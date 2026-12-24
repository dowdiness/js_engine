///|
test "candidate Promise combinators exhaust bounded budget during native iteration" {
  @budget_suite.assert_promise_combinators_exhaust_bounded_budget()
}

///|
test "candidate Promise combinators complete finite iterables within bounded budget" {
  @budget_suite.assert_promise_combinators_complete_finite_iterables()
}

///|
test "candidate Promise combinators close each acquired iterator once" {
  @budget_suite.assert_promise_combinators_close_each_acquired_iterator_once()
}
