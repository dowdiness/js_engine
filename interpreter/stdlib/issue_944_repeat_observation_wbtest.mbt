///|
fn repeat_observation_probe(observations : Ref[Int32]) -> Value {
  @runtime.make_object(
    Map([]),
    Null,
    Some(
      NonConstructableCallable("issue-944-repeat-observer", fn(args) {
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
fn call_repeat_with_observation_probe(
  repetitions : Int32,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  match repeat_observation_probe(observations) {
    Object({ callable: Some(NonConstructableCallable(_, f)), .. }) =>
      interp.set_execution_control_observer(Some(f))
    _ => ()
  }
  let repeat = get_string_method("x", "repeat", interp.realm_state)
  interp.call_value(
    repeat,
    String_("x"),
    [Number(repetitions.to_double())],
    @token.Loc::default(),
  )
}

///|
test "String.repeat observes exactly one step per logical repetition" {
  let observations : Ref[Int32] = { val: 0, }
  match call_repeat_with_observation_probe(3, observations) {
    String_(value) => inspect(value, content="xxx")
    _ => fail("repeat(3) must return the repeated string")
  }
  inspect(observations.val, content="3")
}

///|
test "String.repeat zero count observes no repetition step" {
  let observations : Ref[Int32] = { val: 0, }
  match call_repeat_with_observation_probe(0, observations) {
    String_(value) => inspect(value, content="")
    _ => fail("repeat(0) must return the empty string")
  }
  inspect(observations.val, content="0")
}
