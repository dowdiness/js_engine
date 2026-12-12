///|
/// Internal test helpers for root blackbox tests.
fn test_run_output(source : String) -> (Array[String], String) raise Error {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let output : Array[String] = []
  let console_obj = realm.create_object()
  console_obj["log"] = realm.create_function(name="log", fn(ctx, args) raise {
    let parts = args.map(v => v.to_display_string())
    output.push(parts.join(" "))
    ctx.realm().undefined()
  })
  realm["console"] = console_obj
  let result = realm.eval(source)
  ignore(agent.drain_jobs())
  (output, result.to_display_string())
}

///|
priv struct MapModuleHooks {
  modules : Map[String, String]
}

///|
impl @js_engine.HostHooks for MapModuleHooks with fn load_imported_module(
  self,
  _referrer,
  specifier,
) raise {
  match self.modules.get(specifier) {
    Some(source) => @js_engine.ModuleSource::ModuleSource(specifier~, source~)
    None => fail("module not found: " + specifier)
  }
}

///|
fn test_run_module(source : String) -> @js_engine.Value raise Error {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let mod = realm.parse_module(source, specifier="./main.js")
  ignore(realm.evaluate_module(mod))
  ignore(agent.drain_jobs())
  realm.module_namespace(mod)
}

///|
fn test_run_modules(
  entries : Array[(String, String)],
) -> @js_engine.Value raise Error {
  let map : Map[String, String] = Map([])
  for entry in entries {
    map[entry.0] = entry.1
  }
  let hooks : MapModuleHooks = { modules: map, }
  let agent = @js_engine.Agent(hooks~)
  let realm = agent.create_realm()
  let last = entries[entries.length() - 1]
  let mod = realm.parse_module(last.1, specifier=last.0)
  ignore(realm.evaluate_module(mod))
  ignore(agent.drain_jobs())
  realm.module_namespace(mod)
}

///|
#callsite(autofill(loc))
fn expect_string(
  actual : String,
  expected : String,
  label : String,
  loc~ : SourceLoc,
) -> Unit raise Error {
  if actual != expected {
    fail(label + ": expected " + expected + ", got " + actual, loc~)
  }
}
