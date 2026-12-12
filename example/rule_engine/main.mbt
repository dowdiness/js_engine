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
priv struct AccessRequest {
  role : String
  action : String
}

///|
impl @js_engine.IntoValue for AccessRequest with fn into_value(self, realm) raise {
  @js_engine.IntoValue::into_value(ToJson::to_json(self), realm)
}

///|
#derive(ToJson)
priv struct AccessDecision {
  allowed : Bool
  evaluationCount : Int32
}

///|
impl @js_engine.FromValue for AccessDecision with fn from_value(value) raise {
  let allowed = value["allowed"].as_bool()
  let evaluation_count = value["evaluationCount"].as_int()
  { allowed, evaluationCount: evaluation_count, }
}

///|
fn load_rule_realm() -> @js_engine.Realm raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(RULE_SOURCE))
  realm
}

///|
fn evaluate_demo() -> Array[AccessDecision] raise @js_engine.EngineError {
  let realm = load_rule_realm()
  let isolated = load_rule_realm()
  let allow = realm["allow"]
  let isolated_allow = isolated["allow"]
  [
    allow.call_as([AccessRequest::{ role: "member", action: "read", }]),
    allow.call_as([AccessRequest::{ role: "member", action: "delete", }]),
    allow.call_as([AccessRequest::{ role: "admin", action: "delete", }]),
    isolated_allow.call_as([AccessRequest::{ role: "member", action: "read", }]),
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
