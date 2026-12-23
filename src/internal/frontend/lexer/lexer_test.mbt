///|
fn tok_kinds(source : String) -> Array[@token.TokenKind] raise Error {
  let tokens = @lexer.tokenize(source, goal=@token.Script)
  tokens.map(fn(t) { t.kind })
}

///|
fn inspect_kinds(
  kinds : Array[@token.TokenKind],
  content~ : Json,
) -> Unit raise Error {
  json_inspect(kinds.map(fn(kind) { kind.to_string() }), content~)
}

///|
fn expect_lex_form(
  actual : @token.LexForm,
  expected : @token.LexForm,
) -> Unit raise Error {
  guard actual == expected else {
    fail(
      "expected lex_form " +
      expected.to_string() +
      ", got " +
      actual.to_string(),
    )
  }
}

///|
fn[T] expect_err(result : Result[T, Unit]) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected lexer error")
    Err(_) => ()
  }
}

///|
test "lex arithmetic expression" {
  let kinds = tok_kinds("1 + 2 * 3")
  inspect_kinds(kinds, content=[
    "Number(1)", "Plus", "Number(2)", "Star", "Number(3)", "EOF",
  ])
}

///|
test "lex keywords" {
  let kinds = tok_kinds("let x = 10")
  inspect_kinds(kinds, content=[
    "Let", "Ident(\"x\")", "Assign", "Number(10)", "EOF",
  ])
}

///|
test "lex string" {
  let kinds = tok_kinds("\"hello world\"")
  inspect_kinds(kinds, content=["String_(\"hello world\")", "EOF"])
}

///|
test "lex single-quoted string" {
  let kinds = tok_kinds("'hi'")
  inspect_kinds(kinds, content=["String_(\"hi\")", "EOF"])
}

///|
test "lex string with escape" {
  let kinds = tok_kinds("\"a\\nb\"")
  inspect_kinds(kinds, content=["String_(\"a\\nb\")", "EOF"])
}

///|
test "lex comparison operators" {
  let kinds = tok_kinds("=== !== == != <= >=")
  inspect_kinds(kinds, content=[
    "EqEqEq", "BangEqEq", "EqEq", "BangEq", "LtEq", "GtEq", "EOF",
  ])
}

///|
test "lex logical operators" {
  let kinds = tok_kinds("&& ||")
  inspect_kinds(kinds, content=["And", "Or", "EOF"])
}

///|
test "lex single-line comment" {
  let kinds = tok_kinds("1 // comment\n2")
  inspect_kinds(kinds, content=["Number(1)", "Number(2)", "EOF"])
}

///|
test "lex multi-line comment" {
  let kinds = tok_kinds("1 /* comment */ 2")
  inspect_kinds(kinds, content=["Number(1)", "Number(2)", "EOF"])
}

///|
test "lex function" {
  let kinds = tok_kinds("function foo(x) { return x; }")
  inspect_kinds(kinds, content=[
    "Function", "Ident(\"foo\")", "LParen", "Ident(\"x\")", "RParen", "LBrace", "Return",
    "Ident(\"x\")", "Semicolon", "RBrace", "EOF",
  ])
}

///|
test "lex decimal number" {
  let kinds = tok_kinds("3.14")
  inspect_kinds(kinds, content=["Number(3.14)", "EOF"])
}

///|
test "lex boolean and null" {
  let kinds = tok_kinds("true false null undefined")
  inspect_kinds(kinds, content=["True", "False", "Null", "Undefined", "EOF"])
}

///|
test "lex dot and member" {
  let kinds = tok_kinds("console.log")
  inspect_kinds(kinds, content=[
    "Ident(\"console\")", "Dot", "Ident(\"log\")", "EOF",
  ])
}

///|
test "lex ternary" {
  let kinds = tok_kinds("x ? 1 : 2")
  inspect_kinds(kinds, content=[
    "Ident(\"x\")", "Question", "Number(1)", "Colon", "Number(2)", "EOF",
  ])
}

///|
test "lex typeof" {
  let kinds = tok_kinds("typeof x")
  inspect_kinds(kinds, content=["Typeof", "Ident(\"x\")", "EOF"])
}

///|
test "lex new keywords" {
  let kinds = tok_kinds("throw try catch finally")
  inspect_kinds(kinds, content=["Throw", "Try", "Catch", "Finally", "EOF"])
}

///|
test "lex new this switch" {
  let kinds = tok_kinds("new this switch case default")
  inspect_kinds(kinds, content=[
    "New", "This", "Switch", "Case", "Default", "EOF",
  ])
}

///|
test "lex void delete do in instanceof" {
  let kinds = tok_kinds("void delete do in instanceof")
  inspect_kinds(kinds, content=[
    "Void", "Delete", "Do", "In", "Instanceof", "EOF",
  ])
}

///|
test "lex increment decrement" {
  let kinds = tok_kinds("x++ y--")
  inspect_kinds(kinds, content=[
    "Ident(\"x\")", "PlusPlus", "Ident(\"y\")", "MinusMinus", "EOF",
  ])
}

///|
test "lex compound assignment" {
  let kinds = tok_kinds("+= -= *= /= %=")
  inspect_kinds(kinds, content=[
    "PlusAssign", "MinusAssign", "StarAssign", "SlashAssign", "PercentAssign", "EOF",
  ])
}

///|
test "lex bitwise operators" {
  let kinds = tok_kinds("& | ^ ~")
  inspect_kinds(kinds, content=["BitAnd", "BitOr", "BitXor", "Tilde", "EOF"])
}

///|
test "lex shift operators" {
  let kinds = tok_kinds("<< >> >>>")
  inspect_kinds(kinds, content=["LShift", "RShift", "URShift", "EOF"])
}

///|
test "lex compound bitwise assignment" {
  let kinds = tok_kinds("&= |= ^= <<= >>= >>>=")
  inspect_kinds(kinds, content=[
    "BitAndAssign", "BitOrAssign", "BitXorAssign", "LShiftAssign", "RShiftAssign",
    "URShiftAssign", "EOF",
  ])
}

///|
test "lex regexp after logical assignment" {
  let kinds = tok_kinds("a &&= /and/; b ||= /or/; c ??= /nullish/")
  inspect_kinds(kinds, content=[
    "Ident(\"a\")", "AndAssign", "Regex(\"and\", \"\")", "Semicolon", "Ident(\"b\")",
    "OrAssign", "Regex(\"or\", \"\")", "Semicolon", "Ident(\"c\")", "NullishAssign",
    "Regex(\"nullish\", \"\")", "EOF",
  ])
}

///|
test "lex mixed new operators" {
  let kinds = tok_kinds("a++ + b")
  inspect_kinds(kinds, content=[
    "Ident(\"a\")", "PlusPlus", "Plus", "Ident(\"b\")", "EOF",
  ])
}

///|
test "lex try catch statement tokens" {
  let kinds = tok_kinds("try { x } catch (e) { throw e }")
  inspect_kinds(kinds, content=[
    "Try", "LBrace", "Ident(\"x\")", "RBrace", "Catch", "LParen", "Ident(\"e\")",
    "RParen", "LBrace", "Throw", "Ident(\"e\")", "RBrace", "EOF",
  ])
}

///|
test "lex switch statement tokens" {
  let kinds = tok_kinds("switch (x) { case 1: default: }")
  inspect_kinds(kinds, content=[
    "Switch", "LParen", "Ident(\"x\")", "RParen", "LBrace", "Case", "Number(1)",
    "Colon", "Default", "Colon", "RBrace", "EOF",
  ])
}

///|
test "lex do while tokens" {
  let kinds = tok_kinds("do { x } while (y)")
  inspect_kinds(kinds, content=[
    "Do", "LBrace", "Ident(\"x\")", "RBrace", "While", "LParen", "Ident(\"y\")",
    "RParen", "EOF",
  ])
}

///|
test "lex for in tokens" {
  let kinds = tok_kinds("for (k in obj) {}")
  inspect_kinds(kinds, content=[
    "For", "LParen", "Ident(\"k\")", "In", "Ident(\"obj\")", "RParen", "LBrace",
    "RBrace", "EOF",
  ])
}

///|
test "lex new expression tokens" {
  let kinds = tok_kinds("new Error()")
  inspect_kinds(kinds, content=[
    "New", "Ident(\"Error\")", "LParen", "RParen", "EOF",
  ])
}

///|
test "lex instanceof" {
  let kinds = tok_kinds("x instanceof Array")
  inspect_kinds(kinds, content=[
    "Ident(\"x\")", "Instanceof", "Ident(\"Array\")", "EOF",
  ])
}

///|
test "lex slash assign vs comment" {
  let kinds = tok_kinds("x /= 2")
  inspect_kinds(kinds, content=[
    "Ident(\"x\")", "SlashAssign", "Number(2)", "EOF",
  ])
}

///|
test "lex slash after sloppy yield identifier as division" {
  let kinds = tok_kinds("var yield = 8, x = 2, g = 4; yield / x / g;")
  inspect_kinds(kinds, content=[
    "Var", "Yield", "Assign", "Number(8)", "Comma", "Ident(\"x\")", "Assign", "Number(2)",
    "Comma", "Ident(\"g\")", "Assign", "Number(4)", "Semicolon", "Yield", "Slash",
    "Ident(\"x\")", "Slash", "Ident(\"g\")", "Semicolon", "EOF",
  ])
}

///|
test "lex slash after generator yield as regexp" {
  let kinds = tok_kinds("function* g() { yield /x/g; }")
  inspect_kinds(kinds, content=[
    "Function", "Star", "Ident(\"g\")", "LParen", "RParen", "LBrace", "Yield", "Regex(\"x\", \"g\")",
    "Semicolon", "RBrace", "EOF",
  ])
}

///|
test "lex slash after class generator method yield as regexp" {
  let kinds = tok_kinds("class C { *g(){ yield /x/g; } }")
  inspect_kinds(kinds, content=[
    "Class", "Ident(\"C\")", "LBrace", "Star", "Ident(\"g\")", "LParen", "RParen",
    "LBrace", "Yield", "Regex(\"x\", \"g\")", "Semicolon", "RBrace", "RBrace", "EOF",
  ])
}

///|
test "lex slash after object generator method yield as regexp" {
  let kinds = tok_kinds("({ *g(){ yield /x/g; } })")
  inspect_kinds(kinds, content=[
    "LParen", "LBrace", "Star", "Ident(\"g\")", "LParen", "RParen", "LBrace", "Yield",
    "Regex(\"x\", \"g\")", "Semicolon", "RBrace", "RBrace", "RParen", "EOF",
  ])
}

///|
test "lex slash after async generator method yield as regexp" {
  let kinds = tok_kinds("class C { async *g(){ yield /x/g; } }")
  inspect_kinds(kinds, content=[
    "Class", "Ident(\"C\")", "LBrace", "Ident(\"async\")", "Star", "Ident(\"g\")",
    "LParen", "RParen", "LBrace", "Yield", "Regex(\"x\", \"g\")", "Semicolon", "RBrace",
    "RBrace", "EOF",
  ])
}

///|
test "lex slash after object async generator method yield as regexp" {
  let kinds = tok_kinds("({ async *g(){ yield /x/g; } })")
  inspect_kinds(kinds, content=[
    "LParen", "LBrace", "Ident(\"async\")", "Star", "Ident(\"g\")", "LParen", "RParen",
    "LBrace", "Yield", "Regex(\"x\", \"g\")", "Semicolon", "RBrace", "RBrace", "RParen",
    "EOF",
  ])
}

///|
test "lex unicode escape in string \\uXXXX" {
  let kinds = tok_kinds("\"\\u0041\"")
  inspect_kinds(kinds, content=["String_(\"A\")", "EOF"])
}

///|
test "lex unicode escape in string \\u{} extended" {
  let kinds = tok_kinds("\"\\u{42}\"")
  inspect_kinds(kinds, content=["String_(\"B\")", "EOF"])
}

///|
test "lex unicode escape in identifier start" {
  let kinds = tok_kinds("\\u0061")
  inspect_kinds(kinds, content=["Ident(\"a\")", "EOF"])
}

///|
test "lex unicode escape in identifier middle" {
  let kinds = tok_kinds("a\\u0062c")
  inspect_kinds(kinds, content=["Ident(\"abc\")", "EOF"])
}

///|
test "lex unicode escape identifier resolves to keyword" {
  // Per spec: escaped reserved words become Ident tokens (valid as IdentifierName
  // e.g. in property keys), not keyword tokens. Parser enforces binding restrictions.
  let kinds = tok_kinds("\\u0076\\u0061\\u0072")
  inspect_kinds(kinds, content=["Ident(\"var\")", "EOF"])
}

///|
test "lex unicode escape var decl" {
  let kinds = tok_kinds("var \\u0061 = 1")
  inspect_kinds(kinds, content=[
    "Var", "Ident(\"a\")", "Assign", "Number(1)", "EOF",
  ])
}

///|
test "lex unicode escape extended in identifier" {
  let kinds = tok_kinds("\\u{61}")
  inspect_kinds(kinds, content=["Ident(\"a\")", "EOF"])
}

///|
test "lex unicode escape in template literal" {
  let kinds = tok_kinds("`\\u0048i`")
  inspect_kinds(kinds, content=[
    "NoSubTemplate(\"\\\\u0048i\", Some(\"Hi\"))", "EOF",
  ])
}

///|
test "lex multiple unicode escapes in string" {
  let kinds = tok_kinds("\"\\u0048\\u0065\\u006C\\u006C\\u006F\"")
  inspect_kinds(kinds, content=["String_(\"Hello\")", "EOF"])
}

///|
test "lex unicode escape supplementary plane in string" {
  // \u{1F600} is U+1F600 (😀) — exercises surrogate pair path
  let tokens = @lexer.tokenize("\"\\u{1F600}\"", goal=@token.Script)
  // Should produce a String_ token (surrogate pair encoded)
  match tokens[0].kind {
    String_(_) => ()
    _ => fail("Expected String_ token")
  }
}

///|
test "lex raw supplementary plane string literal" {
  let tokens = @lexer.tokenize(
    "let s = '🥰💩🙏😈'; 0x2A; .5",
    goal=@token.Script,
  )
  guard tokens[3].kind == String_("🥰💩🙏😈") else {
    fail("expected supplementary-plane string token")
  }
  guard tokens[3].raw == "'🥰💩🙏😈'" else {
    fail("expected raw supplementary-plane string literal")
  }
  guard tokens[5].raw == "0x2A" && tokens[7].raw == ".5" else {
    fail("expected later numeric raw slices to remain aligned")
  }
}

///|
test "lex unicode escape invalid identifier start" {
  // \u0031 is '1' — not valid at identifier start
  let result = Ok(@lexer.tokenize("\\u0031", goal=@token.Script)) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "lex unicode escape invalid hex digits" {
  let result = Ok(@lexer.tokenize("\"\\u00GZ\"", goal=@token.Script)) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "lex unicode escape empty braces" {
  let result = Ok(@lexer.tokenize("\"\\u{}\"", goal=@token.Script)) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "lex unicode escape code point too large" {
  let result = Ok(@lexer.tokenize("\"\\u{110000}\"", goal=@token.Script)) catch {
    _ => Err(())
  }
  expect_err(result)
}

///|
test "lex hex number" {
  let kinds = tok_kinds("0xFF")
  inspect_kinds(kinds, content=["Number(255)", "EOF"])
}

///|
test "lex hex number uppercase prefix" {
  let kinds = tok_kinds("0XFF")
  inspect_kinds(kinds, content=["Number(255)", "EOF"])
}

///|
test "lex binary number" {
  let kinds = tok_kinds("0b1010")
  inspect_kinds(kinds, content=["Number(10)", "EOF"])
}

///|
test "lex octal number" {
  let kinds = tok_kinds("0o17")
  inspect_kinds(kinds, content=["Number(15)", "EOF"])
}

///|
test "lex legacy octal" {
  let kinds = tok_kinds("077")
  inspect_kinds(kinds, content=["Number(63)", "EOF"])
}

///|
test "lex leading decimal" {
  let kinds = tok_kinds(".5")
  inspect_kinds(kinds, content=["Number(0.5)", "EOF"])
}

///|
test "lex numeric separator in decimal" {
  let kinds = tok_kinds("1_000_000")
  inspect_kinds(kinds, content=["Number(1000000)", "EOF"])
}

///|
test "lex numeric separator in hex" {
  let kinds = tok_kinds("0xFF_AA")
  inspect_kinds(kinds, content=["Number(65450)", "EOF"])
}

///|
test "lex numeric separator in binary" {
  let kinds = tok_kinds("0b1010_1010")
  inspect_kinds(kinds, content=["Number(170)", "EOF"])
}

///|
test "lex numeric separator in octal" {
  let kinds = tok_kinds("0o7_7")
  inspect_kinds(kinds, content=["Number(63)", "EOF"])
}

///|
test "lex hex missing digits error" {
  let result = Ok(tok_kinds("0x")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "lex binary missing digits error" {
  let result = Ok(tok_kinds("0b")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "lex octal missing digits error" {
  let result = Ok(tok_kinds("0o")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "lex consecutive numeric separator error" {
  let result = Ok(tok_kinds("1__0")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "lex trailing numeric separator error" {
  let result = Ok(tok_kinds("1_")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "legacy octal escape: bare digit tags token" {
  let toks = @lexer.tokenize("\"\\1\"", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::StringLegacyOctalEscape)
}

///|
test "legacy octal escape: \\7 tags" {
  let toks = @lexer.tokenize("\"\\7\"", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::StringLegacyOctalEscape)
}

///|
test "non-octal decimal escape: \\8 tags" {
  let toks = @lexer.tokenize("\"\\8\"", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::StringLegacyOctalEscape)
}

///|
test "non-octal decimal escape: \\9 tags" {
  let toks = @lexer.tokenize("\"\\9\"", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::StringLegacyOctalEscape)
}

///|
test "bare \\0 (no following digit) does NOT tag" {
  let toks = @lexer.tokenize("\"\\0\"", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::LexNormal)
}

///|
test "bare \\0 followed by digit DOES tag" {
  let toks = @lexer.tokenize("\"\\08\"", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::StringLegacyOctalEscape)
}

///|
test "plain string is LexNormal" {
  let toks = @lexer.tokenize("\"hello\"", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::LexNormal)
}

///|
test "string with \\n escape is LexNormal" {
  let toks = @lexer.tokenize("\"a\\nb\"", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::LexNormal)
}

///|
test "numeric 0777 tags as NumberLegacyOctalInt" {
  let toks = @lexer.tokenize("0777", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::NumberLegacyOctalInt)
}

///|
test "numeric 08 tags as NumberNonOctalDecimalInt" {
  let toks = @lexer.tokenize("08", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::NumberNonOctalDecimalInt)
}

///|
test "numeric 09 tags as NumberNonOctalDecimalInt" {
  let toks = @lexer.tokenize("09", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::NumberNonOctalDecimalInt)
}

///|
test "numeric 0o777 (modern octal) is LexNormal" {
  let toks = @lexer.tokenize("0o777", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::LexNormal)
}

///|
test "plain numeric 100 is LexNormal" {
  let toks = @lexer.tokenize("100", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::LexNormal)
}

///|
test "numeric 08.1 (NonOctalDecimal + fraction) tags NumberNonOctalDecimalInt" {
  let toks = @lexer.tokenize("08.1", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::NumberNonOctalDecimalInt)
}

///|
test "numeric 08e2 (NonOctalDecimal + exponent) tags NumberNonOctalDecimalInt" {
  let toks = @lexer.tokenize("08e2", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::NumberNonOctalDecimalInt)
}

///|
test "numeric 09.5 (NonOctalDecimal + fraction) tags NumberNonOctalDecimalInt" {
  let toks = @lexer.tokenize("09.5", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::NumberNonOctalDecimalInt)
}

///|
test "numeric 08.1 has decimal value 8.1" {
  let kinds = tok_kinds("08.1")
  inspect_kinds(kinds, content=["Number(8.1)", "EOF"])
}

///|
test "numeric 08e2 has decimal value 800" {
  let kinds = tok_kinds("08e2")
  inspect_kinds(kinds, content=["Number(800)", "EOF"])
}

///|
test "numeric 0.5 (single-zero fractional) is LexNormal" {
  let toks = @lexer.tokenize("0.5", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::LexNormal)
}

///|
test "numeric 0.1e2 (single-zero exponent) is LexNormal" {
  let toks = @lexer.tokenize("0.1e2", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::LexNormal)
}

///|
test "numeric 01.2 (LegacyOctal + fraction) is SyntaxError in all modes" {
  let result = Ok(tok_kinds("01.2")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "numeric 01e2 (LegacyOctal + exponent) is SyntaxError in all modes" {
  let result = Ok(tok_kinds("01e2")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "numeric 01E2 (LegacyOctal + uppercase exponent) is SyntaxError" {
  let result = Ok(tok_kinds("01E2")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "numeric 00.5 (LegacyOctal + fraction) is SyntaxError" {
  let result = Ok(tok_kinds("00.5")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "numeric 001.2 (LegacyOctal + fraction) is SyntaxError" {
  let result = Ok(tok_kinds("001.2")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "numeric 07.5 (LegacyOctal + fraction) is SyntaxError" {
  let result = Ok(tok_kinds("07.5")) catch { _ => Err(()) }
  expect_err(result)
}

///|
test "LegacyOctal member access: 01.toString tokenizes as Number . Ident" {
  // Per V8: `01.toString()` evaluates to "1" — `.` is member access, not
  // a fractional continuation. The dot-followed-by-digit guard must NOT
  // fire here.
  let kinds = tok_kinds("01.toString")
  inspect_kinds(kinds, content=[
    "Number(1)", "Dot", "Ident(\"toString\")", "EOF",
  ])
}

///|
test "LegacyOctal member access: 01.a tokenizes as Number . Ident" {
  let kinds = tok_kinds("01.a")
  inspect_kinds(kinds, content=["Number(1)", "Dot", "Ident(\"a\")", "EOF"])
}

///|
test "LegacyOctal member access: 00.toString tokenizes as Number . Ident" {
  let kinds = tok_kinds("00.toString")
  inspect_kinds(kinds, content=[
    "Number(0)", "Dot", "Ident(\"toString\")", "EOF",
  ])
}

///|
test "LegacyOctal whitespace dot: 01 .toString tokenizes correctly" {
  let kinds = tok_kinds("01 .toString")
  inspect_kinds(kinds, content=[
    "Number(1)", "Dot", "Ident(\"toString\")", "EOF",
  ])
}

///|
test "numeric 0 is LexNormal" {
  let toks = @lexer.tokenize("0", goal=@token.Script)
  expect_lex_form(toks[0].lex_form, @token.LexForm::LexNormal)
}

// ── end_offset coverage: token kinds where raw != source slice ──────────────

///|
test "end_offset: regex token spans full /pattern/flags" {
  let src = "/abc/gi"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  let tok = toks[0]
  inspect(
    src.unsafe_substring(start=tok.loc.offset, end=tok.end_offset),
    content="/abc/gi",
  )
}

///|
test "end_offset: no-sub template spans backtick-to-backtick" {
  let src = "`hello`"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  let tok = toks[0]
  inspect(
    src.unsafe_substring(start=tok.loc.offset, end=tok.end_offset),
    content="`hello`",
  )
}

///|
test "end_offset: template head spans open-backtick to dollar-brace" {
  let src = "`hi${x}`"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  let head = toks[0]
  inspect(
    src.unsafe_substring(start=head.loc.offset, end=head.end_offset),
    content="`hi${",
  )
}

///|
test "end_offset: template tail spans close-brace to backtick" {
  let src = "`hi${x}`"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  // tokens: TemplateHead, Ident("x"), TemplateTail, EOF
  // TemplateTail loc is at the } that closes the substitution
  let tail = toks[2]
  inspect(
    src.unsafe_substring(start=tail.loc.offset, end=tail.end_offset),
    content="}`",
  )
}

///|
test "end_offset: unicode-escaped identifier spans full escape sequence" {
  // f = 'f', o = 'o', o = 'o'  → decoded "foo", source length 18
  let src = "\\u0066\\u006F\\u006F"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  let tok = toks[0]
  inspect(tok.end_offset, content="18")
  inspect(
    src.unsafe_substring(start=tok.loc.offset, end=tok.end_offset),
    content="\\u0066\\u006F\\u006F",
  )
}

///|
test "end_offset: plain identifier" {
  let src = "hello"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  let tok = toks[0]
  inspect(tok.end_offset, content="5")
  inspect(
    src.unsafe_substring(start=tok.loc.offset, end=tok.end_offset),
    content="hello",
  )
}

///|
test "end_offset: direct supplementary-plane identifier (astral char, 2 UTF-16 units)" {
  // 𝒜 = U+1D49C occupies 1 code point but 2 UTF-16 code units.
  // offset (code-point-based) would give end_offset=1; decoded.length() gives
  // the correct UTF-16 value 2 so unsafe_substring recovers the full identifier.
  let src = "𝒜"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  let tok = toks[0]
  inspect(tok.end_offset, content="2")
  inspect(
    src.unsafe_substring(start=tok.loc.offset, end=tok.end_offset),
    content="𝒜",
  )
}

///|
test "end_offset: numeric separator preserved in source span" {
  // raw = "1000" (underscores stripped for parsing), but end_offset must
  // point past the full "1_000" source text, not loc.offset+raw.length().
  let src = "1_000"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  let tok = toks[0]
  inspect(tok.end_offset, content="5")
  inspect(
    src.unsafe_substring(start=tok.loc.offset, end=tok.end_offset),
    content="1_000",
  )
}

///|
test "loc.offset: token after astral identifier is UTF-16-correct" {
  // 𝒜 (U+1D49C) is 1 code point but 2 UTF-16 units. After consuming 𝒜,
  // the next token must start at UTF-16 offset 3, not code-point offset 2.
  let src = "𝒜 x"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  // toks[0]=𝒜, toks[1]=x, toks[2]=EOF
  inspect(toks[1].loc.offset, content="3")
  inspect(
    src.unsafe_substring(start=toks[1].loc.offset, end=toks[1].end_offset),
    content="x",
  )
}

///|
test "loc.offset: token after astral private identifier is UTF-16-correct" {
  // #𝒜 occupies 3 UTF-16 units; after the following space, x starts at 4.
  let src = "#𝒜 x"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  inspect(toks[1].loc.offset, content="4")
  inspect(
    src.unsafe_substring(start=toks[1].loc.offset, end=toks[1].end_offset),
    content="x",
  )
}

///|
test "loc.offset: token after astral char in string is UTF-16-correct" {
  // "𝒜" spans 4 UTF-16 units (opening quote + 2-unit surrogate pair + closing quote).
  // The x identifier must start at UTF-16 offset 5 (4 for string + 1 for space).
  let src = "\"𝒜\" x"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  // toks[0]="𝒜" string, toks[1]=x, toks[2]=EOF
  inspect(toks[1].loc.offset, content="5")
  inspect(
    src.unsafe_substring(start=toks[1].loc.offset, end=toks[1].end_offset),
    content="x",
  )
}

///|
test "loc.offset: token after astral char in single-line comment is UTF-16-correct" {
  // // 𝒜\n x — 𝒜 is consumed inside the comment; x must start at UTF-16 offset 7.
  // Code-point offset of x is 6; the astral_count bump for 𝒜 adds 1.
  let src = "// 𝒜\n x"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  // toks[0]=x, toks[1]=EOF
  inspect(toks[0].loc.offset, content="7")
  inspect(
    src.unsafe_substring(start=toks[0].loc.offset, end=toks[0].end_offset),
    content="x",
  )
}

///|
test "hashbang: first-line hashbang before code" {
  let src = "#!/usr/bin/env node\nlet x = 1;"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  inspect_kinds(toks.map(t => t.kind), content=[
    "Let", "Ident(\"x\")", "Assign", "Number(1)", "Semicolon", "EOF",
  ])
  inspect(toks[0].loc.line, content="2")
  inspect(toks[0].loc.col, content="1")
  inspect(toks[0].loc.offset, content="20")
  inspect(
    src.unsafe_substring(start=toks[0].loc.offset, end=toks[0].end_offset),
    content="let",
  )
}

///|
test "hashbang: bare hashbang and all line terminators" {
  inspect_kinds(tok_kinds("#!"), content=["EOF"])
  inspect_kinds(tok_kinds("#! only comment"), content=["EOF"])
  // \r\n counts as a single line terminator
  let crlf = "#!foo\r\nx"
  let toks_crlf = @lexer.tokenize(crlf, goal=@token.Script)
  inspect_kinds(toks_crlf.map(t => t.kind), content=["Ident(\"x\")", "EOF"])
  inspect(toks_crlf[0].loc.line, content="2")
  inspect(toks_crlf[0].loc.col, content="1")
  inspect(toks_crlf[0].loc.offset, content="7")
  // \r, U+2028, U+2029
  for sep in ["\r", "\u{2028}", "\u{2029}"] {
    let toks = @lexer.tokenize("#!foo" + sep + "x", goal=@token.Script)
    inspect_kinds(toks.map(t => t.kind), content=["Ident(\"x\")", "EOF"])
    inspect(toks[0].loc.line, content="2")
    inspect(toks[0].loc.col, content="1")
  }
}

///|
test "hashbang: astral char in hashbang preserves UTF-16 offset" {
  // #!𝒜\nx: #(0) !(1) 𝒜(2,3) \n(4) x(5)
  let src = "#!𝒜\nx"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  inspect(toks[0].loc.line, content="2")
  inspect(toks[0].loc.col, content="1")
  inspect(toks[0].loc.offset, content="5")
  inspect(
    src.unsafe_substring(start=toks[0].loc.offset, end=toks[0].end_offset),
    content="x",
  )
}

///|
test "hashbang: allowed in module goal" {
  let toks = @lexer.tokenize(
    "#!/usr/bin/env node\nexport const x = 1;",
    goal=@token.Module,
  )
  inspect_kinds(toks.map(t => t.kind), content=[
    "Export", "Const", "Ident(\"x\")", "Assign", "Number(1)", "Semicolon", "EOF",
  ])
}

///|
test "hashbang: rejected when not at index 0" {
  for
    src in [
      " #!comment\n1", "\t#!comment\n1", "\u{FEFF}#!comment\n1", "\n#!comment\n1",
      "1;\n#!comment\n2", "// comment\n#!comment\n1",
    ] {
    let result : Result[Array[@token.Token], Unit] = Ok(
      @lexer.tokenize(src, goal=@token.Script),
    ) catch {
      _ => Err(())
    }
    expect_err(result)
  }
}

///|
test "html comments: <!-- single-line open comment in script" {
  let src = "<!-- opening comment\nlet x = 1; <!-- trailing comment\nlet y = 2;"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  inspect_kinds(toks.map(t => t.kind), content=[
    "Let", "Ident(\"x\")", "Assign", "Number(1)", "Semicolon", "Let", "Ident(\"y\")",
    "Assign", "Number(2)", "Semicolon", "EOF",
  ])
  inspect(toks[0].loc.line, content="2")
  inspect(toks[0].loc.col, content="1")
  inspect(toks[5].loc.line, content="3")
  inspect(toks[5].loc.col, content="1")
}

///|
test "html comments: <!-- bare and astral offset tracking" {
  inspect_kinds(tok_kinds("<!--"), content=["EOF"])
  // <!-- 𝒜\nx: <(0)!(1)-(2)-(3) (4)𝒜(5,6)\n(7)x(8)
  let src = "<!-- 𝒜\nx"
  let toks = @lexer.tokenize(src, goal=@token.Script)
  inspect(toks[0].loc.line, content="2")
  inspect(toks[0].loc.col, content="1")
  inspect(toks[0].loc.offset, content="8")
  inspect(
    src.unsafe_substring(start=toks[0].loc.offset, end=toks[0].end_offset),
    content="x",
  )
}

///|
test "html comments: --> at line start and after multi-line comment with newline" {
  // First line
  let t1 = @lexer.tokenize("--> first line\nx", goal=@token.Script)
  inspect_kinds(t1.map(t => t.kind), content=["Ident(\"x\")", "EOF"])
  inspect(t1[0].loc.line, content="2")
  inspect(t1[0].loc.col, content="1")
  // First line after whitespace and single-line /* */
  inspect_kinds(tok_kinds("  /* a */ /* b */ --> comment\nx"), content=[
    "Ident(\"x\")", "EOF",
  ])
  // Bare -->
  inspect_kinds(tok_kinds("-->"), content=["EOF"])
  // After newline and optional whitespace/single-line comment
  inspect_kinds(tok_kinds("1;\n  /* c */ --> comment\n2"), content=[
    "Number(1)", "Semicolon", "Number(2)", "EOF",
  ])
  // After multi-line comment containing a LineTerminator
  inspect_kinds(tok_kinds("a /*\n*/ --> comment\nb"), content=[
    "Ident(\"a\")", "Ident(\"b\")", "EOF",
  ])
  // After multi-line comment with newline + single-line comment
  inspect_kinds(tok_kinds("a /*\n*/ /* c */ --> comment\nb"), content=[
    "Ident(\"a\")", "Ident(\"b\")", "EOF",
  ])
}

///|
test "html comments: --> NOT a comment on same line after token" {
  // a --> b is decrement followed by greater-than
  inspect_kinds(tok_kinds("a --> b"), content=[
    "Ident(\"a\")", "MinusMinus", "Gt", "Ident(\"b\")", "EOF",
  ])
  // Single-line /* */ with no newline does NOT enable -->
  inspect_kinds(tok_kinds("a /* */ --> b"), content=[
    "Ident(\"a\")", "MinusMinus", "Gt", "Ident(\"b\")", "EOF",
  ])
  // Regex literal at line start clears at_line_start so --> is NOT a comment
  inspect_kinds(tok_kinds("/foo/ --> b"), content=[
    "Regex(\"foo\", \"\")", "MinusMinus", "Gt", "Ident(\"b\")", "EOF",
  ])
}

///|
test "html comments: disallowed in module goal" {
  let open_toks = @lexer.tokenize("<!-- comment", goal=@token.Module)
  inspect_kinds(open_toks.map(t => t.kind), content=[
    "Lt", "Bang", "MinusMinus", "Ident(\"comment\")", "EOF",
  ])
  let close_toks = @lexer.tokenize("--> comment", goal=@token.Module)
  inspect_kinds(close_toks.map(t => t.kind), content=[
    "MinusMinus", "Gt", "Ident(\"comment\")", "EOF",
  ])
  let mlc_close_toks = @lexer.tokenize("/*\n*/ --> comment", goal=@token.Module)
  inspect_kinds(mlc_close_toks.map(t => t.kind), content=[
    "MinusMinus", "Gt", "Ident(\"comment\")", "EOF",
  ])
}

///|
test "hashbang and html comments in FunctionBody goal" {
  let hb_res : Result[Array[@token.Token], Unit] = Ok(
    @lexer.tokenize("#!comment\nreturn 1;", goal=@token.FunctionBody),
  ) catch {
    _ => Err(())
  }
  assert_true(hb_res is Err(_))
  let html_toks = @lexer.tokenize(
    "<!-- open\n--> close\nreturn 1;",
    goal=@token.FunctionBody,
  )
  inspect_kinds(html_toks.map(t => t.kind), content=[
    "Return", "Number(1)", "Semicolon", "EOF",
  ])
}

///|
test "private identifier escapes preserve source spans" {
  for
    (source, expected) in [
      ("#\\u{6F}", "o"),
      ("#\\u2118", "℘"),
      ("#ZW_\\u200C_NJ", "ZW_\u200C_NJ"),
      ("#ZW_\\u200D_J", "ZW_\u200D_J"),
      ("#\\u{10400}", "𐐀"),
      ("#𐐀\\u{10400}", "𐐀𐐀"),
      ("#a𐐀", "a𐐀"),
    ] {
    let tokens = @lexer.tokenize(source + ";", goal=@token.Script)
    guard tokens[0].kind is PrivateName(name) else { fail(source) }
    assert_eq(name, expected)
    assert_eq(tokens[0].end_offset, source.length())
    assert_eq(tokens[1].loc.offset, source.length())
    assert_eq(tokens[1].loc.col, source.char_length() + 1)
  }
}

///|
test "private identifier escapes reject invalid code points and syntax" {
  for source in ["#\\x", "#\\u123", "#\\u{110000}", "#\\u{30}", "#a\\u{20}"] {
    let _ = tok_kinds(source) catch {
      @errors.SyntaxError(_) => continue
      e => raise e
    }
    fail(source)
  }
}
