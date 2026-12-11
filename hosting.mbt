///|
pub using @runtime {type ConsoleOutputKind}

///|
/// Realm-independent Console Output delivered to an application-owned Output
/// Sink. Runtime Values never cross this boundary.
pub struct ConsoleOutput {
  priv kind_ : ConsoleOutputKind
  priv text_ : String
}

///|
fn ConsoleOutput::ConsoleOutput(
  kind~ : ConsoleOutputKind,
  text~ : String,
) -> ConsoleOutput {
  { kind_: kind, text_: text, }
}

///|
pub fn ConsoleOutput::kind(self : ConsoleOutput) -> ConsoleOutputKind {
  self.kind_
}

///|
pub fn ConsoleOutput::text(self : ConsoleOutput) -> String {
  self.text_
}

///|
/// Application-defined request for a Script Resource. The request and
/// referrer are opaque names; the engine does not apply path or URL rules.
pub struct ScriptRequest {
  priv specifier_ : String
  priv referrer_ : String?
}

///|
fn ScriptRequest::ScriptRequest(
  specifier~ : String,
  referrer~ : String?,
) -> ScriptRequest {
  { specifier_: specifier, referrer_: referrer, }
}

///|
pub fn ScriptRequest::specifier(self : ScriptRequest) -> String {
  self.specifier_
}

///|
pub fn ScriptRequest::referrer(self : ScriptRequest) -> String? {
  self.referrer_
}

///|
/// JavaScript source resolved by an application under an opaque identity.
pub struct ScriptSource {
  priv name_ : String
  priv source_ : String
}

///|
pub fn ScriptSource::ScriptSource(
  name~ : String,
  source~ : String,
) -> ScriptSource {
  { name_: name, source_: source, }
}

///|
pub fn ScriptSource::name(self : ScriptSource) -> String {
  self.name_
}

///|
pub fn ScriptSource::source(self : ScriptSource) -> String {
  self.source_
}

///|
/// Opaque permission to resume one Session-owned timer callback once.
pub struct TimerTask {
  priv host_binding : SessionHostBinding
  priv id : Int32
}

///|
fn TimerTask::TimerTask(
  host_binding~ : SessionHostBinding,
  id~ : Int32,
) -> TimerTask {
  { host_binding, id, }
}

///|
/// A timer request delivered to an application-owned scheduler.
pub struct ScheduledTimer {
  priv delay_milliseconds_ : Int32
  priv task_ : TimerTask
}

///|
fn ScheduledTimer::ScheduledTimer(
  delay_ms~ : Int32,
  task~ : TimerTask,
) -> ScheduledTimer {
  { delay_milliseconds_: delay_ms, task_: task, }
}

///|
pub fn ScheduledTimer::delay_ms(self : ScheduledTimer) -> Int32 {
  self.delay_milliseconds_
}

///|
pub fn ScheduledTimer::task(self : ScheduledTimer) -> TimerTask {
  self.task_
}

///|
const MAX_SCHEDULED_TURN_ID : Int32 = 0x7FFFFFFF

///|
/// Reusable application-owned configuration for creating independent
/// Execution Sessions.
pub struct Host {
  priv annex_b : Bool
  priv console : Bool
  priv scripts : Bool
  priv timers : Bool
}

///|
pub fn Host::Host(
  annex_b~ : Bool = false,
  console~ : Bool = false,
  scripts~ : Bool = false,
  timers~ : Bool = false,
) -> Host {
  { annex_b, console, scripts, timers, }
}

///|
/// Application services bound while creating one Execution Session.
pub struct HostHandlers {
  priv on_console : ((ConsoleOutput) -> Unit raise Error)?
  priv load_script : ((ScriptRequest) -> ScriptSource? raise Error)?
  priv on_timer : ((ScheduledTimer) -> Unit raise Error)?
}

///|
pub fn HostHandlers::HostHandlers(
  on_console~ : ((ConsoleOutput) -> Unit raise Error)? = None,
  load_script~ : ((ScriptRequest) -> ScriptSource? raise Error)? = None,
  on_timer~ : ((ScheduledTimer) -> Unit raise Error)? = None,
) -> HostHandlers {
  { on_console, load_script, on_timer, }
}

///|
/// Invalid combinations of a fixed Host Capability Set and Session Bindings.
#derive(Debug)
pub(all) suberror SessionConfigError {
  UnexpectedHandler(String)
  MissingHandler(String)
}

///|
pub extend SessionConfigError with @debug.Debug::{to_repr}

///|
pub impl Show for SessionConfigError with fn output(self, logger) {
  match self {
    UnexpectedHandler(capability) => {
      logger.write_string("UnexpectedHandler: ")
      logger.write_string(capability)
    }
    MissingHandler(capability) => {
      logger.write_string("MissingHandler: ")
      logger.write_string(capability)
    }
  }
}

///|
pub extend SessionConfigError with Show::{output, to_string}

///|
/// Errors reported by an Execution Session at its application boundary.
pub(all) suberror SessionError {
  ExecutionFailed(Diagnostic)
  HostError(capability~ : String, detail~ : String)
  Busy
  Closed
  Faulted
  TimerUnavailable
}

///|
pub impl Show for SessionError with fn output(self, logger) {
  match self {
    ExecutionFailed(diagnostic) => {
      logger.write_string(diagnostic.kind())
      logger.write_string(": ")
      logger.write_string(diagnostic.message())
    }
    HostError(capability~, detail~) => {
      logger.write_string("HostFailed(")
      logger.write_string(capability)
      logger.write_string("): ")
      logger.write_string(detail)
    }
    Busy => logger.write_string("Busy")
    Closed => logger.write_string("Closed")
    Faulted => logger.write_string("Faulted")
    TimerUnavailable => logger.write_string("TimerUnavailable")
  }
}

///|
pub extend SessionError with Show::{output, to_string}

///|
priv struct SessionHostFailure {
  capability : String
  detail : String
}

///|
priv struct ScheduledCallback {
  callback : @runtime.Value
  arguments : Array[@runtime.Value]
}

///|
priv suberror ScheduledTurnAllocationFailure {
  ScheduledTurnIdSpaceExhausted
}

///|
impl Show for ScheduledTurnAllocationFailure with fn output(self, logger) {
  match self {
    ScheduledTurnIdSpaceExhausted =>
      logger.write_string("Scheduled Turn ID space is exhausted")
  }
}

///|
priv struct SessionHostBinding {
  on_console : ((ConsoleOutput) -> Unit raise Error)?
  load_script : ((ScriptRequest) -> ScriptSource? raise Error)?
  on_timer : ((ScheduledTimer) -> Unit raise Error)?
  load_stack : Array[String]
  scheduled_callbacks : Map[Int32, ScheduledCallback]
  mut next_scheduled_turn_id : Int32
  mut failure : SessionHostFailure?
}

///|
fn SessionHostBinding::SessionHostBinding(
  bindings : HostHandlers,
) -> SessionHostBinding {
  {
    on_console: bindings.on_console,
    load_script: bindings.load_script,
    on_timer: bindings.on_timer,
    load_stack: [],
    scheduled_callbacks: Map([]),
    next_scheduled_turn_id: 1,
    failure: None,
  }
}

///|
fn SessionHostBinding::record_failure(
  self : SessionHostBinding,
  capability : String,
  error : Error,
) -> Unit {
  self.failure = Some({ capability, detail: error.to_string(), })
}

///|
/// Notify this Session's Console destination. A raised application error
/// poisons this binding so the enclosing Hosted Turn can fault its Session.
fn SessionHostBinding::emit_console_output(
  self : SessionHostBinding,
  output : ConsoleOutput,
) -> Unit raise Error {
  match self.on_console {
    Some(sink) => {
      let result : Result[Unit, Error] = Ok(sink(output)) catch {
        error => Err(error)
      }
      match result {
        Ok(_) => ()
        Err(error) => {
          self.record_failure("Console Output Sink", error)
          raise error
        }
      }
    }
    None => ()
  }
}

///|
fn SessionHostBinding::take_failure(
  self : SessionHostBinding,
) -> SessionHostFailure? {
  let failure = self.failure
  self.failure = None
  failure
}

///|
fn SessionHostBinding::load_referrer(self : SessionHostBinding) -> String? {
  guard self.load_stack.length() > 0 else { return None }
  Some(self.load_stack[self.load_stack.length() - 1])
}

///|
fn SessionHostBinding::resolve_script_resource(
  self : SessionHostBinding,
  request : String,
) -> ScriptSource? raise Error {
  guard self.load_script is Some(resolve) else {
    fail("selected Script Resources capability has no Session binding")
  }
  let result : Result[ScriptSource?, Error] = Ok(
    resolve(ScriptRequest(specifier=request, referrer=self.load_referrer())),
  ) catch {
    error => Err(error)
  }
  match result {
    Ok(resource) => resource
    Err(error) => {
      self.record_failure("Script Resource Resolver", error)
      raise error
    }
  }
}

///|
fn SessionHostBinding::schedule_timer(
  self : SessionHostBinding,
  callback : @runtime.Value,
  arguments : Array[@runtime.Value],
  delay_ms : Int32,
) -> Int32 raise Error {
  guard self.on_timer is Some(schedule) else {
    fail("selected Timers capability has no Session binding")
  }
  guard self.next_scheduled_turn_id >= 1 &&
    self.next_scheduled_turn_id < MAX_SCHEDULED_TURN_ID else {
    let error : Error = ScheduledTurnIdSpaceExhausted
    self.record_failure("Timer Scheduler", error)
    raise error
  }
  let id = self.next_scheduled_turn_id
  self.next_scheduled_turn_id += 1
  self.scheduled_callbacks[id] = { callback, arguments, }
  let result : Result[Unit, Error] = Ok(
    schedule(ScheduledTimer(delay_ms~, task=TimerTask(host_binding=self, id~))),
  ) catch {
    error => Err(error)
  }
  match result {
    Ok(_) => id
    Err(error) => {
      ignore(self.scheduled_callbacks.remove(id))
      self.record_failure("Timer Scheduler", error)
      raise error
    }
  }
}

///|
fn SessionHostBinding::cancel_scheduled_turn(
  self : SessionHostBinding,
  id : Int32,
) -> Unit {
  ignore(self.scheduled_callbacks.remove(id))
}

///|
fn SessionHostBinding::take_scheduled_callback(
  self : SessionHostBinding,
  turn : TimerTask,
) -> ScheduledCallback? {
  guard physical_equal(self, turn.host_binding) else { return None }
  let callback = self.scheduled_callbacks.get(turn.id)
  ignore(self.scheduled_callbacks.remove(turn.id))
  callback
}

///|
fn SessionHostBinding::invalidate_scheduled_turns(
  self : SessionHostBinding,
) -> Unit {
  self.scheduled_callbacks.clear()
}

///|
priv suberror ScriptResourceUnavailable {
  ScriptResourceUnavailable(String)
}

///|
impl Show for ScriptResourceUnavailable with fn output(self, logger) {
  let ScriptResourceUnavailable(request) = self
  logger.write_string("Script resource is unavailable: ")
  logger.write_string(request)
}

///|
fn Engine::eval_host_loaded_script(
  self : Engine,
  source : String,
  identity : String,
) -> Unit raise Error {
  let program = @parser.parse(source, goal=@token.Script) catch {
    error => raise @errors.SyntaxError(message=error.to_string())
  }
  ignore(
    @runtime.with_source_identity(self.interp.realm_state, Some(identity), fn() raise {
      if @engine_candidate_mode.candidate_mode_enabled() {
        @compiler.run_candidate_program(self.interp, program.stmts)
      } else {
        self.interp.run(program.stmts)
      }
    }),
  )
}

///|
fn Engine::install_host_global(
  self : Engine,
  name : String,
  value : @runtime.Value,
) -> Unit {
  match self.interp.global_this {
    @runtime.Object(data) => {
      data.bag.properties[name] = value
      data.bag.descriptors[name] = {
        writable: true,
        enumerable: false,
        configurable: true,
        getter: None,
        setter: None,
        is_accessor: false,
      }
    }
    _ => ()
  }
}

///|
fn Engine::install_script_resource_loader(
  self : Engine,
  host_binding : SessionHostBinding,
) -> Unit {
  let load = @runtime.make_native_func(
    name="load",
    length=1,
    realm_state=Some(self.interp.realm_state),
    fn(arguments) raise {
      guard arguments.length() > 0 else {
        raise @errors.TypeError(message="load() requires a resource request")
      }
      let request = self.interp.to_js_string(arguments[0])
      let resource = match host_binding.resolve_script_resource(request) {
        Some(resource) => resource
        None => {
          let error : Error = ScriptResourceUnavailable(request)
          @runtime.raise_js_exception(
            @runtime.js_error_to_value_with_env(error, Some(self.interp.global)),
          )
          return @runtime.Undefined
        }
      }
      host_binding.load_stack.push(resource.name())
      let evaluated : Result[Unit, Error] = Ok(
        self.eval_host_loaded_script(resource.source(), resource.name()),
      ) catch {
        error => Err(error)
      }
      ignore(host_binding.load_stack.pop())
      match evaluated {
        Ok(_) => @runtime.Undefined
        Err(error) => raise error
      }
    },
  )
  self.install_host_global("load", load)
}

///|
fn Engine::install_timer_scheduler(
  self : Engine,
  host_binding : SessionHostBinding,
) -> Unit {
  let set_timeout = @runtime.make_native_func(
    name="setTimeout",
    length=1,
    realm_state=Some(self.interp.realm_state),
    fn(arguments) raise {
      let callback = if arguments.length() > 0 {
        arguments[0]
      } else {
        @runtime.Undefined
      }
      guard @runtime.is_callable(callback) else {
        raise @errors.TypeError(
          message="setTimeout requires a function as first argument",
        )
      }
      let delay = if arguments.length() > 1 {
        match arguments[1] {
          @runtime.Number(value) => {
            let milliseconds = value.to_int()
            if milliseconds < 0 {
              0
            } else {
              milliseconds
            }
          }
          _ => 0
        }
      } else {
        0
      }
      let callback_arguments : Array[@runtime.Value] = []
      for i = 2; i < arguments.length(); i = i + 1 {
        callback_arguments.push(arguments[i])
      }
      let id = host_binding.schedule_timer(callback, callback_arguments, delay)
      @runtime.Number(id.to_double())
    },
  )
  let clear_timeout = @runtime.make_native_func(
    name="clearTimeout",
    length=1,
    realm_state=Some(self.interp.realm_state),
    fn(arguments) {
      if arguments.length() > 0 {
        match arguments[0] {
          @runtime.Number(value) =>
            host_binding.cancel_scheduled_turn(value.to_int())
          _ => ()
        }
      }
      @runtime.Undefined
    },
  )
  self.install_host_global("setTimeout", set_timeout)
  self.install_host_global("clearTimeout", clear_timeout)
}

///|
fn Engine::for_host_environment(
  annex_b : Bool,
  console_enabled : Bool,
  on_console : ((ConsoleOutputKind, String) -> Unit raise Error)?,
) -> Engine {
  let engine : Engine = {
    interp: @interpreter.new_interpreter(
      annex_b~,
      console_enabled~,
      console_output_sink=on_console,
      setup_test262_harness=false,
    ),
  }
  for name in ["setTimeout", "clearTimeout", "setInterval", "clearInterval"] {
    ignore(engine.interp.global.bindings.remove(name))
  }
  engine
}

///|
fn Engine::run_scheduled_callback_diagnostic(
  self : Engine,
  scheduled : ScheduledCallback,
) -> Result[Unit, Diagnostic] {
  let observed = @runtime.observe_source_failure(self.interp.realm_state, fn() raise {
    ignore(
      self.interp.call_value(
        scheduled.callback,
        @runtime.Undefined,
        scheduled.arguments,
        @token.Loc::default(),
      ),
    )
  })
  match observed {
    Ok(_) => Ok(())
    Err(failure) =>
      Err(
        runtime_engine_diagnostic(
          failure.cause(),
          operation="scheduled-turn",
          phase="callback",
          source_identity=failure.source_identity(),
          javascript_integrity=EngineIntegrity::Reusable,
          javascript_effects=RetainedEffects::MayRemain,
          javascript_jobs=self.pending_jobs_snapshot(),
          internal_integrity=EngineIntegrity::Discard,
        ),
      )
  }
}

///|
/// Create a new Execution Session with an independent Hosted Realm.
pub fn Host::open_session(
  self : Host,
  handlers~ : HostHandlers = HostHandlers(),
) -> Session raise SessionConfigError {
  guard self.console || handlers.on_console is None else {
    raise UnexpectedHandler("Console")
  }
  guard self.scripts || handlers.load_script is None else {
    raise UnexpectedHandler("Script Resources")
  }
  guard !self.scripts || handlers.load_script is Some(_) else {
    raise MissingHandler("Script Resources")
  }
  guard self.timers || handlers.on_timer is None else {
    raise UnexpectedHandler("Timers")
  }
  guard !self.timers || handlers.on_timer is Some(_) else {
    raise MissingHandler("Timers")
  }
  let host_binding = SessionHostBinding(handlers)
  let on_console = if self.console {
    Some(fn(kind, text) raise {
      host_binding.emit_console_output(ConsoleOutput(kind~, text~))
    })
  } else {
    None
  }
  let engine = Engine::for_host_environment(
    self.annex_b,
    self.console,
    on_console,
  )
  if self.scripts {
    engine.install_script_resource_loader(host_binding)
  }
  if self.timers {
    engine.install_timer_scheduler(host_binding)
  }
  Session(engine, host_binding)
}

///|
priv enum SessionState {
  Available
  Running
  Closed
  Faulted
}

///|
fn execution_session_state_after_integrity(
  integrity : EngineIntegrity,
) -> SessionState {
  match integrity {
    EngineIntegrity::Reusable => Available
    EngineIntegrity::Discard
    | EngineIntegrity::Unknown
    | EngineIntegrity::NotApplicable => Faulted
  }
}

///|
fn[T] execution_session_should_checkpoint(
  result : Result[T, Diagnostic],
) -> Bool {
  match result {
    Ok(_) => true
    Err(diagnostic) => diagnostic.integrity() is EngineIntegrity::Reusable
  }
}

///|
/// One mutable JavaScript execution state created from a Host Environment.
pub struct Session {
  priv engine : Engine
  priv host_binding : SessionHostBinding
  priv mut state : SessionState
}

///|
fn Session::Session(
  engine : Engine,
  host_binding : SessionHostBinding,
) -> Session {
  { engine, host_binding, state: Available, }
}

///|
fn Session::require_available(self : Session) -> Unit raise SessionError {
  match self.state {
    Available => self.state = Running
    Running => raise Busy
    Closed => raise Closed
    Faulted => raise Faulted
  }
}

///|
/// Permanently make this Execution Session unavailable for new Hosted Turns.
/// Closing a running Session is rejected and does not interrupt execution.
pub fn Session::close(self : Session) -> Unit raise SessionError {
  match self.state {
    Available | Faulted => {
      self.host_binding.invalidate_scheduled_turns()
      self.state = Closed
    }
    Running => raise Busy
    Closed => raise Closed
  }
}

///|
fn[T] Session::finish_turn(
  self : Session,
  result : Result[T, Diagnostic],
) -> T raise SessionError {
  match self.host_binding.take_failure() {
    Some(failure) => {
      self.state = Faulted
      self.host_binding.invalidate_scheduled_turns()
      raise HostError(capability=failure.capability, detail=failure.detail)
    }
    None =>
      match result {
        Ok(value) => {
          self.state = Available
          value
        }
        Err(diagnostic) => {
          self.state = execution_session_state_after_integrity(
            diagnostic.integrity(),
          )
          if self.state is Faulted {
            self.host_binding.invalidate_scheduled_turns()
          }
          raise ExecutionFailed(diagnostic)
        }
      }
  }
}

///|
fn[T] Session::complete_running_turn(
  self : Session,
  result : Result[T, Diagnostic],
) -> T raise SessionError {
  match self.host_binding.take_failure() {
    Some(failure) => {
      self.state = Faulted
      self.host_binding.invalidate_scheduled_turns()
      raise HostError(capability=failure.capability, detail=failure.detail)
    }
    None => ()
  }
  let should_checkpoint = execution_session_should_checkpoint(result)
  guard should_checkpoint else { return self.finish_turn(result) }
  let completed = match self.engine.try_drain_microtasks() {
    Ok(_) => result
    Err(diagnostic) => Err(diagnostic)
  }
  self.finish_turn(completed)
}

///|
fn[T] Session::run_hosted_turn(
  self : Session,
  action : () -> Result[T, Diagnostic],
) -> T raise SessionError {
  self.require_available()
  self.complete_running_turn(action())
}

///|
/// Resume one application-scheduled callback as a new Hosted Turn.
pub fn Session::run_timer(
  self : Session,
  turn : TimerTask,
) -> Unit raise SessionError {
  self.require_available()
  guard self.host_binding.take_scheduled_callback(turn) is Some(scheduled) else {
    self.state = Available
    raise TimerUnavailable
  }
  self.complete_running_turn(
    self.engine.run_scheduled_callback_diagnostic(scheduled),
  )
}

///|
/// Evaluate source in this Execution Session's persistent Realm.
pub fn Session::eval(
  self : Session,
  source : String,
) -> Unit raise SessionError {
  self.run_hosted_turn(() => self.engine.try_eval(source))
}

///|
/// Call a global JavaScript function through the explicit JSON Data Copy
/// boundary.
pub fn Session::call_json(
  self : Session,
  name : String,
  arguments : Array[Json],
) -> Json raise SessionError {
  self.run_hosted_turn(() => self.engine.try_call_json(name, arguments))
}
