///|
fn expect_int(
  actual : Int32,
  expected : Int32,
  label : String,
) -> Unit raise Error {
  guard actual == expected else {
    fail(
      label +
      ": expected " +
      expected.to_string() +
      ", got " +
      actual.to_string(),
    )
  }
}

///|
fn expect_double(
  actual : Double,
  expected : Double,
  label : String,
) -> Unit raise Error {
  guard actual == expected else {
    fail(
      label +
      ": expected " +
      expected.to_string() +
      ", got " +
      actual.to_string(),
    )
  }
}

///|
fn expect_string(
  actual : String,
  expected : String,
  label : String,
) -> Unit raise Error {
  guard actual == expected else {
    fail(label + ": expected " + expected + ", got " + actual)
  }
}

///|
fn expect_true(actual : Bool, label : String) -> Unit raise Error {
  guard actual else { fail(label) }
}

///|
fn expect_var_kind(
  actual : @ast.VarKind,
  expected : @ast.VarKind,
  label : String,
) -> Unit raise Error {
  guard actual == expected else {
    fail(
      label +
      ": expected " +
      expected.to_string() +
      ", got " +
      actual.to_string(),
    )
  }
}

///|
fn expect_bin_op(
  actual : @ast.BinOp,
  expected : @ast.BinOp,
  label : String,
) -> Unit raise Error {
  guard actual == expected else {
    fail(
      label +
      ": expected " +
      expected.to_string() +
      ", got " +
      actual.to_string(),
    )
  }
}

///|
fn expect_loc(
  actual : @token.Loc,
  line : Int32,
  col : Int32,
  offset : Int32,
  label : String,
) -> Unit raise Error {
  expect_int(actual.line, line, label + " line")
  expect_int(actual.col, col, label + " col")
  expect_int(actual.offset, offset, label + " offset")
}

///|
fn expect_lex_form(
  actual : @token.LexForm,
  expected : @token.LexForm,
) -> Unit raise Error {
  guard actual == expected else {
    fail(
      "expected lex_form " +
      expected.to_string() +
      ", got " +
      actual.to_string(),
    )
  }
}

///|
fn expect_number_lit(
  actual : @ast.Expr,
  expected : Double,
  line : Int32,
  col : Int32,
  offset : Int32,
  label : String,
) -> Unit raise Error {
  match actual {
    NumberLit(value, lex_form, loc) => {
      expect_double(value, expected, label + " value")
      expect_lex_form(lex_form, @token.LexForm::LexNormal)
      expect_loc(loc, line, col, offset, label + " loc")
    }
    _ => fail(label + ": expected NumberLit")
  }
}

///|
fn[T] expect_err(result : Result[T, Unit]) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected parser error")
    Err(_) => ()
  }
}

///|
fn expect_parse_err(source : String) -> Unit raise Error {
  let result = Ok(@parser.parse(source, goal=@token.Script)) catch {
    @errors.SyntaxError(_) => Err(())
    error =>
      fail(
        "expected SyntaxError for " +
        source.escape() +
        ", got " +
        error.to_string(),
      )
  }
  match result {
    Ok(_) =>
      fail(
        "expected SyntaxError for " +
        source.escape() +
        ", but parsing succeeded",
      )
    Err(_) => ()
  }
}

///|
fn expect_parse_ok(source : String) -> Unit raise Error {
  let _ = @parser.parse(source, goal=@token.Script) catch {
    error =>
      fail(
        "expected parse success for " +
        source.escape() +
        ", got " +
        error.to_string(),
      )
  }
}

///|
test "parse diagnostic preserves a source span and legacy error surface" {
  match @parser.parse_diagnostic("let =", goal=@token.Script) {
    Ok(_) => fail("expected parse diagnostic failure")
    Err(failure) => {
      inspect(
        failure.message(),
        content="SyntaxError: Expected identifier, got Assign at line 1, col 5",
      )
      match failure.location() {
        Span(span) => {
          let start = span.start()
          let end = span.end()
          json_inspect(
            [start.line, start.col, start.offset, end.line, end.col, end.offset],
            content=[1, 5, 4, 1, 6, 5],
          )
        }
        Point(_) => fail("expected parser token span")
      }
    }
  }
  let legacy_message = try {
    let _ = @parser.parse("let =", goal=@token.Script)
    "no error"
  } catch {
    @errors.SyntaxError(message~) => message
    error => "wrong error: " + error.to_string()
  }
  inspect(
    legacy_message,
    content="Expected identifier, got Assign at line 1, col 5",
  )
}

///|
test "parse variable declaration" {
  let prog = @parser.parse("let x = 42;", goal=@token.Script)
  match prog.stmts[0] {
    VarDecl(kind, name, init, loc) => {
      expect_var_kind(kind, @ast.VarKind::LetKind, "declaration kind")
      expect_string(name, "x", "declaration name")
      expect_loc(loc, 1, 1, 0, "declaration loc")
      match init {
        Some(expr) => expect_number_lit(expr, 42.0, 1, 9, 8, "initializer")
        None => fail("Expected initializer")
      }
    }
    _ => fail("Expected VarDecl")
  }
}

///|
test "parse binary precedence" {
  let prog = @parser.parse("1 + 2 * 3", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Binary(op, left, right, op_loc), stmt_loc) => {
      expect_bin_op(op, @ast.BinOp::Add, "outer operator")
      expect_number_lit(left, 1.0, 1, 1, 0, "left operand")
      expect_loc(op_loc, 1, 3, 2, "outer operator loc")
      expect_loc(stmt_loc, 1, 1, 0, "statement loc")
      match right {
        Binary(inner_op, inner_left, inner_right, inner_loc) => {
          expect_bin_op(inner_op, @ast.BinOp::Mul, "inner operator")
          expect_number_lit(inner_left, 2.0, 1, 5, 4, "inner left operand")
          expect_number_lit(inner_right, 3.0, 1, 9, 8, "inner right operand")
          expect_loc(inner_loc, 1, 7, 6, "inner operator loc")
        }
        _ => fail("Expected right operand Binary")
      }
    }
    _ => fail("Expected ExprStmt(Binary)")
  }
}

///|
test "parse function declaration" {
  let prog = @parser.parse(
    "function add(a, b) { return a + b; }",
    goal=@token.Script,
  )
  expect_int(prog.stmts.length(), 1, "statement count")
  match prog.stmts[0] {
    FuncDecl(name, params, _, _, _) => {
      expect_string(name, "add", "function name")
      json_inspect(params, content=["a", "b"])
    }
    _ => fail("Expected FuncDecl")
  }
}

///|
test "parse if/else" {
  let prog = @parser.parse("if (x > 0) { 1; } else { 2; }", goal=@token.Script)
  match prog.stmts[0] {
    IfStmt(_, _, else_branch, _) =>
      expect_true(!(else_branch is None), "expected else branch")
    _ => fail("Expected IfStmt")
  }
}

///|
test "parse for loop" {
  let prog = @parser.parse(
    "for (let i = 0; i < 10; i = i + 1) { }",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    ForStmt(init, cond, update, _, _) => {
      expect_true(!(init is None), "expected for initializer")
      expect_true(!(cond is None), "expected for condition")
      expect_true(!(update is None), "expected for update")
    }
    _ => fail("Expected ForStmt")
  }
}

///|
test "parse call expression" {
  let prog = @parser.parse("foo(1, 2)", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Call(_, args, _), _) =>
      expect_int(args.length(), 2, "call argument count")
    _ => fail("Expected Call")
  }
}

///|
test "parse member expression" {
  let prog = @parser.parse("console.log(x)", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Call(Member(Ident(obj, _), prop, _), _, _), _) => {
      expect_string(obj, "console", "member object")
      expect_string(prop, "log", "member property")
    }
    _ => fail("Expected member call")
  }
}

///|
test "parse ternary" {
  let prog = @parser.parse("x ? 1 : 2", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Ternary(_, _, _, _), _) => ()
    _ => fail("Expected Ternary")
  }
}

///|
test "parse function expression" {
  let prog = @parser.parse(
    "let f = function(x) { return x; }",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    VarDecl(_, _, Some(FuncExpr(_, params, _, _, _)), _) =>
      json_inspect(params, content=["x"])
    _ => fail("Expected FuncExpr in VarDecl")
  }
}

///|
test "parse unary minus" {
  let prog = @parser.parse("-5", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Unary(Neg, _, _), _) => ()
    _ => fail("Expected unary neg")
  }
}

///|
test "parse typeof" {
  let prog = @parser.parse("typeof x", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Unary(Typeof, _, _), _) => ()
    _ => fail("Expected typeof")
  }
}

///|
test "parse switch statement" {
  let prog = @parser.parse(
    "switch (x) { case 1: break; case 2: break; default: break; }",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    SwitchStmt(_, cases, _) =>
      expect_int(cases.length(), 3, "switch case count")
    _ => fail("Expected SwitchStmt")
  }
}

///|
test "parse do-while" {
  let prog = @parser.parse(
    "do { x = x + 1; } while (x < 10);",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    DoWhileStmt(_, _, _) => ()
    _ => fail("Expected DoWhileStmt")
  }
}

///|
test "parse for-in with var" {
  let prog = @parser.parse("for (let k in obj) { }", goal=@token.Script)
  match prog.stmts[0] {
    ForInStmt(Some(LetKind), name, _, _, _) =>
      expect_string(name, "k", "for-in binding")
    _ => fail("Expected ForInStmt with let")
  }
}

///|
test "parse for-in bare" {
  let prog = @parser.parse("for (k in obj) { }", goal=@token.Script)
  match prog.stmts[0] {
    ForInStmt(None, name, _, _, _) => expect_string(name, "k", "for-in binding")
    _ => fail("Expected ForInStmt bare")
  }
}

///|
test "parse parenthesized for-in/of assignment heads" {
  match @parser.parse("for ((k) of obj) { }", goal=@token.Script).stmts[0] {
    ForOfStmt(None, name, _, _, _) => expect_string(name, "k", "for-of binding")
    _ => fail("Expected parenthesized identifier for-of head")
  }
  match
    @parser.parse("for ((target.x) in obj) { }", goal=@token.Script).stmts[0] {
    ForInExpr(Member(Ident(base, _), prop, _), _, _, _) => {
      expect_string(base, "target", "for-in member base")
      expect_string(prop, "x", "for-in member prop")
    }
    _ => fail("Expected parenthesized member for-in head")
  }
}

///|
test "parenthesized destructuring for-in/of heads are SyntaxError" {
  let object_of = Ok(
    @parser.parse("for (({x}) of [{x: 1}]) { }", goal=@token.Script),
  ) catch {
    _ => Err(())
  }
  expect_err(object_of)
  let array_of = Ok(
    @parser.parse("for (([x]) of [[1]]) { }", goal=@token.Script),
  ) catch {
    _ => Err(())
  }
  expect_err(array_of)
  let object_in = Ok(
    @parser.parse("for (({x}) in obj) { }", goal=@token.Script),
  ) catch {
    _ => Err(())
  }
  expect_err(object_in)
  let array_in = Ok(@parser.parse("for (([x]) in obj) { }", goal=@token.Script)) catch {
    _ => Err(())
  }
  expect_err(array_in)
}

///|
test "parse class accessors allow line terminator after keyword" {
  let prog = @parser.parse(
    "class C { get\nx() { return 1; } set\ny(v) { } }",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    ClassDecl(name, None, members, _, _) => {
      expect_string(name, "C", "class name")
      guard members.length() == 2 else { fail("expected two class members") }
      match members[0] {
        @ast.ClassMember::Method(m) => {
          guard m.kind == @ast.Get else { fail("expected getter") }
        }
        _ => fail("expected getter method")
      }
      match members[1] {
        @ast.ClassMember::Method(m) => {
          guard m.kind == @ast.Set else { fail("expected setter") }
        }
        _ => fail("expected setter method")
      }
    }
    _ => fail("Expected ClassDecl")
  }
}

///|
test "parse class field initializer does not inherit generator yield" {
  let result = Ok(
    @parser.parse(
      "function* g() { class C { static x = yield 1; } }",
      goal=@token.Script,
    ),
  ) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "parse generator methods with yield regexp literal" {
  let _ = @parser.parse("class C { *g(){ yield /x/g; } }", goal=@token.Script)
  let _ = @parser.parse(
    "class C { m(){} *g(){ yield /x/g; } }",
    goal=@token.Script,
  )
  let _ = @parser.parse(
    "class C { async *g(){ yield /x/g; } }",
    goal=@token.Script,
  )
  let _ = @parser.parse("({ *g(){ yield /x/g; } })", goal=@token.Script)
  let _ = @parser.parse("({ async *g(){ yield /x/g; } })", goal=@token.Script)
}

///|
test "parse labeled statement" {
  let prog = @parser.parse(
    "outer: for (let i = 0; i < 3; i = i + 1) { }",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    LabeledStmt(label, _, _) => expect_string(label, "outer", "label")
    _ => fail("Expected LabeledStmt")
  }
}

///|
test "parse break label only on same line" {
  let prog = @parser.parse("while (true) { break\nfoo(); }", goal=@token.Script)
  match prog.stmts[0] {
    WhileStmt(_, Block(body, _), _) => {
      expect_int(body.length(), 2, "while body count")
      match body[0] {
        BreakStmt(None, _) => ()
        _ => fail("Expected unlabeled break")
      }
      match body[1] {
        ExprStmt(Call(Ident(name, _), _, _), _) =>
          expect_string(name, "foo", "call name")
        _ => fail("Expected foo() call")
      }
    }
    _ => fail("Expected WhileStmt with block")
  }
}

///|
test "parse continue label only on same line" {
  let prog = @parser.parse(
    "while (true) { continue\nfoo(); }",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    WhileStmt(_, Block(body, _), _) => {
      expect_int(body.length(), 2, "while body count")
      match body[0] {
        ContinueStmt(None, _) => ()
        _ => fail("Expected unlabeled continue")
      }
      match body[1] {
        ExprStmt(Call(Ident(name, _), _, _), _) =>
          expect_string(name, "foo", "call name")
        _ => fail("Expected foo() call")
      }
    }
    _ => fail("Expected WhileStmt with block")
  }
}

///|
test "parse object literal" {
  let prog = @parser.parse("let o = { a: 1, b: 2 };", goal=@token.Script)
  match prog.stmts[0] {
    VarDecl(_, _, Some(ObjectLit(props, _)), _) =>
      expect_int(props.length(), 2, "object property count")
    _ => fail("Expected ObjectLit")
  }
}

///|
test "parse array literal" {
  let prog = @parser.parse("let a = [1, 2, 3];", goal=@token.Script)
  match prog.stmts[0] {
    VarDecl(_, _, Some(ArrayLit(elems, _)), _) =>
      expect_int(elems.length(), 3, "array element count")
    _ => fail("Expected ArrayLit")
  }
}

///|
test "parse computed member" {
  let prog = @parser.parse("a[0]", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(ComputedMember(Ident(name, _), _, _), _) =>
      expect_string(name, "a", "computed member object")
    _ => fail("Expected ComputedMember")
  }
}

///|
test "parse new expression" {
  let prog = @parser.parse("new Foo(1, 2)", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(NewExpr(Ident(name, _), args, _), _) => {
      expect_string(name, "Foo", "constructor name")
      expect_int(args.length(), 2, "constructor argument count")
    }
    _ => fail("Expected NewExpr")
  }
}

///|
test "parse this expression" {
  let prog = @parser.parse("this.x", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Member(ThisExpr(_), prop, _), _) =>
      expect_string(prop, "x", "this member property")
    _ => fail("Expected this.x")
  }
}

///|
test "parse prefix increment" {
  let prog = @parser.parse("++x", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(UpdateExpr(Increment, _, true, _), _) => ()
    _ => fail("Expected prefix increment")
  }
}

///|
test "parse postfix decrement" {
  let prog = @parser.parse("x--", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(UpdateExpr(Decrement, _, false, _), _) => ()
    _ => fail("Expected postfix decrement")
  }
}

///|
test "parse compound assignment" {
  let prog = @parser.parse("x += 5", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(CompoundAssign(AddAssign, _, _, _), _) => ()
    _ => fail("Expected CompoundAssign")
  }
}

///|
test "parse regexp after logical assignment" {
  let prog = @parser.parse(
    "a &&= /and/; b ||= /or/; c ??= /nullish/",
    goal=@token.Script,
  )
  match prog.stmts {
    [
      ExprStmt(
        CompoundAssign(LogicalAndAssign, _, RegexLit("and", "", _), _),
        _,
      ),
      ExprStmt(CompoundAssign(LogicalOrAssign, _, RegexLit("or", "", _), _), _),
      ExprStmt(
        CompoundAssign(NullishAssign, _, RegexLit("nullish", "", _), _),
        _,
      ),
    ] => ()
    _ => fail("Expected logical assignments with regexp RHS expressions")
  }
}

///|
test "parse bitwise operators" {
  let prog = @parser.parse("a & b | c ^ d", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Binary(BitOr, _, _, _), _) => ()
    _ => fail("Expected BitOr at top level")
  }
}

///|
test "parse shift operators" {
  let prog = @parser.parse("a << 2", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Binary(LShift, _, _, _), _) => ()
    _ => fail("Expected LShift")
  }
}

///|
test "parse comma expression" {
  let prog = @parser.parse("a = 1, b = 2", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Comma(_, _, _), _) => ()
    _ => fail("Expected Comma")
  }
}

///|
test "parse void expression" {
  let prog = @parser.parse("void 0", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Unary(Void, _, _), _) => ()
    _ => fail("Expected void")
  }
}

///|
test "parse delete expression" {
  let prog = @parser.parse("delete obj.prop", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Unary(Delete, _, _), _) => ()
    _ => fail("Expected delete")
  }
}

///|
test "parse bitwise not" {
  let prog = @parser.parse("~x", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Unary(BitNot, _, _), _) => ()
    _ => fail("Expected BitNot")
  }
}

///|
test "parse member assign" {
  let prog = @parser.parse("obj.x = 5", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(MemberAssign(_, prop, _, _), _) =>
      expect_string(prop, "x", "assigned member property")
    _ => fail("Expected MemberAssign")
  }
}

///|
test "parse computed assign" {
  let prog = @parser.parse("arr[0] = 5", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(ComputedAssign(_, _, _, _), _) => ()
    _ => fail("Expected ComputedAssign")
  }
}

///|
test "parse instanceof" {
  let prog = @parser.parse("x instanceof Foo", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Binary(Instanceof, _, _, _), _) => ()
    _ => fail("Expected instanceof")
  }
}

///|
test "parse in operator" {
  let prog = @parser.parse("\"x\" in obj", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Binary(In, _, _, _), _) => ()
    _ => fail("Expected in operator")
  }
}

///|
test "parser propagates lex_form to StringLit" {
  let prog = @parser.parse("\"\\1\"", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(StringLit(_, _, lex_form, _), _) =>
      expect_lex_form(lex_form, @token.LexForm::StringLegacyOctalEscape)
    _ => fail("expected ExprStmt(StringLit(...))")
  }
}

///|
test "parser propagates lex_form for object property key" {
  let prog = @parser.parse("({ \"\\1\": 0 })", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(Grouping(ObjectLit(props, _), _), _) =>
      match props[0] {
        KeyValue(Static(_, lex_form, _), _) =>
          expect_lex_form(lex_form, @token.LexForm::StringLegacyOctalEscape)
        _ => fail("expected KeyValue(Static(...))")
      }
    _ => fail("expected ExprStmt(Grouping(ObjectLit(...)))")
  }
}

///|
test "parser propagates lex_form to NumberLit" {
  let prog = @parser.parse("0777", goal=@token.Script)
  match prog.stmts[0] {
    ExprStmt(NumberLit(_, lex_form, _), _) =>
      expect_lex_form(lex_form, @token.LexForm::NumberLegacyOctalInt)
    _ => fail("expected ExprStmt(NumberLit(...))")
  }
}

///|
test "parser propagates lex_form to numeric property key" {
  let prog = @parser.parse("({ 08: 1 })", goal=@token.Script)
  // Numeric prop key normalizes to StringLit but carries Number's lex_form.
  match prog.stmts[0] {
    ExprStmt(Grouping(ObjectLit(props, _), _), _) =>
      match props[0] {
        KeyValue(Static(_, lex_form, _), _) =>
          expect_lex_form(lex_form, @token.LexForm::NumberNonOctalDecimalInt)
        _ => fail("expected KeyValue(Static(...))")
      }
    _ => fail("expected ExprStmt(Grouping(ObjectLit(...)))")
  }
}

///|
test "object-pattern key carries lex_form" {
  let prog = @parser.parse("let { \"\\1\": x } = o;", goal=@token.Script)
  match prog.stmts[0] {
    DestructureDecl(_, ObjectPat(props, _), _, _) =>
      expect_lex_form(
        props[0].key_lex_form,
        @token.LexForm::StringLegacyOctalEscape,
      )
    _ => fail("expected DestructureDecl with ObjectPat")
  }
}

///|
test "import side-effect propagates source_lex_form" {
  let prog = @parser.parse("import \"\\1\";", goal=@token.Script)
  match prog.stmts[0] {
    ImportDecl(_, _, _, _, lex_form, _) =>
      expect_lex_form(lex_form, @token.LexForm::StringLegacyOctalEscape)
    _ => fail("expected ImportDecl")
  }
}

///|
test "import from-clause propagates source_lex_form" {
  let prog = @parser.parse("import x from \"\\1\";", goal=@token.Script)
  match prog.stmts[0] {
    ImportDecl(_, _, _, _, lex_form, _) =>
      expect_lex_form(lex_form, @token.LexForm::StringLegacyOctalEscape)
    _ => fail("expected ImportDecl")
  }
}

///|
test "export-all propagates source_lex_form" {
  let prog = @parser.parse("export * from \"\\1\";", goal=@token.Script)
  match prog.stmts[0] {
    ExportAllDecl(_, _, lex_form, _) =>
      expect_lex_form(lex_form, @token.LexForm::StringLegacyOctalEscape)
    _ => fail("expected ExportAllDecl")
  }
}

///|
test "export-named-from propagates source_lex_form" {
  let prog = @parser.parse("export {} from \"\\1\";", goal=@token.Script)
  match prog.stmts[0] {
    ExportNamedDecl(_, _, _, lex_form, _) =>
      expect_lex_form(lex_form, @token.LexForm::StringLegacyOctalEscape)
    _ => fail("expected ExportNamedDecl")
  }
}

///|
test "trailing comma in named function params (single)" {
  let prog = @parser.parse("function f(a,) {}", goal=@token.Script)
  match prog.stmts[0] {
    FuncDecl(name, params, _, _, _) => {
      expect_string(name, "f", "function name")
      json_inspect(params, content=["a"])
    }
    _ => fail("Expected FuncDecl")
  }
}

///|
test "trailing comma in named function params (multiple)" {
  let prog = @parser.parse("function f(a, b,) {}", goal=@token.Script)
  match prog.stmts[0] {
    FuncDecl(name, params, _, _, _) => {
      expect_string(name, "f", "function name")
      json_inspect(params, content=["a", "b"])
    }
    _ => fail("Expected FuncDecl")
  }
}

///|
test "trailing comma in nameless function expression params" {
  let prog = @parser.parse("(function (a,) {})", goal=@token.Script)
  expect_int(prog.stmts.length(), 1, "statement count")
}

///|
test "trailing comma in generator params" {
  let prog = @parser.parse(
    "function* g(a, b,) { yield a; }",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    GeneratorDecl(name, params, _, _, _) => {
      expect_string(name, "g", "generator name")
      json_inspect(params, content=["a", "b"])
    }
    _ => fail("Expected GeneratorDecl")
  }
}

///|
test "leading comma in params is SyntaxError" {
  let result = Ok(@parser.parse("function f(,) {}", goal=@token.Script)) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "double comma in params is SyntaxError" {
  let result = Ok(@parser.parse("function f(a,,) {}", goal=@token.Script)) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "trailing comma after rest param is SyntaxError" {
  let result = Ok(@parser.parse("function f(...rest,) {}", goal=@token.Script)) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "trailing comma after rest param with leading param is SyntaxError" {
  let result = Ok(
    @parser.parse("function f(a, ...rest,) {}", goal=@token.Script),
  ) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "ES2015 arrow functions reject a line terminator before the arrow" {
  for
    source in [
      "x\n=> 2", "()\n=> 2", "(x)\n=> x", "async x\n=> x", "async (x)\n=> x",
    ] {
    expect_parse_err(source)
  }
}

///|
test "ES2015 arrow functions have assignment-expression precedence" {
  expect_parse_err("0 || () => 2")
}

///|
test "ES2015 setters reject rest parameters" {
  for
    source in [
      "({ set e(...args) {} })", "({ set e(value, ...rest) {} })", "class C { set e(...args) {} }",
      "class C { set e(value, ...rest) {} }",
    ] {
    expect_parse_err(source)
  }
}

///|
test "ES2015 lexical declarations reject Statement positions" {
  for
    source in [
      "if (true) let x = 1", "if (false) {} else const x = 1", "while (false) let x = 1",
      "for (; false; ) const x = 1", "do let x = 1; while (false)", "with ({}) const x = 1",
      "label: let x = 1", "if (true) let [x] = [1]", "if (true) const { x } = { x: 1 }",
    ] {
    expect_parse_err(source)
  }
}

///|
test "Statement-position let follows ExpressionStatement lookahead" {
  expect_parse_ok("for (var x of []) let\n{}")
  expect_parse_ok("for (var x of []) let\nx = 1;")
  expect_parse_err("for (var x of []) let x = 1;")
  expect_parse_err("for (var x of []) let\n[x] = [];")
}

///|
test "for-of assignment pattern yield shorthand respects generator context" {
  expect_parse_ok("var yield; for ({ yield } of [{ yield: 3 }]) {}")
  expect_parse_err("function* g() { for ({ yield } of []) {} }")
}

///|
test "ES2015 early-error controls remain valid" {
  for
    source in [
      "{ let x = 1; const y = 2; }", "for (let i = 0; i < 1; i++) {}", "function f(...args) { return args; }",
      "() => 2", "(x) => x", "(a, b) => a + b", "(() => 2)", "0 || (() => 2)", "0 || (x => x)",
      "async x => x", "async () => 2", "async (x) => x", "({ set e(value) {} })",
      "class C { set e(value) {} }",
    ] {
    expect_parse_ok(source)
  }
}

///|
test "private early error yield in private read receiver of generator param default" {
  expect_parse_err("function* g(a = (yield this).#x) {}")
}

///|
test "private early error yield in private read receiver of nested arrow default in generator param" {
  expect_parse_err("function* g(a = (q = (yield this).#x) => q) {}")
}

///|
test "private early error yield in private assign receiver of nested arrow default in generator param" {
  expect_parse_err("function* g(a = (q = (yield this).#x = 1) => q) {}")
}

///|
test "private early error yield in private assign value of nested arrow default in generator param" {
  expect_parse_err("function* g(a = (q = this.#x = yield 1) => q) {}")
}

///|
test "private early error await in private read receiver of async param default" {
  expect_parse_err(";(async function f(a = (await this).#x) {})")
}

///|
test "private early error await in private read receiver of nested arrow default in async param" {
  expect_parse_err(";(async function f(a = (q = (await this).#x) => q) {})")
}

///|
test "private early error await in private assign receiver of nested arrow default in async param" {
  expect_parse_err(";(async function f(a = (q = (await this).#x = 1) => q) {})")
}

///|
test "private early error await in private assign value of nested arrow default in async param" {
  expect_parse_err(";(async function f(a = (q = this.#x = await 1) => q) {})")
}

///|
test "private early error generator param default with private read parses when no yield" {
  expect_parse_ok("function* g(a = this.#x) {}")
}

///|
test "private early error generator param default with private assign parses when no yield" {
  expect_parse_ok("function* g(a = (this.#x = 1)) {}")
}

///|
test "private early error yield in nested function body not in arrow param default" {
  expect_parse_ok("function* g(a = (q = function*() { yield 1; }) => q) {}")
}

///|
test "parse_tokens without source leaves source text absent" {
  let source = "function f() {} class C {}"
  let tokens = @lexer.tokenize(source, goal=@token.Script)
  let prog = @parser.parse_tokens(tokens)
  match prog.stmts[0] {
    FuncDecl(_, _, _, _, None) => ()
    _ => fail("Expected FuncDecl without source text")
  }
  match prog.stmts[1] {
    ClassDecl(_, _, _, _, None) => ()
    _ => fail("Expected ClassDecl without source text")
  }
}

///|
test "parser distinguishes __proto__ shorthand from colon and computed forms" {
  let prog = @parser.parse(
    "({ __proto__, __proto__: p, ['__proto__']: q, get __proto__() {} })",
    goal=@token.Script,
  )
  match prog.stmts[0] {
    ExprStmt(Grouping(ObjectLit(props, _), _), _) => {
      assert_eq(props.length(), 4)
      assert_true(props[0] is Shorthand("__proto__", _, _))
      assert_true(props[1] is ProtoSetter(_, _, _))
      assert_true(props[2] is KeyValue(Computed(_), _))
      assert_true(props[3] is Accessor(Static("__proto__", _, _), Get, _))
    }
    _ => fail("expected ExprStmt(Grouping(ObjectLit(...)))")
  }
}

///|
test "parser rejects duplicate __proto__ in object literals per §13.2.5.1" {
  let invalid_cases = [
    "({ __proto__: a, __proto__: b })", "({ \"__proto__\": a, __proto__: b })", "({ a: 1, __proto__: x, b: 2, __proto__: y })",
    "function f() { return { __proto__: {}, __proto__: {} }; }", "({ x = { __proto__: a, __proto__: b } } = {})",
  ]
  for src in invalid_cases {
    let mut threw = false
    try {
      let _ = @parser.parse(src, goal=@token.Script)
    } catch {
      @errors.SyntaxError(_) => threw = true
      e => fail("expected SyntaxError for " + src + ", got: " + e.to_string())
    }
    if !threw {
      fail("expected SyntaxError for duplicate __proto__ in: " + src)
    }
  }

  let valid_cases = [
    "({ __proto__, __proto__: p })", "({ __proto__: p, __proto__ })", "({ __proto__: a, get __proto__() {}, set __proto__(v) {}, ['__proto__']: b })",
    "({ __proto__: a, __proto__() {} })", "({ __proto__: a, __proto__: b } = {})",
    "([{ __proto__: a, __proto__: b }] = [{}])", "for ({ __proto__: a, __proto__: b } of [{}]) {}",
  ]
  for src in valid_cases {
    let _ = @parser.parse(src, goal=@token.Script)
  }
}

///|
test "parse: hashbang and HTML comments in script vs module" {
  // Hashbang accepted in script and module
  let s_prog = @parser.parse(
    "#!/usr/bin/env node\nlet x = 1;",
    goal=@token.Script,
  )
  inspect(s_prog.stmts.length(), content="1")
  let m_prog = @parser.parse(
    "#!/usr/bin/env node\nexport const x = 1;",
    goal=@token.Module,
  )
  inspect(m_prog.stmts.length(), content="1")
  // HTML comments accepted in script
  let html_prog = @parser.parse(
    "<!-- open\n--> close\nlet a = 1; /*\n*/ --> after mlc\nlet b = 2;",
    goal=@token.Script,
  )
  inspect(html_prog.stmts.length(), content="2")
  // HTML comments rejected in module
  for
    src in [
      "<!-- comment\nexport const x = 1;", "--> comment\nexport const x = 1;", "/*\n*/ --> comment\nexport const x = 1;",
    ] {
    let result = Ok(@parser.parse(src, goal=@token.Module)) catch {
      _ => Err(())
    }
    expect_err(result)
  }
  // a --> b parses as (a--) > b
  let dec_prog = @parser.parse("a --> b", goal=@token.Script)
  inspect(dec_prog.stmts.length(), content="1")
}

///|
test "parse: FunctionBody rejects hashbang structurally and allows HTML comments" {
  let hb_parse : Result[@ast.Program, Unit] = Ok(
    @parser.parse("#!comment\nreturn 1;", goal=@token.FunctionBody),
  ) catch {
    _ => Err(())
  }
  expect_err(hb_parse)
  guard @parser.parse_diagnostic(
      "#!comment\nreturn 1;",
      goal=@token.FunctionBody,
    )
    is Err(_) else {
    fail("expected parse_diagnostic to reject hashbang in FunctionBody")
  }
  let html_prog = @parser.parse(
    "<!-- open\n--> close\nreturn 1;",
    goal=@token.FunctionBody,
  )
  inspect(html_prog.stmts.length(), content="1")
}

///|
test "parse_dynamic_function: rejects hashbang and delimiter breakout, allows HTML comments" {
  // Hashbang rejected structurally in both body_src and params_src
  let hb_body : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("", "#!foo\nreturn 1"),
  ) catch {
    _ => Err(())
  }
  expect_err(hb_body)
  let hb_params : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("#!foo\na", "return a"),
  ) catch {
    _ => Err(())
  }
  expect_err(hb_params)

  // Stray delimiters cannot break out of params or body
  let param_breakout : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("a) { return 1; } //", ""),
  ) catch {
    _ => Err(())
  }
  expect_err(param_breakout)
  let body_breakout : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("", "return 1; } function evil() {"),
  ) catch {
    _ => Err(())
  }
  expect_err(body_breakout)

  // HTML comments are allowed in FunctionBody goal
  let html_fn = @parser.parse_dynamic_function(
    "<!-- comment\na", "<!-- comment\nreturn a",
  )
  match html_fn.params {
    Simple(params) => {
      inspect(params.length(), content="1")
      inspect(params[0], content="a")
    }
    Extended(_, _) => fail("expected simple params")
  }
  inspect(html_fn.body.length(), content="1")

  // Async and generator parameter restrictions enforced directly
  let async_await_default : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("a = await 1", "return a", is_async=true),
  ) catch {
    _ => Err(())
  }
  expect_err(async_await_default)
  let async_await_name : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("await", "return 1", is_async=true),
  ) catch {
    _ => Err(())
  }
  expect_err(async_await_name)
  let gen_yield_default : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("a = yield 1", "yield a", is_generator=true),
  ) catch {
    _ => Err(())
  }
  expect_err(gen_yield_default)
  let gen_yield_name : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("yield", "yield 1", is_generator=true),
  ) catch {
    _ => Err(())
  }
  expect_err(gen_yield_name)

  // import/export disallowed inside dynamic function body
  let import_body : Result[@parser.DynamicFunctionAst, Unit] = Ok(
    @parser.parse_dynamic_function("", "import x from 'y'"),
  ) catch {
    _ => Err(())
  }
  expect_err(import_body)
}
