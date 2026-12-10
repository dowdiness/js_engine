///|
// Issue #918 candidate-route coverage for managed name resolution through a
// captured `with` object. The parent is Tree-walker-only; the child is routed
// independently and must suspend through the runtime binding seam.

///|
fn issue918_default_run_for_wb(source : String) -> @runtime.Value raise Error {
  let interp = @interpreter.new_interpreter()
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
  let interp = @interpreter.new_interpreter()
  let (value, evidence) = issue918_candidate_run_on_interpreter_for_wb(
    interp, source,
  )
  assert_eq(value.to_string(), "7")
  assert_eq(interp.host.microtask_queue.length(), 1)
  interp.run_microtasks()
  assert_eq(interp.global.get("queued").to_string(), "1")
  assert_eq(interp.host.microtask_queue.length(), 0)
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
