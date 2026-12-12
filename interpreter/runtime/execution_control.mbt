// Private, JavaScript-free execution-control state transitions.
// Public policy validation and runtime observation-point wiring are separate
// implementation slices.

///|
#warnings("-unused_constructor")
priv enum ExecutionControlFailure {
  Interrupted
  StackDepthLimit
  ExecutionLimit
  StaleActivationRelease
}

///|
priv suberror ExecutionControlError {
  ExecutionControlError(ExecutionControlFailure)
}

///|
/// Terminal outcomes in strict hosted execution are opaque to JavaScript.
priv suberror HostedExecutionTerminal {
  HostedExecutionTerminal(Error)
}

///|
#warnings("-unused_constructor")
priv enum ExecutionControlConfigurationParameter {
  StepBudget
  StackDepth
}

///|
priv suberror ExecutionControlConfigurationError {
  InvalidExecutionControlConfiguration(
    ExecutionControlConfigurationParameter,
    Int64,
  )
}

///|
const MAX_PORTABLE_EXECUTION_COUNT : Int64 = 2147483647L

///|
priv struct ExecutionControlConfiguration {
  remaining_steps : Int64
  maximum_active_depth : Int64
}

///|
fn validate_execution_control_limit(
  parameter : ExecutionControlConfigurationParameter,
  value : Int64,
) -> Int64 raise ExecutionControlConfigurationError {
  guard value >= 0L && value <= MAX_PORTABLE_EXECUTION_COUNT else {
    raise InvalidExecutionControlConfiguration(parameter, value)
  }
  value
}

///|
fn ExecutionControlConfiguration::ExecutionControlConfiguration(
  remaining_steps~ : Int64,
  maximum_active_depth~ : Int64,
) -> ExecutionControlConfiguration raise ExecutionControlConfigurationError {
  {
    remaining_steps: validate_execution_control_limit(
      StepBudget,
      remaining_steps,
    ),
    maximum_active_depth: validate_execution_control_limit(
      StackDepth,
      maximum_active_depth,
    ),
  }
}

///|
priv struct ExecutionControlState {
  remaining_steps : Int64
  maximum_active_depth : Int64
  active_depth : Int64
}

///|
priv enum ExecutionControlEvent {
  ObserveStep(Bool)
  ObserveActivation(Bool)
  RejectUnobservedNativeProgress(Bool)
  ReleaseActivation
}

// Tail replacement is intentionally not an event in this slice. A future
// valid tail replacement must carry the retained `active_depth` forward and
// must not emit another `ObserveActivation` acquisition.

///|
priv enum ExecutionControlDecision {
  StepObserved
  ActivationObserved
  ActivationReleased
  Rejected(ExecutionControlFailure)
}

///|
// Pure execution-control transition core. Interruption visibility is supplied
// by the imperative shell; the reducer owns all precedence and counter
// arithmetic without mutating the caller's state.
fn reduce_execution_control(
  state : ExecutionControlState,
  event : ExecutionControlEvent,
) -> (ExecutionControlState, ExecutionControlDecision) {
  match event {
    ObserveStep(interrupted) =>
      if interrupted {
        (state, Rejected(Interrupted))
      } else if state.remaining_steps == 0L {
        (state, Rejected(ExecutionLimit))
      } else {
        (
          {
            remaining_steps: state.remaining_steps - 1L,
            maximum_active_depth: state.maximum_active_depth,
            active_depth: state.active_depth,
          },
          StepObserved,
        )
      }
    ObserveActivation(interrupted) =>
      if interrupted {
        (state, Rejected(Interrupted))
      } else if state.active_depth >= state.maximum_active_depth {
        (state, Rejected(StackDepthLimit))
      } else if state.remaining_steps == 0L {
        (state, Rejected(ExecutionLimit))
      } else {
        (
          {
            remaining_steps: state.remaining_steps - 1L,
            maximum_active_depth: state.maximum_active_depth,
            active_depth: state.active_depth + 1L,
          },
          ActivationObserved,
        )
      }
    RejectUnobservedNativeProgress(interrupted) =>
      if interrupted {
        (state, Rejected(Interrupted))
      } else {
        (state, Rejected(ExecutionLimit))
      }
    ReleaseActivation =>
      if state.active_depth == 0L {
        (state, Rejected(StaleActivationRelease))
      } else {
        (
          {
            remaining_steps: state.remaining_steps,
            maximum_active_depth: state.maximum_active_depth,
            active_depth: state.active_depth - 1L,
          },
          ActivationReleased,
        )
      }
  }
}

///|
/// Typed signal delivered to the active execution-control observer.
pub(all) enum ExecutionControlSignal {
  Step
  Activation
  Release
  UnobservedNativeProgress
}

///|
const STACK_DEPTH_LIMIT_MESSAGE = "Maximum call stack size exceeded"

///|
priv struct ExecutionInterruptionRequest {
  requested : Ref[Bool]
}

///|
#warnings("-unused_value")
fn ExecutionInterruptionRequest::ExecutionInterruptionRequest() -> ExecutionInterruptionRequest {
  { requested: { val: false, }, }
}

///|
#warnings("-unused_value")
fn ExecutionInterruptionRequest::request(
  self : ExecutionInterruptionRequest,
) -> Unit {
  self.requested.val = true
}

///|
fn ExecutionInterruptionRequest::is_requested(
  self : ExecutionInterruptionRequest,
) -> Bool {
  self.requested.val
}

///|
/// Internal shared carrier for one execution operation.
pub(all) struct ExecutionControl {
  priv mut state : ExecutionControlState
  priv interruption : ExecutionInterruptionRequest
  priv strict_hosted : Bool
  priv mut terminal_cause : Error?
}

///|
fn ExecutionControl::ExecutionControl(
  remaining_steps~ : Int64,
  maximum_active_depth~ : Int64,
  interruption~ : ExecutionInterruptionRequest,
  strict_hosted~ : Bool = false,
) -> ExecutionControl raise ExecutionControlConfigurationError {
  let configuration = ExecutionControlConfiguration(
    remaining_steps~,
    maximum_active_depth~,
  )
  {
    state: {
      remaining_steps: configuration.remaining_steps,
      maximum_active_depth: configuration.maximum_active_depth,
      active_depth: 0L,
    },
    interruption,
    strict_hosted,
    terminal_cause: None,
  }
}

///|
#warnings("-unused_value")
fn ExecutionControl::remaining_steps(self : ExecutionControl) -> Int64 {
  self.state.remaining_steps
}

///|
#warnings("-unused_value")
fn ExecutionControl::active_depth(self : ExecutionControl) -> Int64 {
  self.state.active_depth
}

///|
fn ExecutionControl::transition(
  self : ExecutionControl,
  event : ExecutionControlEvent,
) -> ExecutionControlDecision {
  let (next_state, decision) = reduce_execution_control(self.state, event)
  self.state = next_state
  decision
}

///|
#warnings("-unused_value")
fn ExecutionControl::observe_step(
  self : ExecutionControl,
) -> Result[Unit, ExecutionControlFailure] {
  match self.transition(ObserveStep(self.interruption.is_requested())) {
    StepObserved => Ok(())
    Rejected(failure) => Err(failure)
    _ => Err(ExecutionLimit)
  }
}

///|
fn ExecutionControl::latch_terminal(
  self : ExecutionControl,
  cause : Error,
) -> Error {
  match self.terminal_cause {
    Some(existing) => existing
    None => {
      self.terminal_cause = Some(cause)
      cause
    }
  }
}

///|
fn ExecutionControl::check_terminal(
  self : ExecutionControl,
) -> Unit raise Error {
  match self.terminal_cause {
    Some(cause) => raise HostedExecutionTerminal(cause)
    None => ()
  }
}

///|
fn ExecutionControl::check_hosted(self : ExecutionControl) -> Unit raise Error {
  self.check_terminal()
  if self.interruption.is_requested() {
    let cause : Error = ExecutionControlError(Interrupted)
    raise HostedExecutionTerminal(self.latch_terminal(cause))
  }
}

///|
fn ExecutionControl::dispatch_signal(
  self : ExecutionControl,
  signal : ExecutionControlSignal,
) -> Unit raise Error {
  match signal {
    Release =>
      match self.release_activation() {
        Ok(_) => ()
        Err(failure) => raise ExecutionControlError(failure)
      }
    Step | Activation | UnobservedNativeProgress => {
      self.check_terminal()
      let event = match signal {
        Step => ObserveStep(self.interruption.is_requested())
        Activation => ObserveActivation(self.interruption.is_requested())
        UnobservedNativeProgress =>
          RejectUnobservedNativeProgress(self.interruption.is_requested())
        Release => ReleaseActivation
      }
      match self.transition(event) {
        StepObserved | ActivationObserved | ActivationReleased => ()
        Rejected(failure) =>
          if self.strict_hosted {
            let cause : Error = ExecutionControlError(failure)
            raise HostedExecutionTerminal(self.latch_terminal(cause))
          } else {
            raise ExecutionControlError(failure)
          }
      }
    }
  }
}

///|
fn AgentState::dispatch_execution_signal(
  self : AgentState,
  signal : ExecutionControlSignal,
) -> Unit raise Error {
  match self.execution_control {
    None => ()
    Some(Managed(control)) => control.dispatch_signal(signal)
    Some(Observer(observe)) => observe(signal)
  }
}

///|
pub fn AgentState::check_execution_step(self : AgentState) -> Unit raise Error {
  self.dispatch_execution_signal(Step)
}

///|
pub fn[T] AgentState::with_execution_policy(
  self : AgentState,
  policy : ExecutionPolicy,
  strict_hosted~ : Bool = false,
  action : () -> T raise Error,
) -> T raise Error {
  if strict_hosted {
    if self.execution_control is Some(Managed(existing)) &&
      existing.strict_hosted {
      existing.check_hosted()
      let result = action()
      existing.check_hosted()
      return result
    }
  }
  let control = policy.to_execution_control(strict_hosted~)
  let prev = self.execution_control
  self.execution_control = Some(Managed(control))
  defer {
    self.execution_control = prev
  }
  if strict_hosted {
    control.check_hosted()
    let result = action()
    control.check_hosted()
    result
  } else {
    action()
  }
}

///|
pub fn Interpreter::has_execution_control(self : Interpreter) -> Bool {
  self.agent.execution_control is Some(_)
}

///|
pub fn Interpreter::set_execution_control_observer(
  self : Interpreter,
  observer : ((ExecutionControlSignal) -> Unit raise Error)?,
) -> Unit {
  self.agent.execution_control = observer.map(f => Observer(f))
}

///|
pub fn Interpreter::observe_execution_step(
  self : Interpreter,
) -> Unit raise Error {
  self.agent.dispatch_execution_signal(Step)
}

///|
// Fail closed before a runtime-owned operation begins work that has no
// incremental execution observation. The active observer decides whether the
// operation is bounded; unbounded paths have no observer and are unchanged.
pub fn Interpreter::reject_unobserved_native_progress(
  self : Interpreter,
) -> Unit raise Error {
  self.agent.dispatch_execution_signal(UnobservedNativeProgress)
}

///|
fn Interpreter::observe_execution_activation(
  self : Interpreter,
) -> Unit raise Error {
  self.agent.dispatch_execution_signal(Activation)
}

///|
// Release is an ownership-only lifecycle hook. Valid dispatcher ownership
// always releases an acquired unit; the reducer rejects a stale zero-depth
// release without mutating state.
fn Interpreter::release_execution_activation(self : Interpreter) -> Unit {
  self.agent.dispatch_execution_signal(Release) catch {
    _ => ()
  }
}

///|
fn[T] Interpreter::with_observed_activation(
  self : Interpreter,
  thunk : () -> T raise Error,
) -> T raise Error {
  let observe = self.agent.execution_control is Some(_)
  if observe {
    self.observe_execution_activation()
  }
  defer (if observe { self.release_execution_activation() })
  thunk()
}

///|
// Saving and restoring a previous control carrier guarantees scoped cleanup
// only. It does not authorize or define same-Agent re-entry through public
// operations.
fn[T] Interpreter::with_execution_control(
  self : Interpreter,
  control : ExecutionControl,
  action : () -> T raise Error,
) -> T raise Error {
  let prev = self.agent.execution_control
  self.agent.execution_control = Some(Managed(control))
  defer {
    self.agent.execution_control = prev
  }
  action()
}

///|
#warnings("-unused_value")
fn ExecutionControl::observe_activation(
  self : ExecutionControl,
) -> Result[Unit, ExecutionControlFailure] {
  match self.transition(ObserveActivation(self.interruption.is_requested())) {
    ActivationObserved => Ok(())
    Rejected(failure) => Err(failure)
    _ => Err(ExecutionLimit)
  }
}

///|
#warnings("-unused_value")
fn ExecutionControl::reject_unobserved_native_progress(
  self : ExecutionControl,
) -> Result[Unit, ExecutionControlFailure] {
  match
    self.transition(
      RejectUnobservedNativeProgress(self.interruption.is_requested()),
    ) {
    Rejected(failure) => Err(failure)
    _ => Err(ExecutionLimit)
  }
}

///|
fn ExecutionControl::release_activation(
  self : ExecutionControl,
) -> Result[Unit, ExecutionControlFailure] {
  match self.transition(ReleaseActivation) {
    ActivationReleased => Ok(())
    Rejected(failure) => Err(failure)
    _ => Err(StaleActivationRelease)
  }
}

///|
// Adapt the deterministic depth policy to the policy-free lifecycle port. The
// shell owns cleanup ordering; this adapter only acquires depth at entry and
// releases it on rejected setup or final activation cleanup.
fn Interpreter::execution_control_activation_observation_port(
  self : Interpreter,
) -> ActivationObservationPort {
  ActivationObservationPort(
    begin_entry=() => {
      self.observe_execution_activation()
      ActivationObservationAttemptHooks(
        accepted=() => (),
        // Setup rejection records the acquired attempt; the dispatcher
        // releases it only after restoring the owned runtime state.
        rejected=() => (),
        released=() => self.release_execution_activation(),
      )
    },
    denied=() => (),
  )
}

///|
#warnings("-unused_value")
fn[T] ExecutionControl::with_activation(
  self : ExecutionControl,
  action : () -> T raise Error,
) -> Result[T, ExecutionControlFailure] raise Error {
  match self.observe_activation() {
    Err(failure) => Err(failure)
    Ok(_) => {
      errdefer {
        let _ = self.release_activation()
      }
      let result = action()
      match self.release_activation() {
        Ok(_) => Ok(result)
        Err(failure) => Err(failure)
      }
    }
  }
}
