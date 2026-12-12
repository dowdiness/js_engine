///|
fn last_index_of_observation_probe(observations : Ref[Int32]) -> Value {
  @runtime.make_object(
    Map([]),
    Null,
    Some(
      NonConstructableCallable("issue-950-last-index-of-observer", fn(args) {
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
fn call_last_index_of_with_observation_probe(
  value : String,
  search : String,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  match last_index_of_observation_probe(observations) {
    Object({ callable: Some(NonConstructableCallable(_, f)), .. }) =>
      interp.set_execution_control_observer(Some(f))
    _ => ()
  }
  let last_index_of = get_string_method(
    value,
    "lastIndexOf",
    interp.realm_state,
  )
  interp.call_value(
    last_index_of,
    String_(value),
    [String_(search)],
    @token.Loc::default(),
  )
}

///|
test "String.lastIndexOf observes each reverse code-unit comparison" {
  let observations : Ref[Int32] = { val: 0, }
  match call_last_index_of_with_observation_probe("abc", "z", observations) {
    Number(value) => inspect(value, content="-1")
    _ => fail("lastIndexOf must return a number")
  }
  inspect(observations.val, content="3")
}

///|
test "String.lastIndexOf empty search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_last_index_of_with_observation_probe("abc", "", observations) {
    Number(value) => inspect(value, content="3")
    _ => fail("lastIndexOf must return a number")
  }
  inspect(observations.val, content="0")
}

///|
test "String.lastIndexOf impossible search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_last_index_of_with_observation_probe("abc", "abcd", observations) {
    Number(value) => inspect(value, content="-1")
    _ => fail("lastIndexOf must return a number")
  }
  inspect(observations.val, content="0")
}

///|
test "String.lastIndexOf reports UTF-16 code-unit positions" {
  let observations : Ref[Int32] = { val: 0, }
  match call_last_index_of_with_observation_probe("😀x", "x", observations) {
    Number(value) => inspect(value, content="2")
    _ => fail("lastIndexOf must return a number")
  }
  inspect(observations.val, content="1")
}
