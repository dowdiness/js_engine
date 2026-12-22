///|
test "Issue #1135: verified bytecode and tree-walker report identical throw locations and source identities" {
  let src_a = "function go() {\n throw new Error(\"broken\");\n}"
  let src_b = "go()"

  // Tree-walker path
  let tw_interp = @interpreter.new_interpreter()
  let prog_a = @parser.parse(src_a, goal=@token.Script)
  let prog_b = @parser.parse(src_b, goal=@token.Script)
  ignore(
    @runtime.with_source_identity(tw_interp.realm_state, Some("a.js"), () => {
      tw_interp.run(prog_a.stmts)
    }),
  )
  let tw_obs = @runtime.observe_source_failure(tw_interp.realm_state, () => {
    @runtime.with_source_identity(tw_interp.realm_state, Some("b.js"), () => {
      tw_interp.run(prog_b.stmts)
    })
  })
  guard tw_obs is Err(tw_failure) else {
    fail("expected tree-walker throw failure")
  }

  // Verified bytecode candidate path
  let bc_interp = @interpreter.new_interpreter()
  ignore(
    @runtime.with_source_identity(bc_interp.realm_state, Some("a.js"), () => {
      run_candidate_program(bc_interp, prog_a.stmts)
    }),
  )
  let bc_obs = @runtime.observe_source_failure(bc_interp.realm_state, () => {
    @runtime.with_source_identity(bc_interp.realm_state, Some("b.js"), () => {
      run_candidate_program(bc_interp, prog_b.stmts)
    })
  })
  guard bc_obs is Err(bc_failure) else {
    fail("expected bytecode throw failure")
  }

  let expected_loc : @token.Loc = { line: 2, col: 2, offset: 17, }
  assert_eq(tw_failure.source_identity(), Some("a.js"))
  assert_eq(tw_failure.location(), Some(expected_loc))
  assert_eq(bc_failure.source_identity(), Some("a.js"))
  assert_eq(bc_failure.location(), Some(expected_loc))
}

///|
test "issue 966 candidate native guard fails closed without route fallback" {
  let interp = @interpreter.new_interpreter()
  let native_guard : Value = Value::Object({
    bag: PropertyBag::PropertyBag(),
    prototype: Value::Null,
    kind: Callable(
      Callable::NonConstructableCallable("issue-966-native-progress", fn(
        _args,
      ) raise {
        interp.reject_unobserved_native_progress()
        Value::Undefined
      }),
    ),
    class_name: "Function",
    extensible: true,
  })
  interp.global.def_builtin("testNativeGuard", native_guard)
  let source = "testNativeGuard();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  match program.root.selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) => fail("native guard fixture must start through Bytecode")
  }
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
          @parser.parse(source, goal=@token.Script).stmts,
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
    None => fail("bounded native guard must reject before native work")
  }
  let starts = candidate_started_executors_for_wb(evidence)
  assert_eq(starts.length(), 1)
  match starts[0] {
    CandidateBytecodeExecutor => ()
    CandidateTreeWalkerExecutor =>
      fail("bounded native guard unexpectedly started Tree-walker")
  }
  assert_eq(evidence.val.summary.bytecode_starts, 1)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}
