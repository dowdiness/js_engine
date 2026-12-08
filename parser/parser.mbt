///|
/// Check if a string is a reserved word that cannot be used as a binding identifier.
/// Contextual keywords (get, set, from, as, of) are excluded since they ARE valid identifiers.
fn is_reserved_word(name : String) -> Bool {
  match name {
    "let"
    | "const"
    | "var"
    | "function"
    | "return"
    | "if"
    | "else"
    | "while"
    | "for"
    | "break"
    | "continue"
    | "true"
    | "false"
    | "null"
    | "typeof"
    | "throw"
    | "try"
    | "catch"
    | "finally"
    | "new"
    | "this"
    | "switch"
    | "case"
    | "default"
    | "void"
    | "delete"
    | "do"
    | "in"
    | "instanceof"
    | "class"
    | "extends"
    | "super"
    | "import"
    | "export"
    | "yield"
    | "enum"
    | "with"
    | "debugger" => true
    _ => false
  }
}

///|
/// A parser failure with an optional trustworthy source span.
pub struct ParseFailure {
  cause_ : Error
  span_ : @token.SourceSpan?
}

///|
fn ParseFailure::ParseFailure(
  cause : Error,
  span : @token.SourceSpan?,
) -> ParseFailure {
  { cause_: cause, span_: span, }
}

///|
pub fn ParseFailure::message(self : ParseFailure) -> String {
  self.cause_.to_string()
}

///|
pub fn ParseFailure::source_span(self : ParseFailure) -> @token.SourceSpan? {
  self.span_
}

///|
#derive(Debug)
priv suberror LocatedParserError {
  LocatedSyntaxError(message~ : String, token~ : @token.Token)
}

///|
fn[T] located_syntax_error(
  token : @token.Token,
  message : String,
) -> T raise Error {
  raise LocatedSyntaxError(message~, token~)
}

///|
pub(all) struct Parser {
  tokens : Array[@token.Token]
  source : String
  mut pos : Int32
  mut last_end : Int32
  mut allow_import_export : Bool // true at module top-level, false in nested blocks
  generator_depth : Array[Bool] // Stack: true when inside a generator function body
  async_depth : Array[Bool] // Stack: true when inside an async function body
  yield_identifier_depth : Array[Bool] // Stack: false where `yield` cannot be an IdentifierReference
  mut class_body_depth : Int32 // 0 = outside class body, >0 = inside class body
}

///|
pub fn Parser::new(tokens : Array[@token.Token], source : String) -> Parser {
  {
    tokens,
    source,
    pos: 0,
    last_end: 0,
    allow_import_export: true,
    generator_depth: [false],
    async_depth: [false],
    yield_identifier_depth: [true],
    class_body_depth: 0,
  }
}

///|
fn Parser::in_generator(self : Parser) -> Bool {
  self.generator_depth[self.generator_depth.length() - 1]
}

///|
fn Parser::push_generator_context(self : Parser, is_generator : Bool) -> Unit {
  self.generator_depth.push(is_generator)
}

///|
fn Parser::pop_generator_context(self : Parser) -> Unit {
  let _ = self.generator_depth.pop()
}

///|
fn Parser::allow_yield_identifier(self : Parser) -> Bool {
  self.yield_identifier_depth[self.yield_identifier_depth.length() - 1]
}

///|
fn Parser::push_yield_identifier_context(self : Parser, allowed : Bool) -> Unit {
  self.yield_identifier_depth.push(allowed)
}

///|
fn Parser::pop_yield_identifier_context(self : Parser) -> Unit {
  let _ = self.yield_identifier_depth.pop()
}

///|
fn Parser::in_async(self : Parser) -> Bool {
  self.async_depth[self.async_depth.length() - 1]
}

///|
fn Parser::push_async_context(self : Parser, is_async : Bool) -> Unit {
  self.async_depth.push(is_async)
}

///|
fn Parser::pop_async_context(self : Parser) -> Unit {
  let _ = self.async_depth.pop()
}

///|
fn Parser::peek(self : Parser) -> @token.Token {
  self.tokens[self.pos]
}

///|
fn Parser::peek_kind(self : Parser) -> @token.TokenKind {
  self.tokens[self.pos].kind
}

///|
fn Parser::advance(self : Parser) -> @token.Token {
  let tok = self.tokens[self.pos]
  self.pos += 1
  self.last_end = tok.end_offset
  tok
}

///|
fn Parser::consume_source_text(self : Parser, start_offset : Int32) -> String? {
  if self.source == "" ||
    start_offset < 0 ||
    self.last_end > self.source.length() ||
    start_offset > self.last_end {
    None
  } else {
    Some(self.source.unsafe_substring(start=start_offset, end=self.last_end))
  }
}

///|
fn Parser::at(self : Parser, kind : @token.TokenKind) -> Bool {
  self.peek_kind() == kind
}

///|
fn Parser::eat(self : Parser, kind : @token.TokenKind) -> Bool {
  if self.at(kind) {
    let _ = self.advance()
    true
  } else {
    false
  }
}

///|
fn Parser::expect(
  self : Parser,
  kind : @token.TokenKind,
) -> @token.Token raise Error {
  if self.peek_kind() == kind {
    self.advance()
  } else {
    let tok = self.peek()
    located_syntax_error(
      tok,
      "Expected \{kind}, got \{tok.kind} at line \{tok.loc.line}, col \{tok.loc.col}",
    )
  }
}

///|
fn Parser::expect_ident(self : Parser) -> String raise Error {
  match self.peek_kind() {
    Ident(name) => {
      // Per spec: escaped reserved words (e.g. \u0076\u0061\u0072 = "var")
      // are valid as IdentifierName (property keys) but NOT as Identifier (bindings).
      // Since the lexer now emits them as Ident tokens, reject them here.
      if is_reserved_word(name) {
        let tok = self.peek()
        located_syntax_error(
          tok,
          "Unexpected reserved word '\{name}' at line \{tok.loc.line}, col \{tok.loc.col}",
        )
      }
      let _ = self.advance()
      name
    }
    Get => {
      let _ = self.advance()
      "get"
    }
    Set => {
      let _ = self.advance()
      "set"
    }
    From => {
      let _ = self.advance()
      "from"
    }
    As => {
      let _ = self.advance()
      "as"
    }
    Of => {
      let _ = self.advance()
      "of"
    }
    Undefined => {
      // undefined is NOT a reserved word - it's a regular identifier
      let _ = self.advance()
      "undefined"
    }
    Yield =>
      // yield is only a keyword inside generator bodies; outside it's an identifier
      // unless the current grammar production (for example class field
      // initializers) forbids Yield as an IdentifierReference.
      if !self.in_generator() && self.allow_yield_identifier() {
        let _ = self.advance()
        "yield"
      } else {
        let tok = self.peek()
        located_syntax_error(
          tok,
          "Expected identifier, got \{tok.kind} at line \{tok.loc.line}, col \{tok.loc.col}",
        )
      }
    Static => {
      let _ = self.advance()
      "static"
    }
    _ => {
      let tok = self.peek()
      located_syntax_error(
        tok,
        "Expected identifier, got \{tok.kind} at line \{tok.loc.line}, col \{tok.loc.col}",
      )
    }
  }
}

///|
/// Like expect_ident, but accepts reserved keywords as property names.
/// Used after `.` where ECMAScript allows any IdentifierName.
fn Parser::expect_ident_name(self : Parser) -> String raise Error {
  let tok = self.peek()
  match tok.kind {
    Ident(_)
    | Let
    | Const
    | Var
    | Function
    | Return
    | If
    | Else
    | While
    | For
    | Break
    | Continue
    | Typeof
    | Throw
    | Try
    | Catch
    | Finally
    | New
    | This
    | Switch
    | Case
    | Default
    | Void
    | Delete
    | Do
    | In
    | Instanceof
    | Of
    | Class
    | Extends
    | Super
    | Static
    | Get
    | Set
    | Import
    | Export
    | From
    | As
    | Yield
    | True
    | False
    | Null
    | Undefined => {
      let _ = self.advance()
      tok.raw
    }
    _ =>
      located_syntax_error(
        tok,
        "Expected identifier, got \{tok.kind} at line \{tok.loc.line}, col \{tok.loc.col}",
      )
  }
}

///|
fn Parser::peek_kind_at(self : Parser, offset : Int32) -> @token.TokenKind {
  let idx = self.pos + offset
  if idx < self.tokens.length() {
    self.tokens[idx].kind
  } else {
    EOF
  }
}

///|
fn Parser::eat_semicolon(self : Parser) -> Unit {
  // Lenient: consume semicolon if present, no error otherwise
  let _ = self.eat(Semicolon)
}

///|
/// Check if current position is `async [no LineTerminator] function`.
/// Does NOT consume any tokens.
fn Parser::is_async_function(self : Parser) -> Bool {
  match self.peek_kind() {
    Ident("async") => {
      let async_line = self.tokens[self.pos].loc.line
      match self.peek_kind_at(1) {
        Function => self.tokens[self.pos + 1].loc.line == async_line
        _ => false
      }
    }
    _ => false
  }
}

///|
/// Check if current position is `async [no LineTerminator] function *` (async generator).
fn Parser::is_async_generator(self : Parser) -> Bool {
  match self.peek_kind() {
    Ident("async") => {
      let async_line = self.tokens[self.pos].loc.line
      match self.peek_kind_at(1) {
        Function =>
          self.tokens[self.pos + 1].loc.line == async_line &&
          self.peek_kind_at(2) == Star
        _ => false
      }
    }
    _ => false
  }
}

///|
fn parse_tokens_located(
  tokens : Array[@token.Token],
  source~ : String = "",
) -> @ast.Program raise Error {
  let parser = Parser::new(tokens, source)
  let stmts : Array[@ast.Stmt] = []
  while !parser.at(EOF) {
    stmts.push(parser.parse_stmt())
  }
  validate_program_early_errors(stmts)
  { stmts, }
}

///|
pub fn parse_tokens(
  tokens : Array[@token.Token],
  source~ : String = "",
) -> @ast.Program raise Error {
  parse_tokens_located(tokens, source~) catch {
    LocatedSyntaxError(message~, token=_) => raise @errors.SyntaxError(message~)
    error => raise error
  }
}

///|
pub fn parse_diagnostic(
  source : String,
  is_module~ : Bool = false,
) -> Result[@ast.Program, ParseFailure] {
  let tokens = @lexer.tokenize(source, is_module~) catch {
    error => return Err(ParseFailure(error, None))
  }
  Ok(parse_tokens_located(tokens, source~)) catch {
    LocatedSyntaxError(message~, token~) =>
      Err(
        ParseFailure(@errors.SyntaxError(message~), token.source_span(source)),
      )
    error => Err(ParseFailure(error, None))
  }
}

///|
pub fn parse(
  source : String,
  is_module~ : Bool = false,
) -> @ast.Program raise Error {
  let tokens = @lexer.tokenize(source, is_module~)
  parse_tokens(tokens, source~)
}
