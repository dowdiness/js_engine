///|
pub fn assert_string_repeat_observes_the_bounded_execution_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval("function repeatLength() { return \"x\".repeat(100000).length; }")
  match
    catch_engine_error(() => {
      engine.call_json("repeatLength", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("expected String.repeat to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
pub fn assert_string_repeat_preserves_coercion_and_error_precedence() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var receiver = { toString() { console.log("s"); return "x"; } };
      #|var count = { valueOf() { console.log("n"); return 100000; } };
      #|function repeatWithCoercion() {
      #|  return String.prototype.repeat.call(receiver, count);
      #|}
    ),
  )
  match
    catch_engine_error(() => {
      engine.call_json("repeatWithCoercion", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("coercing String.repeat unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["s", "n"])
  let fresh = TestHost::new()
  fresh.eval(
    (
      #|function precedence() {
      #|  var result = [];
      #|  try { "x".repeat(-1); } catch (error) { result.push(error instanceof RangeError); }
      #|  try { "x".repeat(Infinity); } catch (error) { result.push(error instanceof RangeError); }
      #|  try { String.prototype.repeat.call(null, 1); } catch (error) { result.push(error instanceof TypeError); }
      #|  var throwingCount = { valueOf() { throw "count"; } };
      #|  try { "x".repeat(throwingCount); } catch (error) { result.push(error === "count"); }
      #|  return result;
      #|}
    ),
  )
  json_inspect(fresh.call_json("precedence", []), content=[
    true, true, true, true,
  ])
}

///|
pub fn assert_string_repeat_preserves_normal_completion() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "function emptyRepeat() { return \"x\".repeat(0); } " +
    "function smallRepeat() { return \"ab\".repeat(3); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("emptyRepeat", [], policy=budget_policy(1000L))
    }) {
    Ok(value) => json_inspect(value, content="")
    Err(diagnostic) => fail(diagnostic.message)
  }
  match
    catch_engine_error(() => {
      engine.call_json("smallRepeat", [], policy=budget_policy(1000L))
    }) {
    Ok(value) => json_inspect(value, content="ababab")
    Err(diagnostic) => fail(diagnostic.message)
  }
}
