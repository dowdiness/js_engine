// Candidate-route coercing-addition benchmark. The timed region only repeats a
// stable Realm call; source generation, parsing, candidate preparation, and
// the correctness check all happen before b.bench starts.

///|
const COERCING_ADD_UNROLL_COUNT : Int32 = 10000

///|
fn coercing_add_unrolled_body() -> String {
  Array::makei(COERCING_ADD_UNROLL_COUNT, _ => "  value = left + right;\n").join(
    "",
  )
}

///|
fn coercing_add_source(
  name : String,
  initial : String,
  call : String,
) -> String {
  "function " +
  name +
  "(left, right) {\n" +
  "  var value = " +
  initial +
  ";\n" +
  coercing_add_unrolled_body() +
  "  return value;\n}\n" +
  name +
  call +
  ";\n"
}

///|
fn coercing_add_call(
  func : @js_engine.Value,
  args : Array[&@js_engine.IntoValue],
) -> Json {
  func.call(args).to_json() catch {
    error =>
      abort("candidate coercing-addition call failed: " + error.to_string())
  }
}

///|
test "candidate-engine/coercing-addition/primitive-number" (b : @bench.T) {
  let name = "coercingNumberAdd"
  let source = coercing_add_source(name, "0", "(1, 2)")
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(source))
  let func = realm[name]
  json_inspect(coercing_add_call(func, [1, 2]), content=3)
  b.bench(
    name="number+number",
    fn() { b.keep(coercing_add_call(func, [1, 2])) },
    count=5,
  )
}

///|
test "candidate-engine/coercing-addition/primitive-string" (b : @bench.T) {
  let name = "coercingStringAdd"
  let source = coercing_add_source(name, "\"\"", "(\"x\", \"y\")")
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(source))
  let func = realm[name]
  json_inspect(coercing_add_call(func, ["x", "y"]), content="xy")
  b.bench(
    name="string+string",
    fn() { b.keep(coercing_add_call(func, ["x", "y"])) },
    count=5,
  )
}
