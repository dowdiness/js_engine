///|
test "candidate JSON.parse stops bounded execution before native parsing" {
  @budget_suite.assert_json_parse_stops_bounded_execution_before_native_parsing()
}

///|
test "candidate JSON.stringify stops bounded execution before native escaping" {
  @budget_suite.assert_json_stringify_stops_bounded_execution_before_native_escaping()
}

///|
test "candidate JSON.stringify preserves root protocol ordering before execution control" {
  @budget_suite.assert_json_stringify_preserves_root_protocol_ordering_before_execution_control()
}

///|
test "candidate JSON.stringify preserves revoked Proxy IsArray error precedence" {
  @budget_suite.assert_json_stringify_preserves_revoked_proxy_isarray_error_precedence()
}

///|
test "candidate JSON.stringify treats callable Proxy as undefined without native progress" {
  @budget_suite.assert_json_stringify_treats_callable_proxy_as_undefined_without_native_progress()
}

///|
test "candidate JSON.stringify observes boxed String ToPrimitive before native escaping" {
  @budget_suite.assert_json_stringify_observes_boxed_string_toprimitive_before_native_escaping()
}

///|
test "candidate JSON.stringify trivial primitive remains bounded" {
  @budget_suite.assert_json_stringify_trivial_primitive_remains_bounded()
}

///|
test "candidate JSON.parse execution-control stop faults Agent" {
  @budget_suite.assert_json_parse_execution_control_stop_faults_agent()
}

///|
test "candidate JSON.stringify replacer list stops after length and before first Get" {
  @budget_suite.assert_json_stringify_replacer_list_stops_before_first_get()
}

///|
test "candidate JSON.parse conversion throws before execution control" {
  @budget_suite.assert_json_parse_conversion_throws_before_execution_control()
}
