///|
test "Realm preserves named closures and Promise callbacks across eval turns" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let function_source =
    #|function self() {
    #|  Promise.resolve().then(function() { result = self === first; });
    #|  return function() { return self; };
    #|}
  ignore(
    realm.eval(
      "var result = false; var first = " +
      function_source +
      "; var read = first();",
    ),
  )
  let later =
    #|var unrelated = function self() { return 99; };
    #|function check(expectedSource) {
    #|  return {
    #|    escapedClosure: read() === first,
    #|    promiseCallback: result,
    #|    otherFunction: unrelated(),
    #|    originalSource: first.toString() === expectedSource
    #|  };
    #|}
  ignore(realm.eval(later))
  let _ = agent.drain_jobs()
  json_inspect(realm["check"].call([function_source]).to_json(), content={
    "escapedClosure": true,
    "promiseCallback": true,
    "otherFunction": 99,
    "originalSource": true,
  })
}
