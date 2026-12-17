///|
fn default_array_includes_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Array.includes execution policy")
  }
}

///|
fn expect_default_array_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Json,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=expected)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default Array.includes observes sparse traversal budget" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.includes(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "missing",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.includes to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  let fresh = TestHost::new()
  fresh.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.includes(1); }",
  )
  json_inspect(fresh.call_json("missing", []), content=false)
}

///|
test "default Array.includes preserves SameValueZero and fromIndex semantics" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var fromIndexObject = { valueOf() { return 1; } };
      #|function boundaries() {
      #|  return [
      #|    [1, 2, 3].includes(2),
      #|    [NaN].includes(NaN),
      #|    [0].includes(-0),
      #|    Array(1).includes(undefined),
      #|    [1, 2, 3].includes(1, 3),
      #|    [1, 2, 3].includes(1, -3),
      #|    [1, 2, 3].includes(1, undefined),
      #|    [1, 2, 3].includes(2, fromIndexObject),
      #|    [1, 2, 3].includes(1, Infinity),
      #|    [1, 2, 3].includes(1, -Infinity)
      #|  ];
      #|}
    ),
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "boundaries",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, true, true, true, false, true, true, true, false, true],
  )
}

///|
test "default Array.includes snapshots length and observes indexed effects" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var later = { length: 2, 0: 0, 1: 0 };
      #|Object.defineProperty(later, "0", {
      #|  get() { later[1] = 1; later.length = 0; return 0; }
      #|});
      #|function mutation() { return [Array.prototype.includes.call(later, 1), later.length]; }
      #|var thrownEvents = "";
      #|var thrown = [0, 0];
      #|Object.defineProperty(thrown, "0", {
      #|  get() { thrownEvents += "a"; throw "boom"; }
      #|});
      #|Object.defineProperty(thrown, "1", {
      #|  get() { thrownEvents += "b"; return 1; }
      #|});
      #|function getterThrow() {
      #|  try { thrown.includes(1); } catch (_) {}
      #|  return thrownEvents;
      #|}
      #|var lengthReads = 0;
      #|var arrayLike = { 0: 1 };
      #|Object.defineProperty(arrayLike, "length", {
      #|  get() { lengthReads += 1; return 1; }
      #|});
      #|function lengthOnce() { return [Array.prototype.includes.call(arrayLike, 1), lengthReads]; }
      #|function fromIndexThrow() {
      #|  var position = { valueOf() { throw "position"; } };
      #|  try { [1].includes(1, position); } catch (error) { return error; }
      #|  return "missing";
      #|}
    ),
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "mutation",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, 0],
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "getterThrow",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    "a",
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "fromIndexThrow",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    "position",
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "lengthOnce",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, 1],
  )
}
