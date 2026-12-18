///|
fn Parser::parse_expr(self : Parser) -> @ast.Expr raise Error {
  self.parse_comma()
}

///|
fn Parser::parse_comma(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_assignment()
  while self.at(Comma) {
    let loc = self.advance().loc
    let right = self.parse_assignment()
    left = Comma(left, right, loc)
  }
  left
}

// Strip nested Groupings and return Some(call_expr) if the innermost is a Call.

///|
fn inner_call_of_grouping(expr : @ast.Expr) -> @ast.Expr? {
  match expr {
    Grouping(inner, _) => inner_call_of_grouping(inner)
    Call(_, _, _) => Some(expr)
    _ => None
  }
}

///|
fn Parser::at_arrow_without_line_terminator(self : Parser) -> Bool {
  self.at(Arrow) &&
  self.pos > 0 &&
  self.tokens[self.pos - 1].loc.line == self.peek().loc.line
}

///|
fn Parser::parse_assignment(self : Parser) -> @ast.Expr raise Error {
  // yield expression in generator context (very low precedence, near assignment)
  if self.at(Yield) && self.in_generator() {
    return self.parse_yield_expr()
  }
  // Check for async arrow functions (async arrows are assignment-level)
  // async function expressions are handled in parse_primary
  if self.peek_kind() is Ident("async") {
    let async_line = self.tokens[self.pos].loc.line
    // async arrow: async [no LT] ident =>
    if self.peek_kind_at(1) is Ident(_) &&
      self.tokens[self.pos + 1].loc.line == async_line &&
      self.peek_kind_at(2) == Arrow &&
      self.tokens[self.pos + 2].loc.line == async_line {
      let loc = self.advance().loc // consume 'async'
      let start = loc.offset
      let name = self.expect_ident()
      let _ = self.advance() // consume =>
      let body = self.parse_arrow_body(is_async=true)
      return AsyncArrowFunc([name], body, loc, self.consume_source_text(start))
    }
    // async arrow with parens: async [no LT] ( ... ) =>
    if self.peek_kind_at(1) == LParen &&
      self.tokens[self.pos + 1].loc.line == async_line {
      let saved_pos = self.pos
      let async_loc = self.advance().loc // consume 'async'
      let start = async_loc.offset
      // Try extended params parse
      let try_ext : (Array[@ast.Param], String?)? = Some(
        self.parse_params_ext(),
      ) catch {
        LocatedSyntaxError(message=_, token=_)
        | @errors.SyntaxError(_)
        | Failure::Failure(_) => None
        e => raise e
      }
      match try_ext {
        Some((ext_params, rest_param)) =>
          if self.at_arrow_without_line_terminator() {
            let _ = self.advance() // consume =>
            let body = self.parse_arrow_body(is_async=true)
            let has_ext = rest_param is Some(_) ||
              ext_params
              .iter()
              .any(fn(p) { p.default_val is Some(_) || p.pattern is Some(_) })
            if has_ext {
              return AsyncArrowFuncExt(
                ext_params,
                rest_param,
                body,
                async_loc,
                self.consume_source_text(start),
              )
            } else {
              let param_names = ext_params.map(fn(p) { p.name })
              return AsyncArrowFunc(
                param_names,
                body,
                async_loc,
                self.consume_source_text(start),
              )
            }
          } else {
            // Not an arrow, backtrack
            self.pos = saved_pos
          }
        None => self.pos = saved_pos
      }
    }
  }
  // Check for single-param arrow: ident => ...
  match self.peek_kind() {
    Ident(name) =>
      match self.peek_kind_at(1) {
        Arrow if self.tokens[self.pos + 1].loc.line == self.peek().loc.line => {
          let loc = self.advance().loc // consume ident
          let start = loc.offset
          let _ = self.advance() // consume =>
          let body = self.parse_arrow_body()
          return ArrowFunc([name], body, loc, self.consume_source_text(start))
        }
        _ => ()
      }
    Get | Set | From | As => {
      let name : String = match self.peek_kind() {
        Get => "get"
        Set => "set"
        From => "from"
        As => "as"
        _ => abort("unreachable")
      }
      match self.peek_kind_at(1) {
        Arrow if self.tokens[self.pos + 1].loc.line == self.peek().loc.line => {
          let loc = self.advance().loc // consume keyword
          let start = loc.offset
          let _ = self.advance() // consume =>
          let body = self.parse_arrow_body()
          return ArrowFunc([name], body, loc, self.consume_source_text(start))
        }
        _ => ()
      }
    }
    _ => ()
  }
  // Try to parse arrow function with extended params: (a = 1, ...rest) => ...
  // We detect LParen and tentatively try parse_params_ext
  if self.at(LParen) {
    let saved_pos = self.pos
    let start = self.peek().loc.offset
    // Try extended params parse
    let try_ext : (Array[@ast.Param], String?)? = Some(self.parse_params_ext()) catch {
      _ => None
    }
    match try_ext {
      Some((ext_params, rest_param)) =>
        if self.at_arrow_without_line_terminator() {
          // Check if this has defaults or rest
          let has_ext = rest_param is Some(_) ||
            ext_params
            .iter()
            .any(fn(p) { p.default_val is Some(_) || p.pattern is Some(_) })
          if has_ext {
            let loc = self.advance().loc // consume =>
            let body = self.parse_arrow_body()
            return ArrowFuncExt(
              ext_params,
              rest_param,
              body,
              loc,
              self.consume_source_text(start),
            )
          } else {
            // Simple arrow func, extract names
            let loc = self.advance().loc // consume =>
            let param_names = ext_params.map(fn(p) { p.name })
            let body = self.parse_arrow_body()
            return ArrowFunc(
              param_names,
              body,
              loc,
              self.consume_source_text(start),
            )
          }
        } else {
          // Not an arrow function, backtrack
          self.pos = saved_pos
        }
      None => self.pos = saved_pos
    }
  }
  let expr = self.parse_ternary()
  // Only a parenthesized parameter list can reach this fallback. In
  // particular, an arbitrary conditional expression must not be reinterpreted
  // as arrow parameters.
  if self.at_arrow_without_line_terminator() {
    match expr {
      Grouping(_, _) => {
        let loc = self.advance().loc // consume =>
        // Try simple params first, fall back to extended params for defaults/destructuring
        let simple_params : Array[String]? = Some(
          extract_arrow_params(expr, self.prev_token().loc),
        ) catch {
          _ => None
        }
        match simple_params {
          Some(params) => {
            let body = self.parse_arrow_body()
            return ArrowFunc(params, body, loc, None)
          }
          None => {
            let (ext_params, rest_param) = expr_to_ext_arrow_params(
              expr,
              self.prev_token().loc,
            )
            let body = self.parse_arrow_body()
            return ArrowFuncExt(ext_params, rest_param, body, loc, None)
          }
        }
      }
      _ => ()
    }
  }
  // Plain assignment
  if self.at(Assign) {
    let loc = self.advance().loc
    let value = self.parse_assignment()
    match expr {
      Ident(name, _) => return Assign(name, value, loc)
      Member(obj, prop, _) => return MemberAssign(obj, prop, value, loc)
      PrivateMember(obj, name, _) =>
        return PrivateMemberAssign(obj, name, value, loc)
      ComputedMember(obj, key, _) => return ComputedAssign(obj, key, value, loc)
      SuperMember(prop, _) => return SuperMemberAssign(prop, value, loc)
      SuperComputedMember(key, _) => return SuperComputedAssign(key, value, loc)
      ArrayLit(_, _) | ObjectLit(_, _) => {
        let pattern = expr_to_pattern(expr, loc)
        return DestructureAssign(pattern, value, loc)
      }
      Call(_, _, _) => return WebCompatCallAssign(expr, value, loc)
      Grouping(_, _) =>
        match inner_call_of_grouping(expr) {
          Some(call_expr) => return WebCompatCallAssign(call_expr, value, loc)
          None =>
            located_syntax_error_at(
              loc,
              "Invalid assignment target at line \{loc.line}, col \{loc.col}",
            )
        }
      _ =>
        located_syntax_error_at(
          loc,
          "Invalid assignment target at line \{loc.line}, col \{loc.col}",
        )
    }
  }
  // Compound assignment
  let compound_op : @ast.CompoundOp? = match self.peek_kind() {
    PlusAssign => Some(AddAssign)
    MinusAssign => Some(SubAssign)
    StarAssign => Some(MulAssign)
    StarStarAssign => Some(@ast.ExpAssign)
    SlashAssign => Some(DivAssign)
    PercentAssign => Some(ModAssign)
    BitAndAssign => Some(@ast.BitAndAssign)
    BitOrAssign => Some(@ast.BitOrAssign)
    BitXorAssign => Some(@ast.BitXorAssign)
    LShiftAssign => Some(@ast.LShiftAssign)
    RShiftAssign => Some(@ast.RShiftAssign)
    URShiftAssign => Some(@ast.URShiftAssign)
    AndAssign => Some(@ast.LogicalAndAssign)
    OrAssign => Some(@ast.LogicalOrAssign)
    NullishAssign => Some(@ast.NullishAssign)
    _ => None
  }
  match compound_op {
    Some(op) => {
      let loc = self.advance().loc
      let value = self.parse_assignment()
      CompoundAssign(op, expr, value, loc)
    }
    None => expr
  }
}

///|
fn Parser::parse_ternary(self : Parser) -> @ast.Expr raise Error {
  let expr = self.parse_or()
  if self.at(Question) {
    let loc = self.advance().loc
    let then_expr = self.parse_assignment()
    let _ = self.expect(Colon)
    let else_expr = self.parse_assignment()
    Ternary(expr, then_expr, else_expr, loc)
  } else {
    expr
  }
}

///|
fn Parser::parse_or(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_and()
  let mut seen_nullish = false
  let mut seen_or = false
  while self.at(Or) || self.at(QuestionQuestion) {
    let is_nullish = self.at(QuestionQuestion)
    // Check for illegal mixing of ?? with ||
    if is_nullish && seen_or {
      located_syntax_error(
        self.peek(),
        "Cannot mix nullish coalescing (??) with logical OR (||) without parentheses",
      )
    }
    if !is_nullish && seen_nullish {
      located_syntax_error(
        self.peek(),
        "Cannot mix logical OR (||) with nullish coalescing (??) without parentheses",
      )
    }
    if is_nullish {
      seen_nullish = true
      // Check if left contains && - this means "a && b ?? c" pattern
      match left {
        Binary(@ast.And, _, _, _) =>
          located_syntax_error(
            self.peek(),
            "Cannot mix logical AND (&&) with nullish coalescing (??) without parentheses",
          )
        _ => ()
      }
    } else {
      seen_or = true
    }
    let loc = self.advance().loc
    let right = self.parse_and()
    // Also check if right contains && when using ??
    if is_nullish {
      match right {
        Binary(@ast.And, _, _, _) =>
          located_syntax_error(
            self.prev_token(),
            "Cannot mix nullish coalescing (??) with logical AND (&&) without parentheses",
          )
        _ => ()
      }
    }
    if is_nullish {
      left = Binary(@ast.NullishCoalesce, left, right, loc)
    } else {
      left = Binary(@ast.Or, left, right, loc)
    }
  }
  left
}

///|
fn Parser::parse_and(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_bitwise_or()
  while self.at(And) {
    let loc = self.advance().loc
    let right = self.parse_bitwise_or()
    left = Binary(@ast.And, left, right, loc)
  }
  left
}

///|
fn Parser::parse_bitwise_or(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_bitwise_xor()
  while self.at(BitOr) {
    let loc = self.advance().loc
    let right = self.parse_bitwise_xor()
    left = Binary(@ast.BitOr, left, right, loc)
  }
  left
}

///|
fn Parser::parse_bitwise_xor(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_bitwise_and()
  while self.at(BitXor) {
    let loc = self.advance().loc
    let right = self.parse_bitwise_and()
    left = Binary(@ast.BitXor, left, right, loc)
  }
  left
}

///|
fn Parser::parse_bitwise_and(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_equality()
  while self.at(BitAnd) {
    let loc = self.advance().loc
    let right = self.parse_equality()
    left = Binary(@ast.BitAnd, left, right, loc)
  }
  left
}

///|
fn Parser::parse_equality(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_relational()
  while true {
    let op : @ast.BinOp? = match self.peek_kind() {
      EqEq => Some(@ast.EqEq)
      EqEqEq => Some(@ast.EqEqEq)
      BangEq => Some(@ast.NotEq)
      BangEqEq => Some(@ast.NotEqEq)
      _ => None
    }
    match op {
      Some(op) => {
        let loc = self.advance().loc
        let right = self.parse_relational()
        left = Binary(op, left, right, loc)
      }
      None => break
    }
  }
  left
}

///|
fn Parser::parse_relational(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_shift()
  while true {
    let op : @ast.BinOp? = match self.peek_kind() {
      Lt => Some(@ast.Lt)
      Gt => Some(@ast.Gt)
      LtEq => Some(@ast.LtEq)
      GtEq => Some(@ast.GtEq)
      In => Some(@ast.In)
      Instanceof => Some(@ast.Instanceof)
      _ => None
    }
    match op {
      Some(op) => {
        let loc = self.advance().loc
        let right = self.parse_shift()
        left = Binary(op, left, right, loc)
      }
      None => break
    }
  }
  left
}

///|
fn Parser::parse_shift(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_additive()
  while true {
    let op : @ast.BinOp? = match self.peek_kind() {
      LShift => Some(@ast.LShift)
      RShift => Some(@ast.RShift)
      URShift => Some(@ast.URShift)
      _ => None
    }
    match op {
      Some(op) => {
        let loc = self.advance().loc
        let right = self.parse_additive()
        left = Binary(op, left, right, loc)
      }
      None => break
    }
  }
  left
}

///|
fn Parser::parse_additive(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_multiplicative()
  while true {
    let op : @ast.BinOp? = match self.peek_kind() {
      Plus => Some(@ast.Add)
      Minus => Some(@ast.Sub)
      _ => None
    }
    match op {
      Some(op) => {
        let loc = self.advance().loc
        let right = self.parse_multiplicative()
        left = Binary(op, left, right, loc)
      }
      None => break
    }
  }
  left
}

///|
fn Parser::parse_multiplicative(self : Parser) -> @ast.Expr raise Error {
  let mut left = self.parse_exponentiation()
  while true {
    let op : @ast.BinOp? = match self.peek_kind() {
      Star => Some(@ast.Mul)
      Slash => Some(@ast.Div)
      Percent => Some(@ast.Mod)
      _ => None
    }
    match op {
      Some(op) => {
        let loc = self.advance().loc
        let right = self.parse_exponentiation()
        left = Binary(op, left, right, loc)
      }
      None => break
    }
  }
  left
}

///|
fn Parser::parse_exponentiation(self : Parser) -> @ast.Expr raise Error {
  let base = self.parse_unary()
  if self.at(StarStar) {
    // Check for unary operator on LHS - this is a syntax error in JS
    // Per ES spec, all unary operators (not just -, !, ~) are disallowed
    match base {
      Unary(op, _, _) =>
        match op {
          @ast.Neg
          | @ast.Pos
          | @ast.Not
          | @ast.BitNot
          | @ast.Typeof
          | @ast.Void
          | @ast.Delete =>
            located_syntax_error(
              self.prev_token(),
              "Unary operator used immediately before exponentiation expression. Parentheses must be used to disambiguate.",
            )
        }
      _ => ()
    }
    let loc = self.advance().loc
    // Right-associative: parse right side with exponentiation precedence
    let exp = self.parse_exponentiation()
    Binary(@ast.Exp, base, exp, loc)
  } else {
    base
  }
}

///|
fn Parser::parse_unary(self : Parser) -> @ast.Expr raise Error {
  // await expression in async context
  if self.peek_kind() is Ident("await") && self.in_async() {
    let tok = self.advance() // consume 'await'
    let expr = self.parse_unary()
    return AwaitExpr(expr, tok.loc)
  }
  match self.peek_kind() {
    Plus => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      Unary(@ast.Pos, expr, loc)
    }
    Minus => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      Unary(@ast.Neg, expr, loc)
    }
    Bang => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      Unary(@ast.Not, expr, loc)
    }
    Typeof => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      Unary(@ast.Typeof, expr, loc)
    }
    Void => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      Unary(@ast.Void, expr, loc)
    }
    Delete => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      Unary(@ast.Delete, expr, loc)
    }
    Tilde => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      Unary(@ast.BitNot, expr, loc)
    }
    PlusPlus => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      UpdateExpr(@ast.Increment, expr, true, loc)
    }
    MinusMinus => {
      let loc = self.advance().loc
      let expr = self.parse_unary()
      UpdateExpr(@ast.Decrement, expr, true, loc)
    }
    _ => self.parse_postfix()
  }
}

///|
fn Parser::parse_postfix(self : Parser) -> @ast.Expr raise Error {
  let expr = self.parse_call()
  // [no LineTerminator here] — postfix ++/-- must be on the same line as the operand
  let prev_line = self.tokens[self.pos - 1].loc.line
  match self.peek_kind() {
    PlusPlus =>
      if self.peek().loc.line == prev_line {
        let loc = self.advance().loc
        UpdateExpr(@ast.Increment, expr, false, loc)
      } else {
        expr
      }
    MinusMinus =>
      if self.peek().loc.line == prev_line {
        let loc = self.advance().loc
        UpdateExpr(@ast.Decrement, expr, false, loc)
      } else {
        expr
      }
    _ => expr
  }
}

///|
fn Parser::parse_call(self : Parser) -> @ast.Expr raise Error {
  let mut expr = self.parse_primary()
  // Track if we're in an optional chain - once we see ?., all subsequent
  // member/computed/call accesses in the chain should short-circuit
  let mut in_optional_chain = false
  while true {
    if self.at(LParen) {
      let loc = self.advance().loc
      let args : Array[@ast.Expr] = []
      if !self.at(RParen) {
        if self.at(DotDotDot) {
          let sloc = self.advance().loc
          args.push(SpreadExpr(self.parse_assignment(), sloc))
        } else {
          args.push(self.parse_assignment())
        }
        while self.eat(Comma) {
          // Trailing comma support: if we see ) after comma, stop
          if self.at(RParen) {
            break
          }
          if self.at(DotDotDot) {
            let sloc = self.advance().loc
            args.push(SpreadExpr(self.parse_assignment(), sloc))
          } else {
            args.push(self.parse_assignment())
          }
        }
      }
      let _ = self.expect(RParen)
      // A plain `()` after an optional member is not itself optional:
      // `obj?.missing(arg)` still evaluates `arg` and throws when `missing`
      // is not callable. The call remains part of the chain only for a
      // previously-nullish receiver, which evaluators handle from the
      // `Call(OptionalMember(...))` shape.
      expr = Call(expr, args, loc)
    } else if self.at(Dot) {
      let _ = self.advance()
      let loc = self.peek().loc
      if self.peek_kind() is PrivateName(name) {
        let _ = self.advance()
        if in_optional_chain {
          expr = ChainPrivateMember(expr, name, loc)
        } else {
          expr = PrivateMember(expr, name, loc)
        }
      } else {
        let name = self.expect_ident_name()
        if in_optional_chain {
          expr = ChainMember(expr, name, loc)
        } else {
          expr = Member(expr, name, loc)
        }
      }
    } else if self.at(LBracket) {
      let loc = self.advance().loc
      let key = self.parse_expr()
      let _ = self.expect(RBracket)
      if in_optional_chain {
        expr = ChainComputedMember(expr, key, loc)
      } else {
        expr = ComputedMember(expr, key, loc)
      }
    } else if self.peek_kind() is NoSubTemplate(_) ||
      self.peek_kind() is TemplateHead(_) {
      // Tagged template: tag`string` or tag`str${expr}str`
      if in_optional_chain {
        located_syntax_error(self.peek(), "Bad_optional_template")
      }
      let tloc = self.peek().loc
      match self.peek_kind() {
        NoSubTemplate(raw, cooked) => {
          let _ = self.advance()
          expr = TaggedTemplate(expr, [(raw, cooked)], [], tloc)
        }
        TemplateHead(raw, cooked) => {
          let _ = self.advance()
          let quasis : Array[(String, String?)] = [(raw, cooked)]
          let exprs : Array[@ast.Expr] = []
          while true {
            exprs.push(self.parse_expr())
            match self.peek_kind() {
              TemplateMiddle(raw2, cooked2) => {
                let _ = self.advance()
                quasis.push((raw2, cooked2))
              }
              TemplateTail(raw2, cooked2) => {
                let _ = self.advance()
                quasis.push((raw2, cooked2))
                break
              }
              _ => {
                let t = self.peek()
                located_syntax_error(
                  t,
                  "Expected template continuation, got \{t.kind} at line \{t.loc.line}, col \{t.loc.col}",
                )
              }
            }
          }
          expr = TaggedTemplate(expr, quasis, exprs, tloc)
        }
        _ => ()
      }
    } else if self.at(QuestionDot) {
      // Optional chaining: ?. - start/continue optional chain
      in_optional_chain = true
      let loc = self.advance().loc
      if self.at(LParen) {
        // Optional call: obj?.(args)
        let _ = self.advance()
        let args : Array[@ast.Expr] = []
        if !self.at(RParen) {
          if self.at(DotDotDot) {
            let sloc = self.advance().loc
            args.push(SpreadExpr(self.parse_assignment(), sloc))
          } else {
            args.push(self.parse_assignment())
          }
          while self.eat(Comma) {
            if self.at(RParen) {
              break
            }
            if self.at(DotDotDot) {
              let sloc = self.advance().loc
              args.push(SpreadExpr(self.parse_assignment(), sloc))
            } else {
              args.push(self.parse_assignment())
            }
          }
        }
        let _ = self.expect(RParen)
        expr = OptionalCall(expr, args, loc)
      } else if self.at(LBracket) {
        // Optional computed member: obj?.[expr]
        let _ = self.advance()
        let key = self.parse_expr()
        let _ = self.expect(RBracket)
        expr = OptionalComputedMember(expr, key, loc)
      } else if self.peek_kind() is PrivateName(name) {
        // Optional private member: obj?.#prop
        let _ = self.advance()
        expr = OptionalPrivateMember(expr, name, loc)
      } else {
        // Optional member: obj?.prop
        let name = self.expect_ident_name()
        expr = OptionalMember(expr, name, loc)
      }
    } else {
      break
    }
  }
  expr
}

///|
fn Parser::parse_primary(self : Parser) -> @ast.Expr raise Error {
  let tok = self.peek()
  match tok.kind {
    Number(n) => {
      let _ = self.advance()
      NumberLit(n, tok.lex_form, tok.loc)
    }
    String_(s) => {
      let _ = self.advance()
      // has_escape = true if the raw token contains escape sequences
      let has_escape = tok.raw.length() != s.length() + 2
      StringLit(s, has_escape, tok.lex_form, tok.loc)
    }
    True => {
      let _ = self.advance()
      BoolLit(true, tok.loc)
    }
    False => {
      let _ = self.advance()
      BoolLit(false, tok.loc)
    }
    Null => {
      let _ = self.advance()
      NullLit(tok.loc)
    }
    Undefined => {
      let _ = self.advance()
      // `undefined` is NOT a reserved word in JS — it's a global property.
      // Parse it as an identifier so that assignment/delete follow spec behavior.
      Ident("undefined", tok.loc)
    }
    Ident(name) =>
      // async function expression: async [no LT] function
      if name == "async" && self.is_async_function() {
        self.parse_async_func_expr()
      } else {
        let _ = self.advance()
        Ident(name, tok.loc)
      }
    PrivateName(name) => {
      if self.class_body_depth == 0 {
        located_syntax_error(
          self.prev_token(),
          "Private identifier '#\{name}' cannot be used outside a class body",
        )
      }
      let _ = self.advance()
      PrivateIdent(name, tok.loc)
    }
    Get => {
      let _ = self.advance()
      Ident("get", tok.loc)
    }
    Let => {
      let _ = self.advance()
      Ident("let", tok.loc)
    }
    Set => {
      let _ = self.advance()
      Ident("set", tok.loc)
    }
    From => {
      let _ = self.advance()
      Ident("from", tok.loc)
    }
    As => {
      let _ = self.advance()
      Ident("as", tok.loc)
    }
    Of => {
      let _ = self.advance()
      Ident("of", tok.loc)
    }
    Static => {
      let _ = self.advance()
      Ident("static", tok.loc)
    }
    Yield =>
      // Outside generator context, yield is a valid identifier unless this
      // grammar production forbids Yield as an IdentifierReference.
      if !self.in_generator() && self.allow_yield_identifier() {
        let _ = self.advance()
        Ident("yield", tok.loc)
      } else {
        located_syntax_error(
          tok,
          "Unexpected yield in primary expression at line \{tok.loc.line}, col \{tok.loc.col}",
        )
      }
    This => {
      let _ = self.advance()
      ThisExpr(tok.loc)
    }
    New => self.parse_new_expr()
    LParen => {
      let _ = self.advance()
      // Valid empty-parameter arrows are recognized at assignment-expression
      // precedence before primary-expression parsing. Empty grouping is invalid.
      if self.at(RParen) {
        located_syntax_error(
          tok,
          "Unexpected ) at line \{tok.loc.line}, col \{tok.loc.col}",
        )
      }
      let expr = self.parse_expr()
      let _ = self.expect(RParen)
      Grouping(expr, tok.loc)
    }
    LBracket => self.parse_array_literal()
    LBrace => self.parse_object_literal()
    Function => self.parse_func_expr()
    Class => self.parse_class_expr()
    Super => self.parse_super_expr()
    NoSubTemplate(raw, cooked) => {
      let _ = self.advance()
      TemplateLit([(raw, cooked)], [], tok.loc)
    }
    TemplateHead(raw, cooked) => {
      let _ = self.advance()
      let quasis : Array[(String, String?)] = [(raw, cooked)]
      let exprs : Array[@ast.Expr] = []
      while true {
        exprs.push(self.parse_expr())
        match self.peek_kind() {
          TemplateMiddle(raw2, cooked2) => {
            let _ = self.advance()
            quasis.push((raw2, cooked2))
          }
          TemplateTail(raw2, cooked2) => {
            let _ = self.advance()
            quasis.push((raw2, cooked2))
            break
          }
          _ => {
            let t = self.peek()
            located_syntax_error(
              t,
              "Expected template continuation, got \{t.kind} at line \{t.loc.line}, col \{t.loc.col}",
            )
          }
        }
      }
      TemplateLit(quasis, exprs, tok.loc)
    }
    Regex(pattern, flags) => {
      let _ = self.advance()
      RegexLit(pattern, flags, tok.loc)
    }
    _ =>
      located_syntax_error(
        tok,
        "Unexpected token \{tok.kind} at line \{tok.loc.line}, col \{tok.loc.col}",
      )
  }
}

///|
fn Parser::parse_new_expr(self : Parser) -> @ast.Expr raise Error {
  let loc = self.advance().loc // consume 'new'
  // Check for new.target meta-property
  if self.at(Dot) {
    match self.peek_kind_at(1) {
      Ident("target") => {
        let _ = self.advance() // consume '.'
        let _ = self.advance() // consume 'target'
        return NewTargetExpr(loc)
      }
      _ => ()
    }
  }
  // Parse constructor — allow member access (new Foo.Bar())
  let mut callee = self.parse_primary()
  while self.at(Dot) || self.at(LBracket) {
    if self.at(Dot) {
      let _ = self.advance()
      let name = self.expect_ident_name()
      let mloc = self.peek().loc
      callee = Member(callee, name, mloc)
    } else {
      let mloc = self.advance().loc
      let key = self.parse_expr()
      let _ = self.expect(RBracket)
      callee = ComputedMember(callee, key, mloc)
    }
  }
  // Optional argument list
  let args : Array[@ast.Expr] = []
  if self.at(LParen) {
    let _ = self.advance()
    if !self.at(RParen) {
      if self.at(DotDotDot) {
        let sloc = self.advance().loc
        args.push(SpreadExpr(self.parse_assignment(), sloc))
      } else {
        args.push(self.parse_assignment())
      }
      while self.eat(Comma) {
        if self.at(RParen) {
          break
        }
        if self.at(DotDotDot) {
          let sloc = self.advance().loc
          args.push(SpreadExpr(self.parse_assignment(), sloc))
        } else {
          args.push(self.parse_assignment())
        }
      }
    }
    let _ = self.expect(RParen)
  }
  NewExpr(callee, args, loc)
}

///|
fn Parser::parse_array_literal(self : Parser) -> @ast.Expr raise Error {
  let loc = self.advance().loc // consume '['
  let elements : Array[@ast.Expr] = []
  while !self.at(RBracket) && !self.at(EOF) {
    // Handle elisions: [1,,3] or [,,] - consecutive commas create holes
    if self.at(Comma) {
      elements.push(ArrayHole(self.peek().loc))
      let _ = self.advance() // consume comma
      continue
    }
    if self.at(DotDotDot) {
      let sloc = self.advance().loc
      elements.push(SpreadExpr(self.parse_assignment(), sloc))
    } else {
      elements.push(self.parse_assignment())
    }
    if !self.at(RBracket) {
      if self.at(Comma) {
        let _ = self.advance()
        // consume comma
      }
    }
  }
  let _ = self.expect(RBracket)
  ArrayLit(elements, loc)
}

///|
fn Parser::parse_object_literal(self : Parser) -> @ast.Expr raise Error {
  let loc = self.advance().loc // consume '{'
  let props : Array[@ast.Property] = []
  while !self.at(RBrace) && !self.at(EOF) {
    // Check for spread property: { ...expr }
    if self.at(DotDotDot) {
      let _ = self.advance()
      let expr = self.parse_assignment()
      props.push(@ast.Property::Spread(expr))
      if !self.at(RBrace) {
        if self.at(Comma) {
          let _ = self.advance()
        }
      }
      continue
    }
    // Check for async method: { async method() { ... } } or { async *gen() { ... } }
    let obj_member_start = self.peek().loc.offset
    let mut obj_is_async = false
    if self.peek_kind() is Ident("async") {
      let async_line = self.tokens[self.pos].loc.line
      match self.peek_kind_at(1) {
        // async is itself the property name (shorthand, colon, method, etc.)
        Colon | Comma | RBrace | LParen | Assign => ()
        // async followed by another token on the same line = async modifier
        _ =>
          if self.tokens[self.pos + 1].loc.line == async_line {
            let _ = self.advance() // consume 'async'
            obj_is_async = true
          }
      }
    }
    // Check for generator method: { *gen() { yield 1; } }
    if self.at(Star) {
      let _ = self.advance() // consume '*'
      // Parse the method name
      let (gen_prop_key, gen_key_name, gen_computed) : (
        @ast.PropKey,
        String,
        Bool,
      ) = match self.peek_kind() {
        Ident(name) => {
          let kloc = self.advance().loc
          (Static(name, @token.LexForm::LexNormal, kloc), name, false)
        }
        String_(s) => {
          let tok2 = self.advance()
          (Static(s, tok2.lex_form, tok2.loc), s, false)
        }
        Number(n) => {
          let tok2 = self.advance()
          let kloc = tok2.loc
          let i = n.to_int()
          let name = if i.to_double() == n {
            i.to_string()
          } else {
            n.to_string()
          }
          (Static(name, tok2.lex_form, kloc), name, false)
        }
        LBracket => {
          let _ = self.advance()
          let expr = self.parse_assignment()
          let _ = self.expect(RBracket)
          (Computed(expr), "", true)
        }
        _ => {
          let kw_name : String? = match self.peek_kind() {
            Get => Some("get")
            Set => Some("set")
            Let => Some("let")
            Const => Some("const")
            Var => Some("var")
            Function => Some("function")
            Return => Some("return")
            If => Some("if")
            Else => Some("else")
            While => Some("while")
            For => Some("for")
            Break => Some("break")
            Continue => Some("continue")
            True => Some("true")
            False => Some("false")
            Null => Some("null")
            Undefined => Some("undefined")
            Typeof => Some("typeof")
            Throw => Some("throw")
            Try => Some("try")
            Catch => Some("catch")
            Finally => Some("finally")
            New => Some("new")
            This => Some("this")
            Switch => Some("switch")
            Case => Some("case")
            Default => Some("default")
            Void => Some("void")
            Delete => Some("delete")
            Do => Some("do")
            In => Some("in")
            Instanceof => Some("instanceof")
            Of => Some("of")
            Class => Some("class")
            Extends => Some("extends")
            Super => Some("super")
            Static => Some("static")
            Import => Some("import")
            Export => Some("export")
            From => Some("from")
            As => Some("as")
            Yield => Some("yield")
            _ => None
          }
          match kw_name {
            Some(name) => {
              let kloc = self.advance().loc
              (Static(name, @token.LexForm::LexNormal, kloc), name, false)
            }
            None => {
              let t = self.peek()
              located_syntax_error(
                t,
                "Expected method name after * at line \{t.loc.line}, col \{t.loc.col}",
              )
            }
          }
        }
      }
      // Parse generator method params and body
      let gen_mloc = self.peek().loc
      let gen_start = obj_member_start
      let gen_saved_pos = self.pos
      let gen_name = if gen_computed { None } else { Some(gen_key_name) }
      let gen_func_data : @ast.Expr = try {
        let params = self.parse_params()
        self.push_generator_context(true)
        self.push_async_context(obj_is_async)
        let body = self.parse_block_body()
        self.pop_async_context()
        self.pop_generator_context()
        if obj_is_async {
          @ast.Expr::AsyncGeneratorExpr(
            gen_name,
            params,
            body,
            gen_mloc,
            self.consume_source_text(gen_start),
          )
        } else {
          @ast.Expr::GeneratorExpr(
            gen_name,
            params,
            body,
            gen_mloc,
            self.consume_source_text(gen_start),
          )
        }
      } catch {
        Failure::Failure(msg) =>
          if msg == "REST_PARAM_FOUND" ||
            msg == "DEFAULT_PARAM_FOUND" ||
            msg == "DESTRUCTURE_PARAM_FOUND" {
            self.pos = gen_saved_pos
            let (ext_params, rest_param) = self.parse_params_ext()
            self.push_generator_context(true)
            self.push_async_context(obj_is_async)
            let body = self.parse_block_body()
            self.pop_async_context()
            self.pop_generator_context()
            if obj_is_async {
              AsyncGeneratorExprExt(
                gen_name,
                ext_params,
                rest_param,
                body,
                gen_mloc,
                self.consume_source_text(gen_start),
              )
            } else {
              GeneratorExprExt(
                gen_name,
                ext_params,
                rest_param,
                body,
                gen_mloc,
                self.consume_source_text(gen_start),
              )
            }
          } else {
            located_syntax_error(self.prev_token(), msg)
          }
        e => raise e
      }
      props.push(@ast.Property::Method(gen_prop_key, gen_func_data))
      if !self.at(RBrace) {
        if self.at(Comma) {
          let _ = self.advance()
        }
      }
      continue
    }
    // Check for getter/setter
    // Note: The lexer produces Get/Set tokens for "get"/"set" keywords.
    // We need to distinguish: { get foo() {} } (getter) vs { get: 42 } (property named "get")
    // Also handle: { get() {} } (method named "get")
    let prop_kind : @ast.PropKind = match self.peek_kind() {
      Get =>
        match self.peek_kind_at(1) {
          Ident(_)
          | String_(_)
          | Number(_)
          | LBracket
          | Get
          | Set
          | From
          | As
          | Import
          | Export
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
          | True
          | False
          | Null
          | Undefined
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
          | Yield => {
            // get <name>(...) - this is a getter
            let _ = self.advance()
            @ast.Get
          }
          _ => @ast.Init
        } // get: value, get(), get} etc.
      Set =>
        match self.peek_kind_at(1) {
          Ident(_)
          | String_(_)
          | Number(_)
          | LBracket
          | Get
          | Set
          | From
          | As
          | Import
          | Export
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
          | True
          | False
          | Null
          | Undefined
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
          | Yield => {
            // set <name>(...) - this is a setter
            let _ = self.advance()
            @ast.Set
          }
          _ => @ast.Init
        } // set: value, set(), set} etc.
      _ => @ast.Init
    }
    // Parse the key - can be identifier, string, number, or computed [expr]
    // Track if key was an identifier (needed for shorthand validation)
    let (prop_key, key_name, computed, is_ident_key, key_loc) : (
      @ast.PropKey,
      String,
      Bool,
      Bool,
      @token.Loc,
    ) = match self.peek_kind() {
      Ident(name) => {
        let kloc = self.advance().loc
        (Static(name, @token.LexForm::LexNormal, kloc), name, false, true, kloc)
      }
      String_(s) => {
        let tok2 = self.advance()
        (Static(s, tok2.lex_form, tok2.loc), s, false, false, tok2.loc)
      }
      Number(n) => {
        let tok2 = self.advance()
        let kloc = tok2.loc
        let i = n.to_int()
        let name = if i.to_double() == n {
          i.to_string()
        } else {
          n.to_string()
        }
        (Static(name, tok2.lex_form, kloc), name, false, false, kloc)
      }
      LBracket => {
        // Computed property name: [expr]
        let lloc = self.advance().loc // consume '['
        let expr = self.parse_assignment()
        let _ = self.expect(RBracket)
        (Computed(expr), "", true, false, lloc)
      }
      _ => {
        // Keywords can be used as property names in object literals
        let kw_name : String? = match self.peek_kind() {
          Get => Some("get")
          Set => Some("set")
          Let => Some("let")
          Const => Some("const")
          Var => Some("var")
          Function => Some("function")
          Return => Some("return")
          If => Some("if")
          Else => Some("else")
          While => Some("while")
          For => Some("for")
          Break => Some("break")
          Continue => Some("continue")
          True => Some("true")
          False => Some("false")
          Null => Some("null")
          Undefined => Some("undefined")
          Typeof => Some("typeof")
          Throw => Some("throw")
          Try => Some("try")
          Catch => Some("catch")
          Finally => Some("finally")
          New => Some("new")
          This => Some("this")
          Switch => Some("switch")
          Case => Some("case")
          Default => Some("default")
          Void => Some("void")
          Delete => Some("delete")
          Do => Some("do")
          In => Some("in")
          Instanceof => Some("instanceof")
          Of => Some("of")
          Class => Some("class")
          Extends => Some("extends")
          Super => Some("super")
          Static => Some("static")
          Import => Some("import")
          Export => Some("export")
          From => Some("from")
          As => Some("as")
          Yield => Some("yield")
          _ => None
        }
        match kw_name {
          Some(name) => {
            let is_ident_key = self.at(Yield) &&
              !self.in_generator() &&
              self.allow_yield_identifier()
            let kloc = self.advance().loc
            // `yield` is an IdentifierReference outside generator contexts;
            // strict-mode rejection is handled by the early-error walker.
            // Other keywords remain invalid shorthand property names.
            (
              Static(name, @token.LexForm::LexNormal, kloc),
              name,
              false,
              is_ident_key,
              kloc,
            )
          }
          None => {
            let t = self.peek()
            located_syntax_error(
              t,
              "Expected property name, got \{t.kind} at line \{t.loc.line}, col \{t.loc.col}",
            )
          }
        }
      }
    }
    // Check for method shorthand, getter, or setter: identifier followed by (
    if self.at(LParen) {
      // Method shorthand or getter/setter
      let mloc = self.peek().loc
      let method_start = obj_member_start
      let saved_pos = self.pos
      let meth_name = if computed { None } else { Some(key_name) }
      // Push context before params so method params see a clean scope,
      // isolating them from any outer generator's context.
      self.push_generator_context(false)
      self.push_async_context(obj_is_async)
      errdefer {
        self.pop_async_context()
        self.pop_generator_context()
      }
      let func_data : @ast.Expr = try {
        let params = self.parse_params()
        // Validate getter/setter arity
        match prop_kind {
          @ast.Get =>
            if params.length() != 0 {
              located_syntax_error(
                self.prev_token(),
                "Getter must have exactly zero parameters",
              )
            }
          @ast.Set =>
            if params.length() != 1 {
              located_syntax_error(
                self.prev_token(),
                "Setter must have exactly one parameter",
              )
            }
          @ast.Init | @ast.Spread => ()
        }
        let body = self.parse_block_body()
        self.pop_async_context()
        self.pop_generator_context()
        if obj_is_async {
          @ast.Expr::AsyncFuncExpr(
            meth_name,
            params,
            body,
            mloc,
            self.consume_source_text(method_start),
          )
        } else {
          @ast.Expr::FuncExpr(
            meth_name,
            params,
            body,
            mloc,
            self.consume_source_text(method_start),
          )
        }
      } catch {
        Failure::Failure(msg) =>
          if msg == "REST_PARAM_FOUND" ||
            msg == "DEFAULT_PARAM_FOUND" ||
            msg == "DESTRUCTURE_PARAM_FOUND" {
            self.pos = saved_pos
            let (ext_params, rest_param) = self.parse_params_ext()
            if prop_kind == @ast.Set &&
              (ext_params.length() != 1 || rest_param is Some(_)) {
              located_syntax_error(
                self.prev_token(),
                "Setter must have exactly one non-rest parameter",
              )
            }
            if obj_is_async && params_contain_await(ext_params) {
              located_syntax_error(
                self.prev_token(),
                "Async method formal parameters may not contain await expressions",
              )
            }
            let body = self.parse_block_body()
            self.pop_async_context()
            self.pop_generator_context()
            if obj_is_async {
              AsyncFuncExprExt(
                meth_name,
                ext_params,
                rest_param,
                body,
                mloc,
                self.consume_source_text(method_start),
              )
            } else {
              FuncExprExt(
                meth_name,
                ext_params,
                rest_param,
                body,
                mloc,
                self.consume_source_text(method_start),
              )
            }
          } else {
            located_syntax_error(self.prev_token(), msg)
          }
        e => raise e
      }
      match prop_kind {
        @ast.Get =>
          props.push(
            @ast.Property::Accessor(prop_key, @ast.AccessorKind::Get, func_data),
          )
        @ast.Set =>
          props.push(
            @ast.Property::Accessor(prop_key, @ast.AccessorKind::Set, func_data),
          )
        @ast.Init | @ast.Spread =>
          props.push(@ast.Property::Method(prop_key, func_data))
      }
    } else if self.at(Colon) {
      // Normal property (or __proto__ prototype setter per §B.3.1)
      let _ = self.advance() // consume ':'
      let value = self.parse_assignment()
      match prop_key {
        Static("__proto__", lex_form, kloc) =>
          props.push(@ast.Property::ProtoSetter(value, lex_form, kloc))
        _ => props.push(@ast.Property::KeyValue(prop_key, value))
      }
    } else if self.at(Assign) && is_ident_key {
      // Shorthand with default (cover assignment pattern): { x = 42 }
      // This is valid in destructuring: { x = 42 } = obj
      let eq_tok = self.advance() // consume '='
      let default_val = self.parse_assignment()
      // Represent as Assign expr so destructuring can pick it up
      let value : @ast.Expr = Assign(key_name, default_val, eq_tok.loc)
      props.push(@ast.Property::Shorthand(key_name, value, key_loc))
    } else if self.at(Comma) || self.at(RBrace) {
      // Shorthand property: { x } => { x: x }
      // Only identifier keys can use shorthand syntax
      if !is_ident_key {
        let t = self.peek()
        located_syntax_error(
          t,
          "Shorthand properties require identifier keys at line \{t.loc.line}, col \{t.loc.col}",
        )
      }
      let value : @ast.Expr = Ident(key_name, key_loc)
      props.push(@ast.Property::Shorthand(key_name, value, key_loc))
    } else {
      let t = self.peek()
      located_syntax_error(
        t,
        "Expected ':' or '(' in object literal, got \{t.kind} at line \{t.loc.line}, col \{t.loc.col}",
      )
    }
    if !self.at(RBrace) {
      // Allow trailing comma
      if self.at(Comma) {
        let _ = self.advance()
      }
    }
  }
  let _ = self.expect(RBrace)
  ObjectLit(props, loc)
}

///|
fn Parser::parse_func_expr(self : Parser) -> @ast.Expr raise Error {
  let tok = self.expect(Function)
  // Check for function* (generator expression)
  if self.at(Star) {
    return self.parse_generator_expr(tok)
  }
  // Optional name
  let name : String? = match self.peek_kind() {
    Ident(n) => {
      let _ = self.advance()
      Some(n)
    }
    _ => None
  }
  let saved_pos = self.pos
  // Push non-generator context before params so that `yield` is a valid
  // parameter name in nested non-generator function expressions even when
  // this expression appears inside an outer generator's parameter list.
  self.push_generator_context(false)
  self.push_async_context(false)
  errdefer {
    self.pop_async_context()
    self.pop_generator_context()
  }
  let params = self.parse_params() catch {
    Failure::Failure(msg) =>
      if msg == "REST_PARAM_FOUND" ||
        msg == "DEFAULT_PARAM_FOUND" ||
        msg == "DESTRUCTURE_PARAM_FOUND" {
        self.pos = saved_pos
        let (ext_params, rest_param) = self.parse_params_ext()
        let body = self.parse_block_body()
        self.pop_async_context()
        self.pop_generator_context()
        return FuncExprExt(
          name,
          ext_params,
          rest_param,
          body,
          tok.loc,
          self.consume_source_text(tok.loc.offset),
        )
      } else {
        located_syntax_error(self.prev_token(), msg)
      }
    e => raise e
  }
  let body = self.parse_block_body()
  self.pop_async_context()
  self.pop_generator_context()
  FuncExpr(
    name,
    params,
    body,
    tok.loc,
    self.consume_source_text(tok.loc.offset),
  )
}

///|
fn Parser::parse_generator_expr(
  self : Parser,
  func_tok : @token.Token,
) -> @ast.Expr raise Error {
  let _ = self.expect(Star) // consume *
  // Optional name
  let name : String? = match self.peek_kind() {
    Ident(n) => {
      let _ = self.advance()
      Some(n)
    }
    _ => None
  }
  let saved_pos = self.pos
  let params = self.parse_params() catch {
    Failure::Failure(msg) =>
      if msg == "REST_PARAM_FOUND" ||
        msg == "DEFAULT_PARAM_FOUND" ||
        msg == "DESTRUCTURE_PARAM_FOUND" {
        self.pos = saved_pos
        let (ext_params, rest_param) = self.parse_params_ext()
        self.push_generator_context(true)
        self.push_async_context(false)
        let body = self.parse_block_body()
        self.pop_async_context()
        self.pop_generator_context()
        return GeneratorExprExt(
          name,
          ext_params,
          rest_param,
          body,
          func_tok.loc,
          self.consume_source_text(func_tok.loc.offset),
        )
      } else {
        located_syntax_error(self.prev_token(), msg)
      }
    e => raise e
  }
  self.push_generator_context(true)
  self.push_async_context(false)
  let body = self.parse_block_body()
  self.pop_async_context()
  self.pop_generator_context()
  GeneratorExpr(
    name,
    params,
    body,
    func_tok.loc,
    self.consume_source_text(func_tok.loc.offset),
  )
}

///|
fn Parser::parse_async_func_expr(self : Parser) -> @ast.Expr raise Error {
  let tok = self.advance() // consume 'async'
  let _ = self.expect(Function)
  // Check for async generator expression: async function* [name]() {}
  if self.at(Star) {
    return self.parse_async_generator_expr(tok)
  }
  // Optional name
  let name : String? = match self.peek_kind() {
    Ident(n) => {
      let _ = self.advance()
      Some(n)
    }
    _ => None
  }
  self.parse_async_func_body(name, is_generator=false, tok.loc)
}

///|
fn Parser::parse_async_generator_expr(
  self : Parser,
  async_tok : @token.Token,
) -> @ast.Expr raise Error {
  let _ = self.expect(Star) // consume *
  // Optional name
  let name : String? = match self.peek_kind() {
    Ident(n) => {
      let _ = self.advance()
      Some(n)
    }
    _ => None
  }
  self.parse_async_func_body(name, is_generator=true, async_tok.loc)
}

///|
/// Shared helper for parsing async function/generator expression bodies.
/// Handles parse_params with fallback to parse_params_ext, context push/pop,
/// and returns the appropriate AST variant.
fn Parser::parse_async_func_body(
  self : Parser,
  name : String?,
  is_generator~ : Bool,
  loc : @token.Loc,
) -> @ast.Expr raise Error {
  let saved_pos = self.pos
  // Push context before params so nested async-function params are isolated
  // from any outer generator's context (mirrors fix in parse_func_expr).
  self.push_generator_context(is_generator)
  self.push_async_context(true)
  errdefer {
    self.pop_async_context()
    self.pop_generator_context()
  }
  let params = self.parse_params() catch {
    Failure::Failure(msg) =>
      if msg == "REST_PARAM_FOUND" ||
        msg == "DEFAULT_PARAM_FOUND" ||
        msg == "DESTRUCTURE_PARAM_FOUND" {
        self.pos = saved_pos
        let (ext_params, rest_param) = self.parse_params_ext()
        if params_contain_await(ext_params) ||
          (is_generator && params_contain_yield(ext_params)) {
          located_syntax_error(
            self.prev_token(),
            "Async formal parameters may not contain await/yield expressions",
          )
        }
        let body = self.parse_block_body()
        self.pop_async_context()
        self.pop_generator_context()
        return if is_generator {
          AsyncGeneratorExprExt(
            name,
            ext_params,
            rest_param,
            body,
            loc,
            self.consume_source_text(loc.offset),
          )
        } else {
          AsyncFuncExprExt(
            name,
            ext_params,
            rest_param,
            body,
            loc,
            self.consume_source_text(loc.offset),
          )
        }
      } else {
        located_syntax_error(self.prev_token(), msg)
      }
    e => raise e
  }
  let body = self.parse_block_body()
  self.pop_async_context()
  self.pop_generator_context()
  if is_generator {
    AsyncGeneratorExpr(
      name,
      params,
      body,
      loc,
      self.consume_source_text(loc.offset),
    )
  } else {
    AsyncFuncExpr(name, params, body, loc, self.consume_source_text(loc.offset))
  }
}

///|
fn Parser::parse_yield_expr(self : Parser) -> @ast.Expr raise Error {
  let tok = self.expect(Yield)
  // Check for yield* (delegate)
  // No LineTerminator between yield and * — we check if * is on same line
  let delegate = if self.at(Star) {
    let star_tok = self.peek()
    // Only treat as yield* if star is on the same line as yield
    if star_tok.loc.line == tok.loc.line {
      let _ = self.advance() // consume *
      true
    } else {
      false
    }
  } else {
    false
  }
  // Parse argument: yield is prefix unary with very low precedence
  // yield without argument (e.g., at statement end, before }, ), ], ;, comma)
  let has_argument = match self.peek_kind() {
    TemplateMiddle(_) => false
    TemplateTail(_) => false
    Semicolon | RParen | RBracket | RBrace | Comma | Colon | EOF => false
    _ => true
  }
  // Also check if the next token is on a different line (ASI)
  let next_on_new_line = if has_argument {
    let next_tok = self.peek()
    next_tok.loc.line != tok.loc.line && !delegate
  } else {
    false
  }
  if delegate || (has_argument && !next_on_new_line) {
    let argument = self.parse_assignment()
    YieldExpr(Some(argument), delegate, tok.loc)
  } else {
    YieldExpr(None, false, tok.loc)
  }
}

///|
fn Parser::parse_arrow_body(
  self : Parser,
  is_async~ : Bool = false,
) -> Array[@ast.Stmt] raise Error {
  // Arrow functions are never generators; yield is illegal inside them
  self.push_generator_context(false)
  self.push_async_context(is_async)
  let result = if self.at(LBrace) {
    self.parse_block_body()
  } else {
    let expr = self.parse_assignment()
    let loc = @token.Loc::default()
    [@ast.ReturnStmt(Some(expr), loc)]
  }
  self.pop_async_context()
  self.pop_generator_context()
  result
}

///|
fn extract_arrow_params(
  expr : @ast.Expr,
  fallback_loc : @token.Loc,
) -> Array[String] raise Error {
  match expr {
    Ident(name, _) => [name]
    Grouping(inner, loc) => extract_arrow_params(inner, loc)
    Comma(left, right, loc) => {
      let params = extract_arrow_params(left, loc)
      let right_params = extract_arrow_params(right, loc)
      for p in right_params {
        params.push(p)
      }
      params
    }
    _ =>
      located_syntax_error_at(
        fallback_loc, "Invalid arrow function parameter list",
      )
  }
}

///|
/// Convert an expression to extended arrow function parameters.
/// Handles defaults, destructuring, and rest params that extract_arrow_params cannot.
fn expr_to_ext_arrow_params(
  expr : @ast.Expr,
  fallback_loc : @token.Loc,
) -> (Array[@ast.Param], String?) raise Error {
  let params : Array[@ast.Param] = []
  let mut rest_param : String? = None
  let mut synth_idx = 0
  fn collect(e : @ast.Expr) -> Unit raise Error {
    match e {
      Ident(name, _) =>
        params.push({
          name,
          default_val: None,
          pattern: None,
          is_rest_pattern: false,
        })
      Assign(name, default_expr, _) =>
        params.push({
          name,
          default_val: Some(default_expr),
          pattern: None,
          is_rest_pattern: false,
        })
      Grouping(inner, _) => collect(inner)
      Comma(left, right, _) => {
        collect(left)
        collect(right)
      }
      SpreadExpr(Ident(name, _), _) => rest_param = Some(name)
      ArrayLit(_, _) | ObjectLit(_, _) => {
        let pat = expr_to_pattern(e, fallback_loc)
        let sname = "$" + synth_idx.to_string()
        synth_idx = synth_idx + 1
        params.push({
          name: sname,
          default_val: None,
          pattern: Some(pat),
          is_rest_pattern: false,
        })
      }
      DestructureAssign(pat, default_expr, _) => {
        let sname = "$" + synth_idx.to_string()
        synth_idx = synth_idx + 1
        params.push({
          name: sname,
          default_val: Some(default_expr),
          pattern: Some(pat),
          is_rest_pattern: false,
        })
      }
      _ =>
        located_syntax_error_at(
          fallback_loc, "Invalid arrow function parameter list",
        )
    }
  }

  collect(expr)
  (params, rest_param)
}

///|
fn expr_to_pattern(
  expr : @ast.Expr,
  fallback_loc : @token.Loc,
) -> @ast.Pattern raise Error {
  match expr {
    Ident(name, _) => IdentPat(name)
    ArrayLit(elements, arr_loc) => {
      let pats : Array[@ast.Pattern?] = []
      let mut rest : @ast.Pattern? = None
      let mut rest_seen = false
      for elem in elements {
        if rest_seen {
          located_syntax_error_at(
            arr_loc, "Rest element must be last in array destructuring pattern",
          )
        }
        match elem {
          SpreadExpr(inner, spread_loc) => {
            rest = Some(expr_to_pattern(inner, spread_loc))
            rest_seen = true
          }
          Assign(name, default_expr, _) =>
            // [a = 1] → DefaultPat(IdentPat("a"), NumberLit(1))
            pats.push(Some(DefaultPat(IdentPat(name), default_expr)))
          DestructureAssign(pat, default_expr, _) =>
            // [{x} = {x: 1}] → DefaultPat(ObjectPat(...), ObjectLit(...))
            pats.push(Some(DefaultPat(pat, default_expr)))
          UndefinedLit(_) | ArrayHole(_) =>
            // [,a] → hole (elision) in array pattern
            pats.push(None)
          _ => pats.push(Some(expr_to_pattern(elem, arr_loc)))
        }
      }
      ArrayPat(pats, rest)
    }
    ObjectLit(props, obj_loc) => {
      let prop_pats : Array[@ast.PropPat] = []
      let mut rest : @ast.Pattern? = None
      let mut rest_seen = false
      for prop in props {
        if rest_seen {
          located_syntax_error_at(
            obj_loc, "Rest element must be last in object destructuring pattern",
          )
        }
        match prop {
          @ast.Spread(spread_expr) => {
            rest = Some(expr_to_pattern(spread_expr, obj_loc))
            rest_seen = true
            continue
          }
          @ast.Shorthand(key_str, value, key_loc) => {
            let pat = expr_to_pattern(value, key_loc)
            prop_pats.push({
              key: key_str,
              key_lex_form: @token.LexForm::LexNormal,
              key_loc,
              value: pat,
              default_val: None,
              computed_key: None,
            })
          }
          @ast.ProtoSetter(value, key_lex_form, key_loc) => {
            let pat = expr_to_pattern(value, obj_loc)
            prop_pats.push({
              key: "__proto__",
              key_lex_form,
              key_loc,
              value: pat,
              default_val: None,
              computed_key: None,
            })
          }
          @ast.KeyValue(prop_key, value) => {
            let (key_str, key_lex_form, key_loc, computed_key) : (
              String,
              @token.LexForm,
              @token.Loc,
              @ast.Expr?,
            ) = match prop_key {
              Static(s, lex_form, l) => (s, lex_form, l, None)
              Computed(expr) => {
                let loc = match expr {
                  StringLit(_, _, _, l) | NumberLit(_, _, l) | Ident(_, l) => l
                  _ => @token.Loc::default()
                }
                ("", @token.LexForm::LexNormal, loc, Some(expr))
              }
            }
            // Convert value expression to pattern
            // Assign(name, default) becomes DefaultPat(IdentPat(name), default)
            // which correctly handles both shorthand {x = 5} and non-shorthand {a: b = 1}
            let pat = expr_to_pattern(value, obj_loc)
            prop_pats.push({
              key: key_str,
              key_lex_form,
              key_loc,
              value: pat,
              default_val: None,
              computed_key,
            })
          }
          @ast.Method(_, _) | @ast.Accessor(_, _, _) =>
            located_syntax_error_at(
              obj_loc, "Invalid property in object destructuring pattern",
            )
        }
      }
      ObjectPat(prop_pats, rest)
    }
    Assign(name, default_expr, _) =>
      // Handle default values in destructuring: { x = 5 } or [a = 1]
      DefaultPat(IdentPat(name), default_expr)
    DestructureAssign(pat, default_expr, _) =>
      // Handle complex patterns with defaults: [{x} = {}]
      DefaultPat(pat, default_expr)
    // Member expression targets for destructuring assignment: [obj.x] = [1]
    Member(_, _, _) | ComputedMember(_, _, _) => AssignTarget(expr)
    // Member with default: [{...}.y = 42] = arr  (ES2015 §12.14.5)
    MemberAssign(base, prop, default_expr, loc) =>
      DefaultPat(AssignTarget(Member(base, prop, loc)), default_expr)
    ComputedAssign(base, key, default_expr, loc) =>
      DefaultPat(AssignTarget(ComputedMember(base, key, loc)), default_expr)
    _ => located_syntax_error_at(fallback_loc, "Invalid destructuring pattern")
  }
}

///|
fn Parser::parse_class_expr(self : Parser) -> @ast.Expr raise Error {
  let tok = self.expect(Class)
  // Optional name
  let name : String? = match self.peek_kind() {
    Ident(n) => {
      let _ = self.advance()
      Some(n)
    }
    _ => None
  }
  // Optional extends clause
  let superclass : @ast.Expr? = if self.eat(Extends) {
    Some(self.parse_class_heritage())
  } else {
    None
  }
  let methods = self.parse_class_body()
  ClassExpr(
    name,
    superclass,
    methods,
    tok.loc,
    self.consume_source_text(tok.loc.offset),
  )
}

///|
/// Parse class heritage (superclass expression)
fn Parser::parse_class_heritage(self : Parser) -> @ast.Expr raise Error {
  // Parse the superclass expression - can be an identifier or member expression
  let mut expr = self.parse_primary()
  while self.at(Dot) {
    let _ = self.advance()
    let prop = self.expect_ident_name()
    let loc = self.peek().loc
    expr = Member(expr, prop, loc)
  }
  expr
}

///|
/// Parse class body (methods and properties)
priv enum SeenPrivateKind {
  PrivNonAccessor
  PrivGetter(Bool)
  PrivSetter(Bool)
  PrivGetterAndSetter
}

///|
fn Parser::parse_class_body(
  self : Parser,
) -> Array[@ast.ClassMember] raise Error {
  self.class_body_depth += 1
  let _ = self.expect(LBrace)
  let members : Array[@ast.ClassMember] = []
  let seen_private : Map[String, SeenPrivateKind] = Map([])
  while !self.at(RBrace) && !self.at(EOF) {
    // Skip semicolons (allowed in class bodies)
    if self.at(Semicolon) {
      let _ = self.advance()
      continue
    }
    let mbr = self.parse_class_member()
    match mbr {
      Field(f) =>
        if f.is_private {
          match f.key {
            PrivateIdent(name, priv_loc) => {
              if seen_private.contains(name) {
                located_syntax_error_at(
                  priv_loc,
                  "Identifier '#\{name}' has already been declared",
                )
              }
              seen_private[name] = PrivNonAccessor
            }
            _ => ()
          }
        }
      Method(m) =>
        if m.is_private {
          match m.key {
            PrivateIdent(name, priv_loc) =>
              match (seen_private.get(name), m.kind) {
                (None, Get) => seen_private[name] = PrivGetter(m.is_static)
                (None, Set) => seen_private[name] = PrivSetter(m.is_static)
                (None, _) => seen_private[name] = PrivNonAccessor
                (Some(PrivGetter(prev_static)), Set) =>
                  if prev_static == m.is_static {
                    seen_private[name] = PrivGetterAndSetter
                  } else {
                    located_syntax_error_at(
                      priv_loc,
                      "Identifier '#\{name}' has already been declared",
                    )
                  }
                (Some(PrivSetter(prev_static)), Get) =>
                  if prev_static == m.is_static {
                    seen_private[name] = PrivGetterAndSetter
                  } else {
                    located_syntax_error_at(
                      priv_loc,
                      "Identifier '#\{name}' has already been declared",
                    )
                  }
                (
                  Some(
                    PrivNonAccessor
                    | PrivGetterAndSetter
                    | PrivGetter(_)
                    | PrivSetter(_),
                  ),
                  _,
                ) =>
                  located_syntax_error_at(
                    priv_loc,
                    "Identifier '#\{name}' has already been declared",
                  )
              }
            _ => ()
          }
        }
      StaticBlock(_, _) => ()
    }
    members.push(mbr)
  }
  let _ = self.expect(RBrace)
  self.class_body_depth -= 1
  members
}

///|
/// Parse a class member (method or field)
fn Parser::parse_class_member(self : Parser) -> @ast.ClassMember raise Error {
  // Check for static modifier — but only if the token after `static` would not
  // make `static` itself a member name (e.g. `static() {}` or `static = 1`).
  let is_static = if self.peek_kind() == Static {
    match self.peek_kind_at(1) {
      LParen | Assign | Semicolon | RBrace => false // `static` is the member name
      _ => {
        let _ = self.advance()
        true
      }
    }
  } else {
    false
  }
  // Static block: static { ... }
  if is_static && self.at(LBrace) {
    let block_loc = self.peek().loc
    let stmts = self.parse_block_body()
    return @ast.ClassMember::StaticBlock(stmts, block_loc)
  }
  let class_member_start = self.peek().loc.offset
  // Check for async modifier: async method() {} or static async method() {}
  let is_async = if self.peek_kind() is Ident("async") {
    let async_line = self.tokens[self.pos].loc.line
    match self.peek_kind_at(1) {
      LParen | Colon | Comma | RBrace | Assign | Semicolon => false
      _ =>
        if self.tokens[self.pos + 1].loc.line == async_line {
          let _ = self.advance() // consume 'async'
          true
        } else {
          false
        }
    }
  } else {
    false
  }
  // Check for generator modifier: *method() {} or static *method() {}
  let is_generator = self.eat(Star)
  // Check for getter/setter (not valid with generator *)
  let mut method_kind : @ast.PropKind = @ast.Init
  if !is_generator && !is_async {
    match self.peek_kind() {
      Get =>
        match self.peek_kind_at(1) {
          Ident(_)
          | PrivateName(_)
          | String_(_)
          | Number(_)
          | LBracket
          | Get
          | Set
          | From
          | As
          | Import
          | Export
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
          | True
          | False
          | Null
          | Undefined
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
          | Static => {
            let next_tok = self.tokens[self.pos + 1]
            let next_is_method_name_token = next_tok.kind != LParen &&
              next_tok.kind != Star
            if next_is_method_name_token {
              let _ = self.advance()
              method_kind = @ast.Get
            }
          }
          _ => ()
        }
      Set =>
        match self.peek_kind_at(1) {
          Ident(_)
          | PrivateName(_)
          | String_(_)
          | Number(_)
          | LBracket
          | Get
          | Set
          | From
          | As
          | Import
          | Export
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
          | True
          | False
          | Null
          | Undefined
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
          | Static => {
            let next_tok = self.tokens[self.pos + 1]
            let next_is_method_name_token = next_tok.kind != LParen &&
              next_tok.kind != Star
            if next_is_method_name_token {
              let _ = self.advance()
              method_kind = @ast.Set
            }
          }
          _ => ()
        }
      _ => ()
    }
  }
  // Parse member name (keywords can be used as names)
  let (key_expr, computed) : (@ast.Expr, Bool) = match self.peek_kind() {
    Ident(name) => {
      let kloc = self.advance().loc
      (StringLit(name, false, @token.LexForm::LexNormal, kloc), false)
    }
    PrivateName(name) => {
      let kloc = self.advance().loc
      (PrivateIdent(name, kloc), false)
    }
    String_(s) => {
      let tok2 = self.advance()
      (StringLit(s, false, tok2.lex_form, tok2.loc), false)
    }
    Number(n) => {
      let tok2 = self.advance()
      let kloc = tok2.loc
      let i = n.to_int()
      let name = if i.to_double() == n { i.to_string() } else { n.to_string() }
      (StringLit(name, false, tok2.lex_form, kloc), false)
    }
    LBracket => {
      let _ = self.advance()
      let expr = self.parse_assignment()
      let _ = self.expect(RBracket)
      (expr, true)
    }
    _ => {
      let kw_name : String? = match self.peek_kind() {
        Get => Some("get")
        Set => Some("set")
        Let => Some("let")
        Const => Some("const")
        Var => Some("var")
        Function => Some("function")
        Return => Some("return")
        If => Some("if")
        Else => Some("else")
        While => Some("while")
        For => Some("for")
        Break => Some("break")
        Continue => Some("continue")
        True => Some("true")
        False => Some("false")
        Null => Some("null")
        Undefined => Some("undefined")
        Typeof => Some("typeof")
        Throw => Some("throw")
        Try => Some("try")
        Catch => Some("catch")
        Finally => Some("finally")
        New => Some("new")
        This => Some("this")
        Switch => Some("switch")
        Case => Some("case")
        Default => Some("default")
        Void => Some("void")
        Delete => Some("delete")
        Do => Some("do")
        In => Some("in")
        Instanceof => Some("instanceof")
        Of => Some("of")
        Class => Some("class")
        Extends => Some("extends")
        Super => Some("super")
        Static => Some("static")
        Import => Some("import")
        Export => Some("export")
        From => Some("from")
        As => Some("as")
        Yield => Some("yield")
        _ => None
      }
      match kw_name {
        Some(name) => {
          let kloc = self.advance().loc
          (StringLit(name, false, @token.LexForm::LexNormal, kloc), false)
        }
        None => {
          let t = self.peek()
          located_syntax_error(
            t,
            "Expected class member name at line \{t.loc.line}, col \{t.loc.col}",
          )
        }
      }
    }
  }
  // Track whether this member uses a private name (#name)
  let is_private_member : Bool = match key_expr {
    PrivateIdent(_, _) => true
    _ => false
  }
  // A non-static, non-computed generator named `constructor` is an early error.
  // Computed names are not statically known, and static methods are allowed.
  if is_generator && !is_static && !computed {
    match key_expr {
      StringLit("constructor", _, _, key_loc) =>
        located_syntax_error_at(
          key_loc, "A generator method named 'constructor' is not allowed",
        )
      _ => ()
    }
  }
  // After parsing the key: decide field vs method
  // If async/generator/get/set modifiers were used -> must be a method
  // Otherwise: if next token is NOT '(' -> it's a field
  if !is_async && !is_generator && method_kind == @ast.Init && !self.at(LParen) {
    // This is a class field
    // Non-computed 'constructor' is not allowed as a field name (SyntaxError per spec)
    if !computed {
      match key_expr {
        StringLit("constructor", _, _, key_loc) =>
          located_syntax_error_at(
            key_loc, "Classes may not have a field named 'constructor'",
          )
        _ => ()
      }
      // Non-computed static 'prototype' field is also a SyntaxError
      if is_static {
        match key_expr {
          StringLit("prototype", _, _, key_loc) =>
            located_syntax_error_at(
              key_loc, "Classes may not have a static field named 'prototype'",
            )
          _ => ()
        }
      }
    }
    let initializer : @ast.Expr? = if self.eat(Assign) {
      self.push_generator_context(false)
      self.push_yield_identifier_context(false)
      errdefer {
        self.pop_yield_identifier_context()
        self.pop_generator_context()
      }
      let parsed = self.parse_assignment()
      self.pop_yield_identifier_context()
      self.pop_generator_context()
      Some(parsed)
    } else {
      None
    }
    // Require explicit ';' or ASI boundary (line terminator or '}')
    // to prevent `class C { x = 1 y(){} }` from being accepted.
    let last_line = self.tokens[self.pos - 1].loc.line
    if self.at(Semicolon) {
      let _ = self.advance()
    } else if !self.at(RBrace) &&
      !self.at(EOF) &&
      self.peek().loc.line == last_line {
      let t = self.peek()
      located_syntax_error(
        t,
        "Expected ';' or line terminator after class field at line \{t.loc.line}, col \{t.loc.col}",
      )
    }
    return @ast.ClassMember::Field({
      key: key_expr,
      initializer,
      computed,
      is_static,
      is_private: is_private_member,
    })
  }
  // It's a method - parse params and body
  let mloc = self.peek().loc
  let method_start = class_member_start
  let saved_pos = self.pos
  let params = self.parse_params() catch {
    Failure::Failure(msg) =>
      if msg == "REST_PARAM_FOUND" ||
        msg == "DEFAULT_PARAM_FOUND" ||
        msg == "DESTRUCTURE_PARAM_FOUND" {
        self.pos = saved_pos
        let (ext_params, rest_param) = self.parse_params_ext()
        match method_kind {
          @ast.Get =>
            if ext_params.length() != 0 {
              located_syntax_error(
                self.prev_token(),
                "Getter must have exactly zero parameters",
              )
            }
          @ast.Set =>
            if ext_params.length() != 1 || rest_param is Some(_) {
              located_syntax_error(
                self.prev_token(),
                "Setter must have exactly one non-rest parameter",
              )
            }
          @ast.Init | @ast.Spread => ()
        }
        self.push_generator_context(is_generator)
        self.push_async_context(is_async)
        let body = self.parse_block_body()
        self.pop_async_context()
        self.pop_generator_context()
        let func_val : @ast.Expr = if is_async && is_generator {
          AsyncGeneratorExprExt(
            None,
            ext_params,
            rest_param,
            body,
            mloc,
            self.consume_source_text(method_start),
          )
        } else if is_async {
          AsyncFuncExprExt(
            None,
            ext_params,
            rest_param,
            body,
            mloc,
            self.consume_source_text(method_start),
          )
        } else if is_generator {
          GeneratorExprExt(
            None,
            ext_params,
            rest_param,
            body,
            mloc,
            self.consume_source_text(method_start),
          )
        } else {
          FuncExprExt(
            None,
            ext_params,
            rest_param,
            body,
            mloc,
            self.consume_source_text(method_start),
          )
        }
        return @ast.ClassMember::Method({
          key: key_expr,
          value: func_val,
          kind: method_kind,
          computed,
          is_static,
          is_private: is_private_member,
        })
      } else {
        located_syntax_error(self.prev_token(), msg)
      }
    e => raise e
  }
  match method_kind {
    @ast.Get =>
      if params.length() != 0 {
        located_syntax_error(
          self.prev_token(),
          "Getter must have exactly zero parameters",
        )
      }
    @ast.Set =>
      if params.length() != 1 {
        located_syntax_error(
          self.prev_token(),
          "Setter must have exactly one parameter",
        )
      }
    @ast.Init | @ast.Spread => ()
  }
  self.push_generator_context(is_generator)
  self.push_async_context(is_async)
  let body = self.parse_block_body()
  self.pop_async_context()
  self.pop_generator_context()
  let func_val : @ast.Expr = if is_async && is_generator {
    AsyncGeneratorExpr(
      None,
      params,
      body,
      mloc,
      self.consume_source_text(method_start),
    )
  } else if is_async {
    AsyncFuncExpr(
      None,
      params,
      body,
      mloc,
      self.consume_source_text(method_start),
    )
  } else if is_generator {
    GeneratorExpr(
      None,
      params,
      body,
      mloc,
      self.consume_source_text(method_start),
    )
  } else {
    FuncExpr(None, params, body, mloc, self.consume_source_text(method_start))
  }
  @ast.ClassMember::Method({
    key: key_expr,
    value: func_val,
    kind: method_kind,
    computed,
    is_static,
    is_private: is_private_member,
  })
}

///|
/// Parse super expression (super call or super member access)
fn Parser::parse_super_expr(self : Parser) -> @ast.Expr raise Error {
  let tok = self.expect(Super)
  // Check what follows super
  if self.at(LParen) {
    // super(args) - super call
    let _ = self.advance()
    let args : Array[@ast.Expr] = []
    if !self.at(RParen) {
      if self.at(DotDotDot) {
        let sloc = self.advance().loc
        args.push(SpreadExpr(self.parse_assignment(), sloc))
      } else {
        args.push(self.parse_assignment())
      }
      while self.eat(Comma) {
        if self.at(RParen) {
          break
        }
        if self.at(DotDotDot) {
          let sloc = self.advance().loc
          args.push(SpreadExpr(self.parse_assignment(), sloc))
        } else {
          args.push(self.parse_assignment())
        }
      }
    }
    let _ = self.expect(RParen)
    SuperCall(args, tok.loc)
  } else if self.at(Dot) {
    // super.prop - super member access
    let _ = self.advance()
    let name = self.expect_ident_name()
    SuperMember(name, tok.loc)
  } else if self.at(LBracket) {
    // super[expr] - super computed member access
    let _ = self.advance()
    let key = self.parse_expr()
    let _ = self.expect(RBracket)
    SuperComputedMember(key, tok.loc)
  } else {
    located_syntax_error(
      tok,
      "'super' keyword is only valid inside class constructor and method bodies at line \{tok.loc.line}, col \{tok.loc.col}",
    )
  }
}
