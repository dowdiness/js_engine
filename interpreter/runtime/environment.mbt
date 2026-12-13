///|
#derive(Debug, Eq)
pub(all) enum BindingKind {
  LetBinding
  ConstBinding
  VarBinding
  // §9.1.1.1 CreateImmutableBinding(N, false): immutable but S=false means
  // TypeError only in strict mode; non-strict assignment is silently ignored.
  // Used for named function expression self-name bindings per §14.1.22.
  FunctionNameBinding
}

///|
pub extend BindingKind with @debug.Debug::{to_repr}

///|
pub extend BindingKind with Eq::{equal, not_equal}

///|
pub impl Show for BindingKind with fn output(self, logger) {
  logger.write(Debug::to_repr(self))
}

///|
pub extend BindingKind with Show::{output, to_string}

///|
pub(all) struct Binding {
  mut value : Value
  kind : BindingKind
  mut initialized : Bool
  // Annex B §B.3.3.3: set when this binding was created or marked eligible
  // by the Annex B block-level function extension. Runtime block-entry
  // reinit only updates bindings whose `annex_b_hoisted` is true — this
  // prevents overwriting genuine lex bindings while allowing updates to
  // params (LetBinding kind) reused by the extension.
  mut annex_b_hoisted : Bool
  // True if this binding was created as a function parameter (including
  // rest parameters). Parameters share BindingKind=LetBinding with real
  // `let` declarations, but §B.3.4 treats `var name` as non-conflicting
  // with params (so Annex B hoist may tag them), while real `let` must
  // suppress the extension. This flag is the only runtime-distinguishable
  // signal, since at tag-time both are `initialized=true`.
  is_parameter : Bool
}

///|
/// An opaque capability for one local environment binding. The capability
/// retains the binding cell itself, so captured activations and direct eval
/// observe the same mutable identity without exposing Binding's fields.
pub struct EnvironmentSlot {
  priv name : String
  priv binding : Binding
}

///|
/// Resolve one local binding once for indexed bytecode access. The caller
/// retains the returned capability and must not repeat name lookup per op.
pub fn Environment::resolve_slot(
  self : Environment,
  name : String,
) -> EnvironmentSlot? {
  match self.bindings.get(name) {
    Some(binding) => Some({ name, binding, })
    None => None
  }
}

///|
/// Read a binding through its runtime-owned capability, preserving TDZ
/// diagnostics and the exact cell identity captured by the environment.
pub fn EnvironmentSlot::read(self : EnvironmentSlot) -> Value raise Error {
  if !self.binding.initialized {
    raise @errors.ReferenceError(
      message="Cannot access '\{self.name}' before initialization",
    )
  }
  self.binding.value
}

///|
/// Initialize a declaration's TDZ cell. Initialization is distinct from
/// assignment so the runtime, rather than bytecode, owns declaration state.
pub fn EnvironmentSlot::initialize(
  self : EnvironmentSlot,
  value : Value,
) -> Unit {
  self.binding.value = value
  self.binding.initialized = true
}

///|
/// Assign an already initialized binding, enforcing TDZ and const semantics
/// at the runtime boundary while retaining the shared cell identity.
pub fn EnvironmentSlot::assign(
  self : EnvironmentSlot,
  value : Value,
  strict~ : Bool = false,
) -> Unit raise Error {
  assign_binding_value(self.binding, self.name, value, strict)
}

///|

///|
/// ECMA-262 §9.3 PrivateName binding kind within a PrivateEnvironment.
pub(all) enum PrivateNameEntry {
  PrivateField(Value) // brand symbol (instance or static)
  PrivateMethod(Value, Value) // (brand symbol, method function value)
}

///|
/// ECMA-262 §9.3 PrivateEnvironment Record.
/// Represents the lexical private name scope introduced by a class declaration
/// or expression, mapping each declared `#name` to its brand symbol and
/// optional shared private method value.
pub(all) struct PrivateEnvironment {
  outer : PrivateEnvironment?
  names : Map[String, PrivateNameEntry]
}

///|
pub fn PrivateEnvironment::new(
  outer~ : PrivateEnvironment? = None,
) -> PrivateEnvironment {
  { outer, names: Map([]), }
}

///|
pub fn PrivateEnvironment::resolve(
  self : PrivateEnvironment,
  name : String,
) -> PrivateNameEntry? {
  let mut cur : PrivateEnvironment? = Some(self)
  while cur is Some(pe) {
    match pe.names.get(name) {
      Some(entry) => return Some(entry)
      None => cur = pe.outer
    }
  }
  None
}

///|
/// Per-call state attached to a derived class constructor's environment.
/// Groups the fields that only exist together during `super()` evaluation so
/// ordinary block/function scopes do not carry them and partial states are
/// unrepresentable.
pub(all) struct DerivedConstructorState {
  /// Active derived class constructor for `super()` GetSuperConstructor.
  active_class_function : Value
  /// Pre-`super()` instance held by a derived class constructor environment.
  pending_this : Value
  /// Deferred instance-field initializer invoked after `super()` establishes `this`.
  init_instance_fields : Value?
  /// True once `super()` has bound `this` via BindThisValue.
  mut this_initialized_by_super : Bool
}

///|
/// Semantic kind of an `Environment`, grouping mutually exclusive scope metadata
/// into a single algebraic data type so illegal combinations are unrepresentable
/// and `PerformEval` / `[[NewTarget]]` / `super` queries are exhaustive.
pub(all) enum ScopeKind {
  /// Ordinary block, global, class, arrow, or module scope.
  Plain
  /// Ordinary function or generator activation carrying `[[NewTarget]]` and
  /// the `PerformEval` method-context boundary.
  Function(new_target~ : Value, is_method~ : Bool)
  /// Base class constructor activation (`[[NewTarget]]`; inherits
  /// `[[HomeObject]]` from its enclosing `MethodHome` scope).
  BaseConstructor(new_target~ : Value)
  /// Derived class constructor activation (`[[NewTarget]]` + `super()` state).
  DerivedConstructor(new_target~ : Value, state~ : DerivedConstructorState)
  /// Shared home-object scope enclosing class or object-literal methods.
  MethodHome(Value)
  /// Class field initializer scope (`new.target` = `undefined`, `super.prop`
  /// allowed, `arguments` forbidden in direct `eval`).
  ClassFieldInitializer
  /// Non-strict direct `eval` lexical scope that reconciles function
  /// declarations into its enclosing var scope.
  EvalReconcile
  /// Generator `for-of` loop body scope holding a saved resume value across yield.
  ForOfResume(Value)
}

///|
pub(all) struct Environment {
  bindings : Map[String, Binding]
  parent : Environment?
  mut is_var_scope : Bool // true for function/global scopes (where var is hoisted to)
  mut with_object : Value? // For 'with' statement: the live object to proxy lookups through
  mut realm_state : RealmState? // Realm that owns host-installed builtin functions.
  mut interpreter_context : Interpreter? // Interpreter explicitly threaded through this scope chain.
  mut private_env : PrivateEnvironment? // Lexical PrivateEnvironment (ECMA-262 §9.3).
  /// Semantic kind of this scope.
  mut scope_kind : ScopeKind
  /// Lazily allocated set of non-strict `eval`-created var names that remain
  /// deletable in this var scope.
  mut eval_deletable_vars : @set.Set[String]?
}

///|
pub fn Environment::new(
  parent~ : Environment? = None,
  scope_kind~ : ScopeKind = Plain,
) -> Environment {
  let (realm_state, interpreter_context, private_env) = match parent {
    Some(parent) =>
      (parent.realm_state, parent.interpreter_context, parent.private_env)
    None => (None, None, None)
  }
  {
    bindings: Map([]),
    parent,
    is_var_scope: false,
    with_object: None,
    realm_state,
    interpreter_context,
    private_env,
    scope_kind,
    eval_deletable_vars: None,
  }
}

///|
fn Environment::ancestors(self : Environment) -> Iter[Environment] {
  let mut cur : Environment? = Some(self)
  Iter(fn() {
    match cur {
      Some(env) => {
        cur = env.parent
        Some(env)
      }
      None => None
    }
  })
}

///|
fn[T] Environment::find_in_chain(
  self : Environment,
  extract : (Environment) -> T?,
) -> T? {
  for env in self.ancestors() {
    if extract(env) is Some(v) {
      return Some(v)
    }
  }
  None
}

///|
fn Environment::find_home_object(self : Environment) -> Value? {
  self.find_in_chain(fn(env) {
    match env.scope_kind {
      MethodHome(home) => Some(home)
      _ => None
    }
  })
}

///|
fn Environment::find_new_target(self : Environment) -> Value? {
  self.find_in_chain(fn(env) {
    match env.scope_kind {
      Function(new_target~, ..)
      | BaseConstructor(new_target~)
      | DerivedConstructor(new_target~, ..) => Some(new_target)
      ClassFieldInitializer => Some(Undefined)
      Plain | MethodHome(_) | EvalReconcile | ForOfResume(_) => None
    }
  })
}

///|
fn Environment::find_derived_constructor(
  self : Environment,
) -> DerivedConstructorState? {
  self.find_in_chain(fn(env) {
    match env.scope_kind {
      DerivedConstructor(state~, ..) => Some(state)
      _ => None
    }
  })
}

///|
fn Environment::is_in_class_field_initializer(self : Environment) -> Bool {
  self.ancestors().any(fn(env) { env.scope_kind is ClassFieldInitializer })
}

///|
fn Environment::mark_eval_deletable_var(
  self : Environment,
  name : String,
) -> Unit {
  match self.eval_deletable_vars {
    Some(vars) => vars.insert(name)
    None => self.eval_deletable_vars = Some(Set([name]))
  }
}

///|
fn Environment::is_eval_deletable_var(
  self : Environment,
  name : String,
) -> Bool {
  self
  .ancestors()
  .any(fn(env) { env.eval_deletable_vars is Some(vars) && vars.contains(name) })
}

///|
/// Walk up the scope chain to find the nearest variable environment
/// (function or global scope where var declarations are hoisted to).
pub fn Environment::find_var_env(self : Environment) -> Environment {
  guard !self.is_var_scope else { return self }
  match self.parent {
    Some(parent) => parent.find_var_env()
    None => self // Global scope (no parent) is always a variable scope
  }
}

///|
pub fn Environment::def(
  self : Environment,
  name : String,
  value : Value,
  kind : BindingKind,
) -> Unit raise Error {
  match self.bindings.get(name) {
    Some(existing) =>
      // var can redeclare var, but nothing else can redeclare
      if kind == VarBinding && existing.kind == VarBinding {
        // Allow var/var redeclaration - just update the value
        existing.value = value
      } else {
        raise @errors.SyntaxError(
          message="Identifier '\{name}' has already been declared",
        )
      }
    None =>
      self.bindings[name] = {
        value,
        kind,
        initialized: true,
        annex_b_hoisted: false,
        is_parameter: false,
      }
  }
}

///|
/// Define a function parameter binding. Parameters are stored as
/// `LetBinding` with `is_parameter: true` so the Annex B block-level
/// function extension can distinguish them from real `let` declarations.
pub fn Environment::def_parameter(
  self : Environment,
  name : String,
  value : Value,
) -> Unit raise Error {
  if self.bindings.contains(name) {
    raise @errors.SyntaxError(
      message="Identifier '\{name}' has already been declared",
    )
  }
  self.bindings[name] = {
    value,
    kind: LetBinding,
    initialized: true,
    annex_b_hoisted: false,
    is_parameter: true,
  }
}

///|
/// Define an uninitialized parameter TDZ binding. Used by the parameter
/// pre-pass (§10.2.11 step 21) so self/forward-referring defaults throw
/// ReferenceError rather than resolving the outer scope's binding.
pub fn Environment::def_param_tdz(
  self : Environment,
  name : String,
) -> Unit raise Error {
  if self.bindings.contains(name) {
    raise @errors.SyntaxError(
      message="Identifier '\{name}' has already been declared",
    )
  }
  self.bindings[name] = {
    value: Undefined,
    kind: LetBinding,
    initialized: false,
    annex_b_hoisted: false,
    is_parameter: true,
  }
}

///|
/// Define a TDZ binding (let/const before initialization)
pub fn Environment::def_tdz(
  self : Environment,
  name : String,
  kind : BindingKind,
) -> Unit raise Error {
  if self.bindings.contains(name) {
    raise @errors.SyntaxError(
      message="Identifier '\{name}' has already been declared",
    )
  }
  self.bindings[name] = {
    value: Undefined,
    kind,
    initialized: false,
    annex_b_hoisted: false,
    is_parameter: false,
  }
}

///|
/// Ensure a local lexical binding exists without exposing the binding map to
/// compiler clients. Existing parameters/captures are intentionally reused.
fn Environment::def_tdz_if_absent(
  self : Environment,
  name : String,
  kind : BindingKind,
) -> Unit raise Error {
  if !self.bindings.contains(name) {
    self.def_tdz(name, kind)
  }
}

///|
/// Ensure a local `let` binding exists without exposing BindingKind to the
/// compiler's indexed-slot path.
pub fn Environment::def_let_tdz_if_absent(
  self : Environment,
  name : String,
) -> Unit raise Error {
  self.def_tdz_if_absent(name, LetBinding)
}

///|
/// Ensure a local `const` binding exists without exposing BindingKind to the
/// compiler's indexed-slot path.
pub fn Environment::def_const_tdz_if_absent(
  self : Environment,
  name : String,
) -> Unit raise Error {
  self.def_tdz_if_absent(name, ConstBinding)
}

///|
/// Initialize a TDZ binding (when declaration is executed)
pub fn Environment::initialize(
  self : Environment,
  name : String,
  value : Value,
) -> Unit raise Error {
  match self.bindings.get(name) {
    Some(binding) => {
      binding.value = value
      binding.initialized = true
    }
    None =>
      raise @errors.InternalError(
        message="Cannot initialize non-existent binding '\{name}'",
      )
  }
}

///|
/// Walk the scope chain to find an existing binding for `name` and
/// initialize it with `value`. Unlike `initialize`, which only looks at
/// the local env, this climbs parents. Needed for `super()` to write
/// `this` back to the derived class's param env when body execution
/// happens in a separate body env (§10.2.11 split). For derived-constructor
/// TDZ `this`, the write follows BindThisValue and rejects a second
/// initialization.
pub fn Environment::initialize_in_chain(
  self : Environment,
  name : String,
  value : Value,
) -> Unit raise Error {
  match self.bindings.get(name) {
    Some(binding) => {
      if name == "this" {
        let initialized_by_super = match self.scope_kind {
          DerivedConstructor(state~, ..) => state.this_initialized_by_super
          _ => false
        }
        if binding.initialized &&
          (binding.kind == LetBinding || initialized_by_super) {
          raise @errors.ReferenceError(
            message="Super constructor may only be called once",
          )
        }
      }
      binding.value = value
      binding.initialized = true
      if name == "this" {
        if self.scope_kind is DerivedConstructor(state~, ..) {
          state.this_initialized_by_super = true
        }
      }
    }
    None =>
      match self.parent {
        Some(parent) => parent.initialize_in_chain(name, value)
        None =>
          raise @errors.InternalError(
            message="Cannot initialize non-existent binding '\{name}' in chain",
          )
      }
  }
}

///|
pub fn Environment::def_builtin(
  self : Environment,
  name : String,
  value : Value,
) -> Unit {
  let bound_value = match self.realm_state {
    Some(realm_state) =>
      stamp_function_realm_from_state_if_unstamped(value, realm_state)
    None => value
  }
  self.bindings[name] = {
    value: bound_value,
    kind: VarBinding,
    initialized: true,
    annex_b_hoisted: false,
    is_parameter: false,
  }
}

///|
pub fn Environment::has(self : Environment, name : String) -> Bool raise Error {
  self.resolve_binding_env(name) is Some(_)
}

///|
fn Environment::resolve_binding_env(
  self : Environment,
  name : String,
) -> Environment? raise Error {
  // Check with_object first for 'with' statement environments
  match self.with_object {
    Some(obj) => {
      let has_with = with_object_has(self.interpreter_context, obj, name)
      if has_with {
        return Some(self)
      }
    }
    None => ()
  }
  match self.bindings.get(name) {
    Some(_) => Some(self)
    None =>
      match self.parent {
        Some(parent) => parent.resolve_binding_env(name)
        None => None
      }
  }
}

///|
/// Walk up the scope chain to find a var-compatible binding with the given
/// name. Formal parameters are included because sloppy function-body `var`
/// declarations may redeclare and update mapped parameter bindings.
pub fn Environment::has_var(self : Environment, name : String) -> Bool {
  match self.bindings.get(name) {
    Some(binding) =>
      if binding.kind == VarBinding || binding.is_parameter {
        true
      } else {
        // Name exists but is let/const — continue searching parent scopes
        match self.parent {
          Some(parent) => parent.has_var(name)
          None => false
        }
      }
    None =>
      match self.parent {
        Some(parent) => parent.has_var(name)
        None => false
      }
  }
}

///|
/// Assign to the nearest var-compatible binding with the given name, skipping
/// real let/const bindings in intervening scopes. This is needed for eval'd var
/// declarations that must target the function scope's var or parameter binding,
/// even when a block-scoped let/const shadows the name in between.
pub fn Environment::assign_var(
  self : Environment,
  name : String,
  value : Value,
) -> Unit raise Error {
  match self.bindings.get(name) {
    Some(binding) =>
      if binding.kind == VarBinding || binding.is_parameter {
        binding.value = value
      } else {
        // Skip real let/const binding, look in parent
        match self.parent {
          Some(parent) => parent.assign_var(name, value)
          None => raise @errors.ReferenceError(message="\{name} is not defined")
        }
      }
    None =>
      match self.parent {
        Some(parent) => parent.assign_var(name, value)
        None => raise @errors.ReferenceError(message="\{name} is not defined")
      }
  }
}

///|
pub fn Environment::get(self : Environment, name : String) -> Value raise Error {
  self.get_with_strict(name, false)
}

///|
fn Environment::get_with_strict(
  self : Environment,
  name : String,
  strict : Bool,
) -> Value raise Error {
  // Check with_object first for 'with' statement environments
  match self.with_object {
    Some(obj) => {
      let result = with_object_get(self.interpreter_context, obj, name, strict~)
      match result {
        Some(v) => return v
        None => ()
      }
    }
    None => ()
  }
  match self.bindings.get(name) {
    Some(binding) =>
      if !binding.initialized {
        raise @errors.ReferenceError(
          message="Cannot access '\{name}' before initialization",
        )
      } else {
        resolve_module_export_value(binding.value)
      }
    None =>
      match self.parent {
        Some(parent) => parent.get_with_strict(name, strict)
        None => raise @errors.ReferenceError(message="\{name} is not defined")
      }
  }
}

///|
pub fn Environment::assign(
  self : Environment,
  name : String,
  value : Value,
) -> Unit raise Error {
  self.assign_with_strict(name, value, false)
}

///|
fn Environment::assign_with_strict(
  self : Environment,
  name : String,
  value : Value,
  strict : Bool,
) -> Unit raise Error {
  // Check with_object first for 'with' statement environments
  match self.with_object {
    Some(obj) =>
      if with_object_has(self.interpreter_context, obj, name) {
        let still_present = match self.interpreter_context {
          Some(interp) => interp.has_property_key(obj, String_(name))
          None => true
        }
        if !still_present {
          if strict {
            raise @errors.ReferenceError(message="\{name} is not defined")
          }
          with_object_set(self.interpreter_context, obj, name, value, strict~)
          return
        }
        with_object_set(self.interpreter_context, obj, name, value, strict~)
        return
      }
    None => ()
  }
  match self.bindings.get(name) {
    Some(binding) => assign_binding_value(binding, name, value, strict)
    None =>
      match self.parent {
        Some(parent) => parent.assign_with_strict(name, value, strict)
        None => raise @errors.ReferenceError(message="\{name} is not defined")
      }
  }
}

///|
fn Environment::assign_resolved(
  self : Environment,
  name : String,
  value : Value,
  strict : Bool,
) -> Unit raise Error {
  match self.with_object {
    Some(obj) => {
      match self.interpreter_context {
        Some(interp) => {
          let still_present = interp.has_property_key(obj, String_(name))
          if strict && !still_present {
            raise @errors.ReferenceError(message="\{name} is not defined")
          }
        }
        None => ()
      }
      with_object_set(self.interpreter_context, obj, name, value, strict~)
      return
    }
    None => ()
  }
  match self.bindings.get(name) {
    Some(binding) => assign_binding_value(binding, name, value, strict)
    None => raise @errors.ReferenceError(message="\{name} is not defined")
  }
}

///|
fn assign_binding_value(
  binding : Binding,
  name : String,
  value : Value,
  strict : Bool,
) -> Unit raise Error {
  if !binding.initialized {
    raise @errors.ReferenceError(
      message="Cannot access '\{name}' before initialization",
    )
  } else if binding.kind == ConstBinding {
    raise @errors.TypeError(message="Assignment to constant variable '\{name}'")
  } else if binding.kind == FunctionNameBinding {
    if strict {
      raise @errors.TypeError(
        message="Assignment to constant variable '\{name}'",
      )
    }
    // Non-strict: silently ignore per §9.1.1.1 CreateImmutableBinding(N, false)
  } else {
    binding.value = value
  }
}

///|
/// Check if a property is blocked by @@unscopables on the binding object
fn is_blocked_by_unscopables(
  interp : Interpreter,
  obj : Value,
  name : String,
) -> Bool raise Error {
  let unscopables_sym = interp.realm_state.well_known_symbols.unscopables
  let unscopables = interp.get_computed_property(
    obj,
    Symbol(unscopables_sym),
    @token.Loc::default(),
  )
  if is_object_value(unscopables) {
    is_truthy(interp.get_property(unscopables, name, @token.Loc::default()))
  } else {
    false
  }
}

///|
/// Check if a with-object (or its prototype chain) has a property
fn with_object_has(
  interp_context : Interpreter?,
  obj : Value,
  name : String,
) -> Bool raise Error {
  match interp_context {
    Some(interp) =>
      if interp.has_property_key(obj, String_(name)) {
        return !is_blocked_by_unscopables(interp, obj, name)
      } else {
        return false
      }
    None => ()
  }
  let mut current = obj
  while true {
    match current {
      Object(data) => {
        if data.bag.properties.contains(name) {
          return true
        }
        // Check descriptors (for accessor-only properties)
        if data.bag.descriptors.contains(name) {
          return true
        }
        current = data.prototype
      }
      _ => break
    }
  }
  false
}

///|
/// Internal marker for a selected with binding that disappeared before its
/// value was read. The identifier-reference boundary normalizes it to the
/// user-visible ReferenceError without falling back to globalThis.
fn with_object_binding_missing_message(name : String) -> String {
  "__js_engine_with_binding_missing__:" + name
}

///|
fn with_object_get(
  interp_context : Interpreter?,
  obj : Value,
  name : String,
  strict~ : Bool = false,
) -> Value? raise Error {
  match interp_context {
    Some(interp) => {
      // Check if the property exists (spec's HasProperty). For proxies
      // this triggers the has trap exactly once.
      let has_prop = interp.has_property_key(obj, String_(name))
      if has_prop {
        if !is_blocked_by_unscopables(interp, obj, name) {
          // HasBinding and GetBindingValue are separate spec steps. The
          // unscopables lookup may delete the binding, so re-check
          // HasProperty without running @@unscopables a second time.
          let still_present = interp.has_property_key(obj, String_(name))
          if !still_present {
            return if strict {
              raise @errors.ReferenceError(
                message=with_object_binding_missing_message(name),
              )
            } else {
              Some(Undefined)
            }
          }
          return Some(interp.get_property(obj, name, @token.Loc::default()))
        }
      }
      return None
    }
    None => ()
  }
  let mut current = obj
  while true {
    match current {
      Object(data) => {
        match data.bag.properties.get(name) {
          Some(v) => return Some(v)
          None => ()
        }
        current = data.prototype
      }
      _ => break
    }
  }
  None
}

///|
/// Set a property on a with-object (always sets on the own object)
fn with_object_set(
  interp_context : Interpreter?,
  obj : Value,
  name : String,
  value : Value,
  strict~ : Bool = false,
) -> Unit raise Error {
  match interp_context {
    Some(interp) => {
      let _ = interp.set_property(
        obj,
        name,
        value,
        @token.Loc::default(),
        strict~,
      )
      return
    }
    None => ()
  }
  match obj {
    Object(data) => data.bag.properties[name] = value
    _ => ()
  }
}

///|
/// Find the with-object for a name (walking up env chain to find a with env containing this name)
pub fn Environment::find_with_object(
  self : Environment,
  name : String,
) -> Value? raise Error {
  match self.with_object {
    Some(obj) =>
      if with_object_has(self.interpreter_context, obj, name) {
        return Some(obj)
      }
    None => ()
  }
  match self.parent {
    Some(parent) => parent.find_with_object(name)
    None => None
  }
}
