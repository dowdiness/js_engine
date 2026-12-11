///|
/// Run JavaScript source through the opt-in closure-conversion prototype.
///
/// The normal `run` facade remains the default interpreter path. This entry
/// point parses once, compiles the supported script subset to executable
/// closures, then runs it with the same event-loop drain behavior as `run`.
fn run_compiled(
  source : String,
  annex_b~ : Bool = false,
) -> (Array[String], String) raise Error {
  let interp = @interpreter.new_interpreter(annex_b~)
  let prog = @parser.parse(source, goal=@token.Script)
  let compiled = @compiler.compile_script_to_closure(prog.stmts)
  let result = compiled(interp)
  interp.run_microtasks()
  interp.run_timers()
  (interp.host.output, result.to_string())
}

///|
fn wb_run_outcome(src : String) -> String {
  try {
    let (_, result) = run(src)
    "value:" + result
  } catch {
    EngineError({ kind: JavaScriptException, message, .. }) =>
      "throw:" + message
    err => "error:" + err.to_string()
  }
}

///|
fn wb_run_compiled_outcome(src : String) -> String {
  try {
    let (_, result) = run_compiled(src)
    "value:" + result
  } catch {
    @runtime.JsException(value) => "throw:" + value.to_string()
    err => "error:" + err.to_string()
  }
}

///|
test "run_compiled facade closure factory" {
  let src =
    #|function makeCounter(start) {
    #|  var count = start;
    #|  return function() {
    #|    count = count + 1;
    #|    return count;
    #|  };
    #|}
    #|var counters = [];
    #|for (var i = 0; i < 5; i++) {
    #|  counters.push(makeCounter(i));
    #|}
    #|var total = 0;
    #|for (var i = 0; i < 5; i++) {
    #|  total = total + counters[i]();
    #|}
    #|console.log(total);
    #|total;
  let (output, result) = run_compiled(src)
  json_inspect(output, content=["15"])
  assert_eq(result, "15")
}

///|
test "run_compiled facade constructor calls" {
  let src =
    #|function C(x) { this.x = x; }
    #|var o = new C(41);
    #|console.log(o.x + 1);
    #|o.x + 1;
  let (output, result) = run_compiled(src)
  json_inspect(output, content=["42"])
  assert_eq(result, "42")
}

///|
test "run_compiled facade loop control" {
  let src =
    #|var i = 0;
    #|var total = 0;
    #|while (i < 10) {
    #|  i++;
    #|  if (i % 2 === 0) { continue; }
    #|  if (i > 7) { break; }
    #|  total += i;
    #|}
    #|var once = 0;
    #|do { once = once + 1; } while (false);
    #|console.log(total + once);
    #|total + once;
  let (output, result) = run_compiled(src)
  json_inspect(output, content=["17"])
  assert_eq(result, "17")
}

///|
test "run_compiled facade thrown values match interpreter" {
  let src = "function fail() { throw \"boom\"; } fail();"
  assert_eq(wb_run_compiled_outcome(src), wb_run_outcome(src))
}

///|
test "run_compiled facade reports unsupported syntax clearly" {
  assert_true(
    wb_run_compiled_outcome("var o = { ...{ x: 1 } }; o.x;").contains(
      "closure conversion prototype does not support object literal spread property",
    ),
  )
}

///|
test "run_compiled no-substitution template literal compiles correctly" {
  assert_eq(wb_run_compiled_outcome("`hello`;"), "value:hello")
}

///|
test "facades reject nested invalid loop declarations before eval effects" {
  let source =
    #|var effect = 0;
    #|var caught = false;
    #|Function("try { eval('effect = 1; function never() { for (let i = 0, i = 1; false;) {} }'); } catch (error) { caught = error instanceof SyntaxError; }")();
    #|JSON.stringify([caught, effect]);
  let (_, run_result) = run(source)
  assert_eq(run_result, "[true,0]")
  let (_, compiled_result) = run_compiled(source)
  assert_eq(compiled_result, "[true,0]")
}
