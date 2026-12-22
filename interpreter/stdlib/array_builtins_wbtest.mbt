///|
fn array_includes_observation_probe(
  trace : Ref[Array[String]],
  raises : Bool,
) -> (@runtime.ExecutionControlSignal) -> Unit raise Error {
  fn(signal) raise {
    match signal {
      @runtime.ExecutionControlSignal::Activation
      | @runtime.ExecutionControlSignal::Release => return
      _ => ()
    }
    trace.val.push("observe")
    if raises {
      raise @errors.TypeError(message="issue-959 observer interrupted")
    }
  }
}

///|
fn call_array_includes_with_observation_probe(
  array : Value,
  search : Value,
  args : Array[Value],
  trace : Ref[Array[String]],
  raises : Bool,
) -> Value raise Error {
  let interp = @runtime.Interpreter::new(setup_builtins=fn(env, rs, ab) {
    setup_builtins_with_realm_state(env, rs, annex_b=ab)
  })
  interp.set_execution_control_observer(
    Some(array_includes_observation_probe(trace, raises)),
  )
  let includes = interp.get_property(array, "includes", @token.Loc::default())
  let call_args = Array::makei(args.length() + 1, i => {
    if i == 0 {
      search
    } else {
      args[i - 1]
    }
  })
  interp.call_value(includes, array, call_args, @token.Loc::default())
}

///|
test "Array.includes sparse holes observe each logical index" {
  let trace : Ref[Array[String]] = { val: [], }
  let sparse = @runtime.make_array_with_holes(
    [Undefined, Undefined, Undefined],
    [0, 1, 2],
  )
  match
    call_array_includes_with_observation_probe(
      sparse,
      Number(1.0),
      [],
      trace,
      false,
    ) {
    Bool(value) => inspect(value, content="false")
    _ => fail("Array.includes must return a boolean")
  }
  assert_eq(trace.val.length(), 3)
}

///|
test "Array.includes observes before indexed getter work" {
  let trace : Ref[Array[String]] = { val: [], }
  let getter = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-959-array-includes-getter", fn(args) {
        match args {
          [String_("activation")] | [String_("release")] => return Undefined
          _ => ()
        }
        trace.val.push("get")
        Number(1.0)
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let bag = @runtime.PropertyBag::PropertyBag()
  bag.descriptors["0"] = Accessor(
    getter=Some(getter),
    setter=None,
    enumerable=true,
    configurable=true,
  )
  let array = Value::Array({
    elements: [Undefined, Undefined],
    bag,
    length_writable: true,
    holes: Map([]),
    extensible: true,
  })
  match
    call_array_includes_with_observation_probe(
      array,
      Number(1.0),
      [],
      trace,
      false,
    ) {
    Bool(value) => inspect(value, content="true")
    _ => fail("Array.includes must return a boolean")
  }
  json_inspect(trace.val, content=["observe", "get"])
}

///|
test "Array.includes observation interrupts before indexed getter work" {
  let trace : Ref[Array[String]] = { val: [], }
  let getter = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-959-array-includes-raising-getter", fn(
        _args,
      ) {
        trace.val.push("get")
        Number(1.0)
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let bag = @runtime.PropertyBag::PropertyBag()
  bag.descriptors["0"] = Accessor(
    getter=Some(getter),
    setter=None,
    enumerable=true,
    configurable=true,
  )
  let array = Value::Array({
    elements: [Undefined],
    bag,
    length_writable: true,
    holes: Map([]),
    extensible: true,
  })
  let completion : Error? = try {
    ignore(
      call_array_includes_with_observation_probe(
        array,
        Number(1.0),
        [],
        trace,
        true,
      ),
    )
    None
  } catch {
    error => Some(error)
  }
  match completion {
    Some(_) => ()
    None => fail("execution observation must interrupt the includes loop")
  }
  json_inspect(trace.val, content=["observe"])
}

///|
test "Array.includes fast returns do not observe" {
  let empty_trace : Ref[Array[String]] = { val: [], }
  let empty = @runtime.make_array([])
  match
    call_array_includes_with_observation_probe(
      empty,
      Undefined,
      [],
      empty_trace,
      false,
    ) {
    Bool(value) => inspect(value, content="false")
    _ => fail("Array.includes must return a boolean")
  }
  json_inspect(empty_trace.val, content=[])

  let bounded_trace : Ref[Array[String]] = { val: [], }
  let array = @runtime.make_array([Undefined, Undefined])
  match
    call_array_includes_with_observation_probe(
      array,
      Undefined,
      [Number(2.0)],
      bounded_trace,
      false,
    ) {
    Bool(value) => inspect(value, content="false")
    _ => fail("Array.includes must return a boolean")
  }
  json_inspect(bounded_trace.val, content=[])

  let infinite_trace : Ref[Array[String]] = { val: [], }
  let infinite_start = @runtime.make_array([Undefined])
  match
    call_array_includes_with_observation_probe(
      infinite_start,
      Undefined,
      [Number(1.0 / 0.0)],
      infinite_trace,
      false,
    ) {
    Bool(value) => inspect(value, content="false")
    _ => fail("Array.includes must return a boolean")
  }
  json_inspect(infinite_trace.val, content=[])
}

///|
fn array_index_of_observation_probe_961(
  trace : Ref[Array[String]],
  raises : Bool,
) -> (@runtime.ExecutionControlSignal) -> Unit raise Error {
  fn(signal) raise {
    match signal {
      @runtime.ExecutionControlSignal::Activation
      | @runtime.ExecutionControlSignal::Release => return
      _ => ()
    }
    trace.val.push("observe")
    if raises {
      raise @errors.TypeError(message="issue-961 observer interrupted")
    }
  }
}

///|
fn call_array_index_of_with_observation_probe_961(
  array : Value,
  search : Value,
  args : Array[Value],
  trace : Ref[Array[String]],
  raises : Bool,
) -> Value raise Error {
  let interp = @runtime.Interpreter::new(setup_builtins=fn(env, rs, ab) {
    setup_builtins_with_realm_state(env, rs, annex_b=ab)
  })
  interp.set_execution_control_observer(
    Some(array_index_of_observation_probe_961(trace, raises)),
  )
  let index_of = interp.get_property(array, "indexOf", @token.Loc::default())
  let call_args = Array::makei(args.length() + 1, i => {
    if i == 0 {
      search
    } else {
      args[i - 1]
    }
  })
  interp.call_value(index_of, array, call_args, @token.Loc::default())
}

///|
test "Array.indexOf sparse holes observe each logical index" {
  let trace : Ref[Array[String]] = { val: [], }
  let sparse = @runtime.make_array_with_holes(
    [Undefined, Undefined, Undefined],
    [0, 1, 2],
  )
  match
    call_array_index_of_with_observation_probe_961(
      sparse,
      Number(1.0),
      [],
      trace,
      false,
    ) {
    Number(value) => inspect(value, content="-1")
    _ => fail("Array.indexOf must return a number")
  }
  inspect(trace.val.length(), content="3")
}

///|
test "Array.indexOf observes before indexed getter work" {
  let trace : Ref[Array[String]] = { val: [], }
  let getter = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-961-array-indexof-getter", fn(args) {
        match args {
          [String_("activation")] | [String_("release")] => return Undefined
          _ => ()
        }
        trace.val.push("get")
        Number(1.0)
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let bag = @runtime.PropertyBag::PropertyBag()
  bag.descriptors["0"] = Accessor(
    getter=Some(getter),
    setter=None,
    enumerable=true,
    configurable=true,
  )
  let array = Value::Array({
    elements: [Undefined, Undefined],
    bag,
    length_writable: true,
    holes: Map([]),
    extensible: true,
  })
  match
    call_array_index_of_with_observation_probe_961(
      array,
      Number(1.0),
      [],
      trace,
      false,
    ) {
    Number(value) => inspect(value, content="0")
    _ => fail("Array.indexOf must return a number")
  }
  json_inspect(trace.val, content=["observe", "get"])
}

///|
test "Array.indexOf observation interrupts before indexed property work" {
  let trace : Ref[Array[String]] = { val: [], }
  let getter = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-961-array-indexof-raising-getter", fn(
        _args,
      ) {
        trace.val.push("get")
        Number(1.0)
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let bag = @runtime.PropertyBag::PropertyBag()
  bag.descriptors["0"] = Accessor(
    getter=Some(getter),
    setter=None,
    enumerable=true,
    configurable=true,
  )
  let array = Value::Array({
    elements: [Undefined],
    bag,
    length_writable: true,
    holes: Map([]),
    extensible: true,
  })
  let completion : Error? = try {
    ignore(
      call_array_index_of_with_observation_probe_961(
        array,
        Number(1.0),
        [],
        trace,
        true,
      ),
    )
    None
  } catch {
    error => Some(error)
  }
  match completion {
    Some(_) => ()
    None => fail("execution observation must interrupt the indexOf loop")
  }
  json_inspect(trace.val, content=["observe"])
}

///|
test "Array.indexOf observation interrupts before Proxy has/get" {
  let trace : Ref[Array[String]] = { val: [], }
  let proxy_events : Ref[Array[String]] = { val: [], }
  let target = @runtime.make_array([Number(1.0)])
  let interp = @runtime.Interpreter::new(setup_builtins=fn(env, rs, ab) {
    setup_builtins_with_realm_state(env, rs, annex_b=ab)
  })
  interp.set_execution_control_observer(
    Some(array_index_of_observation_probe_961(trace, true)),
  )
  let get_trap = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-961-array-indexof-proxy-get", fn(
        args,
      ) raise {
        let key = match args[1] {
          String_(value) => value
          _ => "<non-string>"
        }
        if key != "indexOf" && key != "length" {
          proxy_events.val.push("get:" + key)
        }
        interp.get_property(args[0], key, @token.Loc::default())
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let has_trap = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-961-array-indexof-proxy-has", fn(args) {
        let key = match args[1] {
          String_(value) => value
          _ => "<non-string>"
        }
        proxy_events.val.push("has:" + key)
        Bool(true)
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let handler = @runtime.make_object(
    Map([("get", get_trap), ("has", has_trap)]),
    Null,
    Ordinary,
    "Object",
    Map([]),
    true,
  )
  let proxy = Value::Proxy({
    target: Some(target),
    handler: Some(handler),
    is_callable: false,
    is_constructor: false,
  })
  let completion : Error? = try {
    ignore(
      interp.call_value(
        interp.get_property(proxy, "indexOf", @token.Loc::default()),
        proxy,
        [Number(1.0)],
        @token.Loc::default(),
      ),
    )
    None
  } catch {
    error => Some(error)
  }
  match completion {
    Some(_) => ()
    None => fail("execution observation must interrupt the indexOf loop")
  }
  json_inspect(trace.val, content=["observe"])
  json_inspect(proxy_events.val, content=[])
}

///|
test "Array.indexOf fast returns do not observe" {
  let empty_trace : Ref[Array[String]] = { val: [], }
  let empty = @runtime.make_array([])
  match
    call_array_index_of_with_observation_probe_961(
      empty,
      Undefined,
      [],
      empty_trace,
      false,
    ) {
    Number(value) => inspect(value, content="-1")
    _ => fail("Array.indexOf must return a number")
  }
  json_inspect(empty_trace.val, content=[])

  let bounded_trace : Ref[Array[String]] = { val: [], }
  let array = @runtime.make_array([Undefined, Undefined])
  match
    call_array_index_of_with_observation_probe_961(
      array,
      Undefined,
      [Number(2.0)],
      bounded_trace,
      false,
    ) {
    Number(value) => inspect(value, content="-1")
    _ => fail("Array.indexOf must return a number")
  }
  json_inspect(bounded_trace.val, content=[])

  let infinite_trace : Ref[Array[String]] = { val: [], }
  let infinite_start = @runtime.make_array([Undefined])
  match
    call_array_index_of_with_observation_probe_961(
      infinite_start,
      Undefined,
      [Number(1.0 / 0.0)],
      infinite_trace,
      false,
    ) {
    Number(value) => inspect(value, content="-1")
    _ => fail("Array.indexOf must return a number")
  }
  json_inspect(infinite_trace.val, content=[])
}

///|
fn array_last_index_of_observation_probe_963(
  trace : Ref[Array[String]],
  raises : Bool,
) -> (@runtime.ExecutionControlSignal) -> Unit raise Error {
  fn(signal) raise {
    match signal {
      @runtime.ExecutionControlSignal::Activation
      | @runtime.ExecutionControlSignal::Release => return
      _ => ()
    }
    trace.val.push("observe")
    if raises {
      raise @errors.TypeError(message="issue-963 observer interrupted")
    }
  }
}

///|
fn call_array_last_index_of_with_observation_probe_963(
  array : Value,
  search : Value,
  args : Array[Value],
  trace : Ref[Array[String]],
  raises : Bool,
) -> Value raise Error {
  let interp = @runtime.Interpreter::new(setup_builtins=fn(env, rs, ab) {
    setup_builtins_with_realm_state(env, rs, annex_b=ab)
  })
  interp.set_execution_control_observer(
    Some(array_last_index_of_observation_probe_963(trace, raises)),
  )
  let last_index_of = interp.get_property(
    array,
    "lastIndexOf",
    @token.Loc::default(),
  )
  let call_args = Array::makei(args.length() + 1, i => {
    if i == 0 {
      search
    } else {
      args[i - 1]
    }
  })
  interp.call_value(last_index_of, array, call_args, @token.Loc::default())
}

///|
test "Array.lastIndexOf observes every reverse logical index including holes" {
  let trace : Ref[Array[String]] = { val: [], }
  let sparse = @runtime.make_array_with_holes(
    [Undefined, Undefined, Undefined],
    [0, 1, 2],
  )
  match
    call_array_last_index_of_with_observation_probe_963(
      sparse,
      Number(1.0),
      [],
      trace,
      false,
    ) {
    Number(value) => inspect(value, content="-1")
    _ => fail("Array.lastIndexOf must return a number")
  }
  inspect(trace.val.length(), content="3")
}

///|
test "Array.lastIndexOf observes before indexed getter work" {
  let trace : Ref[Array[String]] = { val: [], }
  let getter = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-963-array-lastindexof-getter", fn(args) {
        match args {
          [String_("activation")] | [String_("release")] => return Undefined
          _ => ()
        }
        trace.val.push("get")
        Number(1.0)
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let bag = @runtime.PropertyBag::PropertyBag()
  bag.descriptors["0"] = Accessor(
    getter=Some(getter),
    setter=None,
    enumerable=true,
    configurable=true,
  )
  let array = Value::Array({
    elements: [Undefined],
    bag,
    length_writable: true,
    holes: Map([]),
    extensible: true,
  })
  match
    call_array_last_index_of_with_observation_probe_963(
      array,
      Number(1.0),
      [],
      trace,
      false,
    ) {
    Number(value) => inspect(value, content="0")
    _ => fail("Array.lastIndexOf must return a number")
  }
  json_inspect(trace.val, content=["observe", "get"])
}

///|
test "Array.lastIndexOf observation interrupts before indexed property work" {
  let trace : Ref[Array[String]] = { val: [], }
  let completion : Error? = try {
    ignore(
      call_array_last_index_of_with_observation_probe_963(
        @runtime.make_array([Number(1.0)]),
        Number(1.0),
        [],
        trace,
        true,
      ),
    )
    None
  } catch {
    error => Some(error)
  }
  match completion {
    Some(_) => ()
    None => fail("execution observation must interrupt the lastIndexOf loop")
  }
  json_inspect(trace.val, content=["observe"])
}

///|
test "Array.lastIndexOf observation interrupts before Proxy has and get" {
  let trace : Ref[Array[String]] = { val: [], }
  let has_calls : Ref[Int32] = { val: 0, }
  let get_calls : Ref[Int32] = { val: 0, }
  let interp = @runtime.Interpreter::new(setup_builtins=fn(env, rs, ab) {
    setup_builtins_with_realm_state(env, rs, annex_b=ab)
  })
  let target = @runtime.make_array([Number(1.0), Number(2.0)])
  let get_trap = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-963-array-lastindexof-proxy-get", fn(
        args,
      ) raise {
        let key = match args[1] {
          String_(value) => value
          _ => "<non-string>"
        }
        if key == "0" || key == "1" {
          get_calls.val += 1
        }
        interp.get_property(args[0], key, @token.Loc::default())
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let has_trap = @runtime.make_object(
    Map([]),
    Null,
    Callable(
      NonConstructableCallable("issue-963-array-lastindexof-proxy-has", fn(
        args,
      ) {
        let key = match args[1] {
          String_(value) => value
          _ => "<non-string>"
        }
        if key == "0" || key == "1" {
          has_calls.val += 1
        }
        Bool(true)
      }),
    ),
    "Function",
    Map([]),
    true,
  )
  let handler = @runtime.make_object(
    Map([("get", get_trap), ("has", has_trap)]),
    Null,
    Ordinary,
    "Object",
    Map([]),
    true,
  )
  let proxy = Value::Proxy({
    target: Some(target),
    handler: Some(handler),
    is_callable: false,
    is_constructor: false,
  })
  let last_index_of = interp.get_property(
    proxy,
    "lastIndexOf",
    @token.Loc::default(),
  )
  interp.set_execution_control_observer(
    Some(array_last_index_of_observation_probe_963(trace, true)),
  )
  let completion : Error? = try {
    ignore(
      interp.call_value(
        last_index_of,
        proxy,
        [Number(1.0)],
        @token.Loc::default(),
      ),
    )
    None
  } catch {
    error => Some(error)
  }
  match completion {
    Some(_) => ()
    None => fail("execution observation must interrupt the lastIndexOf loop")
  }
  json_inspect(trace.val, content=["observe"])
  inspect(has_calls.val, content="0")
  inspect(get_calls.val, content="0")
}
