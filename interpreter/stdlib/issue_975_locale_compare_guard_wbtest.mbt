///|
fn locale_compare_observation_probe(
  observations : Ref[Int32],
) -> (@runtime.ExecutionControlSignal) -> Unit raise Error {
  fn(signal) {
    match signal {
      @runtime.ExecutionControlSignal::Activation
      | @runtime.ExecutionControlSignal::Release => ()
      _ => observations.val += 1
    }
  }
}

///|
fn call_locale_compare_with_observation_probe(
  value : String,
  other : String,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(locale_compare_observation_probe(observations)),
  )
  let locale_compare = get_string_method(
    value,
    "localeCompare",
    interp.realm_state,
  )
  interp.call_value(
    locale_compare,
    String_(value),
    [String_(other)],
    @token.Loc::default(),
  )
}

///|
test "String.localeCompare observes before opaque comparison" {
  let observations : Ref[Int32] = { val: 0, }
  match call_locale_compare_with_observation_probe("a", "b", observations) {
    Number(value) => inspect(value, content="-1")
    _ => fail("localeCompare must return a number")
  }
  inspect(observations.val, content="1")
}

///|
test "String.normalize uses the normalization library" {
  let observations : Ref[Int32] = { val: 0, }
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(locale_compare_observation_probe(observations)),
  )
  let normalize = get_string_method("abc", "normalize", interp.realm_state)
  match
    interp.call_value(normalize, String_("abc"), [], @token.Loc::default()) {
    String_(value) => inspect(value, content="abc")
    _ => fail("normalize must return a string")
  }
  // The guard is the required single observation before native normalization.
  inspect(observations.val, content="1")
}

///|
test "get_string_method normalize captures its receiver" {
  let interp = @runtime.Interpreter::new()
  let normalize = get_string_method("e\u{301}", "normalize", interp.realm_state)
  match
    interp.call_value(normalize, String_("ignored"), [], @token.Loc::default()) {
    String_(value) => inspect(value, content="é")
    _ => fail("normalize must return a captured receiver")
  }
}
