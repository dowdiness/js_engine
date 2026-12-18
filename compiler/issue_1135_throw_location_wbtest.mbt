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
