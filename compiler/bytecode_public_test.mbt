///|
test "bytecode public compatibility adapter remains callable" {
  let program = @compiler.compile_script_to_bytecode(
    @parser.parse("1 + 2;", goal=@token.Script).stmts,
  )
  let value = program.run(@interpreter.new_interpreter())
  inspect(value.to_string(), content="3")
}
