///|
const RULE_SOURCE =
  #|let evaluationCount = 0;
  #|function allow(request) {
  #|  evaluationCount += 1;
  #|  const allowed = request.role === "admin" || request.action === "read";
  #|  return { allowed, evaluationCount };
  #|}

///|
#derive(ToJson)
struct AccessRequest {
  role : String
  action : String
}

///|
#derive(ToJson, FromJson)
struct AccessDecision {
  allowed : Bool
  evaluationCount : Int32
}

///|
fn load_rule_engine() -> @js_engine.Engine raise @js_engine.EngineError {
  let engine = @js_engine.Engine()
  engine.eval(RULE_SOURCE)
  engine
}

///|
fn evaluate_demo() -> Array[AccessDecision] raise @js_engine.EngineError {
  let engine = load_rule_engine()
  let isolated = load_rule_engine()
  [
    engine.call("allow", [AccessRequest::{ role: "member", action: "read", }]),
    engine.call("allow", [AccessRequest::{ role: "member", action: "delete", }]),
    engine.call("allow", [AccessRequest::{ role: "admin", action: "delete", }]),
    isolated.call("allow", [AccessRequest::{ role: "member", action: "read", }]),
  ]
}

///|
fn main {
  try {
    for decision in evaluate_demo() {
      println(ToJson::to_json(decision).stringify())
    }
  } catch {
    err => println("rule engine error: " + err.to_string())
  }
}
