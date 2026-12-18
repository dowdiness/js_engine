///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn is_hex_digit(c : Char) -> Bool {
  (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')
}

///|
fn parse_hex(s : String) -> Double {
  let chars = s.to_array()
  let mut result = 0.0
  for c in chars {
    let digit = if c >= '0' && c <= '9' {
      c.to_int() - 48
    } else if c >= 'a' && c <= 'f' {
      c.to_int() - 87
    } else {
      c.to_int() - 55
    }
    result = result * 16.0 + digit.to_double()
  }
  result
}

///|
fn parse_radix_literal(s : String, base : Double) -> Double {
  let chars = s.to_array()
  let mut result = 0.0
  for c in chars {
    result = result * base + (c.to_int() - 48).to_double()
  }
  result
}

///|
fn is_alpha(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || c == '$'
}

///|
fn is_alnum(c : Char) -> Bool {
  is_alpha(c) || is_digit(c)
}

///|
fn is_js_whitespace(c : Char) -> Bool {
  // NOTE: \r (0x0D) is a LineTerminator, NOT whitespace — handled separately
  let cp = c.to_int()
  cp == 0x20 ||
  cp == 0x09 ||
  cp == 0x0B ||
  cp == 0x0C ||
  is_unicode_space_cp(cp)
}

///|
fn is_unicode_space_cp(cp : Int32) -> Bool {
  cp == 0x00A0 || // No-Break Space
  cp == 0xFEFF || // Zero Width No-Break Space (BOM)
  cp == 0x1680 || // OGHAM SPACE MARK
  (cp >= 0x2000 && cp <= 0x200A) || // EN QUAD through HAIR SPACE
  cp == 0x202F || // NARROW NO-BREAK SPACE
  cp == 0x205F || // MEDIUM MATHEMATICAL SPACE
  cp == 0x3000 // IDEOGRAPHIC SPACE
}

///|
/// ECMAScript LineTerminator check: \n, \r, U+2028, U+2029
fn is_line_terminator(c : Char) -> Bool {
  let cp = c.to_int()
  c == '\n' || c == '\r' || cp == 0x2028 || cp == 0x2029
}

///|
fn is_id_start_cp(cp : Int32) -> Bool {
  // ES262 §11.6 IdentifierStartChar = UnicodeIDStart | $ | _.
  // ASCII fast path covers letters + `$` + `_`; non-ASCII delegates to the
  // generated `ID_Start` table (Unicode 17.0, see lexer/unicode_id.mbt).
  if cp < 128 {
    is_alpha(cp.unsafe_to_char())
  } else {
    is_id_start(cp)
  }
}

///|
fn is_id_continue_cp(cp : Int32) -> Bool {
  // ES262 §11.6 IdentifierPartChar = UnicodeIDContinue | $ | <ZWNJ> | <ZWJ>.
  // ZWNJ (U+200C) and ZWJ (U+200D) are themselves in `ID_Continue`, so the
  // generated table covers them directly.
  if cp < 128 {
    is_alnum(cp.unsafe_to_char())
  } else {
    is_id_continue(cp)
  }
}

///|
fn write_code_point(buf : StringBuilder, cp : Int32) -> Unit {
  if cp <= 0xFFFF {
    buf.write_char(cp.unsafe_to_char())
  } else {
    // Supplementary plane: encode as UTF-16 surrogate pair.
    // Use unsafe_to_char because surrogates are not valid Unicode scalar values
    // and Char::from_int rejects them.
    let cp2 = cp - 0x10000
    let high = 0xD800 + (cp2 >> 10)
    let low = 0xDC00 + (cp2 & 0x3FF)
    buf.write_char(high.unsafe_to_char())
    buf.write_char(low.unsafe_to_char())
  }
}

///|
fn resolve_keyword(s : String) -> @token.TokenKind {
  match s {
    "let" => Let
    "const" => Const
    "var" => Var
    "function" => Function
    "return" => Return
    "if" => If
    "else" => Else
    "while" => While
    "for" => For
    "break" => Break
    "continue" => Continue
    "true" => True
    "false" => False
    "null" => Null
    "undefined" => Undefined
    "typeof" => Typeof
    "throw" => Throw
    "try" => Try
    "catch" => Catch
    "finally" => Finally
    "new" => New
    "this" => This
    "switch" => Switch
    "case" => Case
    "default" => Default
    "void" => Void
    "delete" => Delete
    "do" => Do
    "in" => In
    "instanceof" => Instanceof
    "of" => Of
    "class" => Class
    "extends" => Extends
    "super" => Super
    "static" => Static
    "get" => Get
    "set" => Set
    "import" => Import
    "export" => Export
    "from" => From
    "as" => As
    "yield" => Yield
    _ => Ident(s)
  }
}

///|
/// Tokenize ECMAScript source text under an explicit `ParseGoal`.
///
/// - Hashbang comments (`#!...`, ES262 §12.5) are accepted strictly at index 0
///   for `Script` and `Module` goals, and rejected for `FunctionBody`.
/// - Annex B §B.1.1 HTML-like comments (`<!--` and line-start `-->`) are
///   accepted for `Script` and `FunctionBody` goals and disallowed for `Module`.

///|
priv suberror LocatedLexError {
  LocatedLexError(message~ : String, loc~ : @token.Loc)
}

///|
fn[T] located_lex_error(
  loc : @token.Loc,
  message : String,
) -> T raise LocatedLexError {
  raise LocatedLexError(message~, loc~)
}

///|
pub fn tokenize(
  source : String,
  goal~ : @token.ParseGoal,
) -> Array[@token.Token] raise Error {
  tokenize_located(source, goal~) catch {
    LocatedLexError(message~, loc=_) => raise @errors.SyntaxError(message~)
  }
}

///|
pub struct LexFailure {
  cause_ : Error
  loc_ : @token.Loc
}

///|
pub fn LexFailure::cause(self : LexFailure) -> Error noraise {
  self.cause_
}

///|
pub fn LexFailure::loc(self : LexFailure) -> @token.Loc noraise {
  self.loc_
}

///|
pub fn tokenize_diagnostic(
  source : String,
  goal~ : @token.ParseGoal,
) -> Result[Array[@token.Token], LexFailure] noraise {
  Ok(tokenize_located(source, goal~)) catch {
    LocatedLexError(message~, loc~) =>
      Err({ cause_: @errors.SyntaxError(message~), loc_: loc, })
  }
}

///|
fn tokenize_located(
  source : String,
  goal~ : @token.ParseGoal,
) -> Array[@token.Token] raise LocatedLexError {
  let tokens : Array[@token.Token] = []
  let mut line = 1
  let mut col = 1
  let mut offset = 0
  let mut astral_count = 0
  let chars = source.to_array()
  let len = chars.length()
  let template_depth_stack : Array[Int32] = []
  // Track whether each open paren was preceded by a control-flow keyword
  // (if/while/for/switch/with). When the matching ) is emitted, it should
  // trigger regex context (a / after it starts a regex, not division).
  let paren_is_control_flow : Array[Bool] = []
  let mut last_rparen_is_control_flow = false
  let mut paren_depth = 0
  let mut brace_depth = 0
  // Two parallel stacks per open brace:
  //   brace_is_block       — true when the *closing* } puts us in statement context
  //                          (declaration function/class body, plain block).
  //                          Used for last_rbrace_is_block → is_regex and is_plain_block.
  //   brace_content_is_block — true when the *interior* is statement context
  //                          (everything above + arrow bodies + expression fn/class bodies).
  //                          Used for colon_is_stmt_ctx, which must see labels inside arrow
  //                          bodies but must NOT see object-literal property colons as labels.
  let brace_is_block : Array[Bool] = []
  let brace_content_is_block : Array[Bool] = []
  let mut last_rbrace_is_block = false
  let pending_function_is_generator : Array[Bool] = []
  let pending_function_param_depth : Array[Int32] = []
  // Parallel to pending_function_*: whether the function keyword was in statement position
  // (declaration), which means its body } allows a following / to be regex.
  let pending_function_is_stmt_pos : Array[Bool] = []
  let function_body_depth : Array[Int32] = []
  let function_body_is_generator : Array[Bool] = []
  let mut last_yield_allows_regex = false
  // class body tracking: stacked per nesting so class A extends class B {} {} works.
  // Each entry is (is_stmt_pos, paren_depth_when_class_was_seen, brace_depth_when_class_was_seen).
  let class_pending : Array[(Bool, Int32, Int32)] = []
  // Ternary depth: stack of brace_depth at each bare ? (never ?. or ??).
  // A : matches the top entry only when current brace_depth == top, so object-property
  // colons inside the consequent don't consume the ternary's slot.
  let ternary_depths : Array[Int32] = []
  let mut last_colon_is_ternary = false
  fn utf16_pos() -> Int32 {
    offset + astral_count
  }

  fn advance_char(c : Char) -> Unit {
    astral_count += c.utf16_len() - 1
    offset += 1
  }

  fn make_loc() -> @token.Loc {
    { line, col, offset: utf16_pos(), }
  }

  fn char_at(i : Int32) -> Char {
    chars[i]
  }

  fn in_generator_lexer_context() -> Bool {
    if function_body_is_generator.length() == 0 {
      false
    } else {
      function_body_is_generator[function_body_is_generator.length() - 1]
    }
  }

  // Returns true when the Colon token is a statement-context indicator (case/default/label).
  // A Colon is NOT a statement-context indicator when:
  //   - It is a ternary alternate colon — tracked via last_colon_is_ternary
  //   - It is an object-literal property separator — the current brace context is an object
  fn colon_is_stmt_ctx() -> Bool {
    if last_colon_is_ternary {
      return false
    }
    brace_content_is_block.length() == 0 ||
    brace_content_is_block[brace_content_is_block.length() - 1]
  }

  // Parse unicode escape after \u has been consumed.
  // offset should point at '{' or first hex digit.
  // Returns the code point as Int.
  fn parse_unicode_escape() -> Int32 raise LocatedLexError {
    if offset < len && char_at(offset) == '{' {
      // \u{XXXXX} extended form
      offset += 1
      col += 1
      let hex_buf = StringBuilder()
      while offset < len && is_hex_digit(char_at(offset)) {
        hex_buf.write_char(char_at(offset))
        offset += 1
        col += 1
      }
      let hex_str = hex_buf.to_string()
      if hex_str.length() == 0 || hex_str.length() > 6 {
        located_lex_error(
          make_loc(),
          "Invalid Unicode escape sequence at line \{line}, col \{col}",
        )
      }
      if offset >= len || char_at(offset) != '}' {
        located_lex_error(
          make_loc(),
          "Invalid Unicode escape sequence at line \{line}, col \{col}",
        )
      }
      offset += 1 // skip }
      col += 1
      let cp = parse_hex(hex_str).to_int()
      if cp > 0x10FFFF {
        located_lex_error(
          make_loc(),
          "Undefined Unicode code-point at line \{line}, col \{col}",
        )
      }
      cp
    } else {
      // \uXXXX - exactly 4 hex digits
      let hex_buf = StringBuilder()
      let mut count = 0
      while count < 4 {
        if offset >= len || !is_hex_digit(char_at(offset)) {
          located_lex_error(
            make_loc(),
            "Invalid Unicode escape sequence at line \{line}, col \{col}",
          )
        }
        hex_buf.write_char(char_at(offset))
        offset += 1
        col += 1
        count += 1
      }
      parse_hex(hex_buf.to_string()).to_int()
    }
  }

  fn starts_identifier(c : Char) -> Bool {
    is_id_start_cp(c.to_int()) ||
    (c == '\\' && offset + 1 < len && char_at(offset + 1) == 'u')
  }

  fn scan_identifier(c : Char) -> (String, Bool) raise LocatedLexError {
    let ident_buf = StringBuilder()
    let mut has_escape = false
    if c == '\\' {
      // Unicode escape at identifier start
      has_escape = true
      offset += 2 // skip \ and u
      col += 2
      let cp = parse_unicode_escape()
      if !is_id_start_cp(cp) {
        located_lex_error(
          make_loc(),
          "Invalid Unicode escape sequence at line \{line}, col \{col}",
        )
      }
      write_code_point(ident_buf, cp)
    } else {
      ident_buf.write_char(c)
      advance_char(c)
      col += 1
    }
    while offset < len {
      let ch = char_at(offset)
      if is_id_continue_cp(ch.to_int()) {
        ident_buf.write_char(ch)
        advance_char(ch)
        col += 1
      } else if ch == '\\' && offset + 1 < len && char_at(offset + 1) == 'u' {
        has_escape = true
        offset += 2 // skip \ and u
        col += 2
        let cp = parse_unicode_escape()
        if !is_id_continue_cp(cp) {
          located_lex_error(
            make_loc(),
            "Invalid Unicode escape sequence at line \{line}, col \{col}",
          )
        }
        write_code_point(ident_buf, cp)
      } else {
        break
      }
    }
    (ident_buf.to_string(), has_escape)
  }

  // Scan a contiguous run of digits matched by `is_valid`, writing each to `buf`.
  // Supports numeric separators (_) between digits per ES2021.
  // Raises SyntaxError for consecutive or trailing separators, or for an empty run.
  fn scan_digit_seq(
    is_valid : (Char) -> Bool,
    missing_msg : String,
    buf : StringBuilder,
  ) -> Unit raise LocatedLexError {
    let mut has_digits = false
    let mut prev_underscore = true // prevents a leading underscore
    while offset < len {
      let ch = char_at(offset)
      if is_valid(ch) {
        buf.write_char(ch)
        offset += 1
        col += 1
        has_digits = true
        prev_underscore = false
      } else if ch == '_' {
        if prev_underscore {
          located_lex_error(
            make_loc(),
            "Numeric separator cannot appear consecutively at line \{line}, col \{col}",
          )
        }
        prev_underscore = true
        offset += 1
        col += 1
      } else {
        break
      }
    }
    if !has_digits {
      located_lex_error(make_loc(), missing_msg)
    }
    if prev_underscore && buf.to_string().length() > 0 {
      located_lex_error(
        make_loc(),
        "Numeric separator cannot appear at the end at line \{line}, col \{col - 1}",
      )
    }
  }

  // Returns (raw, cooked, has_expr).
  // raw: verbatim template section with \r\n normalized to \n (TRV).
  // cooked: escape-processed value; None when any escape is invalid (NotEscapeSequence).
  fn scan_template_string() -> (String, String?, Bool) raise LocatedLexError {
    let cooked_buf = StringBuilder()
    let raw_buf = StringBuilder()
    let mut cooked_valid = true
    while offset < len {
      let tc = char_at(offset)
      if tc == '`' {
        offset += 1
        col += 1
        let cooked : String? = if cooked_valid {
          Some(cooked_buf.to_string())
        } else {
          None
        }
        return (raw_buf.to_string(), cooked, false)
      }
      if tc == '$' && offset + 1 < len && char_at(offset + 1) == '{' {
        offset += 2
        col += 2
        let cooked : String? = if cooked_valid {
          Some(cooked_buf.to_string())
        } else {
          None
        }
        return (raw_buf.to_string(), cooked, true)
      }
      if tc == '\\' && offset + 1 < len {
        offset += 1
        col += 1
        let esc = char_at(offset)
        // LineContinuation (\<LTS>): cooked = "" (TV), raw = \ + TRV(LTS) (§12.9.6.1)
        // CR/LF/CRLF normalize to \n in raw; LS (U+2028) and PS (U+2029) are preserved.
        if is_line_terminator(esc) {
          raw_buf.write_char('\\')
          match esc {
            '\r' => {
              raw_buf.write_char('\n')
              offset += 1
              if offset < len && char_at(offset) == '\n' {
                offset += 1
              }
            }
            '\n' => {
              raw_buf.write_char('\n')
              offset += 1
            }
            _ => {
              // U+2028 (LS) or U+2029 (PS): preserved verbatim in raw per TRV
              raw_buf.write_char(esc)
              offset += 1
            }
          }
          line += 1
          col = 1
          continue
        }
        // All other escapes: backslash appears in raw
        raw_buf.write_char('\\')
        match esc {
          'n' => {
            raw_buf.write_char('n')
            cooked_buf.write_char('\n')
          }
          't' => {
            raw_buf.write_char('t')
            cooked_buf.write_char('\t')
          }
          'r' => {
            raw_buf.write_char('r')
            cooked_buf.write_char('\r')
          }
          'b' => {
            raw_buf.write_char('b')
            write_code_point(cooked_buf, 8)
          }
          'v' => {
            raw_buf.write_char('v')
            write_code_point(cooked_buf, 11)
          }
          'f' => {
            raw_buf.write_char('f')
            write_code_point(cooked_buf, 12)
          }
          '0' => {
            raw_buf.write_char('0')
            if offset + 1 < len && is_digit(char_at(offset + 1)) {
              // \0 + decimal digit: NotEscapeSequence (tagged: cooked=undefined)
              cooked_valid = false
            } else {
              write_code_point(cooked_buf, 0)
            }
          }
          '1' | '2' | '3' | '4' | '5' | '6' | '7' | '8' | '9' => {
            // NotEscapeSequence: legacy octal (\1-\7) or \8, \9
            raw_buf.write_char(esc)
            cooked_valid = false
          }
          '\\' => {
            raw_buf.write_char('\\')
            cooked_buf.write_char('\\')
          }
          '`' => {
            raw_buf.write_char('`')
            cooked_buf.write_char('`')
          }
          '$' => {
            raw_buf.write_char('$')
            cooked_buf.write_char('$')
          }
          'x' => {
            raw_buf.write_char('x')
            offset += 1
            col += 1
            if offset + 1 < len &&
              is_hex_digit(char_at(offset)) &&
              is_hex_digit(char_at(offset + 1)) {
              raw_buf.write_char(char_at(offset))
              raw_buf.write_char(char_at(offset + 1))
              let hex_str = String::make(1, char_at(offset)) +
                String::make(1, char_at(offset + 1))
              let cp = parse_hex(hex_str).to_int()
              cooked_buf.write_char(cp.unsafe_to_char())
              offset += 2
              col += 2
            } else {
              // Invalid \xHH: NotEscapeSequence (tagged: cooked=undefined)
              cooked_valid = false
            }
            continue
          }
          'u' => {
            raw_buf.write_char('u')
            offset += 1
            col += 1
            let u_start = offset
            try {
              let cp = parse_unicode_escape()
              for i = u_start; i < offset; i = i + 1 {
                raw_buf.write_char(char_at(i))
              }
              write_code_point(cooked_buf, cp)
            } catch {
              _ => {
                for i = u_start; i < offset; i = i + 1 {
                  raw_buf.write_char(char_at(i))
                }
                cooked_valid = false
              }
            }
            continue
          }
          _ => {
            // Identity escape: \q → q in cooked, \q in raw
            raw_buf.write_char(esc)
            cooked_buf.write_char(esc)
          }
        }
        advance_char(esc)
        col += 1
      } else {
        // Unescaped characters in template — \u2028/\u2029 are allowed (unlike strings)
        if is_line_terminator(tc) {
          // \r\n counts as one line terminator; normalize to \n in the value
          if tc == '\r' {
            if offset + 1 < len && char_at(offset + 1) == '\n' {
              offset += 1
            }
            cooked_buf.write_char('\n')
            raw_buf.write_char('\n')
          } else {
            cooked_buf.write_char(tc)
            raw_buf.write_char(tc)
          }
          line += 1
          col = 1
        } else {
          col += 1
          cooked_buf.write_char(tc)
          raw_buf.write_char(tc)
        }
        advance_char(tc)
      }
    }
    located_lex_error(
      make_loc(),
      "Unterminated template literal at line \{line}, col \{col}",
    )
  }

  // Hashbang comment (ES262 §12.5): only valid at code point index 0
  // (before any whitespace, BOM, or line terminator), in Script and Module
  // goals (disallowed in FunctionBody).
  let allow_hashbang = match goal {
    Script | Module => true
    FunctionBody | FormalParameters => false
  }
  let allow_html_comments = match goal {
    Script | FunctionBody | FormalParameters => true
    Module => false
  }
  if allow_hashbang && len >= 2 && char_at(0) == '#' && char_at(1) == '!' {
    offset = 2
    col = 3
    while offset < len {
      let ch = char_at(offset)
      if is_line_terminator(ch) {
        break
      }
      advance_char(ch)
      col += 1
    }
  }
  // True before the first token and after any LineTerminator (including one
  // inside a MultiLineComment), preserved across whitespace and single-line
  // delimited comments (/* ... */). Governs Annex B `-->` HTML close comments.
  let mut at_line_start = match goal {
    FormalParameters => false
    Script | Module | FunctionBody => true
  }
  while offset < len {
    let c = char_at(offset)
    // Skip whitespace
    if is_js_whitespace(c) {
      offset += 1
      col += 1
      continue
    }
    // ECMAScript LineTerminators: \n, \r, U+2028, U+2029
    if is_line_terminator(c) {
      offset += 1
      // \r\n is a single line terminator sequence
      if c == '\r' && offset < len && char_at(offset) == '\n' {
        offset += 1
      }
      line += 1
      col = 1
      at_line_start = true
      continue
    }
    // Standard single-line and multi-line comments
    if c == '/' && offset + 1 < len {
      let next = char_at(offset + 1)
      if next == '/' {
        // Single-line comment — terminates at any LineTerminator
        offset += 2
        col += 2
        while offset < len {
          let ch = char_at(offset)
          if is_line_terminator(ch) {
            break
          }
          advance_char(ch)
          col += 1
        }
        continue
      }
      if next == '*' {
        // Multi-line comment — count all LineTerminators
        offset += 2
        col += 2
        while offset + 1 < len {
          let ch = char_at(offset)
          if ch == '*' && char_at(offset + 1) == '/' {
            offset += 2
            col += 2
            break
          }
          if is_line_terminator(ch) {
            // \r\n counts as a single line terminator
            if ch == '\r' && offset + 1 < len && char_at(offset + 1) == '\n' {
              offset += 1 // skip past \r; advance_char below advances past \n
            }
            line += 1
            col = 1
            at_line_start = true
          } else {
            col += 1
          }
          advance_char(ch)
        }
        continue
      }
    }
    // Annex B §B.1.1 HTML-like comments (Script / FunctionBody only, disallowed in Module)
    if allow_html_comments {
      // SingleLineHTMLOpenComment: <!-- ...
      if c == '<' &&
        offset + 3 < len &&
        char_at(offset + 1) == '!' &&
        char_at(offset + 2) == '-' &&
        char_at(offset + 3) == '-' {
        offset += 4
        col += 4
        while offset < len {
          let ch = char_at(offset)
          if is_line_terminator(ch) {
            break
          }
          advance_char(ch)
          col += 1
        }
        continue
      }
      // SingleLineHTMLCloseComment / MultiLineComment HTMLCloseComment: --> ...
      if at_line_start &&
        c == '-' &&
        offset + 2 < len &&
        char_at(offset + 1) == '-' &&
        char_at(offset + 2) == '>' {
        offset += 3
        col += 3
        while offset < len {
          let ch = char_at(offset)
          if is_line_terminator(ch) {
            break
          }
          advance_char(ch)
          col += 1
        }
        continue
      }
    }
    // Any path below emits a token (or raises), so we are no longer at line start.
    at_line_start = false
    // Regex literals (context-dependent)
    if c == '/' && offset + 1 < len {
      let next = char_at(offset + 1)
      if next != '=' {
        // Determine if this is a regex based on the last token
        let is_regex = match tokens {
          [] => true
          [.., previous] =>
            slash_starts_regexp_after(
              previous.kind,
              yield_allows_regexp=last_yield_allows_regex,
              rparen_is_control_flow=last_rparen_is_control_flow,
              rbrace_is_block=last_rbrace_is_block,
            )
        }
        if is_regex {
          let rloc = make_loc()
          offset += 1 // skip opening /
          col += 1
          let pattern_buf = StringBuilder()
          let mut in_class = false // inside [...]
          while offset < len {
            let rc = char_at(offset)
            if rc == '/' && !in_class {
              break
            }
            // Line terminators are not allowed in regex literals
            if is_line_terminator(rc) {
              located_lex_error(
                rloc,
                "Unterminated regex literal at line \{rloc.line}, col \{rloc.col}",
              )
            }
            if rc == '[' {
              in_class = true
            }
            if rc == ']' {
              in_class = false
            }
            if rc == '\\' && offset + 1 < len {
              pattern_buf.write_char(rc)
              offset += 1
              col += 1
              let esc_ch = char_at(offset)
              pattern_buf.write_char(esc_ch)
              advance_char(esc_ch)
              col += 1
              continue
            }
            pattern_buf.write_char(rc)
            advance_char(rc)
            col += 1
          }
          if offset >= len {
            located_lex_error(
              rloc,
              "Unterminated regex literal at line \{rloc.line}, col \{rloc.col}",
            )
          }
          offset += 1 // skip closing /
          col += 1
          // Read flags
          let flags_buf = StringBuilder()
          while offset < len && is_alpha(char_at(offset)) {
            flags_buf.write_char(char_at(offset))
            offset += 1
            col += 1
          }
          let pattern = pattern_buf.to_string()
          let flags = flags_buf.to_string()
          validate_regexp_literal_unicode_escapes(pattern, flags) catch {
            @errors.SyntaxError(message~) => located_lex_error(rloc, message)
            e => located_lex_error(rloc, e.to_string())
          }
          tokens.push(
            @token.Token(
              Regex(pattern, flags),
              rloc,
              "",
              end_offset=utf16_pos(),
            ),
          )
          continue
        }
      }
    }
    let loc = make_loc()
    // Numbers (supports numeric separators, hex, binary, octal, exponent)
    if is_digit(c) {
      let start = offset
      let buf = StringBuilder()
      let mut is_non_octal_decimal_int = false
      // Check for hex (0x), binary (0b), octal (0o)
      if c == '0' && offset + 1 < len {
        let next = char_at(offset + 1)
        if next == 'x' || next == 'X' {
          // Hex number
          offset += 2
          col += 2
          scan_digit_seq(
            is_hex_digit,
            "Missing hex digits after '0x' at line \{loc.line}, col \{loc.col}",
            buf,
          )
          let hex_str = buf.to_string()
          let value = parse_hex(hex_str)
          // BigInt literal suffix support for compatibility paths where tests
          // use `0n` as a non-callable sentinel. We currently parse BigInt
          // numeric value as Number.
          if offset < len && char_at(offset) == 'n' {
            offset += 1
            col += 1
          }
          let raw = String::from_array(chars[start:offset])
          tokens.push(@token.Token(Number(value), loc, raw))
          continue
        } else if next == 'b' || next == 'B' {
          // Binary number
          offset += 2
          col += 2
          scan_digit_seq(
            fn(ch) { ch == '0' || ch == '1' },
            "Missing binary digits after '0b' at line \{loc.line}, col \{loc.col}",
            buf,
          )
          let bin_str = buf.to_string()
          let value = parse_radix_literal(bin_str, 2.0)
          if offset < len && char_at(offset) == 'n' {
            offset += 1
            col += 1
          }
          let raw = String::from_array(chars[start:offset])
          tokens.push(@token.Token(Number(value), loc, raw))
          continue
        } else if next == 'o' || next == 'O' {
          // Octal number
          offset += 2
          col += 2
          scan_digit_seq(
            fn(ch) { ch >= '0' && ch <= '7' },
            "Missing octal digits after '0o' at line \{loc.line}, col \{loc.col}",
            buf,
          )
          let oct_str = buf.to_string()
          let value = parse_radix_literal(oct_str, 8.0)
          if offset < len && char_at(offset) == 'n' {
            offset += 1
            col += 1
          }
          let raw = String::from_array(chars[start:offset])
          tokens.push(@token.Token(Number(value), loc, raw))
          continue
        } else if next == '8' || next == '9' {
          // 08 / 09 — NonOctalDecimalIntegerLiteral (Annex B)
          is_non_octal_decimal_int = true
        } else if next >= '0' && next <= '7' {
          // Legacy octal number (e.g. 070 = 56)
          // Only valid in non-strict mode, but we parse it and let the
          // interpreter/parser reject it in strict mode
          let mut is_legacy_octal = true
          // Peek ahead to check if all digits are octal
          let mut peek = offset + 1
          while peek < len {
            let pch = char_at(peek)
            if pch >= '0' && pch <= '7' {
              peek += 1
            } else if pch == '8' || pch == '9' {
              // Contains 8 or 9, not octal - treat as decimal (Annex B NonOctalDecimalIntegerLiteral)
              is_legacy_octal = false
              is_non_octal_decimal_int = true
              break
            } else {
              break
            }
          }
          if is_legacy_octal {
            offset += 1 // skip leading '0'
            col += 1
            while offset < len {
              let ch = char_at(offset)
              if ch >= '0' && ch <= '7' {
                buf.write_char(ch)
                offset += 1
                col += 1
              } else {
                break
              }
            }
            // Per ES262 §12.8.3 + Annex B §B.1.1, LegacyOctalIntegerLiteral
            // cannot extend into a fractional or exponent part — `01.2`,
            // `01e2`, `07.5` etc. match no production and are SyntaxErrors
            // in every mode (matches V8).
            //
            // The `.` case must distinguish fractional continuation from
            // member access: `01.toString()` is valid sloppy code (member
            // access on `Number(1)`), so we only reject `.<DecimalDigit>`.
            // `e`/`E` immediately after the digit is unambiguously the
            // exponent grammar entry, which legacy-octal cannot satisfy
            // (V8 errors on `01e2`, `01eFoo`, `01e` alike).
            if offset < len {
              let ch = char_at(offset)
              if ch == '.' && offset + 1 < len && is_digit(char_at(offset + 1)) {
                located_lex_error(
                  loc,
                  "Invalid number literal at line \{loc.line}, col \{loc.col}: leading-zero octal-style integer cannot be followed by a fractional part",
                )
              } else if ch == 'e' || ch == 'E' {
                located_lex_error(
                  loc,
                  "Invalid number literal at line \{loc.line}, col \{loc.col}: leading-zero octal-style integer cannot be followed by an exponent",
                )
              }
            }
            let oct_str = buf.to_string()
            let value = parse_radix_literal(oct_str, 8.0)
            if offset < len && char_at(offset) == 'n' {
              offset += 1
              col += 1
            }
            let raw = String::from_array(chars[start:offset])
            tokens.push(
              @token.Token(
                Number(value),
                loc,
                raw,
                lex_form=NumberLegacyOctalInt,
              ),
            )
            continue
          }
        }
      }
      // Decimal number with optional numeric separators
      let mut prev_underscore = true // Prevent leading underscore
      while offset < len {
        let ch = char_at(offset)
        if is_digit(ch) {
          buf.write_char(ch)
          offset += 1
          col += 1
          prev_underscore = false
        } else if ch == '_' {
          if prev_underscore {
            located_lex_error(
              loc,
              "Numeric separator cannot appear consecutively at line \{loc.line}, col \{col}",
            )
          }
          prev_underscore = true
          offset += 1
          col += 1
        } else {
          break
        }
      }
      // Check for trailing underscore before decimal point
      if prev_underscore && buf.to_string().length() > 0 {
        // Peek if next is not a decimal point
        if offset >= len || char_at(offset) != '.' {
          located_lex_error(
            loc,
            "Numeric separator cannot appear at the end at line \{loc.line}, col \{col - 1}",
          )
        }
      }
      // Decimal part
      if offset < len && char_at(offset) == '.' {
        // Trailing underscore before '.' is actually invalid
        if prev_underscore && buf.to_string().length() > 0 {
          located_lex_error(
            loc,
            "Numeric separator cannot appear before decimal point at line \{loc.line}, col \{col - 1}",
          )
        }
        // Per Annex B §B.1.1, NonOctalDecimalIntegerLiteral participates in
        // DecimalIntegerLiteral, so `08.1` parses but is forbidden in strict.
        // Keep the lex_form so the early-error walker rejects it under
        // "use strict" (matches V8).
        buf.write_char('.')
        offset += 1
        col += 1
        prev_underscore = true // Prevent underscore right after '.'
        while offset < len {
          let ch = char_at(offset)
          if is_digit(ch) {
            buf.write_char(ch)
            offset += 1
            col += 1
            prev_underscore = false
          } else if ch == '_' {
            if prev_underscore {
              located_lex_error(
                loc,
                "Numeric separator cannot appear consecutively at line \{loc.line}, col \{col}",
              )
            }
            prev_underscore = true
            offset += 1
            col += 1
          } else {
            break
          }
        }
        // Check trailing underscore after decimal part
        // (but not if the last char is '.', which means no decimal digits yet - e.g. "0.e1")
        if prev_underscore {
          let num_str_so_far = buf.to_string()
          let last_is_dot = num_str_so_far.length() > 0 &&
            num_str_so_far.to_array()[num_str_so_far.length() - 1] == '.'
          if !last_is_dot {
            located_lex_error(
              loc,
              "Numeric separator cannot appear at the end at line \{loc.line}, col \{col - 1}",
            )
          }
          // Reset prev_underscore since '.' is not actually a separator
          prev_underscore = false
        }
      }
      // Exponent part
      if offset < len && (char_at(offset) == 'e' || char_at(offset) == 'E') {
        // Check for trailing underscore before 'e'
        if prev_underscore && buf.to_string().length() > 0 {
          located_lex_error(
            loc,
            "Numeric separator cannot appear before exponent at line \{loc.line}, col \{col - 1}",
          )
        }
        // Annex B §B.1.1 again: `08e2` parses via DecimalLiteral but the
        // NonOctalDecimalIntegerLiteral integer part is a strict-mode early
        // error. Preserve the lex_form for the walker.
        buf.write_char('e')
        offset += 1
        col += 1
        if offset < len && (char_at(offset) == '+' || char_at(offset) == '-') {
          buf.write_char(char_at(offset))
          offset += 1
          col += 1
        }
        let mut has_exp_digits = false
        prev_underscore = true // Prevent underscore right after e/e+/e-
        while offset < len {
          let ch = char_at(offset)
          if is_digit(ch) {
            buf.write_char(ch)
            offset += 1
            col += 1
            has_exp_digits = true
            prev_underscore = false
          } else if ch == '_' {
            if prev_underscore {
              located_lex_error(
                loc,
                "Numeric separator cannot appear consecutively at line \{loc.line}, col \{col}",
              )
            }
            prev_underscore = true
            offset += 1
            col += 1
          } else {
            break
          }
        }
        if !has_exp_digits {
          located_lex_error(
            loc,
            "Missing exponent digits at line \{loc.line}, col \{col}",
          )
        }
        if prev_underscore {
          located_lex_error(
            loc,
            "Numeric separator cannot appear at the end at line \{loc.line}, col \{col - 1}",
          )
        }
      }
      let num_str = buf.to_string()
      if offset < len && char_at(offset) == 'n' {
        offset += 1
        col += 1
      }
      let raw = String::from_array(chars[start:offset])
      let value = @string.parse_double(num_str) catch {
        _ =>
          located_lex_error(
            loc,
            "Invalid numeric literal at line \{loc.line}, col \{loc.col}",
          )
      }
      let lex_form : @token.LexForm = if is_non_octal_decimal_int {
        NumberNonOctalDecimalInt
      } else {
        LexNormal
      }
      tokens.push(@token.Token(Number(value), loc, raw, lex_form~))
      continue
    }
    // Identifiers / Keywords (including \uXXXX and \u{XXXXX} escapes)
    if starts_identifier(c) {
      let (decoded, has_escape) = scan_identifier(c)
      // Per spec: identifiers formed with unicode escapes must not be
      // treated as keywords. Escaped reserved words are valid as IdentifierName
      // (property keys, member access) but invalid as Identifier (bindings).
      // Emit as Ident and let the parser enforce binding restrictions.
      let kind : @token.TokenKind = if has_escape {
        @token.TokenKind::Ident(decoded)
      } else {
        resolve_keyword(decoded)
      }
      // has_escape=false: loc.offset + decoded.length() is equivalent to utf16_pos()
      // because decoded is the verbatim source span (no \uXXXX escapes change it)
      // and MoonBit String.length() returns UTF-16 length. Keep the formula for
      // clarity over the escape path.
      let end_offset = if has_escape {
        utf16_pos()
      } else {
        loc.offset + decoded.length()
      }
      tokens.push(@token.Token(kind, loc, decoded, end_offset~))
      match kind {
        Function => {
          let follows_dot = tokens.length() >= 2 &&
            tokens[tokens.length() - 2].kind == Dot
          if !follows_dot {
            let in_stmt = if tokens.length() <= 1 {
              true
            } else {
              match tokens[tokens.length() - 2].kind {
                Semicolon | LBrace | Else | Do | Try | Finally => true
                Colon => colon_is_stmt_ctx()
                RBrace => last_rbrace_is_block
                RParen => last_rparen_is_control_flow
                _ => false
              }
            }
            pending_function_is_generator.push(false)
            pending_function_param_depth.push(-1)
            pending_function_is_stmt_pos.push(in_stmt)
          }
        }
        Class => {
          // `class` is a valid property name (e.g. `{ class: fn }`, `obj.class`).
          // Only push a pending class body when it is actually starting a
          // declaration or expression, not when it is a property-name keyword.
          let follows_dot = tokens.length() >= 2 &&
            tokens[tokens.length() - 2].kind == Dot
          let in_object_literal = brace_content_is_block.length() > 0 &&
            !brace_content_is_block[brace_content_is_block.length() - 1]
          if !follows_dot && !in_object_literal {
            let in_stmt = if tokens.length() <= 1 {
              true
            } else {
              match tokens[tokens.length() - 2].kind {
                Semicolon | LBrace | Else | Do | Try | Finally => true
                Colon => colon_is_stmt_ctx()
                RBrace => last_rbrace_is_block
                RParen => last_rparen_is_control_flow
                _ => false
              }
            }
            class_pending.push((in_stmt, paren_depth, brace_depth))
          }
        }
        Yield => last_yield_allows_regex = in_generator_lexer_context()
        _ => ()
      }
      continue
    }
    // Strings
    if c == '"' || c == '\'' {
      let quote = c
      let start = offset
      offset += 1
      col += 1
      let buf = StringBuilder()
      let mut has_legacy_octal_escape = false
      while offset < len && char_at(offset) != quote {
        if char_at(offset) == '\\' && offset + 1 < len {
          offset += 1
          col += 1
          let esc = char_at(offset)
          match esc {
            'n' => buf.write_char('\n')
            't' => buf.write_char('\t')
            'r' => buf.write_char('\r')
            'b' => write_code_point(buf, 8) // backspace
            'v' => write_code_point(buf, 11) // vertical tab
            'f' => write_code_point(buf, 12) // form feed
            '0' | '1' | '2' | '3' | '4' | '5' | '6' | '7' => {
              // Tag this string token with legacy-octal-escape provenance.
              // \0 followed by a non-decimal-digit is the spec-allowed exception (NUL).
              // All other cases (\\1..\\7 always; \\0 followed by 0-9) are legacy.
              if esc == '0' {
                let next_is_decimal_digit = offset + 1 < len &&
                  char_at(offset + 1) >= '0' &&
                  char_at(offset + 1) <= '9'
                if next_is_decimal_digit {
                  has_legacy_octal_escape = true
                }
              } else {
                // \\1..\\7 always tag
                has_legacy_octal_escape = true
              }
              // Legacy octal escape (Annex B, non-strict). Parse 1-3 octal digits.
              let d1 = esc.to_int() - 48
              let next_is_octal = offset + 1 < len &&
                char_at(offset + 1) >= '0' &&
                char_at(offset + 1) <= '7'
              if !next_is_octal {
                write_code_point(buf, d1)
              } else if d1 <= 3 {
                // 0-3: up to two more octal digits
                offset += 1
                col += 1
                let d2 = char_at(offset).to_int() - 48
                let next2_is_octal = offset + 1 < len &&
                  char_at(offset + 1) >= '0' &&
                  char_at(offset + 1) <= '7'
                if next2_is_octal {
                  offset += 1
                  col += 1
                  let d3 = char_at(offset).to_int() - 48
                  write_code_point(buf, d1 * 64 + d2 * 8 + d3)
                } else {
                  write_code_point(buf, d1 * 8 + d2)
                }
              } else {
                // 4-7: exactly one more octal digit
                offset += 1
                col += 1
                let d2 = char_at(offset).to_int() - 48
                write_code_point(buf, d1 * 8 + d2)
              }
            }
            '\\' => buf.write_char('\\')
            '\'' => buf.write_char('\'')
            '"' => buf.write_char('"')
            'x' => {
              // \xHH hex escape — parse exactly 2 hex digits
              offset += 1
              col += 1
              if offset + 1 < len &&
                is_hex_digit(char_at(offset)) &&
                is_hex_digit(char_at(offset + 1)) {
                let hex_str = String::make(1, char_at(offset)) +
                  String::make(1, char_at(offset + 1))
                let cp = parse_hex(hex_str).to_int()
                buf.write_char(cp.unsafe_to_char())
                offset += 2
                col += 2
              } else {
                located_lex_error(
                  make_loc(),
                  "Invalid hexadecimal escape sequence at line \{line}, col \{col}",
                )
              }
              continue
            }
            'u' => {
              offset += 1 // skip 'u'
              col += 1
              let cp = parse_unicode_escape()
              write_code_point(buf, cp)
              continue
            }
            '8' | '9' => {
              // NonOctalDecimalEscapeSequence (Annex B). In non-strict, the backslash
              // is dropped and the digit is preserved. In strict, this is a SyntaxError
              // (handled by the strict-mode validator via the lex_form tag).
              has_legacy_octal_escape = true
              buf.write_char(esc)
            }
            // LineContinuation: \ followed by any LineTerminator (\n, \r, U+2028, U+2029)
            // The backslash and the line terminator are consumed but NOT added to the string value
            _ if is_line_terminator(esc) => {
              if esc == '\r' {
                offset += 1
                if offset < len && char_at(offset) == '\n' {
                  offset += 1 // skip the LF in CRLF
                }
              } else {
                offset += 1
              }
              line += 1
              col = 1
              continue
            }
            _ =>
              // NonEscapeCharacter: the backslash is consumed; the char itself is the value.
              buf.write_char(esc)
          }
          advance_char(esc)
          col += 1
        } else {
          // Only \n (0x0A) and \r (0x0D) terminate string literals.
          // U+2028 and U+2029 are allowed per ES2019 json-superset (§12.9.4).
          let raw_ch = char_at(offset)
          let raw_cp = raw_ch.to_int()
          if raw_cp == 0x0A || raw_cp == 0x0D {
            located_lex_error(
              make_loc(),
              "Unterminated string at line \{line}, col \{col}",
            )
          }
          col += 1
          buf.write_char(raw_ch)
          advance_char(raw_ch)
        }
      }
      if offset >= len {
        located_lex_error(
          loc,
          "Unterminated string at line \{loc.line}, col \{loc.col}",
        )
      }
      offset += 1 // skip closing quote
      col += 1
      let raw = String::from_array(chars[start:offset])
      let lex_form : @token.LexForm = if has_legacy_octal_escape {
        StringLegacyOctalEscape
      } else {
        LexNormal
      }
      tokens.push(@token.Token(String_(buf.to_string()), loc, raw, lex_form~))
      continue
    }
    // Template literals (backtick)
    if c == '`' {
      let tloc = make_loc()
      offset += 1
      col += 1
      let (raw, cooked, has_expr) = scan_template_string()
      if has_expr {
        template_depth_stack.push(1)
        tokens.push(
          @token.Token(
            TemplateHead(raw, cooked),
            tloc,
            "",
            end_offset=utf16_pos(),
          ),
        )
      } else {
        tokens.push(
          @token.Token(
            NoSubTemplate(raw, cooked),
            tloc,
            "",
            end_offset=utf16_pos(),
          ),
        )
      }
      continue
    }
    // Multi-character operators (longest match first)
    // 4-char
    if c == '>' &&
      offset + 3 < len &&
      char_at(offset + 1) == '>' &&
      char_at(offset + 2) == '>' &&
      char_at(offset + 3) == '=' {
      tokens.push(@token.Token(URShiftAssign, loc, ">>>="))
      offset += 4
      col += 4
      continue
    }
    // 3-char
    if c == '=' &&
      offset + 2 < len &&
      char_at(offset + 1) == '=' &&
      char_at(offset + 2) == '=' {
      tokens.push(@token.Token(EqEqEq, loc, "==="))
      offset += 3
      col += 3
      continue
    }
    if c == '!' &&
      offset + 2 < len &&
      char_at(offset + 1) == '=' &&
      char_at(offset + 2) == '=' {
      tokens.push(@token.Token(BangEqEq, loc, "!=="))
      offset += 3
      col += 3
      continue
    }
    if c == '>' &&
      offset + 2 < len &&
      char_at(offset + 1) == '>' &&
      char_at(offset + 2) == '>' {
      tokens.push(@token.Token(URShift, loc, ">>>"))
      offset += 3
      col += 3
      continue
    }
    if c == '>' &&
      offset + 2 < len &&
      char_at(offset + 1) == '>' &&
      char_at(offset + 2) == '=' {
      tokens.push(@token.Token(RShiftAssign, loc, ">>="))
      offset += 3
      col += 3
      continue
    }
    if c == '<' &&
      offset + 2 < len &&
      char_at(offset + 1) == '<' &&
      char_at(offset + 2) == '=' {
      tokens.push(@token.Token(LShiftAssign, loc, "<<="))
      offset += 3
      col += 3
      continue
    }
    // 2-char
    if c == '=' && offset + 1 < len && char_at(offset + 1) == '>' {
      tokens.push(@token.Token(Arrow, loc, "=>"))
      offset += 2
      col += 2
      continue
    }
    if c == '=' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(EqEq, loc, "=="))
      offset += 2
      col += 2
      continue
    }
    if c == '!' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(BangEq, loc, "!="))
      offset += 2
      col += 2
      continue
    }
    if c == '>' && offset + 1 < len && char_at(offset + 1) == '>' {
      tokens.push(@token.Token(RShift, loc, ">>"))
      offset += 2
      col += 2
      continue
    }
    if c == '>' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(GtEq, loc, ">="))
      offset += 2
      col += 2
      continue
    }
    if c == '<' && offset + 1 < len && char_at(offset + 1) == '<' {
      tokens.push(@token.Token(LShift, loc, "<<"))
      offset += 2
      col += 2
      continue
    }
    if c == '<' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(LtEq, loc, "<="))
      offset += 2
      col += 2
      continue
    }
    if c == '+' && offset + 1 < len && char_at(offset + 1) == '+' {
      tokens.push(@token.Token(PlusPlus, loc, "++"))
      offset += 2
      col += 2
      continue
    }
    if c == '+' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(PlusAssign, loc, "+="))
      offset += 2
      col += 2
      continue
    }
    if c == '-' && offset + 1 < len && char_at(offset + 1) == '-' {
      tokens.push(@token.Token(MinusMinus, loc, "--"))
      offset += 2
      col += 2
      continue
    }
    if c == '-' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(MinusAssign, loc, "-="))
      offset += 2
      col += 2
      continue
    }
    if c == '*' && offset + 1 < len && char_at(offset + 1) == '*' {
      if offset + 2 < len && char_at(offset + 2) == '=' {
        tokens.push(@token.Token(StarStarAssign, loc, "**="))
        offset += 3
        col += 3
        continue
      }
      tokens.push(@token.Token(StarStar, loc, "**"))
      offset += 2
      col += 2
      continue
    }
    if c == '*' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(StarAssign, loc, "*="))
      offset += 2
      col += 2
      continue
    }
    if c == '/' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(SlashAssign, loc, "/="))
      offset += 2
      col += 2
      continue
    }
    if c == '%' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(PercentAssign, loc, "%="))
      offset += 2
      col += 2
      continue
    }
    // Logical assignment operators (3-char, must check before 2-char)
    if c == '&' &&
      offset + 2 < len &&
      char_at(offset + 1) == '&' &&
      char_at(offset + 2) == '=' {
      tokens.push(@token.Token(AndAssign, loc, "&&="))
      offset += 3
      col += 3
      continue
    }
    if c == '&' && offset + 1 < len && char_at(offset + 1) == '&' {
      tokens.push(@token.Token(And, loc, "&&"))
      offset += 2
      col += 2
      continue
    }
    if c == '&' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(BitAndAssign, loc, "&="))
      offset += 2
      col += 2
      continue
    }
    if c == '|' &&
      offset + 2 < len &&
      char_at(offset + 1) == '|' &&
      char_at(offset + 2) == '=' {
      tokens.push(@token.Token(OrAssign, loc, "||="))
      offset += 3
      col += 3
      continue
    }
    if c == '|' && offset + 1 < len && char_at(offset + 1) == '|' {
      tokens.push(@token.Token(Or, loc, "||"))
      offset += 2
      col += 2
      continue
    }
    if c == '|' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(BitOrAssign, loc, "|="))
      offset += 2
      col += 2
      continue
    }
    if c == '^' && offset + 1 < len && char_at(offset + 1) == '=' {
      tokens.push(@token.Token(BitXorAssign, loc, "^="))
      offset += 2
      col += 2
      continue
    }
    // Optional chaining (?.) and nullish coalescing (??) and nullish assignment (??=)
    if c == '?' &&
      offset + 2 < len &&
      char_at(offset + 1) == '?' &&
      char_at(offset + 2) == '=' {
      tokens.push(@token.Token(NullishAssign, loc, "??="))
      offset += 3
      col += 3
      continue
    }
    if c == '?' && offset + 1 < len && char_at(offset + 1) == '?' {
      tokens.push(@token.Token(QuestionQuestion, loc, "??"))
      offset += 2
      col += 2
      continue
    }
    if c == '?' && offset + 1 < len && char_at(offset + 1) == '.' {
      // Distinguish from ternary with number: x ? .5 : y
      // ?. is optional chaining only if NOT followed by a digit
      if offset + 2 >= len || !is_digit(char_at(offset + 2)) {
        tokens.push(@token.Token(QuestionDot, loc, "?."))
        offset += 2
        col += 2
        continue
      }
    }
    // Handle } specially for template literal brace-depth tracking
    if c == '}' && template_depth_stack.length() > 0 {
      let top = template_depth_stack.length() - 1
      template_depth_stack[top] = template_depth_stack[top] - 1
      if template_depth_stack[top] == 0 {
        let _ = template_depth_stack.pop()
        let tloc = make_loc()
        offset += 1
        col += 1
        let (raw, cooked, has_expr) = scan_template_string()
        if has_expr {
          template_depth_stack.push(1)
          tokens.push(
            @token.Token(
              TemplateMiddle(raw, cooked),
              tloc,
              "",
              end_offset=utf16_pos(),
            ),
          )
        } else {
          tokens.push(
            @token.Token(
              TemplateTail(raw, cooked),
              tloc,
              "",
              end_offset=utf16_pos(),
            ),
          )
        }
        continue
      }
    }
    // Handle { specially for template literal brace-depth tracking
    if c == '{' && template_depth_stack.length() > 0 {
      let top = template_depth_stack.length() - 1
      template_depth_stack[top] = template_depth_stack[top] + 1
    }
    // .5 style number literals (leading decimal point)
    if c == '.' && offset + 1 < len && is_digit(char_at(offset + 1)) {
      let num_start = offset
      offset += 1 // skip '.'
      col += 1
      while offset < len &&
            (is_digit(char_at(offset)) || char_at(offset) == '_') {
        if char_at(offset) == '_' {
          // Numeric separator must be between digits
          if offset + 1 >= len || !is_digit(char_at(offset + 1)) {
            located_lex_error(
              make_loc(),
              "Numeric separators are not allowed at the end of numeric literals at line \{line}, col \{col}",
            )
          }
        }
        offset += 1
        col += 1
      }
      // Handle exponent part: e.g., .5e10
      if offset < len && (char_at(offset) == 'e' || char_at(offset) == 'E') {
        offset += 1
        col += 1
        if offset < len && (char_at(offset) == '+' || char_at(offset) == '-') {
          offset += 1
          col += 1
        }
        let digit_start = offset
        while offset < len &&
              (is_digit(char_at(offset)) || char_at(offset) == '_') {
          if char_at(offset) == '_' {
            if offset + 1 >= len || !is_digit(char_at(offset + 1)) {
              located_lex_error(
                make_loc(),
                "Numeric separators are not allowed at the end of numeric literals at line \{line}, col \{col}",
              )
            }
          }
          offset += 1
          col += 1
        }
        // Exponent must have at least one digit
        if offset == digit_start {
          located_lex_error(
            make_loc(),
            "Invalid or unexpected token at line \{line}, col \{col}",
          )
        }
      }
      let raw_str = String::from_array(chars[num_start:offset])
      // Remove numeric separators for parsing
      let buf = StringBuilder()
      for ch in raw_str {
        if ch != '_' {
          buf.write_char(ch)
        }
      }
      let num_str = buf.to_string()
      let value = @string.parse_double(num_str) catch {
        _ =>
          located_lex_error(
            make_loc(),
            "Invalid or unexpected token at line \{line}, col \{col}",
          )
      }
      tokens.push(
        @token.Token(Number(value), loc, num_str, end_offset=utf16_pos()),
      )
      continue
    }
    // ... (spread/rest)
    if c == '.' &&
      offset + 2 < len &&
      char_at(offset + 1) == '.' &&
      char_at(offset + 2) == '.' {
      tokens.push(@token.Token(DotDotDot, loc, "..."))
      offset += 3
      col += 3
      continue
    }
    // Private identifier (#name)
    if c == '#' {
      offset += 1
      col += 1
      guard offset < len && starts_identifier(char_at(offset)) else {
        located_lex_error(
          make_loc(),
          "Invalid private name at line \{line}, col \{col}",
        )
      }
      let (name, _) = scan_identifier(char_at(offset))
      tokens.push(
        @token.Token(PrivateName(name), loc, "#" + name, end_offset=utf16_pos()),
      )
      continue
    }

    // Single-character tokens
    let (kind, raw) : (@token.TokenKind, String) = match c {
      '+' => (Plus, "+")
      '-' => (Minus, "-")
      '*' => (Star, "*")
      '/' => (Slash, "/")
      '%' => (Percent, "%")
      '=' => (Assign, "=")
      '!' => (Bang, "!")
      '<' => (Lt, "<")
      '>' => (Gt, ">")
      '&' => (BitAnd, "&")
      '|' => (BitOr, "|")
      '^' => (BitXor, "^")
      '~' => (Tilde, "~")
      '(' => (LParen, "(")
      ')' => (RParen, ")")
      '{' => (LBrace, "{")
      '}' => (RBrace, "}")
      '[' => (LBracket, "[")
      ']' => (RBracket, "]")
      ',' => (Comma, ",")
      ';' => (Semicolon, ";")
      '.' => (Dot, ".")
      ':' => (Colon, ":")
      '?' => (Question, "?")
      _ =>
        located_lex_error(
          loc,
          "Unexpected character '\{c}' at line \{loc.line}, col \{loc.col}",
        )
    }
    tokens.push(@token.Token(kind, loc, raw))
    // Track function bodies and control-flow parens for regex disambiguation.
    match kind {
      Star => {
        let pending_len = pending_function_param_depth.length()
        let follows_function = tokens.length() >= 2 &&
          tokens[tokens.length() - 2].kind == Function
        if pending_len > 0 &&
          pending_function_param_depth[pending_len - 1] == -1 &&
          follows_function {
          pending_function_is_generator[pending_len - 1] = true
        } else if tokens.length() >= 2 {
          let starts_method = match tokens[tokens.length() - 2].kind {
            LBrace | RBrace | Comma | Semicolon | Static => true
            Ident("async") =>
              if tokens.length() >= 3 {
                match tokens[tokens.length() - 3].kind {
                  LBrace | RBrace | Comma | Semicolon | Static => true
                  _ => false
                }
              } else {
                false
              }
            _ => false
          }
          if starts_method {
            pending_function_is_generator.push(true)
            pending_function_param_depth.push(-1)
            pending_function_is_stmt_pos.push(false)
          }
        }
      }
      // Bare ? is exclusively the ternary operator (not ?. or ??).
      // Push brace_depth so the matching : can be identified by depth equality.
      Question => ternary_depths.push(brace_depth)
      Colon | Comma | Semicolon | Assign => {
        if kind == Colon {
          let d_len = ternary_depths.length()
          if d_len > 0 && ternary_depths[d_len - 1] == brace_depth {
            let _ = ternary_depths.pop()
            last_colon_is_ternary = true
          } else {
            last_colon_is_ternary = false
          }
        }
        let pending_len = pending_function_param_depth.length()
        if pending_len > 0 &&
          pending_function_param_depth[pending_len - 1] == -1 {
          let _ = pending_function_is_generator.pop()
          let _ = pending_function_param_depth.pop()
          let _ = pending_function_is_stmt_pos.pop()
        }
      }
      LParen => {
        paren_depth += 1
        // Check if the token before ( is a control-flow keyword
        let is_cf = if tokens.length() >= 2 {
          let prev = tokens[tokens.length() - 2].kind
          match prev {
            If | While | For | Switch => true
            _ => false
          }
        } else {
          false
        }
        paren_is_control_flow.push(is_cf)
        let pending_len = pending_function_param_depth.length()
        if pending_len > 0 &&
          pending_function_param_depth[pending_len - 1] == -1 {
          pending_function_param_depth[pending_len - 1] = paren_depth
        }
      }
      RParen => {
        let closing_depth = paren_depth
        if paren_depth > 0 {
          paren_depth -= 1
        }
        last_rparen_is_control_flow = if paren_is_control_flow.length() > 0 {
          match paren_is_control_flow.pop() {
            Some(v) => v
            None => false
          }
        } else {
          false
        }
        let pending_len = pending_function_param_depth.length()
        if pending_len > 0 &&
          pending_function_param_depth[pending_len - 1] == closing_depth {
          pending_function_param_depth[pending_len - 1] = -2
        }
      }
      LBrace => {
        let pending_len = pending_function_param_depth.length()
        let is_fn_body = pending_len > 0 &&
          pending_function_param_depth[pending_len - 1] == -2
        // Function declaration body (not expression): the function keyword was in statement pos
        let is_fn_decl_body = is_fn_body &&
          pending_function_is_stmt_pos.length() > 0 &&
          pending_function_is_stmt_pos[pending_function_is_stmt_pos.length() - 1]
        // Class body: pop the top of class_pending when paren/brace depth matches.
        // Stack order ensures inner classes (extends clause) are matched before outer ones.
        let c_len = class_pending.length()
        let is_class_body = c_len > 0 &&
          ({
            let top = class_pending[c_len - 1]
            top.1 == paren_depth && top.2 == brace_depth
          })
        let class_body_stmt_pos = if is_class_body {
          let top = class_pending[class_pending.length() - 1]
          let _ = class_pending.pop()
          top.0
        } else {
          false
        }
        // Arrow function body: { follows =>.  Content is statement context (labels, function
        // declarations inside work correctly) but the closing } returns to expression context,
        // so a following / must be division, not regex.
        let is_arrow_body = tokens.length() >= 2 &&
          tokens[tokens.length() - 2].kind == Arrow
        // Block statement: { follows a token that puts us in statement position.
        // Arrow is intentionally excluded — see is_arrow_body above.
        let is_plain_block = if tokens.length() <= 1 {
          true // { is the first token (start of file)
        } else {
          match tokens[tokens.length() - 2].kind {
            Semicolon | LBrace | Else | Do | Try | Finally => true
            Colon => colon_is_stmt_ctx()
            RBrace => last_rbrace_is_block
            RParen => last_rparen_is_control_flow
            _ => false
          }
        }
        let is_block = is_fn_decl_body ||
          (is_class_body && class_body_stmt_pos) ||
          is_plain_block
        // Content is statement context for all non-object-literal braces:
        // declaration/expression fn bodies, class bodies, arrow bodies, and plain blocks.
        let is_content_block = is_fn_body ||
          is_class_body ||
          is_arrow_body ||
          is_plain_block
        brace_is_block.push(is_block)
        brace_content_is_block.push(is_content_block)
        brace_depth += 1
        if is_fn_body {
          let is_gen = pending_function_is_generator[pending_len - 1]
          let _ = pending_function_is_generator.pop()
          let _ = pending_function_param_depth.pop()
          let _ = pending_function_is_stmt_pos.pop()
          function_body_depth.push(brace_depth)
          function_body_is_generator.push(is_gen)
        }
      }
      RBrace => {
        let body_len = function_body_depth.length()
        if body_len > 0 && function_body_depth[body_len - 1] == brace_depth {
          let _ = function_body_depth.pop()
          let _ = function_body_is_generator.pop()
        }
        last_rbrace_is_block = match brace_is_block.pop() {
          Some(v) => v
          None => false
        }
        let _ = brace_content_is_block.pop()
        if brace_depth > 0 {
          brace_depth -= 1
        }
      }
      _ => ()
    }
    offset += 1
    col += 1
  }
  let eof_loc = make_loc()
  tokens.push(@token.Token::eof(eof_loc))
  tokens
}
