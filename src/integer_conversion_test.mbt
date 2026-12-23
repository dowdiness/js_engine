///|
fn assert_conversion_failed(
  err : @js_engine.EngineError,
  agent : @js_engine.Agent,
  expected_pending_jobs~ : @js_engine.PendingJobs = @js_engine.PendingJobs::None,
) -> Unit raise {
  guard err is @js_engine.ConversionFailed(diag) else {
    fail("expected ConversionFailed, got \{err}")
  }
  assert_eq(diag.kind, @js_engine.FailureKind::TypeError)
  assert_eq(diag.operation, @js_engine.Operation::Convert)
  assert_eq(diag.phase, @js_engine.Phase::Conversion)
  assert_eq(diag.integrity, @js_engine.EngineIntegrity::Reusable)
  assert_eq(diag.retained_effects, @js_engine.RetainedEffects::None)
  assert_eq(diag.pending_jobs, expected_pending_jobs)
  assert_eq(agent.state(), @js_engine.AgentState::Available)
}

///|
test "Int32 IntoValue/FromValue round-trips extrema and zero through JS identity" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let id = realm.eval("x => x")

  let cases : Array[Int32] = [
    -2147483648, -2147483647, -1, 0, 1, 42, 2147483646, 2147483647,
  ]
  for n in cases {
    let val = @js_engine.IntoValue::into_value(n, realm)
    let echoed = id.call([val])
    assert_eq(echoed.as_int(), n)
    let from_val : Int32 = @js_engine.FromValue::from_value(echoed)
    assert_eq(from_val, n)
    let via_call_as : Int32 = id.call_as([n])
    assert_eq(via_call_as, n)
  }
}

///|
test "Int64 IntoValue/FromValue round-trips safe integer boundaries through JS identity" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let id = realm.eval("x => x")

  assert_eq(@js_engine.MIN_SAFE_INTEGER, -9007199254740991L)
  assert_eq(@js_engine.MAX_SAFE_INTEGER, 9007199254740991L)

  let safe_cases : Array[Int64] = [
    @js_engine.MIN_SAFE_INTEGER,
    -9007199254740990L,
    -2147483649L,
    -2147483648L,
    -1L,
    0L,
    1L,
    2147483647L,
    2147483648L,
    9007199254740990L,
    @js_engine.MAX_SAFE_INTEGER,
  ]
  for n in safe_cases {
    let val = @js_engine.IntoValue::into_value(n, realm)
    let echoed = id.call([val])
    assert_eq(echoed.as_int64(), n)
    let from_val : Int64 = @js_engine.FromValue::from_value(echoed)
    assert_eq(from_val, n)
    let via_call_as : Int64 = id.call_as([n])
    assert_eq(via_call_as, n)
  }
}

///|
test "Int64 IntoValue rejects values outside safe integer range including 2^53, 2^53+1, and Int64 extrema" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  let unsafe_cases : Array[Int64] = [
    -9223372036854775808L, // Int64 min (-2^63, individually representable as double but outside safe range)
     -9007199254740993L, // -(2^53 + 1)
     -9007199254740992L, // -2^53 (individually representable as double but outside safe range)
     9007199254740992L, // 2^53 (individually representable as double but outside safe range)
     9007199254740993L, // 2^53 + 1
     9223372036854775807L, // Int64 max (2^63 - 1)
  ]
  for n in unsafe_cases {
    let mut failed = false
    ignore(@js_engine.IntoValue::into_value(n, realm)) catch {
      err => {
        failed = true
        assert_conversion_failed(err, agent)
      }
    }
    assert_true(failed)
  }
}

///|
test "FromValue and as_int/as_int64 accept 0 and -0.0 via JS identity" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let id = realm.eval("x => x")

  let pos_zero = id.call([@js_engine.IntoValue::into_value(0.0, realm)])
  let neg_zero = id.call([@js_engine.IntoValue::into_value(-0.0, realm)])

  assert_eq(pos_zero.as_int(), 0)
  assert_eq(pos_zero.as_int64(), 0L)
  assert_eq(neg_zero.as_int(), 0)
  assert_eq(neg_zero.as_int64(), 0L)
  let neg_zero_i32 : Int32 = @js_engine.FromValue::from_value(neg_zero)
  let neg_zero_i64 : Int64 = @js_engine.FromValue::from_value(neg_zero)
  assert_eq(neg_zero_i32, 0)
  assert_eq(neg_zero_i64, 0L)
  // Double preserves -0.0 distinction
  assert_false(pos_zero.same_value(neg_zero))
}

///|
test "FromValue for Int32 and as_int reject fractions, non-finite numbers, and out-of-range doubles" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let id = realm.eval("x => x")

  let bad_int32_doubles : Array[Double] = [
    0.5,
    -0.5,
    1.25,
    -42.75,
    0.0 / 0.0, // NaN
    1.0 / 0.0, // +Infinity
    -1.0 / 0.0, // -Infinity
    -2147483649.0, // Int32 min - 1
    2147483648.0, // Int32 max + 1
    -9007199254740991.0, // MIN_SAFE_INTEGER
    9007199254740991.0, // MAX_SAFE_INTEGER
    9007199254740992.0, // 2^53
    -9223372036854775808.0, // -2^63
  ]
  for d in bad_int32_doubles {
    let echoed = id.call([@js_engine.IntoValue::into_value(d, realm)])
    let mut failed_as_int = false
    ignore(echoed.as_int()) catch {
      err => {
        failed_as_int = true
        assert_conversion_failed(err, agent)
      }
    }
    assert_true(failed_as_int)

    let mut failed_from_val = false
    try {
      let _ : Int32 = @js_engine.FromValue::from_value(echoed)
    } catch {
      err => {
        failed_from_val = true
        assert_conversion_failed(err, agent)
      }
    }
    assert_true(failed_from_val)
  }
}

///|
test "FromValue for Int64 and as_int64 reject fractions, non-finite numbers, and unsafe-range doubles" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let id = realm.eval("x => x")

  let bad_int64_doubles : Array[Double] = [
    0.5,
    -0.5,
    1.25,
    -42.75,
    0.0 / 0.0, // NaN
    1.0 / 0.0, // +Infinity
    -1.0 / 0.0, // -Infinity
    -9007199254740992.0, // -2^53
    9007199254740992.0, // 2^53
    -9223372036854775808.0, // -2^63
    9223372036854775808.0, // 2^63
    1.0e20,
    -1.0e20,
  ]
  for d in bad_int64_doubles {
    let echoed = id.call([@js_engine.IntoValue::into_value(d, realm)])
    let mut failed_as_int64 = false
    ignore(echoed.as_int64()) catch {
      err => {
        failed_as_int64 = true
        assert_conversion_failed(err, agent)
      }
    }
    assert_true(failed_as_int64)

    let mut failed_from_val = false
    try {
      let _ : Int64 = @js_engine.FromValue::from_value(echoed)
    } catch {
      err => {
        failed_from_val = true
        assert_conversion_failed(err, agent)
      }
    }
    assert_true(failed_from_val)
  }
}

///|
test "as_int and as_int64 preserve TypeMismatch for non-Number values and snapshot pending jobs" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  let non_numbers = [
    realm.eval("'42'"),
    realm.eval("true"),
    realm.null(),
    realm.undefined(),
    realm.eval("({})"),
  ]
  for v in non_numbers {
    let mut failed_i32 = false
    ignore(v.as_int()) catch {
      @js_engine.TypeMismatch(expected="number", ..) => failed_i32 = true
      other => fail("expected TypeMismatch, got \{other}")
    }
    assert_true(failed_i32)

    let mut failed_i64 = false
    ignore(v.as_int64()) catch {
      @js_engine.TypeMismatch(expected="number", ..) => failed_i64 = true
      other => fail("expected TypeMismatch, got \{other}")
    }
    assert_true(failed_i64)
  }

  // Pending job snapshot is reflected in ConversionFailed diagnostics
  ignore(realm.eval("Promise.resolve(1).then(() => {})"))
  assert_true(agent.has_pending_jobs())
  let mut failed_pending = false
  ignore(@js_engine.IntoValue::into_value(9007199254740992L, realm)) catch {
    err => {
      failed_pending = true
      assert_conversion_failed(
        err,
        agent,
        expected_pending_jobs=@js_engine.PendingJobs::Present,
      )
    }
  }
  assert_true(failed_pending)

  // Explicit lossy escape hatch remains available via as_number()
  let frac = realm.eval("3.9")
  assert_eq(frac.as_number().to_int(), 3)
  assert_eq(frac.as_number().to_int64(), 3L)
}

///|
test "JSON path shares IEEE-754 safe integer limit while decimal strings preserve arbitrary 64-bit IDs" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let id = realm.eval("x => x")

  // Safe integer round-trips through Json -> Value -> Json
  let safe_json = @json.parse("{\"id\": 9007199254740991}")
  let safe_val = id.call([@js_engine.IntoValue::into_value(safe_json, realm)])
  assert_eq(safe_val.get_as("id"), @js_engine.MAX_SAFE_INTEGER)

  // Values beyond 2^53-1 lose precision in IEEE-754 Number through JSON
  let unsafe_json = @json.parse("{\"id\": 9007199254740993}")
  let unsafe_val = id.call([
    @js_engine.IntoValue::into_value(unsafe_json, realm),
  ])
  assert_eq(unsafe_val.get("id").as_number(), 9007199254740992.0)

  // Recommended decimal-string transport preserves arbitrary 64-bit IDs losslessly
  let ids : Array[Int64] = [
    -9223372036854775808L, -9007199254740993L, -9007199254740992L, 9007199254740992L,
    9007199254740993L, 9223372036854775807L,
  ]
  for raw_id in ids {
    let echoed : String = id.call_as([raw_id.to_string()])
    let parsed = @string.parse_int64(echoed)
    assert_eq(parsed, raw_id)
  }
}

///|
test "as_int64 and IntoValue for Int64 fail with InvalidState on Closed agent" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let v = realm.eval("42")
  agent.close()

  let mut failed_into = false
  ignore(@js_engine.IntoValue::into_value(42L, realm)) catch {
    @js_engine.InvalidState(@js_engine.AgentState::Closed, diag) => {
      assert_eq(diag.operation, @js_engine.Operation::Convert)
      failed_into = true
    }
    other => fail("expected InvalidState(Closed), got \{other}")
  }
  assert_true(failed_into)

  let mut failed_from = false
  ignore(v.as_int64()) catch {
    @js_engine.InvalidState(@js_engine.AgentState::Closed, diag) => {
      assert_eq(diag.operation, @js_engine.Operation::Convert)
      failed_from = true
    }
    other => fail("expected InvalidState(Closed), got \{other}")
  }
  assert_true(failed_from)
}
