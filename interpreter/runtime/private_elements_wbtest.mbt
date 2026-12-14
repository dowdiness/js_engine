///|
test "private accessor function names include the prefix and hash" {
  let interp = Interpreter::new()
  let source = "class C { get #m() {} set #m(v) {} }"
  ignore(interp.run(@parser.parse(source, goal=@token.Script).stmts))
  guard interp.global.get("C") is Object(data) else { fail("missing class") }
  guard data.kind is Callable(ClassConstructor(ctor)) else {
    fail("missing constructor")
  }
  guard require_private_name(ctor.closure, "m")
    is PrivateAccessor(_, GetSet(getter~, setter~)) else {
    fail("missing private accessor pair")
  }
  for (func, expected) in [(getter, "get #m"), (setter, "set #m")] {
    guard func is Object(fn_data) else { fail(expected) }
    guard fn_data.bag.properties.get("name") is Some(String_(name)) else {
      fail(expected)
    }
    assert_eq(name, expected)
  }
}

///|
test "ordinary class without private members skips PrivateBrandStore allocation" {
  let interp = Interpreter::new()
  let source = "class Plain { x = 1; m() {} } var p = new Plain();"
  ignore(interp.run(@parser.parse(source, goal=@token.Script).stmts))
  guard interp.global.get("p") is Object(data) else { fail("missing instance") }
  assert_true(data.bag.get_internal_slot(PrivateBrandStore) is None)
}
