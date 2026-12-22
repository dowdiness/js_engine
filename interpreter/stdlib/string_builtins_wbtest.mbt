///|
fn repeat_observation_probe(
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
fn call_repeat_with_observation_probe(
  repetitions : Int32,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(repeat_observation_probe(observations)),
  )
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

///|
fn includes_observation_probe(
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
fn call_includes_with_observation_probe(
  value : String,
  search : String,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(includes_observation_probe(observations)),
  )
  let includes = get_string_method(value, "includes", interp.realm_state)
  interp.call_value(
    includes,
    String_(value),
    [String_(search)],
    @token.Loc::default(),
  )
}

///|
test "String.includes observes each code-unit comparison" {
  let observations : Ref[Int32] = { val: 0, }
  match call_includes_with_observation_probe("abc", "bc", observations) {
    Bool(value) => inspect(value, content="true")
    _ => fail("includes must return a boolean")
  }
  inspect(observations.val, content="3")
}

///|
test "String.includes empty search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_includes_with_observation_probe("abc", "", observations) {
    Bool(value) => inspect(value, content="true")
    _ => fail("includes must return a boolean")
  }
  inspect(observations.val, content="0")
}

///|
fn index_of_observation_probe(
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
fn call_index_of_with_observation_probe(
  value : String,
  search : String,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(index_of_observation_probe(observations)),
  )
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

///|
fn last_index_of_observation_probe(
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
fn call_last_index_of_with_observation_probe(
  value : String,
  search : String,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(last_index_of_observation_probe(observations)),
  )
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

///|
fn starts_with_observation_probe(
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
fn call_starts_with_with_observation_probe(
  value : String,
  search : String,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(starts_with_observation_probe(observations)),
  )
  let starts_with = get_string_method(value, "startsWith", interp.realm_state)
  interp.call_value(
    starts_with,
    String_(value),
    [String_(search)],
    @token.Loc::default(),
  )
}

///|
test "String.startsWith observes each actual comparison" {
  let observations : Ref[Int32] = { val: 0, }
  match call_starts_with_with_observation_probe("abc", "ab", observations) {
    Bool(value) => inspect(value, content="true")
    _ => fail("startsWith must return a boolean")
  }
  inspect(observations.val, content="2")
}

///|
test "String.startsWith observes the first mismatch before returning" {
  let observations : Ref[Int32] = { val: 0, }
  match call_starts_with_with_observation_probe("abc", "z", observations) {
    Bool(value) => inspect(value, content="false")
    _ => fail("startsWith must return a boolean")
  }
  inspect(observations.val, content="1")
}

///|
test "String.startsWith empty search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_starts_with_with_observation_probe("abc", "", observations) {
    Bool(value) => inspect(value, content="true")
    _ => fail("startsWith must return a boolean")
  }
  inspect(observations.val, content="0")
}

///|
test "String.startsWith impossible search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_starts_with_with_observation_probe("abc", "abcd", observations) {
    Bool(value) => inspect(value, content="false")
    _ => fail("startsWith must return a boolean")
  }
  inspect(observations.val, content="0")
}

///|
fn ends_with_observation_probe(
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
fn call_ends_with_with_observation_probe(
  value : String,
  search : String,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(ends_with_observation_probe(observations)),
  )
  let ends_with = get_string_method(value, "endsWith", interp.realm_state)
  interp.call_value(
    ends_with,
    String_(value),
    [String_(search)],
    @token.Loc::default(),
  )
}

///|
fn call_ends_with_with_position_and_observation_probe(
  value : String,
  search : String,
  end_position : Value,
  observations : Ref[Int32],
) -> Value raise Error {
  let interp = @runtime.Interpreter::new()
  interp.set_execution_control_observer(
    Some(ends_with_observation_probe(observations)),
  )
  let ends_with = get_string_method(value, "endsWith", interp.realm_state)
  interp.call_value(
    ends_with,
    String_(value),
    [String_(search), end_position],
    @token.Loc::default(),
  )
}

///|
test "String.endsWith observes each actual comparison" {
  let observations : Ref[Int32] = { val: 0, }
  match call_ends_with_with_observation_probe("abc", "bc", observations) {
    Bool(value) => inspect(value, content="true")
    _ => fail("endsWith must return a boolean")
  }
  inspect(observations.val, content="2")
}

///|
test "String.endsWith observes the first mismatch before returning" {
  let observations : Ref[Int32] = { val: 0, }
  match call_ends_with_with_observation_probe("abc", "zc", observations) {
    Bool(value) => inspect(value, content="false")
    _ => fail("endsWith must return a boolean")
  }
  inspect(observations.val, content="1")
}

///|
test "String.endsWith empty search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_ends_with_with_observation_probe("abc", "", observations) {
    Bool(value) => inspect(value, content="true")
    _ => fail("endsWith must return a boolean")
  }
  inspect(observations.val, content="0")
}

///|
test "String.endsWith impossible search observes no comparisons" {
  let observations : Ref[Int32] = { val: 0, }
  match call_ends_with_with_observation_probe("abc", "abcd", observations) {
    Bool(value) => inspect(value, content="false")
    _ => fail("endsWith must return a boolean")
  }
  inspect(observations.val, content="0")
}

///|
test "String.endsWith compares UTF-16 code units" {
  let observations : Ref[Int32] = { val: 0, }
  match call_ends_with_with_observation_probe("😀x", "😀", observations) {
    Bool(value) => inspect(value, content="false")
    _ => fail("endsWith must return a boolean")
  }
  inspect(observations.val, content="1")
  let observations : Ref[Int32] = { val: 0, }
  match
    call_ends_with_with_position_and_observation_probe(
      "😀x",
      "😀",
      Number(2.0),
      observations,
    ) {
    Bool(value) => inspect(value, content="true")
    _ => fail("endsWith must return a boolean")
  }
  inspect(observations.val, content="2")
}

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
