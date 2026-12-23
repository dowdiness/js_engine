///|
fn compiler_test_source_parser() -> @runtime.SourceParser {
  {
    parse_script: fn(code) raise {
      @parser.parse(code, goal=@token.Script).stmts
    },
    parse_dynamic_function: fn(params, body, kind) raise {
      @parser.parse_dynamic_function(params, body, kind~)
    },
  }
}

///|
fn new_compiler_wbtest_interpreter() -> @runtime.Interpreter {
  @builtins.new_interpreter(
    agent=@runtime.AgentState::new(source_parser=compiler_test_source_parser()),
  )
}

///|
/// Compact test-only host shim for `compiler` whitebox tests.
/// Provides `console.*`, `queueMicrotask`, and `setTimeout`/`clearTimeout`
/// on top of the pure ECMA-262 `@runtime.Interpreter`.

///|
priv struct CompilerTestTimer {
  id : Int32
  callback : Value
  args : Array[Value]
  delay : Int32
  order : Int32
}

///|
priv struct CompilerTestHost {
  output : Array[String]
  timers : Array[CompilerTestTimer]
  cancelled : Map[Int32, Bool]
}

///|
fn install_compiler_test_global(
  interp : Interpreter,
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
fn new_compiler_test_interpreter() -> (Interpreter, CompilerTestHost) {
  let interp = new_compiler_wbtest_interpreter()
  let output : Array[String] = []
  let timers : Array[CompilerTestTimer] = []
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
  let console_obj = @runtime.make_host_object(
    name="console",
    proto=@runtime.get_obj_proto(realm_state=realm),
    methods={
      "log": make_log("log"),
      "warn": make_log("warn"),
      "error": make_log("error"),
      "info": make_log("info"),
      "debug": make_log("debug"),
    },
  )
  install_compiler_test_global(interp, "console", console_obj)
  install_compiler_test_global(interp, "print", make_log("print"))

  install_compiler_test_global(
    interp,
    "setTimeout",
    @runtime.make_native_func(name="setTimeout", length=1, realm_state=realm, fn(
      args,
    ) raise {
      let cb = if args.length() > 0 { args[0] } else { Value::Undefined }
      if !@runtime.is_callable(cb) {
        raise @errors.TypeError(message="setTimeout requires a function")
      }
      let delay = if args.length() > 1 {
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
      let extra : Array[Value] = []
      for i = 2; i < args.length(); i = i + 1 {
        extra.push(args[i])
      }
      let id = next_id.val
      next_id.val += 1
      cancelled.remove(id)
      let order = next_order.val
      next_order.val += 1
      timers.push({ id, callback: cb, args: extra, delay, order, })
      Value::Number(id.to_double())
    }),
  )
  install_compiler_test_global(
    interp,
    "clearTimeout",
    @runtime.make_native_func(
      name="clearTimeout",
      length=1,
      realm_state=realm,
      fn(args) {
        if args.length() > 0 {
          match args[0] {
            Number(n) => cancelled[n.to_int()] = true
            _ => ()
          }
        }
        Value::Undefined
      },
    ),
  )
  install_compiler_test_global(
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
  (interp, { output, timers, cancelled, })
}

///|
fn CompilerTestHost::pending_timer_count(self : CompilerTestHost) -> Int32 {
  self.timers.retain(fn(t) { !self.cancelled.contains(t.id) })
  self.timers.length()
}

///|
fn CompilerTestHost::run_timers(
  self : CompilerTestHost,
  interp : Interpreter,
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
  }
}

///|
fn default_run_for_wb(source : String) -> @runtime.Value raise Error {
  let (interp, _) = new_compiler_test_interpreter()
  interp.run(@parser.parse(source, goal=@token.Script).stmts)
}

///|
fn wb_budget_policy(
  step_budget : Int64,
) -> @runtime.ExecutionPolicy raise Error {
  match
    @runtime.ExecutionPolicy::new(
      step_budget,
      100L,
      @runtime.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid execution policy")
  }
}
