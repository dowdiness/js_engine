///|
/// WHATWG Web Platform APIs (`console`, `setTimeout`/`clearTimeout`,
/// `setInterval`/`clearInterval`, `queueMicrotask`) kept outside the pure
/// ECMA-262 runtime and standard library.

///|
fn make_console_logger(
  host : @runtime.HostEnv,
  realm_state : @runtime.RealmState,
  name : String,
  kind : @runtime.ConsoleOutputKind,
) -> @runtime.Value {
  @runtime.make_native_func(name~, realm_state=Some(realm_state), fn(
    arguments,
  ) raise {
    let parts : Array[String] = arguments.map(value => value.to_string())
    host.emit_console_output(kind, parts.join(" "))
    @runtime.Undefined
  })
}

///|
/// Install the WHATWG Console Standard `console` object onto `globalThis`.
pub fn install_console(interp : @runtime.Interpreter) -> Unit {
  let host = interp.host
  let log = make_console_logger(host, interp.realm_state, "log", Log)
  let debug = make_console_logger(host, interp.realm_state, "debug", Debug)
  let info = make_console_logger(host, interp.realm_state, "info", Info)
  let warn = make_console_logger(host, interp.realm_state, "warn", Warn)
  let error = make_console_logger(host, interp.realm_state, "error", Error)
  let assert_ = @runtime.make_native_func(
    name="assert",
    length=1,
    realm_state=Some(interp.realm_state),
    fn(arguments) raise {
      if arguments.length() == 0 || !@runtime.is_truthy(arguments[0]) {
        let parts : Array[String] = []
        if arguments.length() < 2 {
          parts.push("Assertion failed")
        } else {
          match arguments[1] {
            @runtime.String_(first) => parts.push("Assertion failed: " + first)
            value => {
              parts.push("Assertion failed")
              parts.push(value.to_string())
            }
          }
          for i = 2; i < arguments.length(); i = i + 1 {
            parts.push(arguments[i].to_string())
          }
        }
        host.emit_console_output(
          @runtime.ConsoleOutputKind::Error,
          parts.join(" "),
        )
      }
      @runtime.Undefined
    },
  )
  let object_prototype = match
    interp.global.bindings.get("[[ObjectPrototype]]") {
    Some(binding) => binding.value
    None => @runtime.Null
  }
  let console = @runtime.make_host_object(
    name="console",
    proto=object_prototype,
    methods={
      "assert": assert_,
      "debug": debug,
      "error": error,
      "info": info,
      "log": log,
      "warn": warn,
    },
  )
  match interp.global_this {
    @runtime.Object(data) => {
      data.bag.properties["console"] = console
      data.bag.descriptors["console"] = {
        writable: true,
        enumerable: false,
        configurable: true,
        getter: None,
        setter: None,
        is_accessor: false,
      }
    }
    _ => ()
  }
}

///|
/// Schedule a timer and return its ID.
/// `period` is 0 for one-shot timers (`setTimeout`) and the repeat interval
/// in virtual ms for repeating timers (`setInterval`).
/// `is_interval` must be true for `setInterval` even when `delay == 0`.
fn schedule_timer(
  interp : @runtime.Interpreter,
  callback : @runtime.Value,
  extra_args : Array[@runtime.Value],
  delay : Int32,
  period : Int32,
  is_interval : Bool,
) -> Int32 {
  let id = interp.host.timer_id_counter.val
  interp.host.timer_id_counter.val = id + 1
  // Purge any stale cancellation for this ID before enqueuing.
  // clearTimeout/clearInterval called with IDs not yet in the queue
  // would otherwise cancel the first timer to inherit this ID.
  interp.host.cancelled_timer_ids.remove(id)
  let order = interp.host.timer_insertion_counter.val
  interp.host.timer_insertion_counter.val = order + 1
  interp.host.timer_queue.push({
    id,
    callback,
    args: extra_args,
    delay,
    period,
    is_interval,
    insertion_order: order,
  })
  id
}

///|
/// Cancel a pending `setTimeout` or `setInterval` by ID.
/// Uses lazy deletion: the ID is recorded here; `run_timers` skips it on pop.
fn cancel_timer(interp : @runtime.Interpreter, id : Int32) -> Unit {
  interp.host.cancelled_timer_ids[id] = true
}

///|
/// Install the WHATWG HTML Timer APIs (`setTimeout`, `clearTimeout`,
/// `setInterval`, `clearInterval`).
pub fn install_timers(interp : @runtime.Interpreter) -> Unit {
  let env = interp.global
  // setTimeout(callback, delay, ...args) -> timerId
  env.def_builtin(
    "setTimeout",
    @runtime.make_interp_method_func(name="setTimeout", length=1, fn(
      interp,
      _this,
      args,
    ) raise {
      let callback = if args.length() > 0 {
        args[0]
      } else {
        @runtime.Undefined
      }
      match callback {
        @runtime.Object(od) =>
          match od.callable {
            Some(_) => ()
            None =>
              raise @errors.TypeError(
                message="setTimeout requires a function as first argument",
              )
          }
        _ =>
          raise @errors.TypeError(
            message="setTimeout requires a function as first argument",
          )
      }
      let delay = if args.length() > 1 {
        match args[1] {
          @runtime.Number(n) => {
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
      let extra_args : Array[@runtime.Value] = []
      for i = 2; i < args.length(); i = i + 1 {
        extra_args.push(args[i])
      }
      let id = schedule_timer(interp, callback, extra_args, delay, 0, false)
      @runtime.Number(id.to_double())
    }),
  )

  // clearTimeout(id)
  env.def_builtin(
    "clearTimeout",
    @runtime.make_interp_method_func(name="clearTimeout", length=1, fn(
      interp,
      _this,
      args,
    ) {
      let id = if args.length() > 0 {
        match args[0] {
          @runtime.Number(n) => n.to_int()
          _ => return @runtime.Undefined
        }
      } else {
        return @runtime.Undefined
      }
      cancel_timer(interp, id)
      @runtime.Undefined
    }),
  )

  // setInterval(callback, delay, ...args) -> timerId
  env.def_builtin(
    "setInterval",
    @runtime.make_interp_method_func(name="setInterval", length=1, fn(
      interp,
      _this,
      args,
    ) raise {
      let callback = if args.length() > 0 {
        args[0]
      } else {
        @runtime.Undefined
      }
      match callback {
        @runtime.Object(od) =>
          match od.callable {
            Some(_) => ()
            None =>
              raise @errors.TypeError(
                message="setInterval requires a function as first argument",
              )
          }
        _ =>
          raise @errors.TypeError(
            message="setInterval requires a function as first argument",
          )
      }
      let delay = if args.length() > 1 {
        match args[1] {
          @runtime.Number(n) => {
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
      let extra_args : Array[@runtime.Value] = []
      for i = 2; i < args.length(); i = i + 1 {
        extra_args.push(args[i])
      }
      let id = schedule_timer(interp, callback, extra_args, delay, delay, true)
      @runtime.Number(id.to_double())
    }),
  )

  // clearInterval(id) - same semantics as clearTimeout
  env.def_builtin(
    "clearInterval",
    @runtime.make_interp_method_func(name="clearInterval", length=1, fn(
      interp,
      _this,
      args,
    ) {
      let id = if args.length() > 0 {
        match args[0] {
          @runtime.Number(n) => n.to_int()
          _ => return @runtime.Undefined
        }
      } else {
        return @runtime.Undefined
      }
      cancel_timer(interp, id)
      @runtime.Undefined
    }),
  )
}

///|
/// Install the WHATWG HTML `queueMicrotask` global function.
pub fn install_queue_microtask(interp : @runtime.Interpreter) -> Unit {
  interp.global.def_builtin(
    "queueMicrotask",
    @runtime.make_interp_method_func(name="queueMicrotask", length=1, fn(
      interp,
      _this,
      args,
    ) raise {
      let callback = if args.length() > 0 {
        args[0]
      } else {
        @runtime.Undefined
      }
      match callback {
        @runtime.Object(od) =>
          match od.callable {
            Some(_) => interp.enqueue_microtask(callback, [])
            None =>
              raise @errors.TypeError(
                message="queueMicrotask requires a function argument",
              )
          }
        _ =>
          raise @errors.TypeError(
            message="queueMicrotask requires a function argument",
          )
      }
      @runtime.Undefined
    }),
  )
}

///|
/// Install selected WHATWG Web Platform APIs onto an interpreter realm.
pub fn install_all(
  interp : @runtime.Interpreter,
  console~ : Bool = true,
  timers~ : Bool = true,
  queue_microtask~ : Bool = true,
) -> Unit {
  if console {
    install_console(interp)
  }
  if timers {
    install_timers(interp)
  }
  if queue_microtask {
    install_queue_microtask(interp)
  }
}
