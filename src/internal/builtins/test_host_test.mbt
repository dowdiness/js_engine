///|
/// Compact test-only host shim for `interpreter` black-box tests.
/// Provides `console.*`, `queueMicrotask`, and `setTimeout`/`clearTimeout`/
/// `setInterval`/`clearInterval` on top of the pure ECMA-262 `@runtime.Interpreter`.

///|
priv struct TestTimer {
  id : Int32
  callback : Value
  args : Array[Value]
  delay : Int32
  period : Int32
  is_interval : Bool
  order : Int32
}

///|
priv struct TestHost {
  output : Array[String]
  timers : Array[TestTimer]
  cancelled : Map[Int32, Bool]
  next_order : Ref[Int32]
}

///|
fn install_test_global(
  interp : @runtime.Interpreter,
  name : String,
  value : Value,
) -> Unit {
  interp.global.def_builtin(name, value)
  match interp.global_this {
    Object(data) => {
      data.bag.properties[name] = value
      data.bag.descriptors[name] = Data(
        writable=true,
        enumerable=false,
        configurable=true,
      )
    }
    _ => ()
  }
}

///|
let builtins_test_source_parser : @runtime.SourceParser = {
  parse_script: fn(code) raise { @parser.parse(code, goal=@token.Script).stmts },
  parse_dynamic_function: fn(params, body, kind) raise {
    @parser.parse_dynamic_function(params, body, kind~)
  },
}

///|
fn new_test_interpreter(
  annex_b~ : Bool = false,
) -> (@runtime.Interpreter, TestHost) {
  let interp = @builtins.new_interpreter(
    annex_b~,
    agent=@runtime.AgentState::new(source_parser=builtins_test_source_parser),
  )
  let output : Array[String] = []
  let timers : Array[TestTimer] = []
  let cancelled : Map[Int32, Bool] = Map([])
  let next_id : Ref[Int32] = { val: 1, }
  let next_order : Ref[Int32] = { val: 0, }
  let realm = Some(interp.realm_state)

  let make_log = fn(name : String) -> Value {
    @runtime.make_native_func(name~, realm_state=realm, fn(args) {
      let parts = args.map(fn(v) { v.to_string() })
      output.push(parts.join(" "))
      Value::Undefined
    })
  }
  let console_assert = @runtime.make_native_func(
    name="assert",
    realm_state=realm,
    fn(args) {
      match args {
        [cond, ..] if @runtime.is_truthy(cond) => ()
        [] | [_] => output.push("Assertion failed")
        [_, msg, .. rest] => {
          let parts : Array[String] = match msg {
            String_(s) => ["Assertion failed: " + s]
            _ => ["Assertion failed", msg.to_string()]
          }
          for arg in rest {
            parts.push(arg.to_string())
          }
          output.push(parts.join(" "))
        }
      }
      Value::Undefined
    },
  )
  let console_obj = @runtime.make_host_object(
    name="console",
    proto=@runtime.get_obj_proto(realm_state=realm),
    methods={
      "log": make_log("log"),
      "warn": make_log("warn"),
      "error": make_log("error"),
      "info": make_log("info"),
      "debug": make_log("debug"),
      "assert": console_assert,
    },
  )
  install_test_global(interp, "console", console_obj)
  install_test_global(interp, "print", make_log("print"))

  let parse_delay = fn(args : Array[Value]) -> Int32 {
    if args.length() > 1 {
      match args[1] {
        Number(n) => {
          let d = n.to_int()
          if d < 0 {
            0
          } else {
            d
          }
        }
        _ => 0
      }
    } else {
      0
    }
  }
  let schedule = fn(args : Array[Value], is_interval : Bool) -> Value raise {
    let cb = if args.length() > 0 { args[0] } else { Value::Undefined }
    if !@runtime.is_callable(cb) {
      raise @errors.TypeError(message="Timer callback must be a function")
    }
    let delay = parse_delay(args)
    let extra : Array[Value] = []
    for i = 2; i < args.length(); i = i + 1 {
      extra.push(args[i])
    }
    let id = next_id.val
    next_id.val += 1
    cancelled.remove(id)
    let order = next_order.val
    next_order.val += 1
    timers.push({
      id,
      callback: cb,
      args: extra,
      delay,
      period: if is_interval {
        delay
      } else {
        0
      },
      is_interval,
      order,
    })
    Value::Number(id.to_double())
  }
  let cancel = fn(args : Array[Value]) -> Value {
    if args.length() > 0 {
      match args[0] {
        Number(n) => cancelled[n.to_int()] = true
        _ => ()
      }
    }
    Value::Undefined
  }
  install_test_global(
    interp,
    "setTimeout",
    @runtime.make_native_func(name="setTimeout", length=1, realm_state=realm, fn(
      args,
    ) raise {
      schedule(args, false)
    }),
  )
  install_test_global(
    interp,
    "clearTimeout",
    @runtime.make_native_func(
      name="clearTimeout",
      length=1,
      realm_state=realm,
      fn(args) { cancel(args) },
    ),
  )
  install_test_global(
    interp,
    "setInterval",
    @runtime.make_native_func(name="setInterval", length=1, realm_state=realm, fn(
      args,
    ) raise {
      schedule(args, true)
    }),
  )
  install_test_global(
    interp,
    "clearInterval",
    @runtime.make_native_func(
      name="clearInterval",
      length=1,
      realm_state=realm,
      fn(args) { cancel(args) },
    ),
  )
  install_test_global(
    interp,
    "queueMicrotask",
    @runtime.make_native_func(
      name="queueMicrotask",
      length=1,
      realm_state=realm,
      fn(args) raise {
        let cb = if args.length() > 0 { args[0] } else { Value::Undefined }
        if !@runtime.is_callable(cb) {
          raise @errors.TypeError(
            message="queueMicrotask requires a function argument",
          )
        }
        interp.enqueue_microtask(cb, [])
        Value::Undefined
      },
    ),
  )
  (interp, { output, timers, cancelled, next_order, })
}

///|
fn TestHost::run_timers(
  self : TestHost,
  interp : @runtime.Interpreter,
) -> Unit raise Error {
  let loc = @token.Loc::default()
  let mut safety = 0
  while safety < 10000 {
    self.timers.retain(fn(t) { !self.cancelled.contains(t.id) })
    if self.timers.length() == 0 {
      break
    }
    let mut best = 0
    for i = 1; i < self.timers.length(); i = i + 1 {
      let c = self.timers[i]
      let b = self.timers[best]
      if c.delay < b.delay || (c.delay == b.delay && c.order < b.order) {
        best = i
      }
    }
    let task = self.timers.remove(best)
    safety += 1
    let _ = interp.call_value(task.callback, Value::Undefined, task.args, loc)
    interp.drain_jobs()
    if task.is_interval && !self.cancelled.contains(task.id) {
      let order = self.next_order.val
      self.next_order.val += 1
      self.timers.push({ ..task, delay: task.period, order, })
    }
  }
}
