///|
const LATEX_POLYFILLS_PRELUDE = "var XML_ENTITIES, HTML_ENTITIES, __set__, __DOMHandler, entities;"

///|
const LATEX_POLYFILLS_EPILOGUE = "entities = { XML_ENTITIES: XML_ENTITIES, HTML_ENTITIES: HTML_ENTITIES };"

///|
const LATEX_BUNDLE_PRELUDE = "var MathJax = { version: '3.2.2', _: {}, config: {} }; globalThis.MathJax = MathJax;"

///|
const LATEX_READINESS_HARNESS =
  #|function __diagoReadinessRender(source) {
  #|  const svg = adaptor.innerHTML(html.convert(source, { em: 16, ex: 8 }));
  #|  function pixels(name) {
  #|    const marker = name + '="';
  #|    const start = svg.indexOf(marker);
  #|    if (start < 0) return null;
  #|    const valueStart = start + marker.length;
  #|    const valueEnd = svg.indexOf('ex"', valueStart);
  #|    if (valueEnd < 0) return null;
  #|    return Math.ceil(Number(svg.slice(valueStart, valueEnd)) * 8);
  #|  }
  #|  return {
  #|    has_math: svg.includes('data-mml-node="math"'),
  #|    width: pixels("width"),
  #|    height: pixels("height"),
  #|  };
  #|}
  #|function __diagoReadinessComplex(source) {
  #|  const result = __diagoReadinessRender(source);
  #|  return {
  #|    has_math: result.has_math,
  #|    positive_finite_dimensions:
  #|      Number.isFinite(result.width) && result.width > 0 &&
  #|      Number.isFinite(result.height) && result.height > 0,
  #|  };
  #|}

///|
priv struct DiagoRuntime {
  realm : @js_engine.Realm
  timers : @web_apis.Timers
}

///|
fn new_diago_runtime() -> DiagoRuntime raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let (_, timers) = @web_apis.install_all(realm)
  { realm, timers, }
}

///|
fn run_diago_source(
  rt : DiagoRuntime,
  source : String,
) -> Unit raise @js_engine.EngineError {
  ignore(rt.realm.eval(source))
  ignore(rt.realm.agent().drain_jobs())
  rt.timers.run_all()
}

///|
fn load_mathjax() -> DiagoRuntime raise @js_engine.EngineError {
  let rt = new_diago_runtime()
  run_diago_source(rt, LATEX_POLYFILLS_PRELUDE)
  run_diago_source(rt, @diago.latex_polyfills_source)
  run_diago_source(rt, LATEX_POLYFILLS_EPILOGUE)
  run_diago_source(rt, LATEX_BUNDLE_PRELUDE)
  run_diago_source(rt, @diago.latex_mathjax_source)
  run_diago_source(rt, @diago.latex_setup_source)
  run_diago_source(rt, LATEX_READINESS_HARNESS)
  rt
}

///|
fn render_mathjax(
  rt : DiagoRuntime,
  source : String,
) -> Json raise @js_engine.EngineError {
  let result = rt.realm["__diagoReadinessRender"].call([source]).to_json()
  ignore(rt.realm.agent().drain_jobs())
  rt.timers.run_all()
  result
}

///|
fn render_complex_mathjax(
  rt : DiagoRuntime,
  source : String,
) -> Json raise @js_engine.EngineError {
  let result = rt.realm["__diagoReadinessComplex"].call([source]).to_json()
  ignore(rt.realm.agent().drain_jobs())
  rt.timers.run_all()
  result
}

///|
test "diago readiness: MathJax renders and measures x^2" {
  let rt = load_mathjax()
  json_inspect(render_mathjax(rt, "x^2"), content={
    "has_math": true,
    "width": 19,
    "height": 17,
  })
}

///|
fn expect_complex_mathjax(source : String) -> Unit raise Error {
  let rt = load_mathjax()
  json_inspect(render_complex_mathjax(rt, source), content={
    "has_math": true,
    "positive_finite_dimensions": true,
  })
}

///|
test "diago readiness: MathJax renders former CD formula" {
  expect_complex_mathjax(
    (
      #|\begin{CD} B @>{\text{very long label}}>> C S^{{\mathcal{W}}_\Lambda}\otimes T @>j>> T\\ @VVV V \end{CD}
    ),
  )
}

///|
test "diago readiness: MathJax renders a minimal amscd arrow" {
  expect_complex_mathjax(
    (
      #|\begin{CD} @>>> \end{CD}
    ),
  )
}

///|
test "diago readiness: MathJax renders former bra-ket formula" {
  expect_complex_mathjax(
    (
      #|\bra{a}\ket{b}
    ),
  )
}

///|
test "diago readiness: MathJax renders former cancel formula" {
  expect_complex_mathjax(
    (
      #|\cancel{Culture + 5}
    ),
  )
}
