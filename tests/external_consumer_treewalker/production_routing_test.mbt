///|
// This fixture imports only the stable facade. Its package-level virtual
// override keeps the Tree-walker available after Bytecode becomes the default.
test "issue 986 explicit Tree-walker override keeps the stable Agent/Realm contract" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval("function answer() { return 42; }"))
  json_inspect(realm["answer"].call([]).to_json(), content=42)
  json_inspect(realm["answer"].call([]).to_json(), content=42)
}
