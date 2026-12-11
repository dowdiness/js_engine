///|
/// Re-exported runtime execution control and ECMA-262 hook types.
pub using @runtime {
  type ExecutionPolicy,
  type ExecutionPolicyError,
  type InterruptionHandle,
  type RejectionOperation,
}

///|
/// Lifecycle state of an `Agent`.
#derive(Eq, Debug)
pub(all) enum AgentState {
  Available
  Running
  Closed
  Faulted
}

///|
pub extend AgentState with Eq::{equal, not_equal}

///|
pub extend AgentState with @debug.Debug::{to_repr}

///|
pub impl Show for AgentState with fn output(self, logger) {
  let code = match self {
    Available => "available"
    Running => "running"
    Closed => "closed"
    Faulted => "faulted"
  }
  logger.write_string(code)
}

///|
pub extend AgentState with Show::{output, to_string}

///|
/// Resolved ES module source returned by `HostHooks::load_imported_module`.
pub struct ModuleSource {
  specifier : String
  source : String
}

///|
pub fn ModuleSource::ModuleSource(
  specifier~ : String,
  source~ : String,
) -> ModuleSource {
  { specifier, source, }
}

///|
/// ECMA-262 host hooks implemented by embedders to customize module loading,
/// Promise rejection tracking, and dynamic code compilation checks.
pub(open) trait HostHooks {
  fn load_imported_module(Self, String?, String) -> ModuleSource raise = _
  fn promise_rejection_tracker(Self, Value, RejectionOperation) -> Unit = _
  fn ensure_can_compile_strings(Self, Realm) -> Unit raise = _
}

///|
impl HostHooks with fn load_imported_module(_self, _referrer, specifier) raise {
  raise @errors.SyntaxError(message="Cannot resolve module: " + specifier)
}

///|
impl HostHooks with fn promise_rejection_tracker(_self, _promise, _operation) {
  ()
}

///|
impl HostHooks with fn ensure_can_compile_strings(_self, _realm) raise {
  ()
}

///|
/// Internal carrier for host callback failures propagated across JS frames.
priv suberror HostCallbackError {
  HostCallbackError(Error)
}

///|
/// An ECMAScript Agent (ECMA-262 §9.7): owns a single shared Job Queue,
/// host hooks, default execution policy, and lifecycle across all Realms
/// created from it.
pub struct Agent {
  priv runtime_agent : @runtime.AgentState
  priv default_policy : ExecutionPolicy?
  priv annex_b : Bool
  priv mut lifecycle : AgentState
  priv mut terminal_cause : Error?
  priv mut next_frame : Int32
  priv mut current_frame : Int32?
  priv realms : Array[Realm]
  priv mut active_realm : Realm?
  priv mut policy_scoped : Bool
}

///|
/// Create a new ECMAScript Agent.
pub fn Agent::Agent(
  hooks? : &HostHooks,
  policy? : ExecutionPolicy,
  annex_b~ : Bool = false,
) -> Agent {
  let agent_ref : Ref[Agent?] = Ref(None)
  let runtime_hooks : @runtime.RuntimeHostHooks = match hooks {
    None => @runtime.RuntimeHostHooks::default()
    Some(h) =>
      {
        load_imported_module: Some(fn(referrer, specifier) raise {
          let resolved = h.load_imported_module(referrer, specifier)
          match agent_ref.val {
            Some(agent) =>
              match agent.active_realm {
                Some(realm) => {
                  let prog = @parser.parse(resolved.source, goal=@token.Module)
                  realm.interp.run_module(prog.stmts)
                }
                None =>
                  raise @errors.InternalError(
                    message="No active Realm for HostLoadImportedModule",
                  )
              }
            None =>
              raise @errors.InternalError(
                message="Agent not initialized for HostLoadImportedModule",
              )
          }
        }),
        promise_rejection_tracker: Some(fn(raw_promise, operation) {
          match agent_ref.val {
            Some(agent) =>
              match agent.active_realm {
                Some(realm) =>
                  h.promise_rejection_tracker(
                    Value::{ realm, raw: raw_promise, },
                    operation,
                  )
                None => ()
              }
            None => ()
          }
        }),
        ensure_can_compile_strings: Some(fn() raise {
          match agent_ref.val {
            Some(agent) =>
              match agent.active_realm {
                Some(realm) =>
                  h.ensure_can_compile_strings(realm) catch {
                    err => raise @errors.EvalError(message=err.to_string())
                  }
                None => ()
              }
            None => ()
          }
        }),
      }
  }
  let agent : Agent = {
    runtime_agent: @runtime.AgentState::new(host_hooks=runtime_hooks),
    default_policy: policy,
    annex_b,
    lifecycle: AgentState::Available,
    terminal_cause: None,
    next_frame: 1,
    current_frame: None,
    realms: [],
    active_realm: None,
    policy_scoped: false,
  }
  agent_ref.val = Some(agent)
  agent
}

///|
/// Return the current lifecycle state of this Agent.
pub fn Agent::state(self : Agent) -> AgentState {
  self.lifecycle
}

///|
/// Return the terminal cause when this Agent entered `Faulted`, if any.
pub fn Agent::terminal_cause(self : Agent) -> Error? {
  self.terminal_cause
}

///|
/// Return whether the Agent's shared Job Queue has pending jobs.
pub fn Agent::has_pending_jobs(self : Agent) -> Bool {
  self.runtime_agent.has_pending_jobs()
}

///|
fn Agent::pending_jobs_snapshot(self : Agent) -> PendingJobs {
  if self.has_pending_jobs() {
    PendingJobs::Present
  } else {
    PendingJobs::None
  }
}

///|
fn Agent::effective_policy(
  self : Agent,
  policy : ExecutionPolicy?,
) -> ExecutionPolicy? {
  match policy {
    Some(_) => policy
    None => if self.policy_scoped { None } else { self.default_policy }
  }
}

///|
fn Agent::require_available(
  self : Agent,
  operation : Operation,
) -> Unit raise EngineError {
  match self.lifecycle {
    Available => ()
    state =>
      raise InvalidState(
        state,
        make_diagnostic(
          kind=FailureKind::InvalidState,
          message="Agent is \{state.to_string()} and cannot start \{operation.to_string()}",
          operation~,
          phase=Phase::Admission,
          integrity=if state == Available || state == Running {
            EngineIntegrity::Reusable
          } else {
            EngineIntegrity::Discard
          },
          retained_effects=RetainedEffects::None,
          pending_jobs=self.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
fn Agent::require_live(
  self : Agent,
  operation : Operation,
) -> Unit raise EngineError {
  match self.lifecycle {
    Available | Running => ()
    state =>
      raise InvalidState(
        state,
        make_diagnostic(
          kind=FailureKind::InvalidState,
          message="Agent is \{state.to_string()} and cannot perform \{operation.to_string()}",
          operation~,
          phase=Phase::Admission,
          integrity=EngineIntegrity::Discard,
          retained_effects=RetainedEffects::None,
          pending_jobs=self.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
fn Agent::require_same_agent(
  self : Agent,
  value : Value,
) -> Unit raise EngineError {
  guard physical_equal(self, value.realm.agent) else { raise ForeignValue }
}

///|
/// Close this Agent permanently. Fails if an operation is currently running.
pub fn Agent::close(self : Agent) -> Unit raise EngineError {
  match self.lifecycle {
    Available | Faulted => {
      self.lifecycle = AgentState::Closed
      self.runtime_agent.job_queue.clear()
    }
    Closed => ()
    Running =>
      raise InvalidState(
        AgentState::Running,
        make_diagnostic(
          kind=FailureKind::InvalidState,
          message="Cannot close Agent while an operation is running",
          operation=Operation::CloseAgent,
          phase=Phase::Admission,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=self.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
/// Create a new pure ECMA-262 Realm belonging to this Agent.
/// All Realms created from the same Agent have isolated globals and intrinsics
/// while sharing the Agent's Job Queue and HostHooks.
pub fn Agent::create_realm(self : Agent) -> Realm raise EngineError {
  self.require_available(Operation::CreateRealm)
  let interp = @interpreter.new_interpreter(
    annex_b=self.annex_b,
    agent=self.runtime_agent,
    console_enabled=false,
    timers_enabled=false,
    queue_microtask_enabled=false,
    setup_test262_harness=false,
  )
  let realm : Realm = { agent: self, interp, }
  self.realms.push(realm)
  realm
}

///|
/// Drain pending jobs in this Agent's shared Job Queue.
/// Returns `true` if more jobs remain queued, or `false` when the queue is empty.
pub fn Agent::drain_jobs(
  self : Agent,
  policy? : ExecutionPolicy,
) -> Bool raise EngineError {
  self.require_available(Operation::DrainJobs)
  if !self.has_pending_jobs() {
    return false
  }
  // The Job Queue is shared across all Realms in this Agent; any live Realm
  // provides the interpreter handle needed to drain it.
  let realm = match self.realms.get(0) {
    Some(r) => r
    None => return false
  }
  let eff_policy = self.effective_policy(policy)
  let observed_failure : Ref[@runtime.MicrotaskRunFailure?] = Ref(None)
  realm.run_agent_turn(
    operation=Operation::DrainJobs,
    phase=Phase::JobDispatch,
    source_name=None,
    policy=eff_policy,
    () => {
      match realm.interp.drain_jobs_observed() {
        Ok(_) => ()
        Err(failure) => observed_failure.val = Some(failure)
      }
    },
  )
  match observed_failure.val {
    Some(failure) =>
      raise self.classify_error(
        realm,
        failure.cause(),
        operation=Operation::DrainJobs,
        phase=Phase::JobDispatch,
        source_name=failure.source_identity(),
      )
    None => ()
  }
  self.has_pending_jobs()
}

///|
fn Agent::classify_error(
  self : Agent,
  realm : Realm,
  err : Error,
  operation~ : Operation,
  phase~ : Phase,
  source_name~ : String?,
) -> EngineError {
  match err {
    ParseFailed(d) => ParseFailed(d)
    Thrown(v, d) => Thrown(v, d)
    Terminated(c, d) => Terminated(c, d)
    HostFailed(c, d) => HostFailed(c, d)
    InvalidState(st, d) => InvalidState(st, d)
    ConversionFailed(d) => ConversionFailed(d)
    GlobalConflict(d) => GlobalConflict(d)
    TypeMismatch(expected~, actual~) => TypeMismatch(expected~, actual~)
    ForeignValue => ForeignValue
    ExpiredCallback => ExpiredCallback
    @runtime.JsException(raw) =>
      if @runtime.is_engine_stack_depth_error(raw) {
        let diag = make_diagnostic(
          kind=FailureKind::StackDepthLimit,
          message=execution_guardrail_message(FailureKind::StackDepthLimit),
          operation~,
          phase~,
          source_name~,
          integrity=EngineIntegrity::Unknown,
          retained_effects=RetainedEffects::MayRemain,
          pending_jobs=self.pending_jobs_snapshot(),
        )
        Terminated(err, diag)
      } else {
        let diag = make_diagnostic(
          kind=FailureKind::JavaScriptException,
          message=format_thrown_value(raw),
          operation~,
          phase~,
          source_name~,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::MayRemain,
          pending_jobs=self.pending_jobs_snapshot(),
        )
        Thrown(Value::{ realm, raw, }, diag)
      }
    HostCallbackError(cause) => {
      self.lifecycle = AgentState::Faulted
      self.terminal_cause = Some(cause)
      let diag = make_diagnostic(
        kind=FailureKind::HostFailure,
        message=cause.to_string(),
        operation~,
        phase=Phase::Callback,
        source_name~,
        integrity=EngineIntegrity::Discard,
        retained_effects=RetainedEffects::MayRemain,
        pending_jobs=self.pending_jobs_snapshot(),
      )
      HostFailed(cause, diag)
    }
    _ =>
      match @runtime.hosted_execution_failure_cause(err) {
        Some(HostCallbackError(cause)) => {
          self.lifecycle = AgentState::Faulted
          self.terminal_cause = Some(cause)
          let diag = make_diagnostic(
            kind=FailureKind::HostFailure,
            message=cause.to_string(),
            operation~,
            phase=Phase::Callback,
            source_name~,
            integrity=EngineIntegrity::Discard,
            retained_effects=RetainedEffects::MayRemain,
            pending_jobs=self.pending_jobs_snapshot(),
          )
          HostFailed(cause, diag)
        }
        Some(cause) => {
          self.lifecycle = AgentState::Faulted
          self.terminal_cause = Some(cause)
          let diag = make_diagnostic(
            kind=FailureKind::ExecutionTermination,
            message=cause.to_string(),
            operation~,
            phase=Phase::Callback,
            source_name~,
            integrity=EngineIntegrity::Discard,
            retained_effects=RetainedEffects::MayRemain,
            pending_jobs=self.pending_jobs_snapshot(),
          )
          Terminated(cause, diag)
        }
        None =>
          match
            @runtime.execution_control_failure_code(err).map(
              failure_kind_from_control_code,
            ) {
            Some(kind) => {
              let diag = make_diagnostic(
                kind~,
                message=execution_guardrail_message(kind),
                operation~,
                phase~,
                source_name~,
                integrity=EngineIntegrity::Unknown,
                retained_effects=RetainedEffects::MayRemain,
                pending_jobs=self.pending_jobs_snapshot(),
              )
              Terminated(err, diag)
            }
            None =>
              match @errors.name_message_if_js_error(err) {
                Some(("InternalError", msg)) => {
                  let diag = make_diagnostic(
                    kind=FailureKind::InternalError,
                    message=msg,
                    operation~,
                    phase~,
                    source_name~,
                    integrity=EngineIntegrity::Discard,
                    retained_effects=RetainedEffects::Unknown,
                    pending_jobs=self.pending_jobs_snapshot(),
                  )
                  Terminated(err, diag)
                }
                Some((name, msg)) => {
                  let raw = @runtime.js_error_to_value_with_env(
                    err,
                    Some(realm.interp.global),
                  )
                  let diag = make_diagnostic(
                    kind=FailureKind::JavaScriptException,
                    message=if msg.length() > 0 {
                      name + ": " + msg
                    } else {
                      name
                    },
                    operation~,
                    phase~,
                    source_name~,
                    integrity=EngineIntegrity::Reusable,
                    retained_effects=RetainedEffects::MayRemain,
                    pending_jobs=self.pending_jobs_snapshot(),
                  )
                  Thrown(Value::{ realm, raw, }, diag)
                }
                None => {
                  let diag = make_diagnostic(
                    kind=FailureKind::InternalError,
                    message=err.to_string(),
                    operation~,
                    phase~,
                    source_name~,
                    integrity=EngineIntegrity::Discard,
                    retained_effects=RetainedEffects::Unknown,
                    pending_jobs=self.pending_jobs_snapshot(),
                  )
                  Terminated(err, diag)
                }
              }
          }
      }
  }
}
