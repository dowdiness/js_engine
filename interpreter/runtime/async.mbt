///|
/// Create an async function value. When called, it:
/// 1. Creates a Promise
/// 2. Internally creates a generator from the body (await → yield)
/// 3. Auto-steps the generator, resolving/rejecting the Promise
/// 4. Returns the Promise
fn Interpreter::make_async_function(
  self : Interpreter,
  name : String?,
  params : Array[String],
  rest_param : String?,
  body : Array[@ast.Stmt],
  strict : Bool,
  closure : Environment,
  has_name_binding~ : Bool = false,
  is_method~ : Bool = false,
  source_text~ : String? = None,
  is_arrow~ : Bool = false,
) -> Value {
  let func_name = match name {
    Some(n) => n
    None => ""
  }
  let internal_slots : Map[InternalSlotKey, Value] = Map([])
  match source_text {
    Some(text) => internal_slots[SourceText] = String_(text)
    None => ()
  }
  let nf_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let async_proto = get_function_prototype(self)
  let effective_closure : Environment = if has_name_binding {
    match name {
      Some(n) => {
        let ne = Environment::new(parent=Some(closure))
        ne.bindings[n] = {
          value: Undefined,
          kind: FunctionNameBinding,
          initialized: true,
          annex_b_hoisted: false,
          is_parameter: false,
        }
        ne
      }
      None => closure
    }
  } else {
    closure
  }
  // Self-reference cell for arguments.callee (sloppy mapped arguments).
  let self_val : Array[Value] = [Undefined]
  let async_func = stamp_function_realm(
    Object({
      bag: make_property_bag(
        properties={
          "name": String_(func_name),
          "length": Number(params.length().to_double()),
        },
        descriptors={ "name": nf_desc, "length": nf_desc },
        internal_slots~,
      ),
      prototype: async_proto,
      kind: Callable(
        InterpreterCallable(func_name, fn(
          ip : Interpreter,
          this_val : Value,
          args : Array[Value],
        ) -> Value raise {
          // Async lowering is not candidate-owned yet. Keep its deferred body
          // from borrowing an unrelated Bytecode caller's source materializer.
          ip.run_materialized_function(None, fn() {
            run_async_body(
              ip,
              this_val,
              args,
              name,
              params,
              None,
              rest_param,
              body,
              strict,
              effective_closure,
              is_method~,
              is_arrow~,
              callee=self_val[0],
            )
          })
        }),
      ),
      class_name: "AsyncFunction",
      extensible: true,
    }),
    realm_state=Some(self.realm_state),
  )
  self_val[0] = async_func
  if has_name_binding {
    match name {
      Some(n) =>
        match effective_closure.bindings.get(n) {
          Some(b) => b.value = async_func
          None => ()
        }
      None => ()
    }
  }
  async_func
}

///|
fn Interpreter::make_async_function_ext(
  self : Interpreter,
  name : String?,
  params : Array[@ast.Param],
  rest_param : String?,
  body : Array[@ast.Stmt],
  strict : Bool,
  closure : Environment,
  has_name_binding~ : Bool = false,
  is_method~ : Bool = false,
  source_text~ : String? = None,
  is_arrow~ : Bool = false,
) -> Value {
  let func_name = match name {
    Some(n) => n
    None => ""
  }
  let internal_slots : Map[InternalSlotKey, Value] = Map([])
  match source_text {
    Some(text) => internal_slots[SourceText] = String_(text)
    None => ()
  }
  let nf_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let async_proto = get_function_prototype(self)
  let func_length = expected_argument_count_ext(params)
  let effective_closure : Environment = if has_name_binding {
    match name {
      Some(n) => {
        let ne = Environment::new(parent=Some(closure))
        ne.bindings[n] = {
          value: Undefined,
          kind: FunctionNameBinding,
          initialized: true,
          annex_b_hoisted: false,
          is_parameter: false,
        }
        ne
      }
      None => closure
    }
  } else {
    closure
  }
  // Self-reference cell for arguments.callee (sloppy mapped arguments).
  let self_val_ext : Array[Value] = [Undefined]
  let async_func = stamp_function_realm(
    Object({
      bag: make_property_bag(
        properties={
          "name": String_(func_name),
          "length": Number(func_length.to_double()),
        },
        descriptors={ "name": nf_desc, "length": nf_desc },
        internal_slots~,
      ),
      prototype: async_proto,
      kind: Callable(
        InterpreterCallable(func_name, fn(
          ip : Interpreter,
          this_val : Value,
          args : Array[Value],
        ) -> Value raise {
          // Extended parameters share the same pre-start Tree-walker boundary.
          ip.run_materialized_function(None, fn() {
            run_async_body(
              ip,
              this_val,
              args,
              name,
              [],
              Some(params),
              rest_param,
              body,
              strict,
              effective_closure,
              is_method~,
              is_arrow~,
              callee=self_val_ext[0],
            )
          })
        }),
      ),
      class_name: "AsyncFunction",
      extensible: true,
    }),
    realm_state=Some(self.realm_state),
  )
  self_val_ext[0] = async_func
  if has_name_binding {
    match name {
      Some(n) =>
        match effective_closure.bindings.get(n) {
          Some(b) => b.value = async_func
          None => ()
        }
      None => ()
    }
  }
  async_func
}

///|
/// Execute an async function body by creating a generator internally
/// and auto-stepping it with Promise resolution.
fn run_async_body(
  ip : Interpreter,
  this_val : Value,
  args : Array[Value],
  name : String?,
  params : Array[String],
  params_ext : Array[@ast.Param]?,
  rest_param : String?,
  body : Array[@ast.Stmt],
  strict : Bool,
  closure : Environment,
  is_method~ : Bool = false,
  is_arrow~ : Bool = false,
  callee~ : Value = Undefined,
) -> Value {
  let cap = PromiseCapability::intrinsic(ip)
  let promise_val = cap.promise
  let resolve_fn = cap.resolve
  let reject_fn = cap.reject
  // Create a generator object from the async function body.
  // The prototype here is unused for step driving — async_step calls
  // generator_resume() directly, bypassing any prototype dispatch.
  let gen_proto = ip.realm_state.get_generator_proto()
  let func_proto = Object({
    bag: PropertyBag(),
    prototype: gen_proto,
    kind: Ordinary,
    class_name: "Object",
    extensible: true,
  })
  let gen_val = create_generator_instance(
    ip,
    this_val,
    args,
    name,
    params,
    params_ext,
    rest_param,
    body,
    strict,
    closure,
    func_proto,
    is_method~,
    is_arrow~,
    callee~,
    kind=AsyncFunction,
  ) catch {
    JsException(e) => {
      // Parameter binding error rejects the promise
      let _ = ip.call_value(reject_fn, Undefined, [e], @token.Loc::default()) catch {
        _ => Undefined
      }
      return promise_val
    }
    e => {
      let err_val = js_error_to_value_with_env(e, Some(ip.global))
      let _ = ip.call_value(
        reject_fn,
        Undefined,
        [err_val],
        @token.Loc::default(),
      ) catch {
        _ => Undefined
      }
      return promise_val
    }
  }
  // Auto-step the generator
  match get_generator_object(gen_val) {
    Some(gen) => async_step(ip, gen, Undefined, resolve_fn, reject_fn, false)
    None => abort("run_async_body: expected GeneratorObject")
  }
  promise_val
}

///|
/// Auto-step an async function: call step_generator_internal, handle result.
fn async_step(
  ip : Interpreter,
  gen : GeneratorObject,
  value : Value,
  resolve_fn : Value,
  reject_fn : Value,
  is_throw : Bool,
) -> Unit {
  let loc = @token.Loc::default()
  let step = try {
    let resume_kind : ResumeKind = if is_throw {
      Throw(value)
    } else {
      Next(value)
    }
    step_generator_internal(ip, gen, resume_kind)
  } catch {
    e => {
      let err_val = ip.error_to_js_value(e)
      let _ = ip.call_value(reject_fn, Undefined, [err_val], loc) catch {
        _ => Undefined
      }
      return
    }
  }
  match step {
    Completed(result_value) => {
      // Generator completed — resolve the promise
      // Do NOT call run_microtasks() here; the outer event loop
      // (run_microtasks in js_engine.mbt) uses index-based draining
      // and will process any newly enqueued reaction microtasks.
      let _ = ip.call_value(resolve_fn, Undefined, [result_value], loc) catch {
        _ => Undefined
      }
    }
    Suspended(_, awaited) =>
      // Generator yielded (await) — schedule continuation via microtask.
      // Do NOT call run_microtasks() here to avoid recursive re-entry;
      // the outer event loop drains the queue with its while loop.
      async_generator_await(ip, awaited, (i, res) => {
        match res {
          Ok(v) => async_step(i, gen, v, resolve_fn, reject_fn, false)
          Err(e) => async_step(i, gen, e, resolve_fn, reject_fn, true)
        }
      })
  }
}

///|
/// Create an async generator function value (simple params).
fn Interpreter::make_async_generator_function(
  self : Interpreter,
  name : String?,
  params : Array[String],
  rest_param : String?,
  body : Array[@ast.Stmt],
  strict : Bool,
  closure : Environment,
  has_name_binding~ : Bool = false,
  is_method~ : Bool = false,
  source_text~ : String? = None,
) -> Value {
  make_async_gen_function_inner(
    self,
    name,
    params,
    None,
    rest_param,
    body,
    strict,
    closure,
    has_name_binding,
    is_method,
    source_text,
  )
}

///|
/// Create an async generator function value (extended params).
fn Interpreter::make_async_generator_function_ext(
  self : Interpreter,
  name : String?,
  params : Array[@ast.Param],
  rest_param : String?,
  body : Array[@ast.Stmt],
  strict : Bool,
  closure : Environment,
  has_name_binding~ : Bool = false,
  is_method~ : Bool = false,
  source_text~ : String? = None,
) -> Value {
  make_async_gen_function_inner(
    self,
    name,
    [],
    Some(params),
    rest_param,
    body,
    strict,
    closure,
    has_name_binding,
    is_method,
    source_text,
  )
}

///|
/// Shared factory for async generator functions.
/// Builds the function object with async generator prototype and class name.
fn make_async_gen_function_inner(
  interp : Interpreter,
  name : String?,
  params : Array[String],
  params_ext : Array[@ast.Param]?,
  rest_param : String?,
  body : Array[@ast.Stmt],
  strict : Bool,
  closure : Environment,
  has_name_binding : Bool,
  is_method : Bool,
  source_text : String?,
) -> Value {
  // Use the shared %AsyncGeneratorPrototype% singleton (set up during interpreter init).
  let async_gen_proto = interp.realm_state.get_async_generator_proto()
  let func_prototype = Object({
    bag: PropertyBag(),
    prototype: async_gen_proto,
    kind: Ordinary,
    class_name: "AsyncGenerator",
    extensible: true,
  })
  // Use the shared %AsyncGeneratorFunction%.prototype (not the sync generator's prototype).
  let gen_func_proto = interp.realm_state.get_async_generator_function_proto()
  let func_name = match name {
    Some(n) => n
    None => ""
  }
  let func_length = match params_ext {
    Some(pext) => expected_argument_count_ext(pext)
    None => params.length()
  }
  let fn_props : Map[String, Value] = Map([])
  fn_props["prototype"] = func_prototype
  fn_props["name"] = String_(func_name)
  fn_props["length"] = Number(func_length.to_double())
  let internal_slots : Map[InternalSlotKey, Value] = Map([])
  match source_text {
    Some(text) => internal_slots[SourceText] = String_(text)
    None => ()
  }
  let nf_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let effective_closure : Environment = if has_name_binding {
    match name {
      Some(n) => {
        let ne = Environment::new(parent=Some(closure))
        ne.bindings[n] = {
          value: Undefined,
          kind: FunctionNameBinding,
          initialized: true,
          annex_b_hoisted: false,
          is_parameter: false,
        }
        ne
      }
      None => closure
    }
  } else {
    closure
  }
  let self_val : Array[Value] = [Undefined]
  let async_gen_func = stamp_function_realm(
    Object({
      bag: make_property_bag(
        properties=fn_props,
        descriptors={
          "name": nf_desc,
          "length": nf_desc,
          "prototype": {
            writable: true,
            enumerable: false,
            configurable: false,
            getter: None,
            setter: None,
            is_accessor: false,
          },
        },
        internal_slots~,
      ),
      prototype: gen_func_proto,
      kind: Callable(
        InterpreterCallable(func_name, fn(ip, this_val, args) raise {
          create_generator_instance(
            ip,
            this_val,
            args,
            name,
            params,
            params_ext,
            rest_param,
            body,
            strict,
            effective_closure,
            async_gen_proto,
            is_method~,
            callee=self_val[0],
            kind=AsyncGenerator,
          )
        }),
      ),
      class_name: "AsyncGeneratorFunction",
      extensible: true,
    }),
    realm_state=Some(interp.realm_state),
  )
  self_val[0] = async_gen_func
  if has_name_binding {
    match name {
      Some(n) =>
        match effective_closure.bindings.get(n) {
          Some(b) => b.value = async_gen_func
          None => ()
        }
      None => ()
    }
  }
  async_gen_func
}

///|
fn async_generator_enqueue(
  ip : Interpreter,
  receiver : Value,
  resume_kind : ResumeKind,
) -> Value {
  let cap = PromiseCapability::intrinsic(ip)
  let gen = match get_generator_object(receiver) {
    Some(g) if g.kind is AsyncGenerator => g
    _ => {
      async_generator_invalid_receiver(ip, cap)
      return cap.promise
    }
  }
  gen.async_queue.push({ resume_kind, capability: cap, })
  match gen.state {
    Executing | AwaitingReturn => ()
    Completed => async_generator_drain_queue(ip, gen)
    SuspendedYield => async_generator_resume_next(ip, gen)
    SuspendedStart =>
      match resume_kind {
        Next(_) => async_generator_drive(ip, gen, resume_kind)
        Return(v) => async_generator_await_return(ip, gen, v)
        Throw(e) => async_generator_finish(ip, gen, Err(e))
      }
  }
  cap.promise
}

///|
fn async_generator_invalid_receiver(
  ip : Interpreter,
  cap : PromiseCapability,
) -> Unit {
  let error = ip.error_to_js_value(
    @errors.TypeError(message="Incompatible async generator receiver"),
  )
  ignore(
    ip.call_value(cap.reject, Undefined, [error], @token.Loc::default()) catch {
      _ => Undefined
    },
  )
}

///|
fn async_generator_complete_step(
  ip : Interpreter,
  gen : GeneratorObject,
  result : Result[Value, Value],
  done~ : Bool,
) -> Unit {
  let cap = gen.async_queue.remove(0).capability
  let (settle, value) = match result {
    Ok(v) =>
      (
        cap.resolve,
        make_iterator_result_object_with_proto(
          v,
          done,
          ip.realm_state.get_obj_proto(),
        ),
      )
    Err(e) => (cap.reject, e)
  }
  ignore(
    ip.call_value(settle, Undefined, [value], @token.Loc::default()) catch {
      _ => Undefined
    },
  )
}

///|
fn async_generator_finish(
  ip : Interpreter,
  gen : GeneratorObject,
  result : Result[Value, Value],
) -> Unit {
  complete_generator(gen)
  async_generator_complete_step(ip, gen, result, done=true)
  async_generator_drain_queue(ip, gen)
}

///|
fn async_generator_drain_queue(ip : Interpreter, gen : GeneratorObject) -> Unit {
  while gen.state is Completed && !gen.async_queue.is_empty() {
    match gen.async_queue[0].resume_kind {
      Next(_) =>
        async_generator_complete_step(ip, gen, Ok(Undefined), done=true)
      Throw(e) => async_generator_complete_step(ip, gen, Err(e), done=true)
      Return(v) => {
        async_generator_await_return(ip, gen, v)
        return
      }
    }
  }
}

///|
/// PromiseResolve can throw synchronously before either reaction is installed.
fn async_generator_await(
  ip : Interpreter,
  value : Value,
  continuation : (Interpreter, Result[Value, Value]) -> Unit,
) -> Unit {
  fn reaction(rejected : Bool) -> Value {
    make_interp_method_func(
      name="",
      length=1,
      realm_state=Some(ip.realm_state),
      (i, _, args) => {
        let v = args.get(0).unwrap_or(Undefined)
        continuation(i, if rejected { Err(v) } else { Ok(v) })
        Undefined
      },
    )
  }
  await_intrinsic_promise(ip, value, reaction(false), reaction(true)) catch {
    e => continuation(ip, Err(ip.error_to_js_value(e)))
  }
}

///|
fn async_generator_await_return(
  ip : Interpreter,
  gen : GeneratorObject,
  value : Value,
) -> Unit {
  gen.state = AwaitingReturn
  async_generator_await(ip, value, (i, result) => {
    async_generator_finish(i, gen, result)
  })
}

///|
fn async_generator_resume_next(ip : Interpreter, gen : GeneratorObject) -> Unit {
  match gen.async_queue[0].resume_kind {
    Return(v) => {
      // AsyncGeneratorUnwrapYieldResumption applies only to external returns.
      gen.state = Executing
      async_generator_await(ip, v, (i, result) => {
        let action : ResumeKind = match result {
          Ok(rv) => Return(rv)
          Err(e) => Throw(e)
        }
        async_generator_drive(i, gen, action)
      })
    }
    action => async_generator_drive(ip, gen, action)
  }
}

///|
fn async_generator_yield(
  ip : Interpreter,
  gen : GeneratorObject,
  v : Value,
) -> Unit {
  async_generator_complete_step(ip, gen, Ok(v), done=false)
  if gen.async_queue.is_empty() {
    gen.state = SuspendedYield
  } else {
    async_generator_resume_next(ip, gen)
  }
}

///|
fn async_generator_drive(
  ip : Interpreter,
  gen : GeneratorObject,
  action : ResumeKind,
) -> Unit {
  let loc = @token.Loc::default()
  let step = step_generator_internal(ip, gen, action) catch {
    e => {
      async_generator_finish(ip, gen, Err(ip.error_to_js_value(e)))
      return
    }
  }
  let (suspension, value) = match step {
    Completed(v) => {
      async_generator_finish(ip, gen, Ok(v))
      return
    }
    Suspended(Async(s), v) => (s, v)
    Suspended(SyncYield | SyncDelegateYield, _) =>
      abort("Unexpected sync yield in async generator")
  }
  gen.state = Executing
  async_generator_await(ip, value, (i, result) => {
    let next : ResumeKind = match (suspension, result) {
      (Await, Ok(v)) => Next(v)
      (Await, Err(e)) => Throw(e)
      (AsyncReturnAwait, Ok(v)) => Return(v)
      (AsyncReturnAwait, Err(e)) => Throw(e)
      (AsyncYield, Ok(v)) => {
        async_generator_yield(i, gen, v)
        return
      }
      (AsyncYield, Err(e)) => Throw(e)
      (AsyncDelegateAwait(_), Err(e)) => {
        gen.delegation = NotDelegating
        Throw(e)
      }
      (AsyncDelegateAwait(from_return~), Ok(ir)) => {
        let (finished, inner) = try {
          guard is_object_value(ir) else {
            raise @errors.TypeError(message="Iterator result is not an object")
          }
          let finished = is_truthy(i.get_property(ir, "done", loc))
          (finished, i.get_property(ir, "value", loc))
        } catch {
          e => {
            gen.delegation = NotDelegating
            async_generator_drive(i, gen, Throw(i.error_to_js_value(e)))
            return
          }
        }
        guard finished else {
          // Async yield* forwards the inner value without a second Await.
          async_generator_yield(i, gen, inner)
          return
        }
        gen.delegation = NotDelegating
        if from_return {
          Return(inner)
        } else {
          Next(inner)
        }
      }
      (AsyncDelegateCloseForThrow, Ok(close)) => {
        gen.delegation = NotDelegating
        let message = if is_object_value(close) {
          "Iterator does not have a 'throw' method"
        } else {
          "Iterator close result is not an object"
        }
        Throw(i.error_to_js_value(@errors.TypeError(message~)))
      }
      (AsyncDelegateCloseForThrow, Err(e)) => {
        gen.delegation = NotDelegating
        Throw(e)
      }
    }
    async_generator_drive(i, gen, next)
  })
}

///|
/// Get the function prototype for async function objects.
fn get_function_prototype(interp : Interpreter) -> Value {
  interp.realm_state.get_async_function_proto()
}

///|
/// Set up the AsyncFunction constructor and prototype chain.
/// Mirrors setup_generator_function_constructor in generator.mbt.
///
/// Prototype chain (per ES spec):
///   AsyncFunction.__proto__ === Function
///   AsyncFunction.prototype.__proto__ === Function.prototype
///   AsyncFunction.prototype[@@toStringTag] === "AsyncFunction"
///   AsyncFunction.prototype.constructor === AsyncFunction
pub fn setup_async_function_constructor(
  env : Environment,
  realm_state : RealmState,
  well_known_symbols~ : WellKnownSymbols,
) -> Unit {
  // %AsyncFunction.prototype% inherits from Function.prototype
  let func_proto = realm_state.get_func_proto()
  let af_sym_props : Map[Int32, Value] = Map([])
  let af_sym_descs : Map[Int32, PropDescriptor] = Map([])
  let tostringtag_sym = well_known_symbols.to_string_tag
  af_sym_props[tostringtag_sym.id] = String_("AsyncFunction")
  af_sym_descs[tostringtag_sym.id] = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let async_func_proto : Value = Object({
    bag: make_property_bag(
      symbol_properties=af_sym_props,
      symbol_descriptors=af_sym_descs,
    ),
    prototype: func_proto,
    kind: Ordinary,
    class_name: "AsyncFunction",
    extensible: true,
  })
  // AsyncFunction constructor: AsyncFunction(p1, p2, ..., body)
  let async_func_ctor : Value = make_interp_method_func(
    name="AsyncFunction",
    length=1,
    realm_state=Some(realm_state),
    fn(interp, _this, args) raise {
      // §20.2.1.1: coerce all parameter args before the body arg
      let param_parts : Array[String] = []
      for i in 0..<(args.length() - 1) {
        match args[i] {
          String_(s) => param_parts.push(s)
          _ => param_parts.push(to_js_string(args[i], interp=Some(interp)))
        }
      }
      let body_str = match args {
        [] => ""
        [.., last] =>
          match last {
            String_(s) => s
            _ => to_js_string(last, interp=Some(interp))
          }
      }
      interp.ensure_can_compile_strings()
      let params_str = param_parts.join(",")
      let parsed = @parser.parse_dynamic_function(
        params_str,
        body_str,
        is_async=true,
      )
      let body = parsed.body
      let source_text = Some(
        "async function anonymous(" + params_str + "\n) {\n" + body_str + "\n}",
      )
      match parsed.params {
        Simple(params) => {
          let body_strict = @static_semantics.has_use_strict(body)
          validate_function_constructor_params(true, params, None, body)
          interp.validate_block_early_errors(body, body_strict)
          interp.make_async_function(
            Some("anonymous"),
            params,
            None,
            body,
            body_strict,
            interp.global,
            source_text~,
          )
        }
        Extended(params, rest_param) => {
          let body_strict = @static_semantics.has_use_strict(body)
          validate_function_constructor_params_ext(params, rest_param, body)
          interp.validate_block_early_errors(body, body_strict)
          interp.make_async_function_ext(
            Some("anonymous"),
            params,
            rest_param,
            body,
            body_strict,
            interp.global,
            source_text~,
          )
        }
      }
    },
  )
  // AsyncFunction.prototype.constructor = AsyncFunction
  match async_func_proto {
    Object(data) => {
      data.bag.properties["constructor"] = async_func_ctor
      data.bag.descriptors["constructor"] = {
        writable: false,
        enumerable: false,
        configurable: true,
        getter: None,
        setter: None,
        is_accessor: false,
      }
    }
    _ => ()
  }
  // AsyncFunction.prototype property on the constructor
  match async_func_ctor {
    Object(data) => {
      data.bag.properties["prototype"] = async_func_proto
      data.bag.descriptors["prototype"] = {
        writable: false,
        enumerable: false,
        configurable: false,
        getter: None,
        setter: None,
        is_accessor: false,
      }
    }
    _ => ()
  }
  // §27.7.2: %AsyncFunction%.[[Prototype]] is the intrinsic %Function% constructor.
  let func_ctor = match env.bindings.get("Function") {
    Some(binding) => binding.value
    None => Null
  }
  match async_func_ctor {
    Object(data) => data.prototype = func_ctor
    _ => ()
  }
  // Note: AsyncFunction is NOT a global property per spec (section 19).
  // It is only reachable via (async function(){}).constructor.
  realm_state.async_function_prototype = Some(async_func_proto)
}

///|
/// Set up the AsyncGeneratorFunction constructor and prototype chain.
/// Mirrors setup_generator_function_constructor in generator.mbt.
///
/// Prototype chain (per ES spec §27.4):
///   %AsyncGeneratorFunction%.__proto__ === Function
///   %AsyncGeneratorFunction%.prototype.__proto__ === Function.prototype
///   %AsyncGeneratorFunction%.prototype[@@toStringTag] === "AsyncGeneratorFunction"
///   %AsyncGeneratorFunction%.prototype.constructor === %AsyncGeneratorFunction%
///   %AsyncGeneratorFunction%.prototype.prototype === %AsyncGeneratorPrototype%
///   %AsyncIteratorPrototype%.__proto__ === Object.prototype
///   %AsyncIteratorPrototype%[@@asyncIterator] returns this
///   %AsyncGeneratorPrototype%.__proto__ === %AsyncIteratorPrototype%
///   %AsyncGeneratorPrototype%.constructor === %AsyncGeneratorFunction%.prototype
///   %AsyncGeneratorPrototype%[@@toStringTag] === "AsyncGenerator"
pub fn setup_async_generator_function_constructor(
  env : Environment,
  realm_state : RealmState,
  well_known_symbols~ : WellKnownSymbols,
) -> Unit {
  let to_string_tag_sym = well_known_symbols.to_string_tag
  let func_proto = realm_state.get_func_proto()
  let non_enum : PropDescriptor = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let non_enum_non_writable : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let frozen : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }

  // Build %AsyncGeneratorFunction%.prototype first so it can be used as the
  // constructor value in %AsyncGeneratorPrototype%'s property map, ensuring
  // insertion order follows spec §27.4.3: constructor, prototype (string keys).
  let agf_sym_props : Map[Int32, Value] = Map([])
  let agf_sym_descs : Map[Int32, PropDescriptor] = Map([])
  agf_sym_props[to_string_tag_sym.id] = String_("AsyncGeneratorFunction")
  agf_sym_descs[to_string_tag_sym.id] = non_enum_non_writable
  let agf_proto : Value = Object({
    bag: make_property_bag(
      symbol_properties=agf_sym_props,
      symbol_descriptors=agf_sym_descs,
    ),
    prototype: func_proto,
    kind: Ordinary,
    class_name: "AsyncGeneratorFunction",
    extensible: true,
  })

  // Reuse the realm-owned %AsyncIteratorPrototype% singleton (§27.1.2).
  let async_iter_proto = realm_state.get_async_iterator_proto()

  // Build %AsyncGeneratorPrototype% — shared singleton for all async gen instances.
  // [[Prototype]] = %AsyncIteratorPrototype% (not Object.prototype).
  // Own string keys follow spec §27.6: constructor, next, return, throw.
  // Own symbol keys: Symbol.toStringTag only — Symbol.asyncIterator is inherited.
  let agp_props : Map[String, Value] = Map([])
  let agp_sym_props : Map[Int32, Value] = Map([])
  let agp_descs : Map[String, PropDescriptor] = Map([])
  let agp_sym_descs : Map[Int32, PropDescriptor] = Map([])

  agp_props["constructor"] = agf_proto
  agp_descs["constructor"] = non_enum_non_writable
  agp_props["next"] = make_interp_method_func(
    name="next",
    length=1,
    realm_state=Some(realm_state),
    fn(ip, this_val, args) {
      let arg = match args {
        [first, ..] => first
        [] => Undefined
      }
      async_generator_enqueue(ip, this_val, Next(arg))
    },
  )
  agp_descs["next"] = non_enum
  agp_props["return"] = make_interp_method_func(
    name="return",
    length=1,
    realm_state=Some(realm_state),
    fn(ip, this_val, args) {
      let arg = match args {
        [first, ..] => first
        [] => Undefined
      }
      async_generator_enqueue(ip, this_val, Return(arg))
    },
  )
  agp_descs["return"] = non_enum
  agp_props["throw"] = make_interp_method_func(
    name="throw",
    length=1,
    realm_state=Some(realm_state),
    fn(ip, this_val, args) {
      let arg = match args {
        [first, ..] => first
        [] => Undefined
      }
      async_generator_enqueue(ip, this_val, Throw(arg))
    },
  )
  agp_descs["throw"] = non_enum
  agp_sym_props[to_string_tag_sym.id] = String_("AsyncGenerator")
  agp_sym_descs[to_string_tag_sym.id] = non_enum_non_writable
  let async_gen_proto : Value = Object({
    bag: make_property_bag(
      properties=agp_props,
      descriptors=agp_descs,
      symbol_properties=agp_sym_props,
      symbol_descriptors=agp_sym_descs,
    ),
    prototype: async_iter_proto,
    kind: Ordinary,
    class_name: "AsyncGenerator",
    extensible: true,
  })

  // Build AsyncGeneratorFunction constructor
  let async_gen_func_ctor : Value = make_interp_method_func(
    name="AsyncGeneratorFunction",
    length=1,
    realm_state=Some(realm_state),
    fn(interp, _this, args) raise {
      // §20.2.1.1: coerce all parameter args before the body arg
      let param_parts : Array[String] = []
      for i in 0..<(args.length() - 1) {
        match args[i] {
          String_(s) => param_parts.push(s)
          _ => param_parts.push(to_js_string(args[i], interp=Some(interp)))
        }
      }
      let body_str = match args {
        [] => ""
        [.., last] =>
          match last {
            String_(s) => s
            _ => to_js_string(last, interp=Some(interp))
          }
      }
      interp.ensure_can_compile_strings()
      let params_str = param_parts.join(",")
      let parsed = @parser.parse_dynamic_function(
        params_str,
        body_str,
        is_async=true,
        is_generator=true,
      )
      let body = parsed.body
      let source_text = Some(
        "async function* anonymous(" + params_str + "\n) {\n" + body_str + "\n}",
      )
      match parsed.params {
        Simple(params) => {
          let body_strict = @static_semantics.has_use_strict(body)
          validate_function_constructor_params(true, params, None, body)
          interp.validate_block_early_errors(body, body_strict)
          interp.make_async_generator_function(
            Some("anonymous"),
            params,
            None,
            body,
            body_strict,
            interp.global,
            source_text~,
          )
        }
        Extended(params, rest_param) => {
          let body_strict = @static_semantics.has_use_strict(body)
          validate_function_constructor_params_ext(params, rest_param, body)
          interp.validate_block_early_errors(body, body_strict)
          interp.make_async_generator_function_ext(
            Some("anonymous"),
            params,
            rest_param,
            body,
            body_strict,
            interp.global,
            source_text~,
          )
        }
      }
    },
  )

  // Wire up cross-references between the three objects.
  // %AsyncGeneratorPrototype%.constructor was set at construction time (agf_proto).
  // §27.4.3: agf_proto string keys must be constructor (§27.4.3.1) then prototype (§27.4.3.2).
  match agf_proto {
    Object(data) => {
      data.bag.properties["constructor"] = async_gen_func_ctor
      data.bag.descriptors["constructor"] = non_enum_non_writable
      // §27.4.3.2: prototype property on %AsyncGeneratorFunction%.prototype is configurable
      data.bag.properties["prototype"] = async_gen_proto
      data.bag.descriptors["prototype"] = non_enum_non_writable
    }
    _ => ()
  }
  // §27.4.1: %AsyncGeneratorFunction%.[[Prototype]] = Function (not Function.prototype)
  let function_ctor = env.get("Function") catch { _ => Null }
  match async_gen_func_ctor {
    Object(data) => {
      data.bag.properties["prototype"] = agf_proto
      data.bag.descriptors["prototype"] = frozen
      data.prototype = function_ctor
    }
    _ => ()
  }

  realm_state.async_generator_prototype = Some(async_gen_proto)
  realm_state.async_generator_function_prototype = Some(agf_proto)
}

///|
/// Get an async iterator from an iterable for for-await-of.
/// Tries [Symbol.asyncIterator]() first, falls back to wrapping [Symbol.iterator]()
/// via CreateAsyncFromSyncIterator.
fn get_async_iterator_for_of(
  interp : Interpreter,
  iterable : Value,
  loc : @token.Loc,
) -> Value raise Error {
  let async_iter_sym = interp.realm_state.well_known_symbols.async_iterator
  let async_iter_method = interp.get_computed_property(
    iterable,
    Symbol(async_iter_sym),
    loc,
  )
  match async_iter_method {
    Undefined | Null => {
      // Fall back to sync iterator wrapper
      let sync_iter_sym = interp.realm_state.well_known_symbols.iterator
      let sync_iter_method = interp.get_computed_property(
        iterable,
        Symbol(sync_iter_sym),
        loc,
      )
      guard is_callable(sync_iter_method) else {
        raise @errors.TypeError(
          message="Result of the Symbol.iterator method is not an object",
        )
      }
      let sync_iter = interp.call_value(sync_iter_method, iterable, [], loc)
      let sync_next = interp.get_iterator_next_method(sync_iter, loc)
      create_async_from_sync_iterator(interp, sync_iter, sync_next, loc)
    }
    _ => {
      guard is_callable(async_iter_method) else {
        raise @errors.TypeError(
          message="Result of the Symbol.asyncIterator method is not callable",
        )
      }
      interp.call_value(async_iter_method, iterable, [], loc)
    }
  }
}
