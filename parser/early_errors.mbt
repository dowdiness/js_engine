///|
// Early-error helpers for formal-parameter validation.
//
// §15.5.1: generator formal parameters must not Contains(YieldExpression).
// §15.8.1: async formal parameters must not Contains(AwaitExpression).
//
// These walkers mirror the runtime versions in interpreter/runtime/generator.mbt
// so the parser can enforce early errors at parse time rather than at the
// dynamic GeneratorFunction/AsyncFunction constructor call site.

///|
fn params_contain_yield(params : Array[@ast.Param]) -> Bool {
  params
  .iter()
  .any(fn(p) {
    let dv = match p.default_val {
      Some(e) => expr_has_yield(e)
      None => false
    }
    let pt = match p.pattern {
      Some(pat) => pat_has_yield(pat)
      None => false
    }
    dv || pt
  })
}

///|
fn params_contain_await(params : Array[@ast.Param]) -> Bool {
  params
  .iter()
  .any(fn(p) {
    let dv = match p.default_val {
      Some(e) => expr_has_await(e)
      None => false
    }
    let pt = match p.pattern {
      Some(pat) => pat_has_await(pat)
      None => false
    }
    dv || pt
  })
}

///|
fn expr_has_yield(expr : @ast.Expr) -> Bool {
  match expr {
    YieldExpr(_, _, _) => true
    // Arrow param defaults are evaluated in the enclosing generator scope.
    ArrowFuncExt(params, _, _, _, _) | AsyncArrowFuncExt(params, _, _, _, _) =>
      params_contain_yield(params)
    // Class heritage and computed member keys are in the enclosing scope.
    ClassExpr(_, superclass, members, _, _) => {
      let h = match superclass {
        Some(e) => expr_has_yield(e)
        None => false
      }
      let m = members
        .iter()
        .any(fn(mbr) {
          match mbr {
            Method(cm) => cm.computed && expr_has_yield(cm.key)
            Field(cf) => cf.computed && expr_has_yield(cf.key)
            StaticBlock(_) => false
          }
        })
      h || m
    }
    // Full function boundaries — yield inside is not the outer generator's.
    ArrowFunc(_, _, _, _)
    | AsyncArrowFunc(_, _, _, _)
    | FuncExpr(_, _, _, _, _)
    | FuncExprExt(_, _, _, _, _, _)
    | GeneratorExpr(_, _, _, _, _)
    | GeneratorExprExt(_, _, _, _, _, _)
    | AsyncFuncExpr(_, _, _, _, _)
    | AsyncFuncExprExt(_, _, _, _, _, _)
    | AsyncGeneratorExpr(_, _, _, _, _)
    | AsyncGeneratorExprExt(_, _, _, _, _, _) => false
    DestructureAssign(pattern, _, _) =>
      pat_has_yield(pattern) ||
      @ast.expr_immediate_children_any(expr, expr_has_yield)
    _ => @ast.expr_immediate_children_any(expr, expr_has_yield)
  }
}

///|
fn pat_has_yield(pat : @ast.Pattern) -> Bool {
  @ast.pattern_immediate_children_any(pat, pat_has_yield, expr_has_yield)
}

///|
fn expr_has_await(expr : @ast.Expr) -> Bool {
  match expr {
    AwaitExpr(_, _) => true
    // Regular arrow param defaults are in the enclosing async scope.
    ArrowFuncExt(params, _, _, _, _) => params_contain_await(params)
    // Class heritage and computed member keys are in the enclosing scope.
    ClassExpr(_, superclass, members, _, _) => {
      let h = match superclass {
        Some(e) => expr_has_await(e)
        None => false
      }
      let m = members
        .iter()
        .any(fn(mbr) {
          match mbr {
            Method(cm) => cm.computed && expr_has_await(cm.key)
            Field(cf) => cf.computed && expr_has_await(cf.key)
            StaticBlock(_) => false
          }
        })
      h || m
    }
    // Full function/async boundaries — await inside is not the outer async's.
    ArrowFunc(_, _, _, _)
    | AsyncArrowFunc(_, _, _, _)
    | AsyncArrowFuncExt(_, _, _, _, _)
    | FuncExpr(_, _, _, _, _)
    | FuncExprExt(_, _, _, _, _, _)
    | GeneratorExpr(_, _, _, _, _)
    | GeneratorExprExt(_, _, _, _, _, _)
    | AsyncFuncExpr(_, _, _, _, _)
    | AsyncFuncExprExt(_, _, _, _, _, _)
    | AsyncGeneratorExpr(_, _, _, _, _)
    | AsyncGeneratorExprExt(_, _, _, _, _, _) => false
    DestructureAssign(pattern, _, _) =>
      pat_has_await(pattern) ||
      @ast.expr_immediate_children_any(expr, expr_has_await)
    _ => @ast.expr_immediate_children_any(expr, expr_has_await)
  }
}

///|
fn pat_has_await(pat : @ast.Pattern) -> Bool {
  @ast.pattern_immediate_children_any(pat, pat_has_await, expr_has_await)
}

///|
fn validate_object_lit_duplicate_proto(
  props : Array[@ast.Property],
  loc : @token.Loc,
) -> Unit raise LocatedParserError {
  let mut proto_count = 0
  for prop in props {
    if prop is @ast.ProtoSetter(_, _, _) {
      proto_count += 1
      if proto_count > 1 {
        located_syntax_error_at(
          loc,
          "Duplicate __proto__ fields are not allowed in object literals at line \{loc.line}, col \{loc.col}",
        )
      }
    }
  }
}

///|
fn validate_program_early_errors(
  stmts : Array[@ast.Stmt],
) -> Unit raise LocatedParserError {
  let stmt_stack : Array[@ast.Stmt] = []
  let expr_stack : Array[@ast.Expr] = []
  let pat_stack : Array[@ast.Pattern] = []
  let push_stmts = fn(xs : Array[@ast.Stmt]) {
    for s in xs {
      stmt_stack.push(s)
    }
  }
  let push_params = fn(params : Array[@ast.Param]) {
    for p in params {
      match p.default_val {
        Some(dv) => expr_stack.push(dv)
        None => ()
      }
      match p.pattern {
        Some(pat) => pat_stack.push(pat)
        None => ()
      }
    }
  }
  let push_class_members = fn(members : Array[@ast.ClassMember]) {
    for mbr in members {
      match mbr {
        Method(cm) => {
          if cm.computed {
            expr_stack.push(cm.key)
          }
          expr_stack.push(cm.value)
        }
        Field(cf) => {
          if cf.computed {
            expr_stack.push(cf.key)
          }
          match cf.initializer {
            Some(v) => expr_stack.push(v)
            None => ()
          }
        }
        StaticBlock(block_stmts, _) => push_stmts(block_stmts)
      }
    }
  }
  push_stmts(stmts)
  while !stmt_stack.is_empty() ||
        !expr_stack.is_empty() ||
        !pat_stack.is_empty() {
    while !stmt_stack.is_empty() {
      let stmt = stmt_stack.pop().unwrap()
      match stmt {
        ExprStmt(e, _) | ThrowStmt(e, _) | ExportDefaultDecl(e, _) =>
          expr_stack.push(e)
        VarDecl(_, _, init, _) =>
          match init {
            Some(e) => expr_stack.push(e)
            None => ()
          }
        ReturnStmt(e, _) =>
          match e {
            Some(expr) => expr_stack.push(expr)
            None => ()
          }
        Block(body, _) | StmtList(body, _) => push_stmts(body)
        IfStmt(cond, then_s, else_s, _) => {
          expr_stack.push(cond)
          stmt_stack.push(then_s)
          match else_s {
            Some(s) => stmt_stack.push(s)
            None => ()
          }
        }
        WhileStmt(cond, body, _) | WithStmt(cond, body, _) => {
          expr_stack.push(cond)
          stmt_stack.push(body)
        }
        DoWhileStmt(body, cond, _) => {
          stmt_stack.push(body)
          expr_stack.push(cond)
        }
        ForStmt(init, cond, update, body, _) => {
          match init {
            Some(s) => stmt_stack.push(s)
            None => ()
          }
          match cond {
            Some(e) => expr_stack.push(e)
            None => ()
          }
          match update {
            Some(e) => expr_stack.push(e)
            None => ()
          }
          stmt_stack.push(body)
        }
        FuncDecl(_, _, body, _, _)
        | GeneratorDecl(_, _, body, _, _)
        | AsyncFuncDecl(_, _, body, _, _)
        | AsyncGeneratorDecl(_, _, body, _, _) => push_stmts(body)
        FuncDeclExt(_, params, _, body, _, _)
        | GeneratorDeclExt(_, params, _, body, _, _)
        | AsyncFuncDeclExt(_, params, _, body, _, _)
        | AsyncGeneratorDeclExt(_, params, _, body, _, _) => {
          push_params(params)
          push_stmts(body)
        }
        TryCatchStmt(try_body, catch_pat, catch_body, finally_body, _) => {
          push_stmts(try_body)
          match catch_pat {
            Some(pat) => pat_stack.push(pat)
            None => ()
          }
          match catch_body {
            Some(b) => push_stmts(b)
            None => ()
          }
          match finally_body {
            Some(b) => push_stmts(b)
            None => ()
          }
        }
        SwitchStmt(disc, cases, _) => {
          expr_stack.push(disc)
          for c in cases {
            match c.condition {
              Some(e) => expr_stack.push(e)
              None => ()
            }
            push_stmts(c.body)
          }
        }
        ForInStmt(_, _, obj, body, _)
        | ForOfStmt(_, _, obj, body, _)
        | AsyncForOfStmt(_, _, obj, body, _) => {
          expr_stack.push(obj)
          stmt_stack.push(body)
        }
        ForInStmtPat(_, pat, obj, body, _)
        | ForOfStmtPat(_, pat, obj, body, _)
        | AsyncForOfStmtPat(_, pat, obj, body, _) => {
          pat_stack.push(pat)
          expr_stack.push(obj)
          stmt_stack.push(body)
        }
        ForInExpr(lhs, obj, body, _)
        | ForOfExpr(lhs, obj, body, _)
        | AsyncForOfExpr(lhs, obj, body, _) => {
          expr_stack.push(lhs)
          expr_stack.push(obj)
          stmt_stack.push(body)
        }
        DestructureDecl(_, pat, init, _) => {
          pat_stack.push(pat)
          expr_stack.push(init)
        }
        LabeledStmt(_, body, _) => stmt_stack.push(body)
        ClassDecl(_, superclass, members, _, _) => {
          match superclass {
            Some(sc) => expr_stack.push(sc)
            None => ()
          }
          push_class_members(members)
        }
        ExportNamedDecl(decl, _, _, _, _) =>
          match decl {
            Some(s) => stmt_stack.push(s)
            None => ()
          }
        BreakStmt(_, _)
        | ContinueStmt(_, _)
        | ImportDecl(_, _, _, _, _, _)
        | ExportAllDecl(_, _, _, _) => ()
      }
    }
    while !expr_stack.is_empty() {
      let expr = expr_stack.pop().unwrap()
      match expr {
        ObjectLit(props, loc) => {
          validate_object_lit_duplicate_proto(props, loc)
          for prop in props {
            match prop {
              Shorthand(_, value, _)
              | ProtoSetter(value, _, _)
              | Spread(value) => expr_stack.push(value)
              KeyValue(key, value)
              | Method(key, value)
              | Accessor(key, _, value) => {
                if key is Computed(key_expr) {
                  expr_stack.push(key_expr)
                }
                expr_stack.push(value)
              }
            }
          }
        }
        FuncExpr(_, _, body, _, _)
        | GeneratorExpr(_, _, body, _, _)
        | AsyncFuncExpr(_, _, body, _, _)
        | AsyncGeneratorExpr(_, _, body, _, _)
        | ArrowFunc(_, body, _, _)
        | AsyncArrowFunc(_, body, _, _) => push_stmts(body)
        FuncExprExt(_, params, _, body, _, _)
        | GeneratorExprExt(_, params, _, body, _, _)
        | AsyncFuncExprExt(_, params, _, body, _, _)
        | AsyncGeneratorExprExt(_, params, _, body, _, _)
        | ArrowFuncExt(params, _, body, _, _)
        | AsyncArrowFuncExt(params, _, body, _, _) => {
          push_params(params)
          push_stmts(body)
        }
        ClassExpr(_, superclass, members, _, _) => {
          match superclass {
            Some(sc) => expr_stack.push(sc)
            None => ()
          }
          push_class_members(members)
        }
        DestructureAssign(pattern, value, _) => {
          pat_stack.push(pattern)
          expr_stack.push(value)
        }
        _ => {
          let _ = @ast.expr_immediate_children_any(expr, fn(child) {
            expr_stack.push(child)
            false
          })
        }
      }
    }
    while !pat_stack.is_empty() {
      let pat = pat_stack.pop().unwrap()
      let _ = @ast.pattern_immediate_children_any(
        pat,
        fn(child_pat) {
          pat_stack.push(child_pat)
          false
        },
        fn(child_expr) {
          expr_stack.push(child_expr)
          false
        },
      )
    }
  }
}
