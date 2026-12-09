///|
fn[T] with_destructuring_iterator_error_cleanup(
  action : () -> T raise Error,
  on_yield : () -> Unit,
  on_error : () -> Unit,
) -> T raise Error {
  let result : Result[T, Error] = Ok(action()) catch { error => Err(error) }
  match result {
    Ok(value) => value
    Err(error) => {
      if error is YieldSignal(_) {
        on_yield()
      } else {
        on_error()
      }
      raise error
    }
  }
}

///|
fn Interpreter::destructuring_property_key(
  self : Interpreter,
  ctx : ExecContext,
  prop : @ast.PropPat,
  env : Environment,
) -> Value raise Error {
  match prop.computed_key {
    Some(key_expr) => {
      let key_val = self.eval_expr(ctx, key_expr, env)
      to_property_key(key_val, interp=Some(self))
    }
    None => String_(prop.key)
  }
}

///|
fn destructuring_mark_used_key(
  key : Value,
  string_keys : @set.Set[String],
  symbol_keys : Map[Int32, Bool],
) -> Unit {
  match key {
    String_(s) => string_keys.insert(s)
    Symbol(sym) => symbol_keys[sym.id] = true
    _ => ()
  }
}

///|
/// Acquire the synchronous iterator record shared by binding and assignment
/// patterns. GetIterator checks the method with the runtime callability
/// predicate, calls it with the original iterable receiver, then resolves
/// `next` exactly once without checking its callability yet.
fn Interpreter::get_destructuring_iterator(
  self : Interpreter,
  value : Value,
  loc : @token.Loc,
) -> (Value, Value) raise Error {
  let iterator_sym = self.realm_state.well_known_symbols.iterator
  let iterator_method = self.get_computed_property(
    value,
    Symbol(iterator_sym),
    loc,
  )
  if !is_callable(iterator_method) {
    raise @errors.TypeError(
      message=value.to_string() + " is not iterable (cannot destructure)",
    )
  }
  let iterator = self.call_value(iterator_method, value, [], loc)
  let next_method = self.get_iterator_next_method(iterator, loc)
  (iterator, next_method)
}

///|
/// Copy the own enumerable properties that are not excluded by an object
/// binding or assignment pattern. The source and exclusion sets are read-only;
/// the returned object is assembled privately until every observable read has
/// completed.
fn Interpreter::copy_object_rest_properties(
  self : Interpreter,
  value : Value,
  excluded_string_keys : @set.Set[String],
  excluded_symbol_keys : Map[Int32, Bool],
  loc : @token.Loc,
) -> Value raise Error {
  let rest_props : Map[String, Value] = Map([])
  let rest_symbol_props : Map[Int32, Value] = Map([])
  for key in self.own_property_keys(value) {
    self.observe_execution_step()
    let excluded = match key {
      String_(name) => excluded_string_keys.contains(name)
      Symbol(sym) => excluded_symbol_keys.contains(sym.id)
      _ => false
    }
    if excluded {
      continue
    }
    self.observe_execution_step()
    match self.get_own_property(value, key) {
      Some((desc, _)) if desc.enumerable => {
        self.observe_execution_step()
        let property_value = self.get_computed_property(value, key, loc)
        match key {
          String_(name) => rest_props[name] = property_value
          Symbol(sym) => rest_symbol_props[sym.id] = property_value
          _ => ()
        }
      }
      _ => ()
    }
  }
  Object({
    bag: {
      properties: rest_props,
      symbol_properties: rest_symbol_props,
      descriptors: Map([]),
      symbol_descriptors: Map([]),
      internal_slots: Map([]),
      host_slots: Map([]),
    },
    prototype: get_obj_proto(realm_state=Some(self.realm_state)),
    callable: None,
    class_name: "Object",
    extensible: true,
    arraybuffer_state: None,
  })
}

///|
fn Interpreter::bind_pattern(
  self : Interpreter,
  pattern : @ast.Pattern,
  value : Value,
  env : Environment,
  bk : BindingKind,
  ctx~ : ExecContext,
) -> Unit raise Error {
  match pattern {
    IdentPat(name) =>
      if bk == VarBinding && env.bindings.contains(name) {
        env.assign(name, value)
      } else if (bk == LetBinding || bk == ConstBinding) &&
        env.bindings.contains(name) {
        // let/const hoisted with TDZ - initialize it
        env.initialize(name, value)
      } else {
        env.def(name, value, bk)
      }
    DefaultPat(inner_pat, default_expr) => {
      let final_val : Value = if value is Undefined {
        match inner_pat {
          IdentPat(name) => self.eval_named_expr(ctx, default_expr, env, name)
          _ => self.eval_expr(ctx, default_expr, env)
        }
      } else {
        value
      }
      self.bind_pattern(inner_pat, final_val, env, bk, ctx~)
    }
    AssignTarget(expr) =>
      // Member expression targets are only valid in assignment destructuring,
      // not in binding declarations (let/const/var). Delegate to assign_to_expr.
      self.assign_to_expr(ctx, expr, value, env)
    ArrayPat(elements, rest) => {
      // Per spec, destructuring null/undefined must throw TypeError
      if value is (Null | Undefined) {
        raise @errors.TypeError(
          message=value.to_string() + " is not iterable (cannot destructure)",
        )
      }
      // Always use iterator protocol per spec (ArrayBindingPattern uses GetIterator)
      let loc_dstr = @token.Loc::default()
      // On generator resume with a stacked dstr iterator: abrupt resumes close
      // and signal; normal (NextAction) resumes drain stale entries without
      // calling return() — the replay creates fresh iterators.
      match ctx.current_generator {
        Some(g) if g.dstr_iterator_stack.length() > 0 =>
          match g.resume_action {
            ReturnAction(_) | ThrowAction(_) =>
              self.close_dstr_stack_on_abrupt_resume(g, loc_dstr)
            NextAction =>
              while g.dstr_iterator_stack.length() > 0 {
                let _ = g.dstr_iterator_stack.pop()
              }
          }
        _ => ()
      }
      // Per spec §7.4.1 GetIterator: next method lookup is part of iterator record
      // construction; its getter is observable even for empty patterns.
      let (iterator, next_method) = self.get_destructuring_iterator(
        value, loc_dstr,
      )
      // Per spec: ArrayBindingPattern : [ ] still requires GetIterator + IteratorClose
      if elements.length() == 0 && rest is None {
        self.iterator_close(iterator, loc_dstr)
        return
      }
      // Lazily consume iterator values per spec — one next() call per element
      let mut iter_done = false
      for i = 0; i < elements.length(); i = i + 1 {
        // Advance iterator one step for this element position. Elisions only
        // perform IteratorStep; they must not perform IteratorValue.
        match elements[i] {
          Some(pat) => {
            let val : Value = if iter_done {
              Undefined
            } else {
              match self.iterator_step_result(iterator, next_method, loc_dstr) {
                None => {
                  iter_done = true
                  Undefined
                }
                Some(result) => self.iterator_result_value(result, loc_dstr)
              }
            }
            with_destructuring_iterator_error_cleanup(
              fn() raise { self.bind_pattern(pat, val, env, bk, ctx~) },
              fn() {
                if !iter_done {
                  match ctx.current_generator {
                    Some(g) => g.dstr_iterator_stack.push(iterator)
                    None => ()
                  }
                }
              },
              fn() {
                if !iter_done {
                  self.iterator_close_throw(iterator, loc_dstr)
                }
              },
            )
          }
          None =>
            if !iter_done {
              match self.iterator_step_result(iterator, next_method, loc_dstr) {
                None => iter_done = true
                Some(_) => ()
              }
            }
        }
      }
      // Handle rest pattern: collect remaining iterator values
      match rest {
        Some(rest_pat) => {
          let rest_elements : Array[Value] = []
          if iter_done {
            // iterator already exhausted, rest is empty
          } else {
            while true {
              match self.iterator_step_value(iterator, next_method, loc_dstr) {
                None => break
                Some(value) => rest_elements.push(value)
              }
            }
          }
          self.bind_pattern(rest_pat, make_array(rest_elements), env, bk, ctx~)
        }
        None =>
          // Per spec: IteratorClose — call iterator.return() if not exhausted
          if iter_done == false {
            self.iterator_close(iterator, loc_dstr)
          }
      }
    }
    ObjectPat(props, rest) => {
      // Per spec, destructuring null/undefined must throw TypeError
      if value is (Null | Undefined) {
        raise @errors.TypeError(
          message="Cannot destructure " + value.to_string() + " value",
        )
      }
      let used_string_keys : @set.Set[String] = Default::default()
      let used_symbol_keys : Map[Int32, Bool] = Map([])
      for prop in props {
        let property_key = self.destructuring_property_key(ctx, prop, env)
        destructuring_mark_used_key(
          property_key, used_string_keys, used_symbol_keys,
        )
        match prop.value {
          IdentPat(name) =>
            if bk == VarBinding {
              // SingleNameBinding resolves the binding before GetV(value, P),
              // so object-environment HasBinding traps are observable before
              // the source getter or default initializer runs.
              let _ = env.has(name)
            }
          _ => ()
        }
        let val : Value = self.get_computed_property(
          value,
          property_key,
          @token.Loc::default(),
        )
        let final_val : Value = if val is Undefined {
          match prop.default_val {
            Some(default_expr) =>
              match prop.value {
                IdentPat(name) =>
                  self.eval_named_expr(ctx, default_expr, env, name)
                _ => self.eval_expr(ctx, default_expr, env)
              }
            None => Undefined
          }
        } else {
          val
        }
        self.bind_pattern(prop.value, final_val, env, bk, ctx~)
      }
      match rest {
        Some(rest_pat) => {
          let loc_rest = @token.Loc::default()
          self.bind_pattern(
            rest_pat,
            self.copy_object_rest_properties(
              value, used_string_keys, used_symbol_keys, loc_rest,
            ),
            env,
            bk,
            ctx~,
          )
        }
        None => ()
      }
    }
  }
}

///|
fn Interpreter::assign_pattern(
  self : Interpreter,
  ctx : ExecContext,
  pattern : @ast.Pattern,
  value : Value,
  env : Environment,
) -> Unit raise Error {
  match pattern {
    IdentPat(name) => {
      @static_semantics.validate_strict_assignment_target_name(ctx.strict, name)
      let reference = self.run_binding_reference_resolution(
        ctx,
        env,
        name,
        @token.Loc::default(),
      )
      let _ = self.run_binding_reference_put(reference, value)
    }
    DefaultPat(inner_pat, default_expr) => {
      let final_val : Value = if value is Undefined {
        match inner_pat {
          IdentPat(name) => self.eval_named_expr(ctx, default_expr, env, name)
          _ => self.eval_expr(ctx, default_expr, env)
        }
      } else {
        value
      }
      self.assign_pattern(ctx, inner_pat, final_val, env)
    }
    AssignTarget(expr) =>
      // Member expression assignment target: [obj.x] = [1]
      self.assign_to_expr(ctx, expr, value, env)
    ArrayPat(elements, rest) => {
      // Per spec, destructuring null/undefined must throw TypeError
      if value is (Null | Undefined) {
        raise @errors.TypeError(
          message=value.to_string() + " is not iterable (cannot destructure)",
        )
      }
      // Always use iterator protocol per spec (ArrayAssignmentPattern uses GetIterator)
      let loc_dstr = @token.Loc::default()
      // On generator resume with a stacked dstr iterator: abrupt resumes close
      // and signal; normal (NextAction) resumes drain stale entries without
      // calling return() — the replay creates fresh iterators.
      match ctx.current_generator {
        Some(g) if g.dstr_iterator_stack.length() > 0 =>
          match g.resume_action {
            ReturnAction(_) | ThrowAction(_) =>
              self.close_dstr_stack_on_abrupt_resume(g, loc_dstr)
            NextAction =>
              while g.dstr_iterator_stack.length() > 0 {
                let _ = g.dstr_iterator_stack.pop()
              }
          }
        _ => ()
      }
      // Per spec §7.4.1 GetIterator: next method lookup is part of iterator record
      // construction; its getter is observable even for empty patterns.
      let (iterator_a, next_method_a) = self.get_destructuring_iterator(
        value, loc_dstr,
      )
      // Per spec: ArrayAssignmentPattern : [ ] still requires GetIterator + IteratorClose
      if elements.length() == 0 && rest is None {
        self.iterator_close(iterator_a, loc_dstr)
        return
      }
      // Lazily consume iterator values per spec — one next() call per element.
      // For AssignTarget elements, lref is evaluated BEFORE the iterator step
      // per spec §13.1 (lref-before-IteratorStepValue ordering).
      let mut iter_done_a = false
      for i = 0; i < elements.length(); i = i + 1 {
        // Advance iterator one step for this element position. Elisions only
        // perform IteratorStep; they must not perform IteratorValue.
        match elements[i] {
          Some(pat) => {
            // For AssignTarget patterns, pre-evaluate the lref before consuming
            // from the iterator so that lref errors fire before next() is called.
            let assign_expr : @ast.Expr? = match pat {
              AssignTarget(expr) => Some(expr)
              DefaultPat(AssignTarget(expr), _) => Some(expr)
              IdentPat(name) => Some(@ast.Ident(name, @token.Loc::default()))
              DefaultPat(IdentPat(name), _) =>
                Some(@ast.Ident(name, @token.Loc::default()))
              _ => None
            }
            match assign_expr {
              Some(expr) => {
                // Phase 1: evaluate lref (may throw before any iterator call)
                let lref = with_destructuring_iterator_error_cleanup(
                  fn() raise { self.eval_lref_of_expr(ctx, expr, env) },
                  fn() {
                    if !iter_done_a {
                      match ctx.current_generator {
                        Some(g) => g.dstr_iterator_stack.push(iterator_a)
                        None => ()
                      }
                    }
                  },
                  fn() {
                    if !iter_done_a {
                      self.iterator_close_throw(iterator_a, loc_dstr)
                    }
                  },
                )
                // Phase 2: consume one value from iterator
                let val : Value = if iter_done_a {
                  Undefined
                } else {
                  let step = self.iterator_step_result(
                    iterator_a, next_method_a, loc_dstr,
                  )
                  match step {
                    None => {
                      iter_done_a = true
                      Undefined
                    }
                    Some(result) =>
                      with_destructuring_iterator_error_cleanup(
                        fn() raise {
                          self.iterator_result_value(result, loc_dstr)
                        },
                        fn() { self.iterator_close_throw(iterator_a, loc_dstr) },
                        fn() { self.iterator_close_throw(iterator_a, loc_dstr) },
                      )
                  }
                }
                // Phase 3: apply default initializer if element is undefined
                let final_val : Value = match pat {
                  DefaultPat(inner_pat, default_expr) =>
                    if val is Undefined {
                      with_destructuring_iterator_error_cleanup(
                        fn() raise {
                          match inner_pat {
                            IdentPat(name) =>
                              self.eval_named_expr(ctx, default_expr, env, name)
                            _ => self.eval_expr(ctx, default_expr, env)
                          }
                        },
                        fn() {
                          if !iter_done_a {
                            match ctx.current_generator {
                              Some(g) => g.dstr_iterator_stack.push(iterator_a)
                              None => ()
                            }
                          }
                        },
                        fn() {
                          if !iter_done_a {
                            self.iterator_close_throw(iterator_a, loc_dstr)
                          }
                        },
                      )
                    } else {
                      val
                    }
                  _ => val
                }
                // Phase 4: assign via the pre-evaluated lref
                with_destructuring_iterator_error_cleanup(
                  fn() raise { self.put_lref(ctx, lref, final_val, env) },
                  () => (),
                  fn() {
                    if !iter_done_a {
                      self.iterator_close_throw(iterator_a, loc_dstr)
                    }
                  },
                )
              }
              None => {
                // Non-AssignTarget: consume from iterator, then bind pattern
                let val : Value = if iter_done_a {
                  Undefined
                } else {
                  match
                    self.iterator_step_result(
                      iterator_a, next_method_a, loc_dstr,
                    ) {
                    None => {
                      iter_done_a = true
                      Undefined
                    }
                    Some(result) => self.iterator_result_value(result, loc_dstr)
                  }
                }
                with_destructuring_iterator_error_cleanup(
                  fn() raise { self.assign_pattern(ctx, pat, val, env) },
                  fn() {
                    if !iter_done_a {
                      match ctx.current_generator {
                        Some(g) => g.dstr_iterator_stack.push(iterator_a)
                        None => ()
                      }
                    }
                  },
                  fn() {
                    if !iter_done_a {
                      self.iterator_close_throw(iterator_a, loc_dstr)
                    }
                  },
                )
              }
            }
          }
          None =>
            if !iter_done_a {
              match
                self.iterator_step_result(iterator_a, next_method_a, loc_dstr) {
                None => iter_done_a = true
                Some(_) => ()
              }
            }
        }
      }
      // Handle rest pattern: collect remaining iterator values.
      // For AssignTarget rest, lref is evaluated BEFORE consuming rest values.
      let rest_assign_expr : @ast.Expr? = match rest {
        Some(AssignTarget(expr)) => Some(expr)
        Some(IdentPat(name)) => Some(@ast.Ident(name, @token.Loc::default()))
        _ => None
      }
      match rest_assign_expr {
        Some(expr) => {
          // Pre-evaluate lref before consuming rest values from iterator
          let lref = with_destructuring_iterator_error_cleanup(
            fn() raise { self.eval_lref_of_expr(ctx, expr, env) },
            fn() {
              if !iter_done_a {
                match ctx.current_generator {
                  Some(g) => g.dstr_iterator_stack.push(iterator_a)
                  None => ()
                }
              }
            },
            fn() {
              if !iter_done_a {
                self.iterator_close_throw(iterator_a, loc_dstr)
              }
            },
          )
          let rest_elements : Array[Value] = []
          if !iter_done_a {
            while true {
              let step = with_destructuring_iterator_error_cleanup(
                fn() raise {
                  self.iterator_step_value(iterator_a, next_method_a, loc_dstr)
                },
                fn() { self.iterator_close_throw(iterator_a, loc_dstr) },
                fn() { self.iterator_close_throw(iterator_a, loc_dstr) },
              )
              match step {
                None => {
                  iter_done_a = true
                  break
                }
                Some(v) => rest_elements.push(v)
              }
            }
          }
          with_destructuring_iterator_error_cleanup(
            fn() raise {
              self.put_lref(ctx, lref, make_array(rest_elements), env)
            },
            () => (),
            fn() {
              if !iter_done_a {
                self.iterator_close_throw(iterator_a, loc_dstr)
              }
            },
          )
        }
        None =>
          match rest {
            Some(rest_pat) => {
              let rest_elements : Array[Value] = []
              if iter_done_a {
                // iterator already exhausted, rest is empty
              } else {
                while true {
                  match
                    self.iterator_step_value(
                      iterator_a, next_method_a, loc_dstr,
                    ) {
                    None => break
                    Some(value) => rest_elements.push(value)
                  }
                }
              }
              self.assign_pattern(ctx, rest_pat, make_array(rest_elements), env)
            }
            None =>
              // Per spec: IteratorClose — call iterator.return() if not exhausted
              if iter_done_a == false {
                self.iterator_close(iterator_a, loc_dstr)
              }
          }
      }
    }
    ObjectPat(props, rest) => {
      // Per spec, destructuring null/undefined must throw TypeError
      if value is (Null | Undefined) {
        raise @errors.TypeError(
          message="Cannot destructure " + value.to_string() + " value",
        )
      }
      let used_string_keys : @set.Set[String] = Default::default()
      let used_symbol_keys : Map[Int32, Bool] = Map([])
      for prop in props {
        let property_key = self.destructuring_property_key(ctx, prop, env)
        destructuring_mark_used_key(
          property_key, used_string_keys, used_symbol_keys,
        )
        let target_expr : @ast.Expr? = match prop.value {
          AssignTarget(expr) => Some(expr)
          DefaultPat(AssignTarget(expr), _) => Some(expr)
          IdentPat(name) => Some(@ast.Ident(name, @token.Loc::default()))
          DefaultPat(IdentPat(name), _) =>
            Some(@ast.Ident(name, @token.Loc::default()))
          _ => None
        }
        match target_expr {
          Some(expr) => {
            let lref = self.eval_lref_of_expr(ctx, expr, env)
            let val : Value = self.get_computed_property(
              value,
              property_key,
              @token.Loc::default(),
            )
            let default_expr_opt : @ast.Expr? = match prop.default_val {
              Some(d) => Some(d)
              None =>
                match prop.value {
                  DefaultPat(_, d) => Some(d)
                  _ => None
                }
            }
            let final_val : Value = if val is Undefined {
              match default_expr_opt {
                Some(default_expr) =>
                  match prop.value {
                    IdentPat(name) | DefaultPat(IdentPat(name), _) =>
                      self.eval_named_expr(ctx, default_expr, env, name)
                    _ => self.eval_expr(ctx, default_expr, env)
                  }
                None => Undefined
              }
            } else {
              val
            }
            self.put_lref(ctx, lref, final_val, env)
          }
          None => {
            let val : Value = self.get_computed_property(
              value,
              property_key,
              @token.Loc::default(),
            )
            let final_val : Value = if val is Undefined {
              match prop.default_val {
                Some(default_expr) =>
                  match prop.value {
                    IdentPat(name) =>
                      self.eval_named_expr(ctx, default_expr, env, name)
                    _ => self.eval_expr(ctx, default_expr, env)
                  }
                None => Undefined
              }
            } else {
              val
            }
            self.assign_pattern(ctx, prop.value, final_val, env)
          }
        }
      }
      match rest {
        Some(rest_pat) => {
          let loc_rest_a = @token.Loc::default()
          let rest_target_expr : @ast.Expr? = match rest_pat {
            AssignTarget(expr) => Some(expr)
            IdentPat(name) => Some(@ast.Ident(name, loc_rest_a))
            _ => None
          }
          match rest_target_expr {
            Some(expr) => {
              let lref = self.eval_lref_of_expr(ctx, expr, env)
              let rest_obj = self.copy_object_rest_properties(
                value, used_string_keys, used_symbol_keys, loc_rest_a,
              )
              self.put_lref(ctx, lref, rest_obj, env)
            }
            None =>
              self.assign_pattern(
                ctx,
                rest_pat,
                self.copy_object_rest_properties(
                  value, used_string_keys, used_symbol_keys, loc_rest_a,
                ),
                env,
              )
          }
        }
        None => ()
      }
    }
  }
}

///|
pub fn Interpreter::eval_destructure_assign(
  self : Interpreter,
  ctx : ExecContext,
  pattern : @ast.Pattern,
  value : Value,
  env : Environment,
) -> Value raise Error {
  self.assign_pattern(ctx, pattern, value, env)
  value
}

///|
fn Interpreter::assign_to_expr(
  self : Interpreter,
  ctx : ExecContext,
  expr : @ast.Expr,
  value : Value,
  env : Environment,
) -> Unit raise Error {
  match expr {
    Ident(name, ident_loc) => {
      @static_semantics.validate_strict_assignment_target_name(ctx.strict, name)
      let reference = self.run_binding_reference_resolution(
        ctx, env, name, ident_loc,
      )
      let _ = self.run_binding_reference_put(reference, value)
    }
    Member(obj_expr, prop, loc) => {
      let obj = self.eval_expr(ctx, obj_expr, env)
      let _ = self.set_property(obj, prop, value, loc, strict=ctx.strict)
    }
    ComputedMember(obj_expr, key_expr, loc) => {
      let obj = self.eval_expr(ctx, obj_expr, env)
      let key = self.eval_expr(ctx, key_expr, env)
      let _ = self.set_computed_property(
        obj,
        key,
        value,
        loc,
        strict=ctx.strict,
      )
    }
    Call(_, _, _) => {
      if ctx.strict {
        raise @errors.SyntaxError(
          message="Invalid left-hand side in for-in/for-of",
        )
      }
      let _ = self.eval_expr(ctx, expr, env)
      raise @errors.ReferenceError(
        message="Invalid left-hand side in for-in/for-of",
      )
    }
    Grouping(_, _) => {
      let inner = unwrap_groupings(expr)
      match inner {
        Call(_, _, _) => {
          if ctx.strict {
            raise @errors.SyntaxError(
              message="Invalid left-hand side in for-in/for-of",
            )
          }
          let _ = self.eval_expr(ctx, inner, env)
          raise @errors.ReferenceError(
            message="Invalid left-hand side in for-in/for-of",
          )
        }
        _ =>
          raise @errors.ReferenceError(
            message="Invalid left-hand side in for-in/for-of",
          )
      }
    }
    _ =>
      raise @errors.ReferenceError(
        message="Invalid left-hand side in for-in/for-of",
      )
  }
}

// A pre-evaluated assignment reference: the LHS components are resolved eagerly
// before consuming from the iterator, so that lref errors fire before any next() call.

///|
priv enum EvalLRef {
  IdentLRef(ResolvedBindingReference)
  MemberLRef(Value, String, @token.Loc)
  ComputedLRef(Value, Value, @token.Loc)
}

///|
// Evaluate the left-hand side of an assignment target expression without assigning.
// Used to implement spec §13.1 lref-before-IteratorStep ordering in destructuring.
fn Interpreter::eval_lref_of_expr(
  self : Interpreter,
  ctx : ExecContext,
  expr : @ast.Expr,
  env : Environment,
) -> EvalLRef raise Error {
  match expr {
    Ident(name, ident_loc) => {
      @static_semantics.validate_strict_assignment_target_name(ctx.strict, name)
      IdentLRef(
        self.run_binding_reference_resolution(ctx, env, name, ident_loc),
      )
    }
    Member(obj_expr, prop, loc) => {
      let obj = self.eval_expr(ctx, obj_expr, env)
      MemberLRef(obj, prop, loc)
    }
    ComputedMember(obj_expr, key_expr, loc) => {
      let obj = self.eval_expr(ctx, obj_expr, env)
      let key = self.eval_expr(ctx, key_expr, env)
      ComputedLRef(obj, key, loc)
    }
    _ =>
      raise @errors.ReferenceError(
        message="Invalid left-hand side in destructuring assignment",
      )
  }
}

///|
// Assign a value to a pre-evaluated assignment reference.
fn Interpreter::put_lref(
  self : Interpreter,
  ctx : ExecContext,
  lref : EvalLRef,
  value : Value,
  _env : Environment,
) -> Unit raise Error {
  match lref {
    IdentLRef(reference) => {
      let _ = self.run_binding_reference_put(reference, value)
    }
    MemberLRef(obj, prop, loc) => {
      let _ = self.set_property(obj, prop, value, loc, strict=ctx.strict)
    }
    ComputedLRef(obj, key, loc) => {
      let _ = self.set_computed_property(
        obj,
        key,
        value,
        loc,
        strict=ctx.strict,
      )
    }
  }
}
