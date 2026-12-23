///|
test "candidate Promise combinators fail closed before native iteration" {
  @budget_suite.assert_promise_combinators_fail_closed_before_native_iteration()
}

///|
test "candidate Promise combinators close each acquired iterator once" {
  @budget_suite.assert_promise_combinators_close_each_acquired_iterator_once()
}
