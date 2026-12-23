///|
test "params_contain_yield handles 4096 nested expressions" {
  let loc = @token.Loc::default()
  let mut nested = @ast.Expr::YieldExpr(None, false, loc)
  for _ in 0..<4096 {
    nested = @ast.Expr::Comma(@ast.Expr::UndefinedLit(loc), nested, loc)
  }
  let param : @ast.Param = {
    name: "value",
    default_val: Some(nested),
    pattern: None,
    is_rest_pattern: false,
  }
  inspect(params_contain_yield([param]), content="true")
}

///|
test "uncaught async delegation rejection releases generator execution state" {
  let interp = Interpreter::new()
  interp.global.def_builtin(
    "asyncIterSym",
    Symbol(interp.realm_state.well_known_symbols.async_iterator),
  )
  let source =
    #|var iterable = {
    #|  [asyncIterSym]() { return this; },
    #|  next() { return { then(_, reject) { reject("boom"); } }; }
    #|};
    #|async function* sample() { yield* iterable; }
    #|var generator = sample();
    #|generator.next();
  let _ = interp.run(@parser.parse(source, goal=@token.Script).stmts)
  interp.drain_jobs()
  let owner = match interp.global.get("generator") {
    Object({ kind: Generator(gen), .. }) => gen
    _ => fail("expected generator object")
  }
  assert_true(owner.state is Completed)
  assert_true(owner.env is None)
  assert_true(owner.yield_resume_values.is_empty())
}
