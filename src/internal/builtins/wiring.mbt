///|
/// Wiring layer: connects the pure ECMA-262 execution engine (runtime) with
/// the standard library implementations (stdlib).

///|
/// Create a new pure ECMA-262 interpreter wired with the standard library.
pub fn new_interpreter(
  annex_b~ : Bool = false,
  agent? : @runtime.AgentState,
  source_parser? : @runtime.SourceParser,
  setup_test262_harness~ : Bool = true,
) -> @runtime.Interpreter {
  let agent = match agent {
    Some(existing) => existing
    None => @runtime.AgentState::new(source_parser?)
  }
  @runtime.Interpreter::new(
    annex_b~,
    agent~,
    setup_builtins=fn(env, realm_state, ab) {
      setup_builtins_with_realm_state(env, realm_state, annex_b=ab)
    },
    setup_harness=fn(env, global_this) {
      if setup_test262_harness {
        setup_harness_builtins(env, global_this)
      }
    },
    stdlib_hooks=make_stdlib_hooks(agent),
  )
}

///|
/// Build the StdlibHooks struct that wires stdlib dispatch functions
/// into the runtime property lookup system.
fn make_stdlib_hooks(agent : @runtime.AgentState) -> @runtime.StdlibHooks {
  {
    get_string_method: fn(s, prop, realm_state, annex_b) {
      get_string_method(s, prop, realm_state, annex_b~)
    },
    get_number_method: fn(obj, prop, realm_state) {
      get_number_method(obj, prop, realm_state)
    },
    get_array_method_with_interp: fn(data, prop, realm_state) {
      get_array_method_with_interp(data, prop, realm_state)
    },
    get_map_method: fn(data, prop, realm_state) {
      get_map_method(data, prop, realm_state)
    },
    get_set_method: fn(data, prop, realm_state) {
      get_set_method(data, prop, realm_state)
    },
    get_promise_method: fn(data, prop, realm_state) {
      get_promise_method(data, prop, realm_state)
    },
    make_regexp_object: (realm_state, pattern, flags) => {
      make_regexp_object_with_realm_state(pattern, flags, realm_state)
    },
    typedarray_get_index: fn(data, idx) { typedarray_get_index(data, idx) },
    typedarray_set_index: fn(data, idx, val) {
      typedarray_set_index(data, idx, val)
    },
    typedarray_is_valid_index: fn(data, idx) {
      typedarray_is_valid_index(data, idx)
    },
    create_realm: fn() { new_interpreter(agent~) },
  }
}
