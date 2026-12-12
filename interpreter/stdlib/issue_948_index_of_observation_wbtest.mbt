///|
fn index_of_observation_probe(observations : Ref[Int32]) -> Value {
  @runtime.make_object(
    Map([]),
    Null,
    Some(
      NonConstructableCallable("issue-948-index-of-observer", fn(args) {
        match args {
          [String_("activation")] | [String_("release")] => return Undefined
          _ => ()
        }
        observations.val += 1
        Undefined
      }),
    ),
    "Function",
    Map([]),
    true,
  )
}

///|
fn call_index_of_with_observation_probe(
  value : String,
  search : String,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  match index_of_observation_probe(observations) {
    Object({ callable: Some(NonConstructableCallable(_, f)), .. }) =>
      interp.set_execution_control_observer(Some(f))
    _ => ()
  }
  let index_of = get_string_method(value, "indexOf", interp.realm_state)
  interp.call_value(
    index_of,
    String_(value),
    [String_(search)],
    @token.Loc::default(),
  )
}

///|
test "String.indexOf observes each code-unit comparison" {
  let observations : Ref[Int32] = { val: 0, }
  match call_index_of_with_observation_probe("abc", "bc", observations) {
    Number(value) => inspect(value, content="1")
    _ => fail("indexOf must return a number")
  }
  inspect(observations.val, content="3")
}

///|
test "String.indexOf empty search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_index_of_with_observation_probe("abc", "", observations) {
    Number(value) => inspect(value, content="0")
    _ => fail("indexOf must return a number")
  }
  inspect(observations.val, content="0")
}

///|
test "String.indexOf impossible search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_index_of_with_observation_probe("abc", "abcd", observations) {
    Number(value) => inspect(value, content="-1")
    _ => fail("indexOf must return a number")
  }
  inspect(observations.val, content="0")
}

///|
test "String.indexOf reports UTF-16 code-unit positions" {
  let observations : Ref[Int32] = { val: 0, }
  match call_index_of_with_observation_probe("😀x", "x", observations) {
    Number(value) => inspect(value, content="2")
    _ => fail("indexOf must return a number")
  }
  inspect(observations.val, content="3")
}
