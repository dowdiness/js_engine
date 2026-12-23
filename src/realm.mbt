///|
/// An ECMAScript Realm (ECMA-262 §9.3): owns an isolated global object,
/// intrinsic set, and module registry within its parent `Agent`.
struct Realm {
  agent : Agent
  interp : @runtime.Interpreter
}

///|
/// A parsed classic ECMAScript Script (ECMA-262 §16.1).
struct Script {
  realm : Realm
  program : @ast.Program
  name : String?
}

///|
/// A parsed ECMAScript Module (ECMA-262 §16.2).
struct Module {
  realm : Realm
  program : @ast.Program
  specifier : String
  mut exports : Map[String, @runtime.Value]?
}

///|
/// Return the parent `Agent` that owns this `Realm`.
pub fn Realm::agent(self : Realm) -> Agent {
  self.agent
}

///|
/// Return this Realm's `globalThis` object as a `Value`.
pub fn Realm::global_this(self : Realm) -> Value {
  { realm: self, raw: self.interp.global_this, }
}

///|
/// Return `undefined` bound to this Realm.
pub fn Realm::undefined(self : Realm) -> Value {
  { realm: self, raw: @runtime.Undefined, }
}

///|
/// Return `null` bound to this Realm.
pub fn Realm::null(self : Realm) -> Value {
  { realm: self, raw: @runtime.Null, }
}

///|
/// Create a new ordinary empty JavaScript object (`{}`) in this Realm.
pub fn Realm::create_object(self : Realm) -> Value raise EngineError {
  self.agent.require_live(Operation::DefineGlobal)
  let proto = self.interp.realm_state.get_obj_proto()
  let raw = @runtime.make_object(
    Map([]),
    proto,
    Ordinary,
    "Object",
    Map([]),
    true,
  )
  { realm: self, raw, }
}

///|
fn[T] Realm::run_agent_turn(
  self : Realm,
  operation~ : Operation,
  phase~ : Phase,
  source_name~ : String?,
  policy~ : ExecutionPolicy?,
  body : () -> T raise,
) -> T raise EngineError {
  let prev_realm = self.agent.active_realm
  self.agent.lifecycle = AgentState::Running
  self.agent.active_realm = Some(self)
  defer {
    self.agent.active_realm = prev_realm
    if self.agent.lifecycle == AgentState::Running {
      self.agent.lifecycle = AgentState::Available
    }
  }
  let observed = @runtime.observe_source_failure(self.interp.realm_state, fn() raise {
    @runtime.with_source_identity(self.interp.realm_state, source_name, fn() raise {
      match policy {
        Some(p) =>
          self.agent.runtime_agent.with_execution_policy(p.to_runtime(), body)
        None => body()
      }
    })
  })
  match observed {
    Ok(value) => value
    Err(failure) => {
      let failure_source = match failure.source_identity() {
        Some(id) => Some(id)
        None => source_name
      }
      raise self.agent.classify_error(
        Some(self),
        failure.cause(),
        operation~,
        phase~,
        source_name=failure_source,
        location=point_source_location(failure.location()),
      )
    }
  }
}

///|
fn[T] Realm::run_live_op(
  self : Realm,
  operation~ : Operation,
  phase~ : Phase,
  body : () -> T raise,
) -> T raise EngineError {
  self.agent.require_live(operation)
  if self.agent.lifecycle == AgentState::Running {
    match @runtime.observe_source_failure(self.interp.realm_state, body) {
      Ok(value) => value
      Err(failure) =>
        raise self.agent.classify_error(
          Some(self),
          failure.cause(),
          operation~,
          phase~,
          source_name=failure.source_identity(),
          location=point_source_location(failure.location()),
        )
    }
  } else {
    self.run_agent_turn(
      operation~,
      phase~,
      source_name=None,
      policy=self.agent.effective_policy(None),
      body,
    )
  }
}

///|
fn Realm::exec_stmts(
  self : Realm,
  stmts : Array[@ast.Stmt],
) -> @runtime.Value raise {
  if @mode.candidate_mode_enabled() {
    @compiler.run_candidate_program(self.interp, stmts)
  } else {
    self.interp.run(stmts)
  }
}

///|
/// Parse classic JavaScript source into a reusable `Script`.
pub fn Realm::parse_script(
  self : Realm,
  source : String,
  name? : String,
) -> Script raise EngineError {
  self.agent.require_live(Operation::ParseScript)
  match @parser.parse_diagnostic(source, goal=@token.Script) {
    Ok(program) => { realm: self, program, name, }
    Err(failure) =>
      raise ParseFailed(
        make_diagnostic(
          kind=FailureKind::ParseError,
          message=failure.message(),
          operation=Operation::ParseScript,
          phase=Phase::Parse,
          source_name=name,
          location=Some(parse_failure_location(failure)),
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=self.agent.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
/// Evaluate a previously parsed `Script` in this Realm and return its completion value.
pub fn Realm::evaluate_script(
  self : Realm,
  script : Script,
  policy? : ExecutionPolicy,
) -> Value raise EngineError {
  guard physical_equal(self, script.realm) else { raise ForeignValue }
  self.agent.require_available(Operation::EvaluateScript)
  let eff_policy = self.agent.effective_policy(policy)
  let raw = self.run_agent_turn(
    operation=Operation::EvaluateScript,
    phase=Phase::Execute,
    source_name=script.name,
    policy=eff_policy,
    fn() raise { self.exec_stmts(script.program.stmts) },
  )
  { realm: self, raw, }
}

///|
/// Parse and evaluate classic JavaScript source in this Realm, returning its completion value.
pub fn Realm::eval(
  self : Realm,
  source : String,
  name? : String,
  policy? : ExecutionPolicy,
) -> Value raise EngineError {
  self.agent.require_available(Operation::EvaluateScript)
  let script = self.parse_script(source, name?)
  self.evaluate_script(script, policy?)
}

///|
/// Parse and evaluate classic JavaScript source in this Realm and decode the
/// completion value via `FromValue`.
pub fn[R : FromValue] Realm::eval_as(
  self : Realm,
  source : String,
  name? : String,
  policy? : ExecutionPolicy,
) -> R raise EngineError {
  let result = self.eval(source, name?, policy?)
  FromValue::from_value(result)
}

///|
/// Parse ES module source into a `Module`.
pub fn Realm::parse_module(
  self : Realm,
  source : String,
  specifier~ : String,
) -> Module raise EngineError {
  self.agent.require_live(Operation::ParseModule)
  match @parser.parse_diagnostic(source, goal=@token.Module) {
    Ok(program) => { realm: self, program, specifier, exports: None, }
    Err(failure) =>
      raise ParseFailed(
        make_diagnostic(
          kind=FailureKind::ParseError,
          message=failure.message(),
          operation=Operation::ParseModule,
          phase=Phase::Parse,
          source_name=Some(specifier),
          location=Some(parse_failure_location(failure)),
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=self.agent.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
/// Evaluate a `Module` in this Realm (ECMA-262 §16.2.1.5.2) and return its namespace object.
pub fn Realm::evaluate_module(
  self : Realm,
  mod : Module,
  policy? : ExecutionPolicy,
) -> Value raise EngineError {
  guard physical_equal(self, mod.realm) else { raise ForeignValue }
  self.agent.require_available(Operation::EvaluateModule)
  let eff_policy = self.agent.effective_policy(policy)
  let exports = self.run_agent_turn(
    operation=Operation::EvaluateModule,
    phase=Phase::Execute,
    source_name=Some(mod.specifier),
    policy=eff_policy,
    fn() raise { self.interp.run_module(mod.program.stmts) },
  )
  self.interp.register_module(mod.specifier, exports)
  mod.exports = Some(exports)
  self.module_namespace(mod)
}

///|
/// Parse, link, instantiate, and evaluate a complete ES module graph in
/// dependency order within this Realm (supporting cyclic imports and live
/// bindings).
pub fn Realm::evaluate_modules(
  self : Realm,
  modules : Array[ModuleSource],
  policy? : ExecutionPolicy,
) -> Unit raise EngineError {
  self.agent.require_available(Operation::EvaluateModule)
  let eff_policy = self.agent.effective_policy(policy)
  ignore(
    self.run_agent_turn(
      operation=Operation::EvaluateModule,
      phase=Phase::Execute,
      source_name=modules.last().map(fn(m) { m.specifier }),
      policy=eff_policy,
      fn() raise {
        let parsed_modules : Array[(String, Array[@ast.Stmt])] = []
        for m in modules {
          let prog = @parser.parse(m.source, goal=@token.Module)
          parsed_modules.push((m.specifier, prog.stmts))
        }
        self.interp.run_modules(parsed_modules)
      },
    ),
  )
}

///|
/// Detach an ECMA-262 `ArrayBuffer` value (ECMA-262 §25.1.2.3).
/// Raises `TypeMismatch` if `value` is not an `ArrayBuffer`.
pub fn Realm::detach_array_buffer(
  self : Realm,
  value : Value,
) -> Unit raise EngineError {
  self.agent.require_live(Operation::Call)
  self.agent.require_same_agent(value)
  guard @runtime.detach_arraybuffer_value(value.raw) else {
    raise TypeMismatch(expected="ArrayBuffer", actual=value.kind())
  }
}

///|
/// Return the module namespace object for an evaluated `Module`.
pub fn Realm::module_namespace(
  self : Realm,
  mod : Module,
) -> Value raise EngineError {
  guard physical_equal(self, mod.realm) else { raise ForeignValue }
  self.agent.require_live(Operation::EvaluateModule)
  let exports = match mod.exports {
    Some(map) => map
    None =>
      raise InvalidState(
        self.agent.lifecycle,
        make_diagnostic(
          kind=FailureKind::InvalidState,
          message="Module '\{mod.specifier}' has not been evaluated yet",
          operation=Operation::EvaluateModule,
          phase=Phase::Lookup,
          source_name=Some(mod.specifier),
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=self.agent.pending_jobs_snapshot(),
        ),
      )
  }
  let props : Map[String, @runtime.Value] = Map([])
  let descs : Map[String, @runtime.PropDescriptor] = Map([])
  for k, v in exports {
    props[k] = v
    descs[k] = Data(writable=false, enumerable=true, configurable=false)
  }
  let raw = @runtime.make_object(
    props,
    @runtime.Null,
    Ordinary,
    "Module",
    descs,
    false,
  )
  { realm: self, raw, }
}

///|
/// Read a property from this Realm's `globalThis`.
#alias("_[_]")
pub fn Realm::get(self : Realm, key : String) -> Value raise EngineError {
  self.global_this().get(key)
}

///|
/// Set a property on this Realm's `globalThis`.
#alias("_[_]=_")
pub fn[T : IntoValue] Realm::set(
  self : Realm,
  key : String,
  value : T,
) -> Unit raise EngineError {
  self.global_this().set(key, value)
}

///|
/// Define an immutable global binding and own property on `globalThis`.
pub fn[T : IntoValue] Realm::define_global(
  self : Realm,
  name : String,
  value : T,
) -> Unit raise EngineError {
  self.agent.require_available(Operation::DefineGlobal)
  let js_val = value.into_value(self)
  self.agent.require_same_agent(js_val)
  let has_binding = self.interp.global.has(name) catch {
    err =>
      raise self.agent.classify_error(
        Some(self),
        err,
        operation=Operation::DefineGlobal,
        phase=Phase::Define,
        source_name=None,
      )
  }
  if has_binding {
    raise GlobalConflict(
      make_diagnostic(
        kind=FailureKind::GlobalConflict,
        message="global name already has a binding: " + name,
        operation=Operation::DefineGlobal,
        phase=Phase::Define,
        integrity=EngineIntegrity::Reusable,
        retained_effects=RetainedEffects::None,
        pending_jobs=self.agent.pending_jobs_snapshot(),
      ),
    )
  }
  match self.interp.global_this {
    @runtime.Object(data) => {
      if data.bag.properties.contains(name) ||
        data.bag.descriptors.contains(name) {
        raise GlobalConflict(
          make_diagnostic(
            kind=FailureKind::GlobalConflict,
            message="global name already has an own property: " + name,
            operation=Operation::DefineGlobal,
            phase=Phase::Define,
            integrity=EngineIntegrity::Reusable,
            retained_effects=RetainedEffects::None,
            pending_jobs=self.agent.pending_jobs_snapshot(),
          ),
        )
      }
      if !data.extensible {
        raise GlobalConflict(
          make_diagnostic(
            kind=FailureKind::GlobalConflict,
            message="global object is not extensible",
            operation=Operation::DefineGlobal,
            phase=Phase::Define,
            integrity=EngineIntegrity::Reusable,
            retained_effects=RetainedEffects::None,
            pending_jobs=self.agent.pending_jobs_snapshot(),
          ),
        )
      }
      self.interp.global.def(name, js_val.raw, @runtime.ConstBinding) catch {
        err =>
          raise self.agent.classify_error(
            Some(self),
            err,
            operation=Operation::DefineGlobal,
            phase=Phase::Define,
            source_name=None,
          )
      }
      data.bag.properties[name] = js_val.raw
      data.bag.descriptors[name] = Data(
        writable=false,
        enumerable=true,
        configurable=false,
      )
    }
    _ =>
      raise GlobalConflict(
        make_diagnostic(
          kind=FailureKind::GlobalConflict,
          message="global object cannot accept host-owned data",
          operation=Operation::DefineGlobal,
          phase=Phase::Define,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=self.agent.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
/// Create a host-backed JavaScript function `Value` in this Realm without
/// attaching it to `globalThis`.
pub fn Realm::create_function(
  self : Realm,
  name~ : String = "",
  f : (CallContext, Array[Value]) -> Value raise,
) -> Value raise EngineError {
  self.agent.require_live(Operation::DefineFunction)
  let native = @runtime.make_native_func(
    name~,
    realm_state=Some(self.interp.realm_state),
    args => self.dispatch_host_callback(f, args),
  )
  { realm: self, raw: native, }
}

///|
/// Define a host-backed JavaScript function on this Realm's global environment
/// and `globalThis`.
pub fn Realm::define_function(
  self : Realm,
  name : String,
  f : (CallContext, Array[Value]) -> Value raise,
) -> Unit raise EngineError {
  self.agent.require_available(Operation::DefineFunction)
  let func_val = self.create_function(name~, f)
  self.interp.global.def_builtin(name, func_val.raw)
  match self.interp.global_this {
    @runtime.Object(data) => {
      data.bag.properties[name] = func_val.raw
      data.bag.descriptors[name] = Data(
        writable=true,
        enumerable=false,
        configurable=true,
      )
    }
    _ => ()
  }
}

///|
fn Realm::dispatch_host_callback(
  self : Realm,
  callback : (CallContext, Array[Value]) -> Value raise,
  raw_args : Array[@runtime.Value],
) -> @runtime.Value raise {
  self.interp.check_hosted_execution()
  let id = self.agent.next_frame
  self.agent.next_frame += 1
  let frame : CallbackFrame = { realm: self, id, active: true, }
  let previous = self.agent.current_frame
  self.agent.current_frame = Some(id)
  let wrapped_args = raw_args.map(raw => Value::{ realm: self, raw, })
  let val = try {
    defer {
      frame.active = false
      self.agent.current_frame = previous
    }
    let val = callback(CallContext::{ frame, }, wrapped_args)
    self.agent.require_same_agent(val)
    val
  } catch {
    Thrown(val, _) => {
      self.interp.check_hosted_execution()
      self.agent.require_same_agent(val) catch {
        e => self.interp.terminate_hosted_execution(HostCallbackError(e))
      }
      @runtime.raise_js_exception(self.interp.realm_state, val.raw)
    }
    Terminated(cause, _) as err => {
      self.interp.check_hosted_execution()
      self.interp.terminate_hosted_execution(cause)
      raise err
    }
    HostFailed(cause, _) as err => {
      self.interp.check_hosted_execution()
      self.interp.terminate_hosted_execution(HostCallbackError(cause))
      raise err
    }
    @runtime.JsException(_) as err => {
      self.interp.check_hosted_execution()
      raise err
    }
    err => {
      self.interp.check_hosted_execution()
      match @runtime.hosted_execution_failure_cause(err) {
        Some(cause) => self.interp.terminate_hosted_execution(cause)
        None => self.interp.terminate_hosted_execution(HostCallbackError(err))
      }
      raise err
    }
  }
  self.interp.check_hosted_execution()
  val.raw
}

///|
/// Enqueue a JavaScript function as a job on the parent `Agent`'s shared Job Queue.
pub fn Realm::enqueue_job(
  self : Realm,
  callback : Value,
  args~ : ArrayView[&IntoValue] = [],
) -> Unit raise EngineError {
  self.agent.require_live(Operation::DrainJobs)
  self.agent.require_same_agent(callback)
  if callback.kind() != ValueKind::Function {
    raise TypeMismatch(expected="function", actual=callback.kind())
  }
  let raw_args : Array[@runtime.Value] = []
  for arg in args {
    let v = arg.into_value(self)
    self.agent.require_same_agent(v)
    raw_args.push(v.raw)
  }
  self.interp.enqueue_microtask(callback.raw, raw_args)
}
