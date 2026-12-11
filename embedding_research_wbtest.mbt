///|
fn research_number_argument(
  call : CallbackContext,
  argument : HostedValue?,
) -> Double raise {
  let owner = call.frame.owner
  owner.begin_nested(call.frame)
  let value = match argument {
    Some(value) => value
    None => HostedValue::HostedValue(owner, @runtime.Undefined)
  }
  owner.require_owner(value)
  value.as_number() catch {
    ExpectedNumber => {
      // Authority/control were checked before allocating the mapped JS error.
      let thrown = @runtime.js_error_to_value_with_env(
        @errors.TypeError(message="Expected a numeric argument"),
        Some(owner.session.engine.interp.global),
      )
      // Engine-private registry, not mutable guest TypeError/prototype lookup.
      let prototype = match
        owner.session.engine.interp.realm_state.constructor_prototype_registry {
        @runtime.Object(registry) =>
          match registry.bag.properties.get("TypeError") {
            Some(@runtime.Object(_) as prototype) => prototype
            _ => fail("missing intrinsic TypeError prototype")
          }
        _ => fail("missing intrinsic constructor prototype registry")
      }
      match thrown {
        @runtime.Object(error) => error.prototype = prototype
        _ => fail("TypeError allocation did not produce an object")
      }
      raise call.guest_failure(HostedValue::HostedValue(owner, thrown))
    }
    error => raise error
  }
}

///|
/// Experimental unary Host adapter. Only strict Double conversion is supported.
/// Missing/non-number arguments throw JS TypeError; user errors are not mapped.
fn number_fn(
  f : (Double) -> Double raise,
) -> (CallbackContext, Array[HostedValue]) -> HostedValue raise {
  (call, args) => {
    let value = research_number_argument(call, args.get(0))
    let result = f(value)
    call.frame.owner.begin_nested(call.frame)
    HostedValue::HostedValue(call.frame.owner, @runtime.Number(result))
  }
}

///|
/// Experimental binary Host adapter. Both strict arguments precede user code.
fn number_fn2(
  f : (Double, Double) -> Double raise,
) -> (CallbackContext, Array[HostedValue]) -> HostedValue raise {
  (call, args) => {
    let a = research_number_argument(call, args.get(0))
    let b = research_number_argument(call, args.get(1))
    let result = f(a, b)
    call.frame.owner.begin_nested(call.frame)
    HostedValue::HostedValue(call.frame.owner, @runtime.Number(result))
  }
}

///|
/// Retain a unary JS function with strict Double input/output. Calls are public
/// Hosted turns, not callback-context reentry: Running rejects Busy before argument creation.
fn as_number_fn(function : HostedValue) -> (Double) -> Double raise HostedError {
  arg => {
    let value = function.owner.number(arg)
    function.call([value]).as_number()
  }
}

///|

///|
fn research_hosted_probe() -> HostedSession raise {
  let policy = match
    @runtime.ExecutionPolicy::new(100000L, 64L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(error) => fail(error.message())
  }
  HostedSession(policy)
}

///|
test "R4 numeric Host adapters reject before user code with catchable TypeError and no coercion" {
  let probe = research_hosted_probe()
  let entered = Ref(0)
  probe.define_function(
    "double",
    number_fn((n : Double) => {
      entered.val += 1
      n * 2
    }),
  )
  probe.define_function(
    "sum",
    number_fn2((a : Double, b : Double) => {
      entered.val += 1
      a + b
    }),
  )
  let source =
    #|var coercions = 0, caught = 0;
    #|var object = { get valueOf() { coercions++; return () => 21; }, get toString() { coercions++; return () => '21'; } };
    #|var proxy = new Proxy({}, { get() { coercions++; return () => 21; } });
    #|var valid = [double(21), sum(20, 22), double(21, 99)];
    #|var rejected = [() => double(), () => double(undefined), () => double('21'), () => double(object), () => double(proxy), () => sum(), () => sum(20), () => sum('20', 22), () => sum(20, object)];
    #|for (var invoke of rejected) { try { invoke(); } catch (e) { if (!(e instanceof TypeError)) throw e; caught++; } }
  ignore(probe.eval(source))
  assert_eq(entered.val, 3)
  assert_eq(probe.global("valid").get("0").as_number(), 42.0)
  assert_eq(probe.global("valid").get("1").as_number(), 42.0)
  assert_eq(probe.global("valid").get("2").as_number(), 42.0)
  assert_eq(probe.global("caught").as_number(), 9.0)
  assert_eq(probe.global("coercions").as_number(), 0.0)
  assert_eq(probe.state(), SessionState::Available)
}

///|
test "R4 uncaught typed mismatch retains a real TypeError and leaves Available" {
  let probe = research_hosted_probe()
  let entered = Ref(0)
  probe.define_function(
    "double",
    number_fn((n : Double) => {
      entered.val += 1
      n * 2
    }),
  )
  let thrown : HostedValue? = try {
    ignore(probe.eval("double('21')"))
    None
  } catch {
    HostedError::Thrown(value, _) => Some(value)
    error => raise error
  }
  let value = match thrown {
    Some(value) => value
    None => fail("expected guest TypeError")
  }
  assert_eq(value.get("name").as_string(), "TypeError")
  let is_type_error = probe.eval("(e) => e instanceof TypeError")
  assert_true(is_type_error.call([value]).as_bool())
  assert_eq(entered.val, 0)
  assert_eq(probe.state(), SessionState::Available)
}

///|
test "R4 user function errors remain original noncatchable Host Failures" {
  let probe = research_hosted_probe()
  let original : Error = @errors.TypeError(
    message="application error, not adapter mismatch",
  )
  let guest_cleanup = Ref(0)
  probe.define_function(
    "explode",
    number_fn((n : Double) => {
      if n == 1 {
        raise original
      }
      n
    }),
  )
  probe.define_function("mark", (_call, args) => {
    guest_cleanup.val += 1
    args[0]
  })
  let faulted = try {
    ignore(
      probe.eval(
        "try { explode(1); } catch (e) { mark(1); } finally { mark(2); }",
      ),
    )
    false
  } catch {
    HostedError::HostFailed(cause, _, _) => {
      assert_true(physical_equal(cause, original))
      true
    }
    error => raise error
  }
  assert_true(faulted)
  assert_eq(guest_cleanup.val, 0)
  assert_eq(probe.state(), SessionState::Faulted)
}

///|
test "R4 retained numeric closure preserves identity and rejects implicit Running reentry" {
  let probe = research_hosted_probe()
  let entered = Ref(0)
  probe.define_function("touch", (_call, args) => {
    entered.val += 1
    args[0]
  })
  ignore(probe.eval("function saved(n) { touch(0); return n + 1; }"))
  let saved : (Double) -> Double raise HostedError = as_number_fn(
    probe.global("saved"),
  )
  assert_eq(saved(41), 42.0)
  ignore(probe.eval("saved = function(n) { return n + 1000; };"))
  probe.define_function("busySaved", (_call, args) => {
    let busy = try {
      ignore(saved(41))
      false
    } catch {
      HostedError::SessionBusy => true
      error => raise error
    }
    assert_true(busy)
    assert_eq(entered.val, 1)
    args[0]
  })
  assert_eq(probe.eval("busySaved(7)").as_number(), 7.0)
  assert_eq(probe.state(), SessionState::Available)
  assert_eq(saved(40), 41.0)
  assert_eq(entered.val, 2)
}

///|
test "R4 retained numeric result mismatch does not coerce or fault" {
  let probe = research_hosted_probe()
  let source =
    #|var coercions = 0;
    #|function saved(n) { return { get valueOf() { coercions++; return () => n; }, get toString() { coercions++; return () => '' + n; } }; }
  ignore(probe.eval(source))
  let saved : (Double) -> Double raise HostedError = as_number_fn(
    probe.global("saved"),
  )
  let rejected = try {
    ignore(saved(21))
    false
  } catch {
    HostedError::ExpectedNumber => true
    error => raise error
  }
  assert_true(rejected)
  assert_eq(probe.global("coercions").as_number(), 0.0)
  assert_eq(probe.state(), SessionState::Available)
}

///|
test "R4 exposed Host adapter validates owner and live authority before user code" {
  let probe = research_hosted_probe()
  let donor = research_hosted_probe()
  let foreign = donor.number(21)
  let owned = probe.number(21)
  let entered = Ref(0)
  let escaped : Ref[CallbackContext?] = Ref(None)
  let typed = number_fn(n => {
    entered.val += 1
    n * 2
  })
  donor.close()
  probe.define_function("checkForeign", (call, args) => {
    escaped.val = Some(call)
    let rejected = try {
      ignore(typed(call, [foreign]))
      false
    } catch {
      HostedError::ForeignValue => true
      error => raise error
    }
    assert_true(rejected)
    assert_eq(entered.val, 0)
    args[0]
  })
  assert_eq(probe.eval("checkForeign(7)").as_number(), 7.0)
  let expired = try {
    ignore(typed(escaped.val.unwrap(), [owned]))
    false
  } catch {
    HostedError::ExpiredCallback => true
    error => raise error
  }
  assert_true(expired)
  assert_eq(entered.val, 0)
  assert_eq(probe.state(), SessionState::Available)
}

///|
test "R4 mapped TypeError keeps intrinsic identity after guest constructor rebinding" {
  let probe = research_hosted_probe()
  let entered = Ref(0)
  probe.define_function(
    "double",
    number_fn(n => {
      entered.val += 1
      n * 2
    }),
  )
  let source =
    #|var NativeTypeError = TypeError;
    #|TypeError = function ReboundTypeError() {};
    #|var intrinsic = false;
    #|try { double('21'); } catch (e) { intrinsic = e instanceof NativeTypeError; }
    #|intrinsic;
  assert_true(probe.eval(source).as_bool())
  assert_eq(entered.val, 0)
  assert_eq(probe.state(), SessionState::Available)
}
