///|
// Issue #918 candidate-route coverage for managed name resolution through a
// captured `with` object. The parent is Tree-walker-only; the child is routed
// independently and must suspend through the runtime binding seam.

///|
fn issue918_default_run_for_wb(source : String) -> @runtime.Value raise Error {
  let (interp, _) = new_compiler_test_interpreter()
  interp.run(@parser.parse(source, goal=@token.Script).stmts)
}

///|
fn issue918_candidate_run_on_interpreter_for_wb(
  interp : @interpreter.Interpreter,
  source : String,
) -> (@runtime.Value, Ref[CandidateRouteEvidence]) raise Error {
  run_candidate_program_with_evidence(
    interp,
    @parser.parse(source, goal=@token.Script).stmts,
  ) catch {
    @runtime.JsException(value) =>
      fail("candidate execution threw: " + value.to_string())
    error => fail("candidate execution failed: " + error.to_string())
  }
}

///|
test "issue 918 candidate child resolves a Proxy-backed with binding" {
  let source =
    #|var events = [];
    #|var target = { captured: 7 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push(key === "captured" ? "has:c" : "has:o"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push(key === Symbol.unscopables ? "get:u" : "get:c"); return Reflect.get(t, key, receiver); }
    #|});
    #|var child;
    #|with (scope) { child = function() { return captured; }; }
    #|events = [];
    #|child() + ":" + events.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "7:has:c,get:u,has:c,get:c")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 preserves lexical binding fast paths above with objects" {
  let source =
    #|var events = [];
    #|var target = { captured: 7 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push("has"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push("get"); return Reflect.get(t, key, receiver); }
    #|});
    #|var child;
    #|with (scope) { child = function() { var local = 4; return local; }; }
    #|events = [];
    #|child() + ":" + events.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "4:")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 candidate child stores through a Proxy-backed with binding" {
  let source =
    #|var events = [];
    #|var target = { captured: 1 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push(key === "captured" ? "has" : "other"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push(key === Symbol.unscopables ? "unscopables" : "get"); return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { events.push("set"); return Reflect.set(t, key, value, receiver); }
    #|});
    #|var child;
    #|with (scope) { child = function(value) { captured = value; return captured; }; }
    #|events = [];
    #|child(9) + ":" + target.captured + ":" + events.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(
    value.to_string(),
    "9:9:has,unscopables,has,set,has,unscopables,has,get",
  )
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 binding seam survives a native callback activation" {
  let source =
    #|var events = [];
    #|var target = { captured: 7 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push("has"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push(key === Symbol.unscopables ? "unscopables" : "get"); return Reflect.get(t, key, receiver); }
    #|});
    #|var callback;
    #|with (scope) { callback = function(value) { this.seen = captured + value; }; }
    #|events = [];
    #|[1].forEach(callback, target);
    #|String(target.seen) + ":" + events.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "8:has,unscopables,has,get")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 candidate child resolves typeof through a Proxy-backed with binding" {
  let source =
    #|var events = [];
    #|var target = { captured: 7 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push(key === "captured" ? "has" : "other"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push(key === Symbol.unscopables ? "unscopables" : "get"); return Reflect.get(t, key, receiver); }
    #|});
    #|var child;
    #|with (scope) { child = function() { return typeof captured; }; }
    #|events = [];
    #|child() + ":" + events.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "number:has,unscopables,has,get")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 candidate with unscopables preserves fallback ordering" {
  let source =
    #|var events = [];
    #|var captured = 3;
    #|var target = { captured: 7 };
    #|target[Symbol.unscopables] = { captured: true };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push(key === "captured" ? "has" : "other"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push(key === Symbol.unscopables ? "unscopables" : "get"); return Reflect.get(t, key, receiver); }
    #|});
    #|var child;
    #|with (scope) { child = function() { return captured; }; }
    #|events = [];
    #|child() + ":" + events.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "3:has,unscopables")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 default and candidate with binding paths stay equivalent" {
  let source =
    #|var events = [];
    #|var phase = 0;
    #|var target = { captured: 7 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (phase === 1 && key === "captured") events.push("has"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (phase === 1 && key === Symbol.unscopables) events.push("unscopables"); if (phase === 1 && key === "captured") events.push("get"); return Reflect.get(t, key, receiver); }
    #|});
    #|var child;
    #|with (scope) { child = function() { return captured; }; }
    #|events = [];
    #|phase = 1;
    #|child() + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "7:has,unscopables,has,get")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 candidate with binding abrupt completion cleans for reuse" {
  let source =
    #|var attempts = 0;
    #|var target = { get captured() { attempts = attempts + 1; if (attempts === 1) throw new Error("boom"); return 8; } };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { return Reflect.get(t, key, receiver); }
    #|});
    #|var child;
    #|with (scope) { child = function() { return captured; }; }
    #|var first = "none";
    #|try { child(); } catch (error) { first = error.name; }
    #|first + ":" + child() + ":" + attempts;
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "Error:8:2")
  assert_true(evidence.val.summary.abrupt_completions > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 binding guest entry preserves queue state" {
  let source =
    #|var phase = 0;
    #|var queued = 0;
    #|var target = { captured: 7 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) {
    #|    if (phase === 1 && key === "captured") queueMicrotask(function() { queued = queued + 1; });
    #|    return Reflect.get(t, key, receiver);
    #|  }
    #|});
    #|var child;
    #|with (scope) { child = function() { return captured; }; }
    #|phase = 1;
    #|child();
  let (interp, _) = new_compiler_test_interpreter()
  let (value, evidence) = issue918_candidate_run_on_interpreter_for_wb(
    interp, source,
  )
  assert_eq(value.to_string(), "7")
  assert_eq(interp.agent.job_queue.length(), 1)
  interp.drain_jobs()
  assert_eq(interp.global.get("queued").to_string(), "1")
  assert_eq(interp.agent.job_queue.length(), 0)
  assert_true(evidence.val.summary.fallback_violations == 0)
  assert_true(evidence.val.summary.replay_violations == 0)
  assert_true(evidence.val.summary.active_activations == 0)
}

///|
test "issue 918 candidate with binding traps terminate exactly once" {
  let source =
    #|var mode = 0;
    #|var events = [];
    #|var target = { captured: 1 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push("h"); if (mode === 1) throw new Error("has"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push(key === Symbol.unscopables ? "u" : "g"); if (mode === 2 && key === Symbol.unscopables) throw new Error("get"); return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { events.push("s"); if (mode === 3) throw new Error("set"); return Reflect.set(t, key, value, receiver); }
    #|});
    #|var read;
    #|var store;
    #|with (scope) { read = function() { return captured; }; store = function(value) { captured = value; return value; }; }
    #|events = [];
    #|var errors = [];
    #|mode = 1; try { read(); } catch (error) { errors.push(error.name); }
    #|mode = 2; try { read(); } catch (error) { errors.push(error.name); }
    #|mode = 3; try { store(9); } catch (error) { errors.push(error.name); }
    #|errors.join(",") + ":" + events.join("");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "Error,Error,Error:hhuhuhs")
  assert_true(evidence.val.summary.abrupt_completions > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 rechecks inherited binding before strict read" {
  let source =
    #|var events = [];
    #|var inherited = { captured: 7 };
    #|var target = Object.create(inherited);
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete inherited.captured; return undefined; }
    #|});
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "captured") events.push("h"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) events.push("u"); if (key === "captured") events.push("g"); return Reflect.get(t, key, receiver); }
    #|});
    #|var read;
    #|with (scope) { read = function() { "use strict"; return captured; }; }
    #|events = [];
    #|var errorName = "";
    #|try { read(); } catch (error) { errorName = error.name; }
    #|errorName + ":" + events.join(",") + ":" + String(target.captured);
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "ReferenceError:h,u,u,h:undefined")
  assert_true(evidence.val.summary.fallback_violations == 0)
  assert_true(evidence.val.summary.replay_violations == 0)
  assert_true(evidence.val.summary.active_activations == 0)
}

///|
test "issue 918 rechecks inherited binding before strict write" {
  let source =
    #|var events = [];
    #|var inherited = { captured: 1 };
    #|var target = Object.create(inherited);
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete inherited.captured; return undefined; }
    #|});
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "captured") events.push("h"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) events.push("u"); return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { if (key === "captured") events.push("s"); return Reflect.set(t, key, value, receiver); }
    #|});
    #|var write;
    #|with (scope) { write = function(value) { "use strict"; captured = value; return "done"; }; }
    #|events = [];
    #|var errorName = "";
    #|try { write(9); } catch (error) { errorName = error.name; }
    #|errorName + ":" + events.join(",") + ":" + String(target.captured);
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "ReferenceError:h,u,u,h:undefined")
  assert_true(evidence.val.summary.fallback_violations == 0)
  assert_true(evidence.val.summary.replay_violations == 0)
  assert_true(evidence.val.summary.active_activations == 0)
}

///|
test "issue 918 strict read does not restart after selected binding disappears" {
  let source =
    #|var captured = 3;
    #|var events = [];
    #|var inherited = { captured: 7 };
    #|var target = Object.create(inherited);
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete inherited.captured; return undefined; }
    #|});
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "captured") events.push("h"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) events.push("u"); if (key === "captured") events.push("g"); return Reflect.get(t, key, receiver); }
    #|});
    #|var read;
    #|with (scope) { read = function() { "use strict"; return captured; }; }
    #|events = [];
    #|var result = "";
    #|try { result = String(read()); } catch (error) { result = error.name; }
    #|result + ":" + String(captured) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "ReferenceError:3:h,u,u,h")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 strict write does not restart after selected binding disappears" {
  let source =
    #|var captured = 3;
    #|var events = [];
    #|var inherited = { captured: 7 };
    #|var target = Object.create(inherited);
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete inherited.captured; return undefined; }
    #|});
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "captured") events.push("h"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) events.push("u"); return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { if (key === "captured") events.push("s"); return Reflect.set(t, key, value, receiver); }
    #|});
    #|var write;
    #|with (scope) { write = function(value) { "use strict"; captured = value; }; }
    #|events = [];
    #|var result = "";
    #|try { write(9); } catch (error) { result = error.name; }
    #|result + ":" + String(captured) + ":" + String(target.captured) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "ReferenceError:3:undefined:h,u,u,h")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 non-strict read stays on selected binding after deletion" {
  let source =
    #|var captured = 3;
    #|var events = [];
    #|var inherited = { captured: 7 };
    #|var target = Object.create(inherited);
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete inherited.captured; return undefined; }
    #|});
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "captured") events.push("h"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) events.push("u"); if (key === "captured") events.push("g"); return Reflect.get(t, key, receiver); }
    #|});
    #|var read;
    #|with (scope) { read = function() { return captured; }; }
    #|events = [];
    #|String(read()) + ":" + String(captured) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "undefined:3:h,u,u,h")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 non-strict write sets selected object after deletion" {
  let source =
    #|var captured = 3;
    #|var events = [];
    #|var inherited = { captured: 7 };
    #|var target = Object.create(inherited);
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete inherited.captured; return undefined; }
    #|});
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "captured") events.push("h"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) events.push("u"); return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { if (key === "captured") events.push("s"); return Reflect.set(t, key, value, receiver); }
    #|});
    #|var write;
    #|with (scope) { write = function(value) { captured = value; }; }
    #|events = [];
    #|write(9);
    #|String(captured) + ":" + String(target.captured) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "3:9:h,u,u,h,s")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 strict write accepts an inherited binding after own deletion" {
  let source =
    #|var captured = 3;
    #|var events = [];
    #|var inherited = { captured: 7 };
    #|var target = Object.create(inherited);
    #|target.captured = 1;
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete target.captured; return undefined; }
    #|});
    #|var scope = target;
    #|var write;
    #|with (scope) { write = function(value) { "use strict"; captured = value; }; }
    #|events = [];
    #|var errorName = "";
    #|try { write(9); } catch (error) { errorName = error.name; }
    #|errorName + ":" + String(captured) + ":" + String(target.captured) + ":" + String(inherited.captured) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), ":3:9:7:u")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 strict typeof does not restart after selected binding disappears" {
  let source =
    #|var captured = 3;
    #|var events = [];
    #|var target = { captured: 1 };
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete target.captured; return undefined; }
    #|});
    #|var scope = target;
    #|var read;
    #|with (scope) { read = function() { "use strict"; return typeof captured; }; }
    #|events = [];
    #|var result = "";
    #|try { result = read(); } catch (error) { result = error.name; }
    #|result + ":" + String(captured) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "ReferenceError:3:u")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 sloppy typeof stays undefined after selected binding disappears" {
  let source =
    #|var captured = 3;
    #|var events = [];
    #|var target = { captured: 1 };
    #|Object.defineProperty(target, Symbol.unscopables, {
    #|  get: function() { events.push("u"); delete target.captured; return undefined; }
    #|});
    #|var scope = target;
    #|var read;
    #|with (scope) { read = function() { return typeof captured; }; }
    #|events = [];
    #|var result = "";
    #|try { result = read(); } catch (error) { result = error.name; }
    #|result + ":" + String(captured) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), "undefined:3:u")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 strict with binding shadows immutable undefined" {
  let source =
    #|var events = [];
    #|var target = { undefined: 1 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "undefined") events.push("h"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) events.push("u"); return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { if (key === "undefined") events.push("s"); return Reflect.set(t, key, value, receiver); }
    #|});
    #|var write;
    #|with (scope) { write = function(value) { "use strict"; undefined = value; }; }
    #|events = [];
    #|var errorName = "";
    #|try { write(9); } catch (error) { errorName = error.name; }
    #|errorName + ":" + String(target.undefined) + ":" + (typeof undefined) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(candidate_value.to_string(), ":9:undefined:h,u,h,s")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 918 sloppy with binding shadows immutable globals" {
  let source =
    #|var events = [];
    #|var target = { undefined: 1, NaN: 2, Infinity: 3 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "undefined" || key === "NaN" || key === "Infinity") events.push("h"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) events.push("u"); return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { if (key === "undefined" || key === "NaN" || key === "Infinity") events.push("s"); return Reflect.set(t, key, value, receiver); }
    #|});
    #|var write;
    #|with (scope) { write = function() { undefined = 9; NaN = 8; Infinity = 7; }; }
    #|events = [];
    #|var errorName = "";
    #|try { write(); } catch (error) { errorName = error.name; }
    #|errorName + ":" + String(target.undefined) + ":" + String(target.NaN) + ":" + String(target.Infinity) + ":" + (typeof undefined) + ":" + String(NaN) + ":" + String(Infinity) + ":" + events.join(",");
  let default_value = issue918_default_run_for_wb(source)
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), candidate_value.to_string())
  assert_eq(
    candidate_value.to_string(),
    ":9:8:7:undefined:NaN:Infinity:h,u,h,s,h,u,h,s,h,u,h,s",
  )
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
// Issue #931 UpdateName route and default/candidate semantic parity coverage.

///|
fn issue931_assert_form_route_for_wb(
  source : String,
  expected : String,
) -> Unit raise Error {
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), expected)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.bytecode_starts, 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 candidate admits typed UpdateName" {
  let (value, evidence) = candidate_run_with_evidence_for_wb(
    "var value = 1; value++; value;",
  )
  assert_eq(value.to_string(), "2")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 admits each opcode-specific UpdateName form" {
  issue931_assert_form_route_for_wb("var value = 1; ++value; value;", "2")
  issue931_assert_form_route_for_wb("var value = 1; value++; value;", "2")
  issue931_assert_form_route_for_wb("var value = 1; --value; value;", "0")
  issue931_assert_form_route_for_wb("var value = 1; value--; value;", "0")
}

///|
test "issue 931 candidate preserves all name update result forms" {
  let source =
    #|var value = 1;
    #|var prefix_increment = ++value;
    #|var postfix_increment = value++;
    #|var prefix_decrement = --value;
    #|var postfix_decrement = value--;
    #|[prefix_increment, postfix_increment, prefix_decrement, postfix_decrement, value].join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "2,2,2,2,1")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 default and candidate agree on name update results" {
  let source =
    #|var value = 1;
    #|var postfix = value++;
    #|var prefix = ++value;
    #|[postfix, prefix, value].join(",");
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "1,3,3")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.bytecode_starts, 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 candidate owns primitive Number-domain conversions" {
  let source =
    #|var numeric_string = "4";
    #|var bool_value = true;
    #|var null_value = null;
    #|var undefined_value;
    #|[numeric_string++, ++bool_value, null_value++, undefined_value++].join(",") + ":" + [numeric_string, bool_value, null_value, undefined_value].join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "4,2,0,NaN:5,2,1,NaN")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 candidate preserves Number-hint hooks and receivers" {
  let source =
    #|var events = [];
    #|var primitive = {};
    #|primitive[Symbol.toPrimitive] = function(hint) { events.push(hint + ":" + (this === primitive)); return "6"; };
    #|var primitive_old = primitive++;
    #|var fallback = { valueOf: function() { events.push("valueOf:" + (this === fallback)); return {}; }, toString: function() { events.push("toString:" + (this === fallback)); return "8"; } };
    #|var fallback_old = fallback++;
    #|var array = [9];
    #|var array_old = array++;
    #|var proxy_target = { valueOf: function() { events.push("proxyValueOf:" + (this === proxy)); return 10; } };
    #|var proxy = new Proxy(proxy_target, { get: function(t, key, receiver) { events.push("get:" + String(key)); return Reflect.get(t, key, receiver); } });
    #|var proxy_old = proxy++;
    #|[primitive_old, fallback_old, array_old, proxy_old].join(",") + ":" + events.join("|");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(
    value.to_string(),
    "6,8,9,10:number:true|valueOf:true|toString:true|get:Symbol(Symbol.toPrimitive)|get:valueOf|proxyValueOf:true",
  )
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 candidate propagates Symbol conversion TypeError" {
  let interp = @interpreter.new_interpreter()
  let source = "var value = Symbol('value'); value++;"
  let result : String = try {
    ignore(
      run_candidate_program_with_evidence(
        interp,
        @parser.parse(source, goal=@token.Script).stmts,
      ),
    )
    "no error"
  } catch {
    @runtime.JsException(value) => value.to_string()
    error => error.to_string()
  }
  assert_true(result.contains("Cannot convert a Symbol value to a number"))
  assert_eq(interp.agent.job_queue.length(), 0)
}

///|
test "issue 931 candidate retains one with Proxy Reference" {
  let source =
    #|var events = [];
    #|var target = { value: 3 };
    #|var outer = { value: 90 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push("has:" + key); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push(key === Symbol.unscopables ? "unscopables" : "get:" + key); return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { events.push("set:" + key + ":" + value); return Reflect.set(t, key, value, receiver); }
    #|});
    #|var update;
    #|with (scope) { update = function() { return value++; }; }
    #|events = [];
    #|var old = update();
    #|old + ":" + target.value + ":" + outer.value + ":" + events.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(
    value.to_string(),
    "3:4:90:has:value,unscopables,has:value,get:value,has:value,set:value:4",
  )
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 default and candidate retain the conversion-selected reference" {
  let source =
    #|var events = [];
    #|var phase = 0;
    #|var outer = { value: 100 };
    #|var target = {};
    #|var changing = { valueOf: function() { phase = 1; events.push("convert"); return 3; } };
    #|target.value = changing;
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { if (key === "value") { events.push("has:" + key + ":" + phase); } return phase === 0 && Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { if (key === Symbol.unscopables) { events.push("unscopables"); } else if (key === "value") { events.push("get:value"); } return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { if (key === "value") { events.push("set:value:" + value); } return Reflect.set(t, key, value, receiver); }
    #|});
    #|var update;
    #|with (scope) { update = function() { return value++; }; }
    #|events = [];
    #|var old = update();
    #|old + ":" + target.value + ":" + outer.value + ":" + events.join(",");
  let default_interp = @interpreter.new_interpreter()
  let default_value = default_interp.run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let candidate_interp = @interpreter.new_interpreter()
  let (candidate_value, evidence) = run_candidate_program_with_evidence(
    candidate_interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  assert_eq(
    default_value.to_string(),
    "3:4:100:has:value:0,unscopables,has:value:0,get:value,convert,has:value:1,set:value:4",
  )
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 default and candidate preserve abrupt PutValue parity" {
  let source =
    #|var events = [];
    #|var target = { value: { valueOf: function() { events.push("convert"); return 3; } } };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { return Reflect.get(t, key, receiver); },
    #|  set: function(t, key, value, receiver) { events.push("set:" + value); throw "write failed"; }
    #|});
    #|var update;
    #|with (scope) { update = function() { return value++; }; }
    #|try { update(); } catch (error) { events.push(error); }
    #|events.join(",") + ":" + (typeof target.value);
  let default_interp = @interpreter.new_interpreter()
  let default_value = default_interp.run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let candidate_interp = @interpreter.new_interpreter()
  let (candidate_value, evidence) = run_candidate_program_with_evidence(
    candidate_interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  assert_eq(default_value.to_string(), "convert,set:4,write failed:object")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 strict name updates reject a disappeared with binding" {
  for form in ["x++", "x--", "++x", "--x"] {
    let prefix =
      #|var count = 0;
      #|var outcome = "none";
      #|var scope = {
      #|  get x() {
      #|    delete this.x;
      #|    return 2;
      #|  }
      #|};
      #|var update;
      #|with (scope) {
      #|  update = function() {
      #|    "use strict";
      #|    count++;
    let suffix =
      #|;
      #|    count++;
      #|  };
      #|}
      #|try { update(); } catch (error) { outcome = error.name; }
      #|count + ":" + outcome + ":" + ("x" in scope);
    let source = prefix + form + suffix
    let default_value = @interpreter.new_interpreter().run(
      @parser.parse(source, goal=@token.Script).stmts,
    )
    let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
    assert_eq(default_value.to_string(), "1:ReferenceError:false")
    assert_eq(candidate_value.to_string(), default_value.to_string())
    assert_true(evidence.val.summary.bytecode_starts > 0)
    assert_eq(evidence.val.summary.fallback_violations, 0)
    assert_eq(evidence.val.summary.replay_violations, 0)
    assert_eq(evidence.val.summary.active_activations, 0)
  }
}

///|
test "issue 931 candidate preserves TDZ const unresolved and immutable rules" {
  let source =
    #|var results = [];
    #|try { { let tdz = tdz++; } } catch (error) { results.push(error.name); }
    #|try { { const fixed = 1; fixed++; } } catch (error) { results.push(error.name); }
    #|try { missing++; } catch (error) { results.push(error.name); }
    #|var sloppy = undefined++;
    #|results.push("sloppy:" + sloppy);
    #|(function() { "use strict"; try { undefined++; } catch (error) { results.push("strict:" + error.name); } })();
    #|results.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(
    value.to_string(),
    "ReferenceError,TypeError,ReferenceError,sloppy:NaN,strict:TypeError",
  )
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 admits managed UpdateLocal" {
  let source = "for (var unused of [0]) {}; function local() { var value = 1; return value++; } local();"
  let prepared = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard prepared.root.children[0].selection is UseBytecode(_) else {
    fail("managed local update did not select bytecode")
  }
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "1")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
}

///|
test "issue 931 leaves excluded UpdateEnvSlot typed" {
  let source =
    #|function outer() { var value = 1; function read() { return value; } value++; return value; }
    #|outer();
  let root = prepare_candidate_program(
      @parser.parse(source, goal=@token.Script).stmts,
    ).root
  let outer = root.children[0]
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "2")
  let mut prepared = 0
  let mut tree_starts = 0
  let mut bytecode_starts = 0
  let mut completed = 0
  for event in evidence.val.events {
    match event {
      CandidateRoutePreparedEvent(item) if bytecode_source_identity_coordinates_equal_for_wb(
          item.source_identity,
          outer.source_identity,
        ) => {
        prepared += 1
        match item.decision {
          UseTreeWalker(CandidateActivationUnsupported(_)) => ()
          UseTreeWalker(CandidateLoweringUnsupported(_)) =>
            fail("captured UpdateEnvSlot used lowering fallback")
          UseBytecode(_) => fail("captured UpdateEnvSlot prepared bytecode")
        }
      }
      CandidateRouteStartedEvent(item) if bytecode_source_identity_coordinates_equal_for_wb(
          item.source_identity,
          outer.source_identity,
        ) =>
        match item.executor {
          CandidateTreeWalkerExecutor => tree_starts += 1
          CandidateBytecodeExecutor => bytecode_starts += 1
        }
      CandidateRouteCompletedEvent(item) if bytecode_source_identity_coordinates_equal_for_wb(
          item.source_identity,
          outer.source_identity,
        ) => {
        completed += 1
        match item.completion {
          CandidateRouteNormal => ()
          CandidateRouteAbrupt =>
            fail("captured UpdateEnvSlot completed abruptly")
        }
      }
      _ => ()
    }
  }
  assert_eq(prepared, 1)
  assert_eq(tree_starts, 1)
  assert_eq(bytecode_starts, 0)
  assert_eq(completed, 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 characterization sees captured update env slot" {
  let source =
    #|function outer() { var value = 1; function read() { return value; } value++; return value; }
    #|outer();
  let bytecode = parse_bytecode_for_wb(source)
  let outer = bytecode.main_for_wb().children[0]
  let mut saw_env_update = false
  for instr in outer.code {
    match instr {
      UpdateEnvSlot(_, _, _) => saw_env_update = true
      UpdateName(_, _, _, _) => fail("captured update lowered to UpdateName")
      _ => ()
    }
  }
  assert_true(saw_env_update)
}

///|
test "issue 931 leaves excluded UpdateComputed typed" {
  assert_candidate_tree_route_evidence_for_wb(
    "var target = { value: 1 }; var key = 'value'; target[key]++; target[key];",
    "2",
  )
}

///|
test "issue 931 canonical property chain graduates with aggregate evidence" {
  let source = @benchmark_workloads.PROPERTY_CHAIN_SRC
  let (value, evidence) = candidate_run_with_summary_for_wb(source)
  assert_eq(value.to_string(), "420000")
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.bytecode_starts, 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
  assert_eq(evidence.val.events.length(), 0)
  assert_eq(evidence.val.lifecycles.length(), 0)
}

///|
test "issue 931 three-iteration chain has exact observable counts" {
  let source =
    #|var events = "";
    #|var limit = { valueOf: function() { events = events + "l"; return 3; } };
    #|var leaf = { valueOf: function() { events = events + "a"; return 42; } };
    #|var level4 = { get e() { events = events + "r"; return leaf; } };
    #|var level3 = { get d() { events = events + "r"; return level4; } };
    #|var level2 = { get c() { events = events + "r"; return level3; } };
    #|var level1 = { get b() { events = events + "r"; return level2; } };
    #|var root = { get a() { events = events + "r"; return level1; } };
    #|var sum = 0;
    #|for (var i = 0; i < limit; i++) { sum = sum + root.a.b.c.d.e; }
    #|sum + ":" + i + ":" + events;
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "126:3:lrrrrralrrrrralrrrrral")
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 931 loop-only control remains aggregate and route-clean" {
  let source =
    #|var total = 0;
    #|for (var i = 0; i < 10000; i++) { total = total + 1; }
    #|total;
  let (value, evidence) = candidate_run_with_summary_for_wb(source)
  assert_eq(value.to_string(), "10000")
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.bytecode_starts, 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
  assert_eq(evidence.val.events.length(), 0)
  assert_eq(evidence.val.lifecycles.length(), 0)
}

///|
// Issue #936 RED: computed call preparation must retain the original base as
// the receiver while the managed property lookup completes.
test "issue 936 admits ordinary computed receiver calls" {
  let source =
    #|var receiver = { value: 42, method: function() { return this.value; } };
    #|var key = "method";
    #|receiver[key]();
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "42")
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 936 graduates the unchanged closure factory benchmark" {
  let source =
    #|function makeCounter(start) {
    #|  var count = start;
    #|  return function() {
    #|    count = count + 1;
    #|    return count;
    #|  };
    #|}
    #|var counters = [];
    #|for (var i = 0; i < 1000; i++) {
    #|  counters.push(makeCounter(i));
    #|}
    #|var total = 0;
    #|for (var i = 0; i < 1000; i++) {
    #|  total = total + counters[i]();
    #|}
    #|total;
  let (value, evidence) = candidate_run_with_summary_for_wb(source)
  assert_eq(value.to_string(), "500500")
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 936 keeps independently captured counter cells" {
  let source =
    #|function makeCounter(start) {
    #|  var count = start;
    #|  return function() {
    #|    count = count + 1;
    #|    return count;
    #|  };
    #|}
    #|var first = makeCounter(0);
    #|var second = makeCounter(1);
    #|var third = makeCounter(10);
    #|first() + ":" + second() + ":" + third();
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "1:2:11")
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 936 keeps an old counter closure callable after later eval" {
  let interp = @interpreter.new_interpreter()
  let initial_source =
    #|function makeCounter(start) {
    #|  var count = start;
    #|  return function() {
    #|    count = count + 1;
    #|    return count;
    #|  };
    #|}
    #|var oldCounter = makeCounter(2);
  let (_, initial_evidence) = run_candidate_program_with_evidence(
    interp,
    @parser.parse(initial_source, goal=@token.Script).stmts,
  )
  let initial_start_count = candidate_started_executors_for_wb(initial_evidence).length()
  ignore(
    run_candidate_program_with_evidence(
      interp,
      @parser.parse("var later = 7;", goal=@token.Script).stmts,
    ),
  )
  let (value, call_evidence) = run_candidate_program_with_evidence(
    interp,
    @parser.parse("oldCounter();", goal=@token.Script).stmts,
  )
  assert_eq(value.to_string(), "3")
  assert_eq(call_evidence.val.summary.tree_starts, 0)
  assert_true(call_evidence.val.summary.bytecode_starts > 0)
  assert_eq(call_evidence.val.summary.fallback_violations, 0)
  assert_eq(call_evidence.val.summary.replay_violations, 0)
  assert_eq(call_evidence.val.summary.active_activations, 0)
  let initial_starts = candidate_started_executors_for_wb(initial_evidence)
  assert_eq(initial_starts.length(), initial_start_count + 1)
  match initial_starts[initial_starts.length() - 1] {
    CandidateBytecodeExecutor => ()
    CandidateTreeWalkerExecutor =>
      fail("old counter closure did not start through bytecode")
  }
  assert_eq(initial_evidence.val.summary.tree_starts, 0)
  assert_eq(initial_evidence.val.summary.fallback_violations, 0)
  assert_eq(initial_evidence.val.summary.replay_violations, 0)
  assert_eq(initial_evidence.val.summary.active_activations, 0)
}

///|
test "issue 936 preserves computed call receiver identity" {
  let source =
    #|var functions = [function() { return this === functions; }];
    #|functions[0]();
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "true")
  assert_eq(candidate_started_executors_for_wb(evidence).length(), 2)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 936 preserves key getter argument call ordering" {
  let source =
    #|var log = "";
    #|var receiver = {
    #|  get method() {
    #|    log = log + "g";
    #|    return function(value) {
    #|      log = log + "c" + value;
    #|      return this === receiver;
    #|    };
    #|  }
    #|};
    #|function key() { log = log + "k"; return "method"; }
    #|function argument() { log = log + "a"; return 7; }
    #|receiver[key()](argument()) + ":" + log;
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "true:kgac7")
  assert_eq(value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 936 getter throw skips computed call arguments" {
  let source =
    #|var log = "";
    #|var receiver = { get method() { log = log + "g"; throw new Error("getter"); } };
    #|function argument() { log = log + "a"; return 7; }
    #|receiver["method"](argument());
  let interp = @interpreter.new_interpreter()
  let caught : Error? = try {
    ignore(run_executor_neutral_bytecode(interp, source))
    None
  } catch {
    error => Some(error)
  }
  guard caught is Some(_) else { fail("computed getter must throw") }
  assert_eq(interp.global.get("log").to_string(), "g")
}

///|
test "issue 936 non-callable computed callee evaluates arguments first" {
  let source =
    #|var log = "";
    #|var receiver = { method: 1 };
    #|function argument() { log = log + "a"; return 7; }
    #|receiver["method"](argument());
  let interp = @interpreter.new_interpreter()
  let caught : Error? = try {
    ignore(run_executor_neutral_bytecode(interp, source))
    None
  } catch {
    error => Some(error)
  }
  guard caught is Some(_) else {
    fail("non-callable computed callee must throw")
  }
  assert_eq(interp.global.get("log").to_string(), "a")
}

///|
test "issue 936 argument throw retains one computed get effect" {
  let source =
    #|var log = "";
    #|var receiver = { get method() { log = log + "g"; return function() {}; } };
    #|function argument() { log = log + "a"; throw new Error("argument"); }
    #|receiver["method"](argument());
  let interp = @interpreter.new_interpreter()
  let caught : Error? = try {
    ignore(run_executor_neutral_bytecode(interp, source))
    None
  } catch {
    error => Some(error)
  }
  guard caught is Some(_) else { fail("argument throw must propagate") }
  assert_eq(interp.global.get("log").to_string(), "ga")
}

///|
test "issue 936 converts object Symbol and numeric computed keys once" {
  let source =
    #|var events = "";
    #|var receiver = { method: function() { return this === receiver; } };
    #|var key = {};
    #|Object.defineProperty(key, Symbol.toPrimitive, { value: function(hint) { events = events + hint; return "method"; } });
    #|var symbol = Symbol("method");
    #|Object.defineProperty(receiver, symbol, { value: function() { return this === receiver; } });
    #|var functions = [function() { return this === functions; }];
    #|receiver[key]() + ":" + receiver[symbol]() + ":" + functions[0]() + ":" + events;
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "true:true:true:string")
  assert_eq(value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 936 preserves inherited and Proxy computed call lookup" {
  let inherited =
    #|var log = "";
    #|var proto = { get method() { log = log + "g"; return function() { log = log + "c"; return 7; }; } };
    #|var receiver = Object.create(proto);
    #|receiver["method"]() + ":" + log;
  let inherited_value = run_executor_neutral_bytecode(
    @interpreter.new_interpreter(),
    inherited,
  )
  assert_eq(inherited_value.to_string(), "7:gc")
  let proxied =
    #|var log = "";
    #|var target = { method: function() { log = log + "c"; return 7; } };
    #|var receiver = new Proxy(target, { get: function(t, key, r) { log = log + "p"; return Reflect.get(t, key, r); } });
    #|receiver["method"]() + ":" + log;
  let proxied_value = run_executor_neutral_bytecode(
    @interpreter.new_interpreter(),
    proxied,
  )
  assert_eq(proxied_value.to_string(), "7:pc")
}

///|
test "issue 936 preserves the original base for callable Proxy thisArg" {
  let source =
    #|var base = {};
    #|var target = function() { return 0; };
    #|var callable = new Proxy(target, { apply: function(_target, thisArg, _args) { return thisArg === base; } });
    #|base.method = callable;
    #|base["method"]();
  let value = run_executor_neutral_bytecode(
    @interpreter.new_interpreter(),
    source,
  )
  assert_eq(value.to_string(), "true")
}

///|
test "issue 936 does not replay base key or getter after suspension" {
  let source =
    #|var keyCalls = 0;
    #|var getCalls = 0;
    #|var receiver = {};
    #|var key = { [Symbol.toPrimitive]: function() { keyCalls = keyCalls + 1; receiver.changed = 1; return "method"; } };
    #|Object.defineProperty(receiver, "method", { get: function() { getCalls = getCalls + 1; receiver.changed = 2; return function() { return receiver.changed; }; } });
    #|receiver[key]() + ":" + keyCalls + ":" + getCalls;
  let value = run_executor_neutral_bytecode(
    @interpreter.new_interpreter(),
    source,
  )
  assert_eq(value.to_string(), "2:1:1")
}

///|
test "issue 936 rejects null computed call before key conversion" {
  let source =
    #|var keyCalls = 0;
    #|var key = { [Symbol.toPrimitive]: function() { keyCalls = keyCalls + 1; return "method"; } };
    #|null[key]();
  let interp = @interpreter.new_interpreter()
  let caught : Error? = try {
    ignore(run_executor_neutral_bytecode(interp, source))
    None
  } catch {
    error => Some(error)
  }
  match caught {
    Some(@runtime.JsException(value)) =>
      match value {
        Object(data) => assert_eq(data.class_name, "TypeError")
        _ => fail("null computed call must throw a TypeError object")
      }
    Some(error) => fail("null computed call raised: " + error.to_string())
    None => fail("null computed call must throw TypeError")
  }
  assert_eq(interp.global.get("keyCalls").to_string(), "0")
}

///|
test "issue 936 rejects undefined computed call before key conversion" {
  let source =
    #|var keyCalls = 0;
    #|var key = { [Symbol.toPrimitive]: function() { keyCalls = keyCalls + 1; return "method"; } };
    #|undefined[key]();
  let interp = @interpreter.new_interpreter()
  let caught : Error? = try {
    ignore(run_executor_neutral_bytecode(interp, source))
    None
  } catch {
    error => Some(error)
  }
  match caught {
    Some(@runtime.JsException(value)) =>
      match value {
        Object(data) => assert_eq(data.class_name, "TypeError")
        _ => fail("undefined computed call must throw a TypeError object")
      }
    Some(error) => fail("undefined computed call raised: " + error.to_string())
    None => fail("undefined computed call must throw TypeError")
  }
  assert_eq(interp.global.get("keyCalls").to_string(), "0")
}

///|
test "issue 936 boxes primitive computed-call bases but preserves receiver" {
  let source =
    #|var key = "issue936Receiver";
    #|Number.prototype.issue936Receiver = function() { "use strict"; return typeof this + ":" + this.valueOf(); };
    #|(1)[key]();
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "number:1")
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 936 propagates revoked Proxy computed call errors" {
  let source =
    #|var target = { method: function() { return 7; } };
    #|var revocable = Proxy.revocable(target, {});
    #|var receiver = revocable.proxy;
    #|revocable.revoke();
    #|receiver["method"]();
  let interp = @interpreter.new_interpreter()
  let caught : Error? = try {
    ignore(run_executor_neutral_bytecode(interp, source))
    None
  } catch {
    error => Some(error)
  }
  guard caught is Some(_) else { fail("revoked computed call must throw") }
}

///|
test "issue 936 admits fixed spread optional and tagged computed calls" {
  let fixed =
    #|var receiver = { method: function(value) { return value; } };
    #|receiver["method"](3);
  let spread =
    #|var receiver = { method: function(left, right) { return left + right; } };
    #|receiver["method"](...[2, 4]);
  let optional_chain =
    #|var receiver = { method: function() { return "chain"; } };
    #|receiver?.["method"]();
  let optional_callee =
    #|var receiver = { method: function() { return "callee"; } };
    #|receiver["method"]?.();
  let tagged =
    #|var receiver = { tag: function(strings, value) { return value; } };
    #|receiver["tag"]`a${2}b`;
  let mut index = 0
  for
    pair in [
      (fixed, "3"),
      (spread, "6"),
      (optional_chain, "chain"),
      (optional_callee, "callee"),
      (tagged, "2"),
    ] {
    let source = pair.0
    let expected = pair.1
    let (value, evidence) = candidate_run_with_evidence_for_wb(source)
    assert_eq(value.to_string(), expected)
    if evidence.val.summary.tree_starts != 0 {
      fail(
        "computed consumer form selected Tree-walker at index " +
        index.to_string(),
      )
    }
    assert_eq(evidence.val.summary.fallback_violations, 0)
    assert_eq(evidence.val.summary.replay_violations, 0)
    assert_eq(evidence.val.summary.active_activations, 0)
    index += 1
  }
}

///|
test "issue 936 admits computed reads without admitting computed updates" {
  let read = prepare_candidate_program(
    @parser.parse(
      "var receiver = { method: 1 }; var key = 'method'; receiver[key];",
      goal=@token.Script,
    ).stmts,
  )
  guard read.root.selection is UseBytecode(_) else {
    fail("managed computed Get did not select bytecode")
  }
  let update = prepare_candidate_program(
    @parser.parse(
      "var receiver = { method: 1 }; var key = 'method'; receiver[key]++;",
      goal=@token.Script,
    ).stmts,
  )
  guard update.root.selection is UseTreeWalker(_) else {
    fail("computed Update was admitted with computed-call preparation")
  }
}
