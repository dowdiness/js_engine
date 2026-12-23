///|
fn assert_location(
  loc : @js_engine.SourceLocation?,
  start~ : (Int32, Int32, Int32),
  end~ : (Int32, Int32, Int32)? = None,
) -> Unit raise {
  guard loc is Some(actual) else { fail("expected Some(SourceLocation)") }
  assert_eq(
    (actual.start.line, actual.start.column, actual.start.offset),
    start,
  )
  match (actual.end, end) {
    (None, None) => ()
    (Some(e), Some(exp)) => assert_eq((e.line, e.column, e.offset), exp)
    _ => fail("SourceLocation.end mismatch")
  }
}

///|
test "Issue #1135: parse errors preserve structured source locations across single-line and multiline inputs" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  // Case 1: existing positive parse case (`let =`)
  let r1 : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("let =", name="case1.js"),
  ) catch {
    e => Err(e)
  }
  guard r1 is Err(ParseFailed(d1)) else { fail("expected ParseFailed") }
  assert_eq(d1.kind, @js_engine.FailureKind::ParseError)
  assert_eq(d1.operation, @js_engine.Operation::ParseScript)
  assert_eq(d1.phase, @js_engine.Phase::Parse)
  assert_eq(d1.integrity, @js_engine.EngineIntegrity::Reusable)
  assert_eq(d1.source_name, Some("case1.js"))
  assert_location(d1.location, start=(1, 5, 4), end=Some((1, 6, 5)))

  // Case 2: multiline parse error (`function go() {\n const x = ;\n}`)
  let src2 = "function go() {\n const x = ;\n}"
  let r2 : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval(src2, name="case2.js"),
  ) catch {
    e => Err(e)
  }
  guard r2 is Err(ParseFailed(d2)) else {
    fail("expected ParseFailed on multiline input")
  }
  assert_eq(d2.kind, @js_engine.FailureKind::ParseError)
  assert_eq(d2.operation, @js_engine.Operation::ParseScript)
  assert_eq(d2.phase, @js_engine.Phase::Parse)
  assert_eq(d2.integrity, @js_engine.EngineIntegrity::Reusable)
  assert_eq(d2.source_name, Some("case2.js"))
  assert_location(d2.location, start=(2, 12, 27), end=Some((2, 13, 28)))
}

///|
test "Issue #1135: uncaught explicit throw preserves original throw site and source identity" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  // Case 3: direct script throw inside function
  let src3 = "function go() {\n throw new Error(\"broken\");\n}\ngo()"
  let r3 : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval(src3, name="case3.js"),
  ) catch {
    e => Err(e)
  }
  guard r3 is Err(Thrown(_, d3)) else { fail("expected Thrown") }
  assert_eq(d3.kind, @js_engine.FailureKind::JavaScriptException)
  assert_eq(d3.operation, @js_engine.Operation::EvaluateScript)
  assert_eq(d3.phase, @js_engine.Phase::Execute)
  assert_eq(d3.integrity, @js_engine.EngineIntegrity::Reusable)
  assert_eq(d3.source_name, Some("case3.js"))
  assert_location(d3.location, start=(2, 2, 17))

  // Multi-script attribution: define in a.js, call from b.js and from MoonBit
  let src_a = "function failInA() {\n  throw new Error(\"from-a\");\n}"
  ignore(realm.eval(src_a, name="a.js"))

  let r_from_b : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("failInA()", name="b.js"),
  ) catch {
    e => Err(e)
  }
  guard r_from_b is Err(Thrown(_, d_b)) else {
    fail("expected Thrown from b.js")
  }
  assert_eq(d_b.source_name, Some("a.js"))
  assert_location(d_b.location, start=(2, 3, 23))

  let fail_fn = realm["failInA"]
  let r_from_host : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    fail_fn.call([]),
  ) catch {
    e => Err(e)
  }
  guard r_from_host is Err(Thrown(_, d_host)) else {
    fail("expected Thrown from host call")
  }
  assert_eq(d_host.operation, @js_engine.Operation::Call)
  assert_eq(d_host.source_name, Some("a.js"))
  assert_location(d_host.location, start=(2, 3, 23))

  // Queued job (drain_jobs) preserves original throw site and source identity
  realm.enqueue_job(fail_fn)
  let r_job : Result[Bool, @js_engine.EngineError] = Ok(agent.drain_jobs()) catch {
    e => Err(e)
  }
  guard r_job is Err(Thrown(_, d_job)) else {
    fail("expected Thrown from drain_jobs")
  }
  assert_eq(d_job.operation, @js_engine.Operation::DrainJobs)
  assert_eq(d_job.phase, @js_engine.Phase::JobDispatch)
  assert_eq(d_job.source_name, Some("a.js"))
  assert_location(d_job.location, start=(2, 3, 23))

  // finally pass-through preserves original site; catch + rethrow updates to rethrow site
  let r_fin : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("try { failInA(); } finally { 1; }", name="fin.js"),
  ) catch {
    e => Err(e)
  }
  guard r_fin is Err(Thrown(_, d_fin)) else {
    fail("expected Thrown through finally")
  }
  assert_eq(d_fin.source_name, Some("a.js"))
  assert_location(d_fin.location, start=(2, 3, 23))

  let r_rethrow : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("try { failInA(); } catch (e) {\n  throw e;\n}", name="c.js"),
  ) catch {
    e => Err(e)
  }
  guard r_rethrow is Err(Thrown(_, d_rethrow)) else {
    fail("expected Thrown from rethrow")
  }
  assert_eq(d_rethrow.source_name, Some("c.js"))
  assert_location(d_rethrow.location, start=(2, 3, 33))
}

///|
test "Issue #1135: non-ASCII, surrogate pairs, and CRLF coordinates match UTF-16 offsets and scalar columns" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  // Surrogate pair '😀' is 2 UTF-16 code units, 1 Unicode scalar column; CRLF is 2 UTF-16 units and 1 line break
  // Line 1: `const s = "😀";\r\n` -> 11 + 2 + 2 + 2 = 17 UTF-16 units
  // Line 2: `const あ = ;` -> `;` is at scalar col 11, UTF-16 offset 17 + 10 = 27
  let parse_src = "const s = \"😀\";\r\nconst あ = ;"
  let r_parse : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval(parse_src, name="unicode-parse.js"),
  ) catch {
    e => Err(e)
  }
  guard r_parse is Err(ParseFailed(d_parse)) else {
    fail("expected ParseFailed for unicode input")
  }
  assert_eq(d_parse.source_name, Some("unicode-parse.js"))
  assert_location(d_parse.location, start=(2, 11, 27), end=Some((2, 12, 28)))

  // Runtime throw after surrogate pair and CRLF
  // Line 1: `const s = "😀";\r\n` -> 17 UTF-16 units
  // Line 2: `const あ = 1; throw "err";` -> `throw` starts at scalar col 14, UTF-16 offset 17 + 13 = 30
  let throw_src = "const s = \"😀\";\r\nconst あ = 1; throw \"err\";"
  let r_throw : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval(throw_src, name="unicode-throw.js"),
  ) catch {
    e => Err(e)
  }
  guard r_throw is Err(Thrown(_, d_throw)) else {
    fail("expected Thrown for unicode input")
  }
  assert_eq(d_throw.source_name, Some("unicode-throw.js"))
  assert_location(d_throw.location, start=(2, 14, 30))
}

///|
test "Issue #1135: implicit runtime errors preserve location and direct host throws have None" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  // Implicit runtime TypeError on line 2
  let r_type : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("let x = null;\nx.foo", name="implicit.js"),
  ) catch {
    e => Err(e)
  }
  guard r_type is Err(Thrown(_, d_type)) else {
    fail("expected Thrown for x.foo")
  }
  assert_eq(d_type.source_name, Some("implicit.js"))
  assert_location(d_type.location, start=(2, 3, 16))

  // Implicit runtime ReferenceError on line 2
  let r_ref : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("const a = 1;\nmissingVar", name="ref.js"),
  ) catch {
    e => Err(e)
  }
  guard r_ref is Err(Thrown(_, d_ref)) else {
    fail("expected Thrown for missingVar")
  }
  assert_eq(d_ref.source_name, Some("ref.js"))
  assert_location(d_ref.location, start=(2, 1, 13))

  // Direct host function call with no JS frame has legitimately absent location
  realm.define_function("hostThrow", fn(ctx, _args) raise {
    ctx.throw_value(@js_engine.IntoValue::into_value("from-host", ctx.realm()))
  })
  let host_fn = realm.eval("hostThrow")
  let r_host : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    host_fn.call([]),
  ) catch {
    e => Err(e)
  }
  guard r_host is Err(Thrown(_, d_host)) else {
    fail("expected Thrown from direct hostThrow call")
  }
  assert_eq(d_host.location, None)
}

///|
test "Issue #1135: lexer errors and point syntax errors preserve start source location" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  // Lexer: unexpected character '@' on line 2, column 3
  let r_lex_char : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("let a = 1;\n  @", name="lex-char.js"),
  ) catch {
    e => Err(e)
  }
  guard r_lex_char is Err(ParseFailed(d_char)) else {
    fail("expected ParseFailed for unexpected character")
  }
  assert_eq(d_char.source_name, Some("lex-char.js"))
  assert_location(d_char.location, start=(2, 3, 13))

  // Lexer: unterminated string literal
  let r_lex_str : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("const s = \"hello", name="lex-str.js"),
  ) catch {
    e => Err(e)
  }
  guard r_lex_str is Err(ParseFailed(d_str)) else {
    fail("expected ParseFailed for unterminated string")
  }
  assert_eq(d_str.source_name, Some("lex-str.js"))
  assert_location(d_str.location, start=(1, 11, 10))

  // Point syntax error: invalid assignment target (`1 = 2`)
  let r_assign : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("1 = 2", name="assign.js"),
  ) catch {
    e => Err(e)
  }
  guard r_assign is Err(ParseFailed(d_assign)) else {
    fail("expected ParseFailed for invalid assignment target")
  }
  assert_eq(d_assign.source_name, Some("assign.js"))
  assert_location(d_assign.location, start=(1, 3, 2))

  // Point early error: duplicate __proto__
  let r_proto : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("({ __proto__: null, __proto__: null })", name="proto.js"),
  ) catch {
    e => Err(e)
  }
  guard r_proto is Err(ParseFailed(d_proto)) else {
    fail("expected ParseFailed for duplicate __proto__")
  }
  assert_eq(d_proto.source_name, Some("proto.js"))
  assert_true(d_proto.location is Some(_))
}
