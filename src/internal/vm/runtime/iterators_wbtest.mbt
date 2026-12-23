///| Whitebox tests for iterator prototype cache behavior.

///|
fn shifted_realm_state() -> RealmState {
  RealmState::from_symbols(SymbolState::new(initial_id=1))
}

///|
fn assert_symbol_prop(
  label : String,
  proto : Value,
  sym : SymbolData,
) -> Unit raise Error {
  match proto {
    Object(data) =>
      if !data.bag.has_symbol(sym.id) {
        fail(label + " missing expected symbol property")
      }
    _ => fail(label + " expected object prototype")
  }
}

///|
fn assert_same_object(
  label : String,
  left : Value,
  right : Value,
) -> Unit raise Error {
  match (left, right) {
    (Object(left_data), Object(right_data)) =>
      if !physical_equal(left_data, right_data) {
        fail(label + " expected same object")
      }
    _ => fail(label + " expected object values")
  }
}

///|
fn assert_distinct_object(
  label : String,
  left : Value,
  right : Value,
) -> Unit raise Error {
  match (left, right) {
    (Object(left_data), Object(right_data)) =>
      if physical_equal(left_data, right_data) {
        fail(label + " expected distinct objects")
      }
    _ => fail(label + " expected object values")
  }
}

///|
fn assert_object_prototype(
  label : String,
  value : Value,
  expected : Value,
) -> Unit raise Error {
  match value {
    Object(data) =>
      assert_same_object(label + " prototype", data.prototype, expected)
    _ => fail(label + " expected object value")
  }
}

///|
test "runtime iterator prototype getters reuse cached objects" {
  let realm_state = RealmState()
  let iterator_proto = realm_state.get_iterator_proto()
  assert_same_object(
    "iterator prototype",
    iterator_proto,
    realm_state.get_iterator_proto(),
  )

  let array_proto = realm_state.get_array_iterator_proto()
  assert_same_object(
    "array iterator prototype",
    array_proto,
    realm_state.get_array_iterator_proto(),
  )
  assert_object_prototype(
    "array iterator prototype", array_proto, iterator_proto,
  )

  let string_proto = realm_state.get_string_iterator_proto()
  assert_same_object(
    "string iterator prototype",
    string_proto,
    realm_state.get_string_iterator_proto(),
  )
  assert_object_prototype(
    "string iterator prototype", string_proto, iterator_proto,
  )
}

///|
test "runtime iterator prototype caches are isolated by realm state" {
  let default_realm = RealmState()
  let shifted_realm = shifted_realm_state()
  let default_symbols = default_realm.well_known_symbols
  let shifted_symbols = shifted_realm.well_known_symbols
  if default_symbols.iterator.id == shifted_symbols.iterator.id {
    fail("expected shifted symbols to use different ids")
  }

  assert_distinct_object(
    "iterator prototype",
    default_realm.get_iterator_proto(),
    shifted_realm.get_iterator_proto(),
  )
  assert_distinct_object(
    "array iterator prototype",
    default_realm.get_array_iterator_proto(),
    shifted_realm.get_array_iterator_proto(),
  )
  assert_distinct_object(
    "string iterator prototype",
    default_realm.get_string_iterator_proto(),
    shifted_realm.get_string_iterator_proto(),
  )
}

///|
test "iterator prototypes use their realm well-known symbol ids" {
  let default_realm = RealmState()
  let shifted_realm = shifted_realm_state()
  let default_symbols = default_realm.well_known_symbols
  let shifted_symbols = shifted_realm.well_known_symbols
  if default_symbols.iterator.id == shifted_symbols.iterator.id {
    fail("expected shifted symbols to use different ids")
  }

  let _ = default_realm.get_iterator_proto()
  let _ = default_realm.get_array_iterator_proto()
  let _ = default_realm.get_string_iterator_proto()

  assert_symbol_prop(
    "iterator prototype",
    shifted_realm.get_iterator_proto(),
    shifted_symbols.iterator,
  )
  let array_proto = shifted_realm.get_array_iterator_proto()
  assert_object_prototype(
    "array iterator prototype",
    array_proto,
    shifted_realm.get_iterator_proto(),
  )
  assert_symbol_prop(
    "array iterator prototype",
    array_proto,
    shifted_symbols.to_string_tag,
  )
  let string_proto = shifted_realm.get_string_iterator_proto()
  assert_object_prototype(
    "string iterator prototype",
    string_proto,
    shifted_realm.get_iterator_proto(),
  )
  assert_symbol_prop(
    "string iterator prototype",
    string_proto,
    shifted_symbols.to_string_tag,
  )
}

///|
fn call_array_iterator_next_for_test(
  interp : Interpreter,
  iter : Value,
) -> Value raise Error {
  match iter {
    Object(iter_data) =>
      match iter_data.prototype {
        Object(proto_data) =>
          match proto_data.bag.properties.get("next") {
            Some(next_method) =>
              interp.call_value(next_method, iter, [], @token.Loc::default())
            _ => fail("expected array iterator next method")
          }
        _ => fail("expected array iterator prototype")
      }
    _ => fail("expected array iterator object")
  }
}

///|
fn expect_iterator_number_result(
  label : String,
  result : Value,
  expected : Double,
) -> Unit raise Error {
  match result {
    Object(data) => {
      match data.bag.properties.get("done") {
        Some(Bool(false)) => ()
        _ => fail(label + " expected done=false")
      }
      match data.bag.properties.get("value") {
        Some(Number(n)) =>
          if n != expected {
            fail(label + " expected value " + expected.to_string())
          }
        _ => fail(label + " expected numeric value")
      }
    }
    _ => fail(label + " expected iterator result object")
  }
}

///|
fn expect_iterator_done_result(
  label : String,
  result : Value,
) -> Unit raise Error {
  match result {
    Object(data) => {
      match data.bag.properties.get("done") {
        Some(Bool(true)) => ()
        _ => fail(label + " expected done=true")
      }
      match data.bag.properties.get("value") {
        Some(Undefined) => ()
        _ => fail(label + " expected undefined value")
      }
    }
    _ => fail(label + " expected iterator result object")
  }
}

///|
test "array iterators read live length" {
  let interp = Interpreter::new()
  let realm_state = interp.realm_state
  let growing_data : ArrayData = {
    elements: [Number(1.0)],
    bag: PropertyBag(),
    length_writable: true,
    holes: Map([]),
    extensible: true,
  }
  let growing_iter = realm_state.make_array_iterator_value(growing_data)
  growing_data.elements.push(Number(2.0))
  expect_iterator_number_result(
    "first growing result",
    call_array_iterator_next_for_test(interp, growing_iter),
    1.0,
  )
  expect_iterator_number_result(
    "second growing result",
    call_array_iterator_next_for_test(interp, growing_iter),
    2.0,
  )
  expect_iterator_done_result(
    "done growing result",
    call_array_iterator_next_for_test(interp, growing_iter),
  )
  growing_data.elements.push(Number(3.0))
  expect_iterator_done_result(
    "still done after growing exhausted iterator",
    call_array_iterator_next_for_test(interp, growing_iter),
  )

  let shrinking_data : ArrayData = {
    elements: [Number(1.0), Number(2.0)],
    bag: PropertyBag(),
    length_writable: true,
    holes: Map([]),
    extensible: true,
  }
  let shrinking_iter = realm_state.make_array_iterator_value(shrinking_data)
  expect_iterator_number_result(
    "first shrinking result",
    call_array_iterator_next_for_test(interp, shrinking_iter),
    1.0,
  )
  let _ = shrinking_data.elements.pop()
  expect_iterator_done_result(
    "done shrinking result",
    call_array_iterator_next_for_test(interp, shrinking_iter),
  )
}

///|
fn iter_result_parts(result : Value) -> (Value, Bool) raise Error {
  guard result is Object(data) else { fail("expected iterator result object") }
  let value = match data.bag.properties.get("value") {
    Some(v) => v
    None => fail("missing iterator result value")
  }
  let done = match data.bag.properties.get("done") {
    Some(Bool(b)) => b
    _ => fail("missing iterator result done flag")
  }
  (value, done)
}

///|
test "string iterator preserves valid surrogate pairs and lone surrogates" {
  let realm = RealmState::new()
  // "A" + U+1F600 (surrogate pair) + lone high 0xD800 + "x" + lone low 0xDC00 + trailing lone high 0xD83D
  let s = "A😀" +
    String::from_array([(0xD800).unsafe_to_char()]) +
    "x" +
    String::from_array([(0xDC00).unsafe_to_char()]) +
    String::from_array([(0xD83D).unsafe_to_char()])
  let iter = realm.make_string_iterator_value(s)

  // Newly constructed iterator allocates no PropertyBagAux / symbol maps.
  guard iter is Object(iter_data) else { fail("expected Object") }
  assert_true(iter_data.bag.symbol_properties_opt() is None)

  let (v1, d1) = iter_result_parts(string_iterator_next(iter))
  assert_eq(d1, false)
  guard v1 is String_("A") else { fail("expected 'A'") }

  let (v2, d2) = iter_result_parts(string_iterator_next(iter))
  assert_eq(d2, false)
  guard v2 is String_("😀") else { fail("expected '😀'") }

  let (v3, d3) = iter_result_parts(string_iterator_next(iter))
  assert_eq(d3, false)
  guard v3 is String_(lone_hi) else { fail("expected lone high surrogate") }
  assert_eq(lone_hi.length(), 1)
  assert_eq(lone_hi[0], 0xD800)

  let (v4, d4) = iter_result_parts(string_iterator_next(iter))
  assert_eq(d4, false)
  guard v4 is String_("x") else { fail("expected 'x'") }

  let (v5, d5) = iter_result_parts(string_iterator_next(iter))
  assert_eq(d5, false)
  guard v5 is String_(lone_lo) else { fail("expected lone low surrogate") }
  assert_eq(lone_lo.length(), 1)
  assert_eq(lone_lo[0], 0xDC00)

  let (v6, d6) = iter_result_parts(string_iterator_next(iter))
  assert_eq(d6, false)
  guard v6 is String_(trail_hi) else {
    fail("expected trailing high surrogate")
  }
  assert_eq(trail_hi.length(), 1)
  assert_eq(trail_hi[0], 0xD83D)

  // Exhaustion clears [[IteratedString]] and stays done on subsequent calls.
  let (v7, d7) = iter_result_parts(string_iterator_next(iter))
  assert_eq(d7, true)
  guard v7 is Undefined else { fail("expected Undefined") }
  guard iter_data.kind is StringIterator(iterated=None, ..) else {
    fail("expected iterated cleared to None")
  }
  let (v8, d8) = iter_result_parts(string_iterator_next(iter))
  assert_eq(d8, true)
  guard v8 is Undefined else { fail("expected Undefined on repeat next") }
}

///|
test "iterator next rejects cross-receiver and prototype calls without aux allocation" {
  let interp = Interpreter::new()
  let realm = interp.realm_state
  let arr_iter = realm.make_array_values_iterator_value(
    make_array([Number(1.0)]),
  )
  let str_iter = realm.make_string_iterator_value("z")

  // Array iterator also starts with no PropertyBagAux allocated.
  guard arr_iter is Object(arr_iter_data) else { fail("expected Object") }
  assert_true(arr_iter_data.bag.symbol_properties_opt() is None)

  // Cross-receiver and prototype brand checks must throw TypeError.
  let str_on_arr : Result[Value, Error] = Ok(string_iterator_next(arr_iter)) catch {
    err => Err(err)
  }
  assert_true(str_on_arr is Err(@errors.TypeError(_)))

  let str_on_proto : Result[Value, Error] = Ok(
    string_iterator_next(realm.get_string_iterator_proto()),
  ) catch {
    err => Err(err)
  }
  assert_true(str_on_proto is Err(@errors.TypeError(_)))

  let arr_on_str : Result[Value, Error] = Ok(
    array_iterator_next(interp, str_iter),
  ) catch {
    err => Err(err)
  }
  assert_true(arr_on_str is Err(@errors.TypeError(_)))

  let arr_on_proto : Result[Value, Error] = Ok(
    array_iterator_next(interp, realm.get_array_iterator_proto()),
  ) catch {
    err => Err(err)
  }
  assert_true(arr_on_proto is Err(@errors.TypeError(_)))
}
