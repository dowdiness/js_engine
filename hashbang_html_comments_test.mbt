///|
test "runtime: hashbang at index 0 in script, eval, and module" {
  let (_, res) = @js_engine.run("#!/usr/bin/env node\n1 + 2")
  inspect(res, content="3")
  let (_, eval_res) = @js_engine.run("eval('#!comment\\n40 + 2')")
  inspect(eval_res, content="42")
  let (_, exports) = @js_engine.run_module(
    "#!/usr/bin/env node\nexport const answer = 42;",
  )
  json_inspect(exports.get("answer").map(v => v.to_string()), content=["42"])
  let (_, multi_exports) = @js_engine.run_modules([
    ("./dep.js", "#!/usr/bin/env node\nexport const base = 40;"),
    (
      "./main.js", "#!/usr/bin/env node\nimport { base } from './dep.js';\nexport const total = base + 2;",
    ),
  ])
  json_inspect(multi_exports.get("total").map(v => v.to_string()), content=[
    "42",
  ])
}

///|
test "runtime: non-initial hashbang and Function body hashbang throw SyntaxError" {
  let (_, r1) = @js_engine.run(
    "try { eval(' #!comment\\n1'); 'ok' } catch (e) { e.name }",
  )
  inspect(r1, content="SyntaxError")
  let (_, r2) = @js_engine.run(
    "try { eval('\\uFEFF#!comment\\n1'); 'ok' } catch (e) { e.name }",
  )
  inspect(r2, content="SyntaxError")
  let (_, r3) = @js_engine.run(
    "try { eval('\\n#!comment\\n1'); 'ok' } catch (e) { e.name }",
  )
  inspect(r3, content="SyntaxError")
  let (_, r4) = @js_engine.run(
    "try { new Function('#!comment\\nreturn 1;'); 'ok' } catch (e) { e.name }",
  )
  inspect(r4, content="SyntaxError")
}

///|
test "runtime: Annex B HTML comments in script" {
  let src =
    #|<!-- HTML open comment at start
    #|var a = 5; <!-- trailing HTML open comment
    #|--> HTML close comment at line start
    #|  /* inline */ --> HTML close comment after inline comment
    #|var b = a /*
    #|*/ --> HTML close comment after multi-line comment with newline
    #|b
  let (_, res) = @js_engine.run(src)
  inspect(res, content="5")
  // Template literal expression with --> on its own line
  let (_, tmpl) = @js_engine.run("`${\n--> comment\n7}`")
  inspect(tmpl, content="7")
  // Hashbang followed by HTML close comment
  let (_, combo) = @js_engine.run("#!shebang\n--> comment\n99")
  inspect(combo, content="99")
}

///|
test "runtime: a --> b is decrement + greater-than, not an HTML comment" {
  let (_, r1) = @js_engine.run("var a = 5; var cmp = a --> 0; cmp + ':' + a")
  inspect(r1, content="true:4")
  // Single-line /* */ with NO newline between a and --> keeps --> as operators
  let (_, r2) = @js_engine.run(
    "var a = 5; var cmp = a /* */ --> 0; cmp + ':' + a",
  )
  inspect(r2, content="true:4")
  // Multi-line /* \n */ WITH newline turns --> into an HTML close comment
  let (_, r3) = @js_engine.run("var a = 5; a /*\n*/ --> 0")
  inspect(r3, content="5")
}

///|
test "runtime: HTML comments are rejected in Module goal" {
  for
    src in [
      "<!-- comment\nexport const x = 1;", "--> comment\nexport const x = 1;", "/*\n*/ --> comment\nexport const x = 1;",
    ] {
    let single : Result[_, Error] = Ok(@js_engine.run_module(src)) catch {
      err => Err(err)
    }
    guard single is Err(_) else {
      fail("expected run_module to reject HTML comment: " + src)
    }
    let multi : Result[_, Error] = Ok(
      @js_engine.run_modules([("./main.js", src)]),
    ) catch {
      err => Err(err)
    }
    guard multi is Err(_) else {
      fail("expected run_modules to reject HTML comment: " + src)
    }
  }
}

///|
test "runtime: Function/AsyncFunction/GeneratorFunction reject hashbang and allow HTML comments" {
  let (_, ok) = @js_engine.run("new Function('<!-- comment\\nreturn 42;')()")
  inspect(ok, content="42")
  let (_, af) = @js_engine.run(
    "var AF = Object.getPrototypeOf(async function(){}).constructor; try { new AF('#!comment\\nreturn 1;'); 'ok' } catch (e) { e.name }",
  )
  inspect(af, content="SyntaxError")
  let (_, gf) = @js_engine.run(
    "var GF = Object.getPrototypeOf(function*(){}).constructor; try { new GF('#!comment\\nreturn 1;'); 'ok' } catch (e) { e.name }",
  )
  inspect(gf, content="SyntaxError")
  let (_, agf) = @js_engine.run(
    "var AGF = Object.getPrototypeOf(async function*(){}).constructor; try { new AGF('#!comment\\nreturn 1;'); 'ok' } catch (e) { e.name }",
  )
  inspect(agf, content="SyntaxError")
}

///|
test "issue 235: Function params reject leading --> without preceding LineTerminator" {
  let engine = @js_engine.Engine()
  let _ = engine.eval(
    (
      #|var threw = false;
      #|try { new Function("-->", ""); } catch (e) { threw = e instanceof SyntaxError; }
      #|var f1 = new Function("\n-->", "return 1;");
      #|var f2 = new Function("/*\n*/-->", "return 2;");
      #|var f3 = new Function("", "-->");
      #|if (!threw || f1() !== 1 || f2() !== 2 || f3() !== undefined) {
      #|  throw new Error("unexpected Function HTML close comment result");
      #|}
    ),
  )
}

///|
test "dynamic Function constructors: reject hashbang and wrapper breakout, allow HTML comments" {
  let engine = @js_engine.Engine()
  let _ = engine.eval(
    (
      #|function expectSyntaxError(fn) {
      #|  try {
      #|    fn();
      #|    return "no-error";
      #|  } catch (e) {
      #|    return e instanceof SyntaxError ? "SyntaxError" : e.name;
      #|  }
      #|}
      #|const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
      #|const GeneratorFunction = Object.getPrototypeOf(function* () {}).constructor;
      #|const AsyncGeneratorFunction = Object.getPrototypeOf(
      #|  async function* () {},
      #|).constructor;
      #|const log = [];
      #|
      #|// Function
      #|log.push(expectSyntaxError(() => Function("#!foo\nreturn 1")));
      #|log.push(expectSyntaxError(() => Function("#!foo\na", "return 1")));
      #|log.push(expectSyntaxError(() => Function("a) { return 1; } //", "")));
      #|log.push(expectSyntaxError(() => Function("", "return 1; } function evil() {")));
      #|const f = Function("<!-- c\na", "<!-- c\nreturn a + 1");
      #|log.push(String(f(41)));
      #|log.push(f.toString());
      #|
      #|// AsyncFunction
      #|log.push(expectSyntaxError(() => AsyncFunction("#!foo\nreturn 1")));
      #|log.push(expectSyntaxError(() => AsyncFunction("a) { return 1; } //", "")));
      #|log.push(expectSyntaxError(() => AsyncFunction("", "return 1; } function evil() {")));
      #|log.push(expectSyntaxError(() => AsyncFunction("a = await 1", "return a")));
      #|log.push(expectSyntaxError(() => AsyncFunction("await", "return 1")));
      #|const af = AsyncFunction("x", "return await Promise.resolve(x + 1);");
      #|log.push(af.toString());
      #|af(41).then((v) => log.push("async:" + v));
      #|
      #|// GeneratorFunction
      #|log.push(expectSyntaxError(() => GeneratorFunction("#!foo\nyield 1")));
      #|log.push(expectSyntaxError(() => GeneratorFunction("a) { yield 1; } //", "")));
      #|log.push(expectSyntaxError(() => GeneratorFunction("", "yield 1; } function evil() {")));
      #|log.push(expectSyntaxError(() => GeneratorFunction("a = yield 1", "yield a")));
      #|log.push(expectSyntaxError(() => GeneratorFunction("yield", "yield 1")));
      #|const gf = GeneratorFunction("x", "yield x; yield x + 1;");
      #|log.push(gf.toString());
      #|const g = gf(10);
      #|log.push("gen:" + g.next().value + "," + g.next().value);
      #|
      #|// AsyncGeneratorFunction
      #|log.push(expectSyntaxError(() => AsyncGeneratorFunction("#!foo\nyield 1")));
      #|log.push(expectSyntaxError(() => AsyncGeneratorFunction("a) { yield 1; } //", "")));
      #|log.push(expectSyntaxError(() => AsyncGeneratorFunction("", "yield 1; } function evil() {")));
      #|log.push(expectSyntaxError(() => AsyncGeneratorFunction("a = await 1", "yield a")));
      #|log.push(expectSyntaxError(() => AsyncGeneratorFunction("a = yield 1", "yield a")));
      #|const agf = AsyncGeneratorFunction("x", "yield await Promise.resolve(x * 2);");
      #|log.push(agf.toString());
      #|agf(21).next().then((r) => log.push("asyncgen:" + r.value));
      #|globalThis.__dynfn_log = log;
      #|function __get_dynfn_log() {
      #|  return globalThis.__dynfn_log;
      #|}
    ),
  )
  let _ = engine.run_microtask_checkpoint()
  json_inspect(engine.call_json("__get_dynfn_log", []), content=[
    "SyntaxError", "SyntaxError", "SyntaxError", "SyntaxError", "42", "function anonymous(<!-- c\na\n) {\n<!-- c\nreturn a + 1\n}",
    "SyntaxError", "SyntaxError", "SyntaxError", "SyntaxError", "SyntaxError", "async function anonymous(x\n) {\nreturn await Promise.resolve(x + 1);\n}",
    "SyntaxError", "SyntaxError", "SyntaxError", "SyntaxError", "SyntaxError", "function* anonymous(x\n) {\nyield x; yield x + 1;\n}",
    "gen:10,11", "SyntaxError", "SyntaxError", "SyntaxError", "SyntaxError", "SyntaxError",
    "async function* anonymous(x\n) {\nyield await Promise.resolve(x * 2);\n}", "async:42",
    "asyncgen:42",
  ])
}
