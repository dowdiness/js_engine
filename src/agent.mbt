///|
/// ECMA-262 HostPromiseRejectionTracker operation kind.
#derive(Eq, Debug)
pub(all) enum RejectionOperation {
  Reject
  Handle
}

///|
pub extend RejectionOperation with Eq::{equal, not_equal}

///|
pub extend RejectionOperation with @debug.Debug::{to_repr}

///|
pub impl Show for RejectionOperation with fn output(self, logger) {
  let code = match self {
    Reject => "reject"
    Handle => "handle"
  }
  logger.write_string(code)
}

///|
pub extend RejectionOperation with Show::{output, to_string}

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
struct Agent {
  runtime_agent : @runtime.AgentState
  default_policy : ExecutionPolicy?
  annex_b : Bool
  mut lifecycle : AgentState
  mut terminal_cause : Error?
  mut next_frame : Int32
  mut current_frame : Int32?
  mut active_realm : Realm?
  mut policy_scoped : Bool
}

///|
fn default_source_parser() -> @runtime.SourceParser {
  {
    parse_script: fn(code) raise {
      @parser.parse(code, goal=@token.Script).stmts
    },
    parse_dynamic_function: fn(params, body, is_async, is_generator) raise {
      @parser.parse_dynamic_function(params, body, is_async~, is_generator~)
    },
  }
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
            Some({ active_realm: Some(realm), .. }) => {
              let prog = @parser.parse(resolved.source, goal=@token.Module)
              realm.interp.run_module(prog.stmts)
            }
            Some(_) =>
              raise @errors.InternalError(
                message="No active Realm for HostLoadImportedModule",
              )
            None =>
              raise @errors.InternalError(
                message="Agent not initialized for HostLoadImportedModule",
              )
          }
        }),
        promise_rejection_tracker: Some(fn(raw_promise, operation) {
          if agent_ref.val is Some({ active_realm: Some(realm), .. }) {
            let public_op = match operation {
              @runtime.RejectionOperation::Reject => RejectionOperation::Reject
              @runtime.RejectionOperation::Handle => RejectionOperation::Handle
            }
            h.promise_rejection_tracker(
              Value::{ realm, raw: raw_promise, },
              public_op,
            )
          }
        }),
        ensure_can_compile_strings: Some(fn() raise {
          if agent_ref.val is Some({ active_realm: Some(realm), .. }) {
            h.ensure_can_compile_strings(realm) catch {
              err => raise @errors.EvalError(message=err.to_string())
            }
          }
        }),
      }
  }
  let agent : Agent = {
    runtime_agent: @runtime.AgentState::new(
      host_hooks=runtime_hooks,
      source_parser=default_source_parser(),
    ),
    default_policy: policy,
    annex_b,
    lifecycle: AgentState::Available,
    terminal_cause: None,
    next_frame: 1,
    current_frame: None,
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
fn Agent::fault(self : Agent, cause : Error) -> Unit {
  self.lifecycle = AgentState::Faulted
  self.terminal_cause = Some(cause)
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
  let interp = @builtins.new_interpreter(
    annex_b=self.annex_b,
    agent=self.runtime_agent,
    setup_test262_harness=false,
  )
  { agent: self, interp, }
}

///|
fn[T] Agent::run_turn(
  self : Agent,
  operation~ : Operation,
  phase~ : Phase,
  policy~ : ExecutionPolicy?,
  body : () -> T raise,
) -> T raise EngineError {
  let prev_realm = self.active_realm
  self.lifecycle = AgentState::Running
  defer {
    self.active_realm = prev_realm
    if self.lifecycle == AgentState::Running {
      self.lifecycle = AgentState::Available
    }
  }
  let run = fn() raise {
    match policy {
      Some(p) => self.runtime_agent.with_execution_policy(p.to_runtime(), body)
      None => body()
    }
  }
  run() catch {
    err =>
      raise self.classify_error(
        self.active_realm,
        err,
        operation~,
        phase~,
        source_name=None,
      )
  }
}

///|
/// Run `body` under a single shared `ExecutionPolicy` across all operations
/// and Realms within this Agent (such as host event loops driving timers and
/// microtasks under one shared step budget).
pub fn[T] Agent::with_policy(
  self : Agent,
  policy : ExecutionPolicy,
  body : () -> T raise EngineError,
) -> T raise EngineError {
  self.require_live(Operation::EvaluateScript)
  let prev_scoped = self.policy_scoped
  self.policy_scoped = true
  defer {
    self.policy_scoped = prev_scoped
  }
  self.runtime_agent.with_execution_policy(policy.to_runtime(), fn() raise {
    body()
  }) catch {
    err =>
      raise self.classify_error(
        self.active_realm,
        err,
        operation=Operation::EvaluateScript,
        phase=Phase::Execute,
        source_name=None,
      )
  }
}

///|
/// Charge one execution step and verify interruption state under the active
/// `ExecutionPolicy` (no-op when unbounded). Host schedulers (such as timer
/// queues) call this before dequeuing the next task so an interrupted or
/// zero-budget policy leaves the task queued.
pub fn Agent::check_budget(self : Agent) -> Unit raise EngineError {
  self.require_live(Operation::Call)
  self.run_turn(operation=Operation::Call, phase=Phase::Execute, policy=None, fn() raise {
    self.runtime_agent.check_execution_step()
  })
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
  let eff_policy = self.effective_policy(policy)
  let outcome = self.run_turn(
    operation=Operation::DrainJobs,
    phase=Phase::JobDispatch,
    policy=eff_policy,
    () => {
      self.runtime_agent.drain_jobs_observed(on_enter_realm=interp => {
        self.active_realm = Some(Realm::{ agent: self, interp, })
      })
    },
  )
  match outcome {
    Ok(_) => ()
    Err(failure) => {
      let failing_realm = failure
        .interp()
        .map(interp => Realm::{ agent: self, interp, })
      raise self.classify_error(
        failing_realm,
        failure.cause(),
        operation=Operation::DrainJobs,
        phase=Phase::JobDispatch,
        source_name=failure.source_identity(),
        location=point_source_location(failure.location()),
      )
    }
  }
  self.has_pending_jobs()
}

///|
fn Agent::classify_error(
  self : Agent,
  realm : Realm?,
  err : Error,
  operation~ : Operation,
  phase~ : Phase,
  source_name~ : String?,
  location~ : SourceLocation? = None,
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
        self.fault(err)
        let diag = make_diagnostic(
          kind=FailureKind::StackDepthLimit,
          message=execution_guardrail_message(FailureKind::StackDepthLimit),
          operation~,
          phase~,
          source_name~,
          integrity=EngineIntegrity::Discard,
          retained_effects=RetainedEffects::MayRemain,
          pending_jobs=self.pending_jobs_snapshot(),
        )
        Terminated(err, diag)
      } else {
        match realm {
          Some(r) => {
            let diag = make_diagnostic(
              kind=FailureKind::JavaScriptException,
              message=format_thrown_value(raw),
              operation~,
              phase~,
              source_name~,
              location~,
              integrity=EngineIntegrity::Reusable,
              retained_effects=RetainedEffects::MayRemain,
              pending_jobs=self.pending_jobs_snapshot(),
            )
            Thrown(Value::{ realm: r, raw, }, diag)
          }
          None => {
            self.fault(err)
            let diag = make_diagnostic(
              kind=FailureKind::JavaScriptException,
              message=format_thrown_value(raw),
              operation~,
              phase~,
              source_name~,
              location~,
              integrity=EngineIntegrity::Discard,
              retained_effects=RetainedEffects::MayRemain,
              pending_jobs=self.pending_jobs_snapshot(),
            )
            Terminated(err, diag)
          }
        }
      }
    HostCallbackError(cause) => {
      self.fault(cause)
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
          self.fault(cause)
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
          self.fault(cause)
          let (kind, message) = match
            @runtime.execution_control_failure_code(cause).map(
              failure_kind_from_control_code,
            ) {
            Some(kind) => (kind, execution_guardrail_message(kind))
            None => (FailureKind::ExecutionTermination, cause.to_string())
          }
          let diag = make_diagnostic(
            kind~,
            message~,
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
              self.fault(err)
              let diag = make_diagnostic(
                kind~,
                message=execution_guardrail_message(kind),
                operation~,
                phase~,
                source_name~,
                integrity=EngineIntegrity::Discard,
                retained_effects=RetainedEffects::MayRemain,
                pending_jobs=self.pending_jobs_snapshot(),
              )
              Terminated(err, diag)
            }
            None =>
              match @errors.name_message_if_js_error(err) {
                Some(("InternalError", msg)) => {
                  self.fault(err)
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
                  let message = if msg.length() > 0 {
                    name + ": " + msg
                  } else {
                    name
                  }
                  match realm {
                    Some(r) => {
                      let raw = @runtime.js_error_to_value_with_env(
                        err,
                        Some(r.interp.global),
                      )
                      let diag = make_diagnostic(
                        kind=FailureKind::JavaScriptException,
                        message~,
                        operation~,
                        phase~,
                        source_name~,
                        integrity=EngineIntegrity::Reusable,
                        retained_effects=RetainedEffects::MayRemain,
                        pending_jobs=self.pending_jobs_snapshot(),
                      )
                      Thrown(Value::{ realm: r, raw, }, diag)
                    }
                    None => {
                      self.fault(err)
                      let diag = make_diagnostic(
                        kind=FailureKind::JavaScriptException,
                        message~,
                        operation~,
                        phase~,
                        source_name~,
                        integrity=EngineIntegrity::Discard,
                        retained_effects=RetainedEffects::MayRemain,
                        pending_jobs=self.pending_jobs_snapshot(),
                      )
                      Terminated(err, diag)
                    }
                  }
                }
                None => {
                  self.fault(err)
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
