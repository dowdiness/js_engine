///|
// Issue #940: primitive String named-property lookup must observe the live
// String.prototype property before the lazy builtin shortcut.
test "issue 940 primitive String prototype override reaches default and candidate" {
  let source =
    #|String.prototype.toUpperCase = function() { return "override"; };
    #|"hello".toUpperCase();
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "override")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 computed String lookup observes prototype override" {
  let source =
    #|String.prototype.toUpperCase = function() { return "computed override"; };
    #|var key = "toUpperCase";
    #|"hello"[key]();
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "computed override")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 preserves callable Proxy String prototype overrides" {
  let source =
    #|var target = function() { "use strict"; return typeof this + ":" + this; };
    #|String.prototype.toUpperCase = new Proxy(target, {});
    #|"hello".toUpperCase();
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "string:hello")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 propagates revoked Proxy String prototype overrides" {
  let source =
    #|var record = Proxy.revocable(function() { "use strict"; return "proxy"; }, {});
    #|String.prototype.toUpperCase = record.proxy;
    #|record.revoke();
    #|try { "hello".toUpperCase(); } catch (error) { error.name; }
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "TypeError")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 explicit undefined shadows lazy String builtin" {
  let source =
    #|String.prototype.toUpperCase = undefined;
    #|try { "hello".toUpperCase(); } catch (error) { error.name; }
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "TypeError")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 String accessor observes primitive receiver once" {
  let source =
    #|var calls = 0;
    #|Object.defineProperty(String.prototype, "toUpperCase", { get: function() {
    #|  calls = calls + 1;
    #|  return function() { "use strict"; return typeof this + ":" + this; };
    #|} });
    #|"hello".toUpperCase() + ":" + calls;
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "string:hello:1")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 String accessors shadow lazy builtin when getter is absent" {
  let source =
    #|var errors = [];
    #|Object.defineProperty(String.prototype, "toUpperCase", { get: undefined, configurable: true });
    #|try { "hello".toUpperCase(); } catch (error) { errors.push(error.name); }
    #|Object.defineProperty(String.prototype, "toUpperCase", { set: function(_){}, configurable: true });
    #|try { "hello".toUpperCase(); } catch (error) { errors.push(error.name); }
    #|errors.join(":");
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "TypeError:TypeError")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 preserves String indexed properties and length" {
  let source =
    #|"abc"[0] + ":" + "abc".length;
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "a:3")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 observes String prototype chain properties" {
  let source =
    #|var upper = { upperStringMethod: function() {
    #|  "use strict";
    #|  return typeof this + ":" + this;
    #|} };
    #|Object.setPrototypeOf(String.prototype, upper);
    #|"hello".upperStringMethod();
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "string:hello")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 observes String prototype-chain Proxy exactly once" {
  let source =
    #|delete String.prototype.toUpperCase;
    #|var gets = 0;
    #|var receiverKind = "";
    #|var receiverText = "";
    #|var proxyProto = new Proxy({}, { get: function(target, key, receiver) {
    #|  gets = gets + 1;
    #|  receiverKind = typeof receiver;
    #|  receiverText = receiver + "";
    #|  return undefined;
    #|} });
    #|Object.setPrototypeOf(String.prototype, proxyProto);
    #|var errorName = "";
    #|try { "hello".toUpperCase(); } catch (error) { errorName = error.name; }
    #|errorName + ":" + gets + ":" + receiverKind + ":" + receiverText;
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "TypeError:1:string:hello")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 propagates String prototype getter errors without fallback" {
  let source =
    #|Object.defineProperty(String.prototype, "toUpperCase", { get: function() {
    #|  throw "string getter";
    #|}, configurable: true });
    #|try { "hello".toUpperCase(); } catch (error) { error; }
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "string getter")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 replaceAll checks search protocol before receiver coercion" {
  let source =
    #|var events = "";
    #|var receiver = { toString: function() { events = events + "T"; throw "receiver"; } };
    #|var search = {};
    #|Object.defineProperty(search, Symbol.match, { get: function() {
    #|  events = events + "M";
    #|  throw "match";
    #|} });
    #|try { "".replaceAll.call(receiver, search, receiver); }
    #|catch (error) { events + ":" + error; }
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "M:match")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 replaceAll rejects flags before receiver coercion" {
  let source =
    #|var poisoned = 0;
    #|var receiver = { toString: function() { poisoned = poisoned + 1; throw "receiver"; } };
    #|var events = "";
    #|var search = { get flags() { events = events + "F"; return ""; } };
    #|search[Symbol.match] = true;
    #|try { "".replaceAll.call(receiver, search, receiver); }
    #|catch (error) { error.name + ":" + events + ":" + poisoned; }
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "TypeError:F:0")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 replaceAll passes original receiver to symbol replacer" {
  let source =
    #|var receiver = { toString: function() { throw "receiver"; } };
    #|var search = {};
    #|search[Symbol.match] = false;
    #|search[Symbol.replace] = function(value, replacement) {
    #|  return (value === receiver) + ":" + replacement;
    #|};
    #|"".replaceAll.call(receiver, search, "replacement");
  let default_value = @interpreter.new_interpreter().run(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let (candidate_value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(default_value.to_string(), "true:replacement")
  assert_eq(candidate_value.to_string(), default_value.to_string())
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "issue 940 graduates the unchanged string_ops benchmark" {
  let source = @benchmark_workloads.STRING_OPS_SRC
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  match program.root.selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) => fail("string_ops root selected Tree-walker")
  }
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "600")
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
  guard evidence.val.summary.bytecode_starts > 0 else {
    fail("string_ops did not start a Bytecode activation")
  }
}

///|
test "candidate String.repeat function remains bytecode-eligible" {
  let source = "function repeatLength() { return \"x\".repeat(100000).length; } " +
    "repeatLength();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("repeat fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) => fail("String.repeat function lost bytecode eligibility")
  }
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "100000")
  assert_eq(evidence.val.summary.bytecode_starts, 2)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate String.includes keeps the search function on Bytecode" {
  let source = "var large = \"x\".repeat(100000); " +
    "function includesMissing() { return large.includes(\"z\"); } " +
    "includesMissing();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("includes fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) =>
      fail("String.includes function lost bytecode eligibility")
  }
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "false")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate String.indexOf keeps the search function on Bytecode" {
  let source = "var large = \"x\".repeat(100000); " +
    "function indexOfMissing() { return large.indexOf(\"z\"); } " +
    "indexOfMissing();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("indexOf fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) =>
      fail("String.indexOf function lost bytecode eligibility")
  }
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "-1")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "RED: bounded String.lastIndexOf search must reach execution limit" {
  let interp = @interpreter.new_interpreter()
  // Prepare the large haystack outside the bounded call so this test measures
  // only the reverse search loop.
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var large = \"x\".repeat(100000); " +
      "function lastIndexOfMissing() { return large.lastIndexOf(\"z\"); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("lastIndexOfMissing();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("lastIndexOf search must be interruptible")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "default bounded String.lastIndexOf search reaches execution limit" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var large = \"x\".repeat(100000); " +
      "function lastIndexOfMissing() { return large.lastIndexOf(\"z\"); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        interp.run(
          @parser.parse("lastIndexOfMissing();", goal=@token.Script).stmts,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("default lastIndexOf search must be interruptible")
  }
}

///|
test "candidate String.lastIndexOf keeps the search function on Bytecode" {
  let source = "var large = \"x\".repeat(100000); " +
    "function lastIndexOfMissing() { return large.lastIndexOf(\"z\"); } " +
    "lastIndexOfMissing();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("lastIndexOf fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) =>
      fail("String.lastIndexOf function lost bytecode eligibility")
  }
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "-1")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "RED: bounded String.startsWith search must reach execution limit" {
  let interp = @interpreter.new_interpreter()
  // Prepare the large receiver and search outside the bounded call so this
  // test measures only the startsWith comparison loop.
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var large = \"a\".repeat(100000) + \"b\"; " +
      "var needle = \"a\".repeat(100000) + \"c\"; " +
      "function startsWithLateMismatch() { return large.startsWith(needle); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("startsWithLateMismatch();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("startsWith search must be interruptible")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "default bounded String.startsWith search reaches execution limit" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var large = \"a\".repeat(100000) + \"b\"; " +
      "var needle = \"a\".repeat(100000) + \"c\"; " +
      "function startsWithLateMismatch() { return large.startsWith(needle); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        interp.run(
          @parser.parse("startsWithLateMismatch();", goal=@token.Script).stmts,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("default startsWith search must be interruptible")
  }
}

///|
test "candidate String.startsWith keeps the search function on Bytecode" {
  let source = "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function startsWithLateMismatch() { return large.startsWith(needle); } " +
    "startsWithLateMismatch();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("startsWith fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) =>
      fail("String.startsWith function lost bytecode eligibility")
  }
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "false")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate String.endsWith interruption starts Bytecode only" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var large = \"a\".repeat(100000) + \"b\"; " +
      "var needle = \"a\".repeat(100000) + \"c\"; " +
      "function endsWithLateMismatch() { return large.endsWith(needle); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("endsWithLateMismatch();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("endsWith search must be interruptible")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate String.endsWith function remains bytecode-eligible" {
  let source = "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); } " +
    "endsWithLateMismatch();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("endsWith fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) =>
      fail("String.endsWith function lost bytecode eligibility")
  }
}

///|
fn issue974_native_string_object(
  name : String,
  calls : Ref[Int32],
  result : String,
) -> Value {
  let to_string : Value = Value::Object({
    bag: PropertyBag::PropertyBag(),
    prototype: Value::Null,
    kind: Callable(
      Callable::NonConstructableCallable(name, fn(_args) {
        calls.val += 1
        Value::String_(result)
      }),
    ),
    class_name: "Function",
    extensible: true,
  })
  let bag = PropertyBag::PropertyBag()
  bag.properties["toString"] = to_string
  Value::Object({
    bag,
    prototype: Value::Null,
    kind: Ordinary,
    class_name: "Object",
    extensible: true,
  })
}

///|
test "candidate String.concat observes output code units" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var large = \"a\".repeat(5000); " +
      "function concatLarge() { return large.concat(\"\"); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(100L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("concatLarge();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      match @runtime.execution_control_failure_code(error) {
        Some("execution-limit") => ()
        _ => fail("large String.concat raised the wrong error")
      }
    None => fail("large String.concat must be interruptible")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate String.concat coerces a throwing first argument before output" {
  let interp = @interpreter.new_interpreter()
  let first_calls : Ref[Int32] = { val: 0, }
  let throwing_to_string : Value = Value::Object({
    bag: PropertyBag::PropertyBag(),
    prototype: Value::Null,
    kind: Callable(
      Callable::NonConstructableCallable("issue-974-concat-throwing-toString", fn(
        _args,
      ) raise {
        first_calls.val += 1
        @runtime.raise_js_exception(
          interp.realm_state,
          Value::String_("concat-first-arg"),
        )
        Value::Undefined
      }),
    ),
    class_name: "Function",
    extensible: true,
  })
  let first_arg : Value = Value::Object({
    bag: {
      let bag = PropertyBag::PropertyBag()
      bag.properties["toString"] = throwing_to_string
      bag
    },
    prototype: Value::Null,
    kind: Ordinary,
    class_name: "Object",
    extensible: true,
  })
  interp.global.def_builtin("issue974ConcatThrowingArg", first_arg)
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var issue974ConcatLarge = 'a'.repeat(5000); " +
      "function concatThrowingFirst() { " +
      "return issue974ConcatLarge.concat(issue974ConcatThrowingArg); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(100L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid concat coercion policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("concatThrowingFirst();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(@runtime.JsException(value)) =>
      assert_eq(value.to_string(), "concat-first-arg")
    Some(error) => fail("first concat coercion raised " + error.to_string())
    None => fail("throwing first concat coercion unexpectedly completed")
  }
  assert_eq(first_calls.val, 1)
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate String.concat interleaves host coercion and output" {
  let interp = @interpreter.new_interpreter()
  let first_calls : Ref[Int32] = { val: 0, }
  let later_calls : Ref[Int32] = { val: 0, }
  interp.global.def_builtin(
    "issue974ConcatFirstHostArg",
    issue974_native_string_object(
      "issue-974-concat-first-host-toString", first_calls, "first",
    ),
  )
  interp.global.def_builtin(
    "issue974ConcatLaterHostArg",
    issue974_native_string_object(
      "issue-974-concat-later-host-toString", later_calls, "later",
    ),
  )
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var issue974ConcatInterleaveLarge = 'a'.repeat(5000); " +
      "function concatHostOrder() { return " +
      "issue974ConcatInterleaveLarge.concat(" +
      "issue974ConcatFirstHostArg, issue974ConcatLaterHostArg); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(100L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid concat interleaving policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("concatHostOrder();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("long concat unexpectedly completed")
  }
  assert_eq(first_calls.val, 1)
  assert_eq(later_calls.val, 0)
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
fn assert_issue974_true(
  interp : @runtime.Interpreter,
  source : String,
) -> Unit raise Error {
  let result = run_executor_neutral_bytecode(interp, source)
  assert_eq(result.to_string(), "true")
}

///|
test "String progress preserves UTF-16 and selected output ranges" {
  let interp = @interpreter.new_interpreter()
  assert_issue974_true(
    interp,
    "var pair = String.fromCharCode(0xD83D, 0xDE00); " +
    "var lone = String.fromCharCode(0xD800); " +
    "pair.length === 2 && " +
    "pair.charAt(0) === String.fromCharCode(0xD83D) && " +
    "pair.charCodeAt(1) === 0xDE00 && " +
    "pair.codePointAt(0) === 0x1F600 && " +
    "pair.codePointAt(1) === 0xDE00 && " +
    "pair.at(-1) === String.fromCharCode(0xDE00) && " +
    "lone.isWellFormed() === false && " +
    "lone.toWellFormed() === String.fromCharCode(0xFFFD) && " +
    "pair.slice(1) === String.fromCharCode(0xDE00);",
  )
}

///|
test "String progress consumers preserve ordinary results" {
  let interp = @interpreter.new_interpreter()
  assert_issue974_true(
    interp,
    "var whitespace = String.fromCharCode(0x20, 0x09); " +
    "whitespace + 'Abc' + String.fromCharCode(0x0A); " +
    "'Abc'.concat('!') === 'Abc!' && " +
    "'abcdef'.slice(1, 3) === 'bc' && " +
    "'abcdef'.substring(4, 1) === 'bcd' && " +
    "'abcdef'.substr(1, 2) === 'bc' && " +
    "'Abc'.toLowerCase() === 'abc' && " +
    "'abc'.toUpperCase() === 'ABC' && " +
    "'Abc'.toLocaleLowerCase() === 'abc' && " +
    "'abc'.toLocaleUpperCase() === 'ABC' && " +
    "(whitespace + 'Abc' + String.fromCharCode(0x0A)).trim() === 'Abc' && " +
    "(whitespace + 'Abc' + String.fromCharCode(0x0A)).trimStart() === " +
    "'Abc' + String.fromCharCode(0x0A) && " +
    "(whitespace + 'Abc' + String.fromCharCode(0x0A)).trimEnd() === " +
    "String.fromCharCode(0x20, 0x09) + 'Abc' && " +
    "(whitespace + 'Abc' + String.fromCharCode(0x0A)).trimLeft() === " +
    "'Abc' + String.fromCharCode(0x0A) && " +
    "(whitespace + 'Abc' + String.fromCharCode(0x0A)).trimRight() === " +
    "String.fromCharCode(0x20, 0x09) + 'Abc' && " +
    "'a,b'.split(',')[1] === 'b' && " +
    "'a-b-a'.replace('a', 'x') === 'x-b-a' && " +
    "'a-b-a'.replaceAll('a', 'x') === 'x-b-x' && " +
    "'abc'.padStart(5, '0') === '00abc' && " +
    "'abc'.padEnd(5, '0') === 'abc00';",
  )
}

///|
test "String progress observes expanded Annex B HTML output" {
  let interp = @interpreter.new_interpreter(annex_b=true)
  assert_issue974_true(
    interp,
    "var quote = String.fromCharCode(34); " +
    "'x'.anchor(quote) === '<a name=\"&quot;\">x</a>' && " +
    "'x'.fontcolor(quote) === '<font color=\"&quot;\">x</font>' && " +
    "'x'.link(quote) === '<a href=\"&quot;\">x</a>';",
  )
}

///|
test "String replace keeps protocol, coercion, and callback precedence" {
  let interp = @interpreter.new_interpreter()
  assert_issue974_true(
    interp,
    "var calls = 0; " +
    "var hook = {}; " +
    "hook[Symbol.replace] = function(value, replacement) { calls += 1; return 'hook'; }; " +
    "var callbackThrew = false; " +
    "try { 'abc'.replace('a', function() { throw new Error('callback'); }); } " +
    "catch (error) { callbackThrew = true; } " +
    "'abc'.replace(hook, 'x') === 'hook' && calls === 1 && callbackThrew;",
  )
}

///|
test "String progress keeps empty and invalid fast paths" {
  let interp = @interpreter.new_interpreter()
  assert_issue974_true(
    interp,
    "var empty = ''; " +
    "var invalid = false; " +
    "try { 'abc'.replaceAll(/a/, 'x'); } catch (error) { invalid = true; } " +
    "empty.concat() === '' && " +
    "'abc'.slice(99) === '' && " +
    "'abc'.substring(99) === '' && " +
    "'abc'.substr(0, 0) === '' && " +
    "'abc'.padStart(3, 'x') === 'abc' && " +
    "invalid;",
  )
}

///|
test "candidate String selected access stays bounded on a huge input" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var issue974Huge = 'a'.repeat(100000); " +
      "function selectedRead() { return issue974Huge.charAt(99999); } " +
      "function selectedCode() { return issue974Huge.codePointAt(0); } " +
      "function selectedRange() { return issue974Huge.slice(99997, 100000); }",
    ),
  )
  for
    (call_source, expected) in [
      ("selectedRead();", "a"),
      ("selectedCode();", "97"),
      ("selectedRange();", "aaa"),
    ] {
    let policy = match
      @runtime.ExecutionPolicy::new(500L, 100L, @runtime.InterruptionHandle()) {
      Ok(policy) => policy
      Err(_) => fail("expected a valid selected-access policy")
    }
    let evidence : Ref[CandidateRouteEvidence] = {
      val: CandidateRouteEvidence(trace=true),
    }
    let outcome : Result[@runtime.Value, Error] = Ok(
      interp.with_execution_policy(policy, () => {
        run_candidate_program_with_recorder(
          interp,
          @parser.parse(call_source, goal=@token.Script).stmts,
          evidence,
        )
      }),
    ) catch {
      error => Err(error)
    }
    match outcome {
      Ok(result) => assert_eq(result.to_string(), expected)
      Err(_) =>
        fail("selected String access exceeded its bounded work: " + call_source)
    }
    assert_true(evidence.val.summary.bytecode_starts > 0)
    assert_eq(evidence.val.summary.tree_starts, 0)
    assert_eq(evidence.val.summary.fallback_violations, 0)
    assert_eq(evidence.val.summary.replay_violations, 0)
    assert_eq(evidence.val.summary.active_activations, 0)
  }
}

///|
test "candidate String replace observes native callback boundary" {
  let interp = @interpreter.new_interpreter()
  let callback_calls : Ref[Int32] = { val: 0, }
  let native_callback : Value = Value::Object({
    bag: PropertyBag::PropertyBag(),
    prototype: Value::Null,
    kind: Callable(
      Callable::NonConstructableCallable("issue-974-native-replace", fn(_args) {
        callback_calls.val += 1
        Value::String_("x")
      }),
    ),
    class_name: "Function",
    extensible: true,
  })
  interp.global.def_builtin("issue974NativeReplace", native_callback)
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var issue974ReplaceLarge = 'a'.repeat(2000) + 'z'; " +
      "function replaceLate() { return issue974ReplaceLarge.replace('z', issue974NativeReplace); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid callback policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("replaceLate();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None =>
      fail(
        "native replacement callback must be preceded by bounded prefix work",
      )
  }
  assert_eq(callback_calls.val, 0)
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
fn assert_issue974_bounded_call(
  interp : @runtime.Interpreter,
  call_source : String,
) -> Unit raise Error {
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid String progress policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse(call_source, goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      match @runtime.execution_control_failure_code(error) {
        Some("execution-limit") => ()
        _ => fail("long String consumer raised the wrong error: " + call_source)
      }
    None =>
      fail(
        "long String consumer completed without an execution limit: " +
        call_source,
      )
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate String consumers stop bounded input and output work" {
  let interp = @interpreter.new_interpreter(annex_b=true)
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var issue974Large = 'a'.repeat(2000); " +
      "var issue974TrimLarge = ' '.repeat(2000) + 'a'; " +
      "function sliceLarge() { return issue974Large.slice(0, 2000); } " +
      "function substringLarge() { return issue974Large.substring(0, 2000); } " +
      "function substrLarge() { return issue974Large.substr(0, 2000); } " +
      "function lowerLarge() { return issue974Large.toLowerCase(); } " +
      "function trimLarge() { return issue974TrimLarge.trim(); } " +
      "function splitLarge() { return issue974Large.split('z'); } " +
      "function replaceLarge() { return issue974Large.replace('z', 'x'); } " +
      "function replaceAllLarge() { return issue974Large.replaceAll('a', 'x'); } " +
      "function padStartLarge() { return 'a'.padStart(3000, 'x'); } " +
      "function padEndLarge() { return 'a'.padEnd(3000, 'x'); } " +
      "function wellFormedLarge() { return issue974Large.isWellFormed(); } " +
      "function toWellFormedLarge() { return issue974Large.toWellFormed(); } " +
      "function htmlLarge() { return issue974Large.bold(); }",
    ),
  )
  for
    call_source in [
      "sliceLarge();", "substringLarge();", "substrLarge();", "lowerLarge();", "trimLarge();",
      "splitLarge();", "replaceLarge();", "replaceAllLarge();", "padStartLarge();",
      "padEndLarge();", "wellFormedLarge();", "toWellFormedLarge();", "htmlLarge();",
    ] {
    assert_issue974_bounded_call(interp, call_source)
  }
}

///|
test "candidate String.localeCompare guard stays on Bytecode" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var localeLeft = 'a'.repeat(2000) + 'b'; " +
      "var localeRight = 'a'.repeat(2000) + 'c'; " +
      "function compareLocaleLarge() { return localeLeft.localeCompare(localeRight); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded localeCompare policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("compareLocaleLarge();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("localeCompare must fail closed before opaque comparison")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate String.localeCompare function remains bytecode eligible" {
  let source = "var localeLeft = 'a'.repeat(2000) + 'b'; " +
    "var localeRight = 'a'.repeat(2000) + 'c'; " +
    "function compareLocaleLarge() { return localeLeft.localeCompare(localeRight); } " +
    "compareLocaleLarge();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("localeCompare fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) =>
      fail("String.localeCompare function lost bytecode eligibility")
  }
}
