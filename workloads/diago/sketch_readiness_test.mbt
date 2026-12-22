///|
const SKETCH_READINESS_HARNESS =
  #|function __diagoReadinessRectangle(width, height, strokeWidth) {
  #|  const node = rc.rectangle(0, 0, width, height, {
  #|    fill: "#000",
  #|    stroke: "#000",
  #|    strokeWidth,
  #|    fillWeight: 2,
  #|    hachureGap: 16,
  #|    fillStyle: "solid",
  #|    bowing: 2,
  #|    seed: 1,
  #|  });
  #|  const children = node.children || [];
  #|  return {
  #|    multiple_paths: children.length >= 2,
  #|    all_paths_nonempty: children.every((child) =>
  #|      typeof child.attrs?.d === "string" && child.attrs.d.length > 0
  #|    ),
  #|  };
  #|}

///|
fn load_roughjs() -> DiagoRuntime raise @js_engine.EngineError {
  let rt = new_diago_runtime()
  run_diago_source(rt, @diago.sketch_runtime_source)
  run_diago_source(rt, @diago.sketch_setup_source)
  run_diago_source(rt, SKETCH_READINESS_HARNESS)
  rt
}

///|
test "diago readiness: Rough.js rectangle produces multiple paths" {
  let rt = load_roughjs()
  let result = rt.realm["__diagoReadinessRectangle"]
    .call([100.0, 60.0, 2.0])
    .to_json()
  ignore(rt.realm.agent().drain_jobs())
  rt.timers.run_all()
  json_inspect(result, content={
    "multiple_paths": true,
    "all_paths_nonempty": true,
  })
}
