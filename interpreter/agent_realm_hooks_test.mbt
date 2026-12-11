///|
test "two Realms in one Agent isolate globals while sharing one Job Queue" {
  let agent = @runtime.AgentState::new()
  let realm_a = @interpreter.new_interpreter(agent~)
  let realm_b = @interpreter.new_interpreter(agent~)
  let events : Array[String] = []
  let make_record = fn(tag : String) {
    @runtime.make_native_func(name="record", fn(args) {
      events.push(tag + ":" + args[0].to_string())
      @runtime.Undefined
    })
  }
  realm_a.global.def_builtin("record", make_record("A"))
  realm_b.global.def_builtin("record", make_record("B"))

  // Globals and intrinsics are completely isolated between realms
  let prog_a = @parser.parse(
    (
      #|var x = 1;
      #|Promise.resolve("first").then(v => record(v + ":" + x));
    ),
    goal=@token.Script,
  )
  let prog_b = @parser.parse(
    (
      #|var x = 2;
      #|Promise.resolve("second").then(v => record(v + ":" + x));
    ),
    goal=@token.Script,
  )
  ignore(realm_a.run(prog_a.stmts))
  ignore(realm_b.run(prog_b.stmts))

  // Both realms observe the same pending Agent Job Queue
  assert_true(agent.has_pending_jobs())
  assert_true(realm_a.has_pending_jobs())
  assert_true(realm_b.has_pending_jobs())

  // Draining from realm_a executes jobs from both realms in FIFO order
  realm_a.drain_jobs()
  assert_false(agent.has_pending_jobs())
  assert_false(realm_b.has_pending_jobs())
  json_inspect(events, content=["A:first:1", "B:second:2"])
}

///|
test "HostPromiseRejectionTracker observes unhandled reject and late handle" {
  let ops : Array[String] = []
  let hooks : @runtime.RuntimeHostHooks = {
    ..@runtime.RuntimeHostHooks::default(),
    promise_rejection_tracker: Some(fn(_promise, op) {
      ops.push(op.to_string())
    }),
  }
  let interp = @interpreter.new_interpreter(
    agent=@runtime.AgentState::new(host_hooks=hooks),
  )

  // Unhandled rejection fires "reject", then late .catch fires "handle"
  let prog1 = @parser.parse(
    (
      #|var p = Promise.reject("boom");
    ),
    goal=@token.Script,
  )
  ignore(interp.run(prog1.stmts))
  json_inspect(ops, content=["reject"])

  let prog2 = @parser.parse(
    (
      #|p.catch(() => "recovered");
    ),
    goal=@token.Script,
  )
  ignore(interp.run(prog2.stmts))
  interp.drain_jobs()
  json_inspect(ops, content=["reject", "handle"])

  // Pending promise with handler attached before rejection never fires "reject"
  let prog3 = @parser.parse(
    (
      #|var rej;
      #|var q = new Promise((_, r) => { rej = r; });
      #|q.catch(() => "handled-before-reject");
      #|rej("ignored");
    ),
    goal=@token.Script,
  )
  ignore(interp.run(prog3.stmts))
  interp.drain_jobs()
  json_inspect(ops, content=["reject", "handle"])
}

///|
test "HostEnsureCanCompileStrings blocks eval and dynamic Function constructors" {
  let hooks : @runtime.RuntimeHostHooks = {
    ..@runtime.RuntimeHostHooks::default(),
    ensure_can_compile_strings: Some(fn() raise {
      raise @errors.EvalError(message="CSP blocked dynamic code compilation")
    }),
  }
  let interp = @interpreter.new_interpreter(
    agent=@runtime.AgentState::new(host_hooks=hooks),
  )
  let prog = @parser.parse(
    (
      #|const results = [];
      #|const cases = [
      #|  () => eval("1 + 1"),
      #|  () => (0, eval)("1 + 1"),
      #|  () => new Function("return 1"),
      #|  () => new (function*(){}).constructor("yield 1"),
      #|  () => new (async function(){}).constructor("return 1"),
      #|  () => new (async function*(){}).constructor("yield 1"),
      #|];
      #|for (const fn of cases) {
      #|  try {
      #|    fn();
      #|    results.push("allowed");
      #|  } catch (e) {
      #|    results.push(e.name + ":" + e.message);
      #|  }
      #|}
      #|results.join("|");
    ),
    goal=@token.Script,
  )
  let result = interp.run(prog.stmts)
  json_inspect(
    result.to_string(),
    content="EvalError:CSP blocked dynamic code compilation|EvalError:CSP blocked dynamic code compilation|EvalError:CSP blocked dynamic code compilation|EvalError:CSP blocked dynamic code compilation|EvalError:CSP blocked dynamic code compilation|EvalError:CSP blocked dynamic code compilation",
  )
}

///|
test "HostLoadImportedModule dynamically resolves and caches module exports" {
  let loads : Array[String] = []
  let hooks : @runtime.RuntimeHostHooks = {
    ..@runtime.RuntimeHostHooks::default(),
    load_imported_module: Some(fn(_referrer, specifier) raise {
      loads.push(specifier)
      if specifier == "math" {
        { "answer": @runtime.Number(42.0) }
      } else {
        raise @errors.SyntaxError(message="unknown module: " + specifier)
      }
    }),
  }
  let interp = @interpreter.new_interpreter(
    agent=@runtime.AgentState::new(host_hooks=hooks),
  )
  let mod_prog = @parser.parse(
    (
      #|import { answer } from "math";
      #|import { answer as again } from "math";
      #|export const total = answer + again;
    ),
    goal=@token.Module,
  )
  let exports = interp.run_module(mod_prog.stmts)
  json_inspect(loads, content=["math"])
  json_inspect(exports.get("total").map(v => v.to_string()), content=["84"])
}
