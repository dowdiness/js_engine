///|
/// High-level category of a failure reported in a `Diagnostic`.
#derive(Eq, Debug)
pub(all) enum FailureKind {
  ParseError
  JavaScriptException
  ExecutionLimit
  StackDepthLimit
  Interrupted
  MissingGlobal
  NotCallable
  JsonConversionError
  GlobalConflict
  HostFailure
  ExecutionTermination
  InternalError
}

///|
pub extend FailureKind with Eq::{equal, not_equal}

///|
pub extend FailureKind with @debug.Debug::{to_repr}

///|
pub impl Show for FailureKind with fn output(self, logger) {
  let code = match self {
    ParseError => "parse-error"
    JavaScriptException => "javascript-exception"
    ExecutionLimit => "execution-limit"
    StackDepthLimit => "stack-depth-limit"
    Interrupted => "interrupted"
    MissingGlobal => "missing-global"
    NotCallable => "not-callable"
    JsonConversionError => "json-conversion-error"
    GlobalConflict => "injection-conflict"
    HostFailure => "host-failure"
    ExecutionTermination => "execution-termination"
    InternalError => "internal-error"
  }
  logger.write_string(code)
}

///|
pub extend FailureKind with Show::{output, to_string}

///|
fn failure_kind_from_control_code(code : String) -> FailureKind {
  match code {
    "interrupted" => Interrupted
    "execution-limit" => ExecutionLimit
    "stack-depth-limit" => StackDepthLimit
    _ => InternalError
  }
}

///|
/// Public operation that was executing when a `Diagnostic` was produced.
#derive(Eq, Debug)
pub(all) enum Operation {
  Run
  Eval
  CallJson
  DefineGlobal
  DrainMicrotasks
  RunTimers
  RunTimer
  CreateSession
  CloseSession
  LookupGlobal
  GetProperty
  CallValue
  CallMethod
  EvaluateHosted
}

///|
pub extend Operation with Eq::{equal, not_equal}

///|
pub extend Operation with @debug.Debug::{to_repr}

///|
pub impl Show for Operation with fn output(self, logger) {
  let code = match self {
    Run => "run"
    Eval => "eval"
    CallJson => "call-json"
    DefineGlobal => "inject-json"
    DrainMicrotasks => "microtask-checkpoint"
    RunTimers => "timer-checkpoint"
    RunTimer => "scheduled-turn"
    CreateSession => "create"
    CloseSession => "close"
    LookupGlobal => "global"
    GetProperty => "get"
    CallValue => "call"
    CallMethod => "call-property"
    EvaluateHosted => "evaluate"
  }
  logger.write_string(code)
}

///|
pub extend Operation with Show::{output, to_string}

///|
/// Phase within an operation where a `Diagnostic` was produced.
#derive(Eq, Debug)
pub(all) enum Phase {
  Admission
  Parse
  Lookup
  Define
  Conversion
  ArgumentConversion
  ResultConversion
  Execute
  Callback
  Checkpoint
  MicrotaskDispatch
  TimerDispatch
  TimerQueueDispatch
  TimerCallback
  IntervalCallback
  TimerMicrotaskCheckpoint
  Body
  Inspection
  Commit
  Nested
  CheckpointNested
}

///|
pub extend Phase with Eq::{equal, not_equal}

///|
pub extend Phase with @debug.Debug::{to_repr}

///|
pub impl Show for Phase with fn output(self, logger) {
  let code = match self {
    Admission => "admission"
    Parse => "parse"
    Lookup => "lookup"
    Define => "define"
    Conversion => "conversion"
    ArgumentConversion => "argument-conversion"
    ResultConversion => "result-conversion"
    Execute => "execute"
    Callback => "callback"
    Checkpoint => "checkpoint"
    MicrotaskDispatch => "microtask-dispatch"
    TimerDispatch => "timer-dispatch"
    TimerQueueDispatch => "timer-queue-dispatch"
    TimerCallback => "timer-callback"
    IntervalCallback => "interval-callback"
    TimerMicrotaskCheckpoint => "timer-microtask-checkpoint"
    Body => "body"
    Inspection => "inspection"
    Commit => "commit"
    Nested => "nested"
    CheckpointNested => "checkpoint-nested"
  }
  logger.write_string(code)
}

///|
pub extend Phase with Show::{output, to_string}

///|
/// Lifecycle state of a `Session` or `HostedSession`.
#derive(Eq, Debug)
pub(all) enum SessionState {
  Available
  Running
  Closed
  Faulted
}

///|
pub extend SessionState with Eq::{equal, not_equal}

///|
pub extend SessionState with @debug.Debug::{to_repr}

///|
pub impl Show for SessionState with fn output(self, logger) {
  let code = match self {
    Available => "available"
    Running => "running"
    Closed => "closed"
    Faulted => "faulted"
  }
  logger.write_string(code)
}

///|
pub extend SessionState with Show::{output, to_string}

///|
/// Whether a persistent Engine remains supported for later operations.
#derive(Eq, Debug)
pub(all) enum EngineIntegrity {
  Reusable
  Discard
  Unknown
  NotApplicable
}

///|
pub extend EngineIntegrity with Eq::{equal, not_equal}

///|
pub extend EngineIntegrity with @debug.Debug::{to_repr}

///|
pub impl Show for EngineIntegrity with fn output(self, logger) {
  let code = match self {
    Reusable => "reusable"
    Discard => "discard"
    Unknown => "unknown"
    NotApplicable => "not-applicable"
  }
  logger.write_string(code)
}

///|
pub extend EngineIntegrity with Show::{output, to_string}

///|
/// Whether observable work from the failed operation may remain committed.
#derive(Eq, Debug)
pub(all) enum RetainedEffects {
  None
  MayRemain
  Unknown
}

///|
pub extend RetainedEffects with Eq::{equal, not_equal}

///|
pub extend RetainedEffects with @debug.Debug::{to_repr}

///|
pub impl Show for RetainedEffects with fn output(self, logger) {
  let code = match self {
    None => "none"
    MayRemain => "may-remain"
    Unknown => "unknown"
  }
  logger.write_string(code)
}

///|
pub extend RetainedEffects with Show::{output, to_string}

///|
/// Whether either Engine job queue contains pending work at the failure boundary.
#derive(Eq, Debug)
pub(all) enum PendingJobs {
  None
  Present
  Unknown
}

///|
pub extend PendingJobs with Eq::{equal, not_equal}

///|
pub extend PendingJobs with @debug.Debug::{to_repr}

///|
pub impl Show for PendingJobs with fn output(self, logger) {
  let code = match self {
    None => "none"
    Present => "present"
    Unknown => "unknown"
  }
  logger.write_string(code)
}

///|
pub extend PendingJobs with Show::{output, to_string}

///|
/// A position within a source identified by a diagnostic.
/// Readonly outside this package: fields can be read and pattern-matched directly.
#derive(Eq, Debug)
pub struct SourcePosition {
  line : Int32
  column : Int32
  offset : Int32
}

///|
pub extend SourcePosition with Eq::{equal, not_equal}

///|
pub extend SourcePosition with @debug.Debug::{to_repr}

///|
#warnings("-unused_value")
fn SourcePosition::SourcePosition(
  line : Int32,
  column : Int32,
  offset : Int32,
) -> SourcePosition {
  { line, column, offset, }
}

///|
/// A half-open source range. The end position is absent when unavailable.
/// Readonly outside this package: fields can be read and pattern-matched directly.
#derive(Eq, Debug)
pub struct SourceLocation {
  start : SourcePosition
  end : SourcePosition?
}

///|
pub extend SourceLocation with Eq::{equal, not_equal}

///|
pub extend SourceLocation with @debug.Debug::{to_repr}

///|
#warnings("-unused_value")
fn SourceLocation::SourceLocation(
  start : SourcePosition,
  end : SourcePosition?,
) -> SourceLocation {
  { start, end, }
}

///|
/// Portable, operation-aware details for a failed engine operation.
/// Readonly outside this package: fields can be read and pattern-matched directly.
#derive(Eq, Debug)
pub struct Diagnostic {
  kind : FailureKind
  message : String
  operation : Operation
  phase : Phase
  source_name : String?
  location : SourceLocation?
  integrity : EngineIntegrity
  retained_effects : RetainedEffects
  pending_jobs : PendingJobs
}

///|
pub extend Diagnostic with Eq::{equal, not_equal}

///|
pub extend Diagnostic with @debug.Debug::{to_repr}

///|
pub impl Show for Diagnostic with fn output(self, logger) {
  logger.write_string(self.kind.to_string())
  logger.write_string(": ")
  logger.write_string(self.message)
}

///|
pub extend Diagnostic with Show::{output, to_string}

///|
fn Diagnostic::Diagnostic(
  kind~ : FailureKind,
  message~ : String,
  operation~ : Operation,
  phase~ : Phase,
  source_identity~ : String?,
  location~ : SourceLocation? = None,
  integrity~ : EngineIntegrity,
  retained_effects~ : RetainedEffects,
  pending_jobs~ : PendingJobs,
) -> Diagnostic {
  {
    kind,
    message,
    operation,
    phase,
    source_name: source_identity,
    location,
    integrity,
    retained_effects,
    pending_jobs,
  }
}

///|
/// Structured error raised by `run`, `Engine`, and `Shell` operations.
#derive(Eq, Debug)
pub suberror EngineError {
  EngineError(Diagnostic)
}

///|
pub extend EngineError with Eq::{equal, not_equal}

///|
pub extend EngineError with @debug.Debug::{to_repr}

///|
pub impl Show for EngineError with fn output(self, logger) {
  let EngineError(diagnostic) = self
  diagnostic.output(logger)
}

///|
pub extend EngineError with Show::{output, to_string}

///|
/// Extract the underlying `Diagnostic` from an `EngineError`.
pub fn EngineError::diagnostic(self : EngineError) -> Diagnostic {
  let EngineError(diagnostic) = self
  diagnostic
}

///|
fn Engine::pending_jobs_snapshot(self : Engine) -> PendingJobs {
  if self.has_pending_microtasks() || self.has_pending_timers() {
    PendingJobs::Present
  } else {
    PendingJobs::None
  }
}

///|
fn Engine::inject_json_expected_failure(
  self : Engine,
  kind : FailureKind,
  message : String,
  phase : Phase,
) -> Diagnostic {
  make_engine_diagnostic(
    kind~,
    message~,
    operation=Operation::DefineGlobal,
    phase~,
    source_identity=None,
    integrity=EngineIntegrity::Reusable,
    retained_effects=RetainedEffects::None,
    pending_jobs=self.pending_jobs_snapshot(),
  )
}

///|
fn inject_json_internal_failure(err : Error, phase : Phase) -> Diagnostic {
  runtime_engine_diagnostic(
    err,
    operation=Operation::DefineGlobal,
    phase~,
    source_identity=None,
    javascript_integrity=EngineIntegrity::Discard,
    javascript_effects=RetainedEffects::Unknown,
    javascript_jobs=PendingJobs::Unknown,
    internal_integrity=EngineIntegrity::Discard,
  )
}

///|
/// Copy host-owned JSON into this Engine as an immutable global binding and
/// matching immutable own property of `globalThis`.
fn Engine::define_global_json_result(
  self : Engine,
  name : String,
  value : Json,
) -> Result[Unit, Diagnostic] {
  let has_binding = self.interp.global.has(name) catch {
    err => return Err(inject_json_internal_failure(err, Phase::Define))
  }
  if has_binding {
    return Err(
      self.inject_json_expected_failure(
        FailureKind::GlobalConflict,
        "global name already has a binding: " + name,
        Phase::Define,
      ),
    )
  }
  let global_data = match self.interp.global_this {
    @runtime.Object(data) => data
    _ =>
      return Err(
        self.inject_json_expected_failure(
          FailureKind::GlobalConflict,
          "global object cannot accept host-owned data",
          Phase::Define,
        ),
      )
  }
  if global_data.bag.properties.contains(name) ||
    global_data.bag.descriptors.contains(name) {
    return Err(
      self.inject_json_expected_failure(
        FailureKind::GlobalConflict,
        "global name already has an own property: " + name,
        Phase::Define,
      ),
    )
  }
  if !global_data.extensible {
    return Err(
      self.inject_json_expected_failure(
        FailureKind::GlobalConflict,
        "global object is not extensible",
        Phase::Define,
      ),
    )
  }
  let runtime_value = @runtime.json_to_realm_value(
    self.interp.realm_state,
    value,
  ) catch {
    @runtime.JsonBridgeFailure(message) =>
      return Err(
        self.inject_json_expected_failure(
          FailureKind::JsonConversionError,
          message,
          Phase::Conversion,
        ),
      )
  }
  self.interp.global.def(name, runtime_value, @runtime.ConstBinding) catch {
    err => return Err(inject_json_internal_failure(err, Phase::Define))
  }
  global_data.bag.properties[name] = runtime_value
  global_data.bag.descriptors[name] = {
    writable: false,
    enumerable: true,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  Ok(())
}

///|
fn Engine::eval_failure(
  self : Engine,
  kind : FailureKind,
  message : String,
  phase : Phase,
  source_id : String?,
  effects : RetainedEffects,
  location~ : SourceLocation? = None,
) -> Diagnostic {
  Diagnostic(
    kind~,
    message~,
    operation=Operation::Eval,
    phase~,
    source_identity=source_id,
    location~,
    integrity=EngineIntegrity::Reusable,
    retained_effects=effects,
    pending_jobs=self.pending_jobs_snapshot(),
  )
}

///|
/// Translate the parser's semantic source span into the stable facade types.
fn parse_failure_location(failure : @parser.ParseFailure) -> SourceLocation? {
  match failure.source_span() {
    None => None
    Some(span) => {
      let span_start = span.start()
      let span_end = span.end()
      Some(
        SourceLocation(
          SourcePosition(span_start.line, span_start.col, span_start.offset),
          Some(SourcePosition(span_end.line, span_end.col, span_end.offset)),
        ),
      )
    }
  }
}

///|
fn Engine::eval_runtime_failure(
  self : Engine,
  err : Error,
  source_id : String?,
) -> Diagnostic {
  runtime_engine_diagnostic(
    err,
    operation=Operation::Eval,
    phase=Phase::Execute,
    source_identity=source_id,
    javascript_integrity=EngineIntegrity::Reusable,
    javascript_effects=RetainedEffects::MayRemain,
    javascript_jobs=self.pending_jobs_snapshot(),
    internal_integrity=EngineIntegrity::Discard,
  )
}

///|
fn Engine::bounded_eval_guardrail_failure(
  self : Engine,
  kind : FailureKind,
  message : String,
  source_id : String?,
) -> Diagnostic {
  make_engine_diagnostic(
    kind~,
    message~,
    operation=Operation::Eval,
    phase=Phase::Execute,
    source_identity=source_id,
    integrity=EngineIntegrity::Unknown,
    retained_effects=RetainedEffects::MayRemain,
    pending_jobs=self.pending_jobs_snapshot(),
  )
}

///|
fn execution_guardrail_message(kind : FailureKind) -> String {
  match kind {
    FailureKind::Interrupted => "Execution interrupted"
    FailureKind::ExecutionLimit => "Execution limit exceeded"
    FailureKind::StackDepthLimit => @runtime.stack_depth_limit_message()
    _ => "Execution guardrail rejected the operation"
  }
}

///|
/// Evaluate source under one explicitly supplied, operation-scoped policy.
/// Parsing remains outside the control carrier; all existing unbounded Engine
/// entry points retain their current behavior and signatures.

///|
/// Evaluate source and return structured diagnostics on failure.
/// When `policy` is provided, execution runs under that operation-scoped budget.
fn Engine::eval_result(
  self : Engine,
  source : String,
  source_name? : String,
  policy? : @runtime.ExecutionPolicy,
) -> Result[Unit, Diagnostic] {
  match policy {
    Some(policy) => self.eval_with_policy(source, policy, source_name?)
    None => self.eval_unbounded(source, source_name?)
  }
}

///|
fn Engine::eval_with_policy(
  self : Engine,
  source : String,
  policy : @runtime.ExecutionPolicy,
  source_name? : String,
) -> Result[Unit, Diagnostic] {
  let source_id = source_name
  let program = match @parser.parse_diagnostic(source, goal=@token.Script) {
    Ok(program) => program
    Err(failure) =>
      return Err(
        self.eval_failure(
          FailureKind::ParseError,
          failure.message(),
          Phase::Parse,
          source_id,
          RetainedEffects::None,
          location=parse_failure_location(failure),
        ),
      )
  }
  let observed = @runtime.observe_source_failure(self.interp.realm_state, fn() raise {
    ignore(
      @runtime.with_source_identity(self.interp.realm_state, source_id, fn() raise {
        self.interp.run_bounded(program.stmts, policy)
      }),
    )
  })
  match observed {
    Ok(_) => Ok(())
    Err(failure) => {
      let failure_source = match failure.source_identity() {
        Some(identity) => Some(identity)
        None => source_id
      }
      let cause = failure.cause()
      match
        @runtime.execution_control_failure_code(cause).map(
          failure_kind_from_control_code,
        ) {
        Some(kind) =>
          Err(
            self.bounded_eval_guardrail_failure(
              kind,
              execution_guardrail_message(kind),
              failure_source,
            ),
          )
        None =>
          match cause {
            @runtime.JsException(value) =>
              if @runtime.is_engine_stack_depth_error(value) {
                Err(
                  self.bounded_eval_guardrail_failure(
                    FailureKind::StackDepthLimit,
                    @runtime.stack_depth_limit_message(),
                    failure_source,
                  ),
                )
              } else {
                Err(
                  self.eval_failure(
                    FailureKind::JavaScriptException,
                    value.to_string(),
                    Phase::Execute,
                    failure_source,
                    RetainedEffects::MayRemain,
                  ),
                )
              }
            err => Err(self.eval_runtime_failure(err, failure_source))
          }
      }
    }
  }
}

///|
/// Evaluate source while returning operation-aware failure details atomically.
fn Engine::eval_unbounded(
  self : Engine,
  source : String,
  source_name? : String,
) -> Result[Unit, Diagnostic] {
  let source_id = source_name
  let program = match @parser.parse_diagnostic(source, goal=@token.Script) {
    Ok(program) => program
    Err(failure) =>
      return Err(
        self.eval_failure(
          FailureKind::ParseError,
          failure.message(),
          Phase::Parse,
          source_id,
          RetainedEffects::None,
          location=parse_failure_location(failure),
        ),
      )
  }
  let observed = @runtime.observe_source_failure(self.interp.realm_state, fn() raise {
    ignore(
      @runtime.with_source_identity(self.interp.realm_state, source_id, fn() raise {
        if @engine_candidate_mode.candidate_mode_enabled() {
          @compiler.run_candidate_program(self.interp, program.stmts)
        } else {
          self.interp.run(program.stmts)
        }
      }),
    )
  })
  match observed {
    Ok(_) => ()
    Err(failure) => {
      let failure_source = match failure.source_identity() {
        Some(identity) => Some(identity)
        None => source_id
      }
      match failure.cause() {
        @runtime.JsException(value) =>
          return Err(
            self.eval_failure(
              FailureKind::JavaScriptException,
              value.to_string(),
              Phase::Execute,
              failure_source,
              RetainedEffects::MayRemain,
            ),
          )
        err => return Err(self.eval_runtime_failure(err, failure_source))
      }
    }
  }
  Ok(())
}

///|
fn make_engine_diagnostic(
  kind~ : FailureKind,
  message~ : String,
  operation~ : Operation,
  phase~ : Phase,
  source_identity~ : String?,
  location~ : SourceLocation? = None,
  integrity~ : EngineIntegrity,
  retained_effects~ : RetainedEffects,
  pending_jobs~ : PendingJobs,
) -> Diagnostic {
  Diagnostic(
    kind~,
    message~,
    operation~,
    phase~,
    source_identity~,
    location~,
    integrity~,
    retained_effects~,
    pending_jobs~,
  )
}

///|
fn runtime_engine_diagnostic(
  err : Error,
  operation~ : Operation,
  phase~ : Phase,
  source_identity~ : String?,
  javascript_integrity~ : EngineIntegrity,
  javascript_effects~ : RetainedEffects,
  javascript_jobs~ : PendingJobs,
  internal_integrity~ : EngineIntegrity,
) -> Diagnostic {
  match err {
    @runtime.JsException(value) =>
      make_engine_diagnostic(
        kind=FailureKind::JavaScriptException,
        message=value.to_string(),
        operation~,
        phase~,
        source_identity~,
        integrity=javascript_integrity,
        retained_effects=javascript_effects,
        pending_jobs=javascript_jobs,
      )
    other =>
      match @errors.name_message_if_js_error(other) {
        Some(("InternalError", message)) =>
          make_engine_diagnostic(
            kind=FailureKind::InternalError,
            message~,
            operation~,
            phase~,
            source_identity~,
            integrity=internal_integrity,
            retained_effects=RetainedEffects::Unknown,
            pending_jobs=PendingJobs::Unknown,
          )
        Some((name, message)) =>
          make_engine_diagnostic(
            kind=FailureKind::JavaScriptException,
            message=name + ": " + message,
            operation~,
            phase~,
            source_identity~,
            integrity=javascript_integrity,
            retained_effects=javascript_effects,
            pending_jobs=javascript_jobs,
          )
        None =>
          make_engine_diagnostic(
            kind=FailureKind::InternalError,
            message=other.to_string(),
            operation~,
            phase~,
            source_identity~,
            integrity=internal_integrity,
            retained_effects=RetainedEffects::Unknown,
            pending_jobs=PendingJobs::Unknown,
          )
      }
  }
}

///|
/// Resolve a global export without translating runtime errors first, so the
/// detailed observer can pair the original failure with its deepest source.
fn Engine::get_global_export_for_diagnostic(
  self : Engine,
  name : String,
) -> @runtime.Value raise Error {
  if self.interp.global.has(name) {
    return self.interp.global.get(name)
  }
  let own_property = self.interp.get_own_property(
    self.interp.global_this,
    @runtime.String_(name),
  )
  guard own_property is Some(_) else { raise MissingGlobalBinding(name) }
  self.interp.get_property(self.interp.global_this, name, @token.Loc::default())
}

///|
priv suberror MissingGlobalBinding {
  MissingGlobalBinding(String)
}

///|
fn Engine::call_json_lookup_diagnostic(
  self : Engine,
  name : String,
) -> Result[@runtime.Value, Diagnostic] {
  let lookup_result = @runtime.observe_source_failure(self.interp.realm_state, fn() raise {
    self.get_global_export_for_diagnostic(name)
  })
  match lookup_result {
    Ok(callee) => Ok(callee)
    Err(failure) =>
      match failure.cause() {
        MissingGlobalBinding(message) =>
          Err(
            make_engine_diagnostic(
              kind=FailureKind::MissingGlobal,
              message~,
              operation=Operation::CallJson,
              phase=Phase::Lookup,
              source_identity=None,
              integrity=EngineIntegrity::Reusable,
              retained_effects=RetainedEffects::None,
              pending_jobs=self.pending_jobs_snapshot(),
            ),
          )
        other =>
          Err(
            runtime_engine_diagnostic(
              other,
              operation=Operation::CallJson,
              phase=Phase::Lookup,
              source_identity=failure.source_identity(),
              javascript_integrity=EngineIntegrity::Reusable,
              javascript_effects=RetainedEffects::MayRemain,
              javascript_jobs=self.pending_jobs_snapshot(),
              internal_integrity=EngineIntegrity::Discard,
            ),
          )
      }
  }
}

///|
/// Call a JSON-boundary function while returning operation-aware failure details.

///|
/// Call a global JavaScript function through the JSON boundary and return
/// structured diagnostics on failure. When `policy` is provided, the call runs
/// under that operation-scoped budget.
fn Engine::call_json_result(
  self : Engine,
  name : String,
  args : Array[Json],
  policy? : @runtime.ExecutionPolicy,
) -> Result[Json, Diagnostic] {
  match policy {
    Some(policy) => self.call_json_with_policy(name, args, policy)
    None => self.call_json_unbounded(name, args)
  }
}

///|
fn Engine::call_json_unbounded(
  self : Engine,
  name : String,
  args : Array[Json],
) -> Result[Json, Diagnostic] {
  let callee = match self.call_json_lookup_diagnostic(name) {
    Ok(value) => value
    Err(diagnostic) => return Err(diagnostic)
  }
  guard @runtime.is_callable(callee) else {
    return Err(
      make_engine_diagnostic(
        kind=FailureKind::NotCallable,
        message=name,
        operation=Operation::CallJson,
        phase=Phase::Lookup,
        source_identity=None,
        integrity=EngineIntegrity::Reusable,
        retained_effects=RetainedEffects::MayRemain,
        pending_jobs=self.pending_jobs_snapshot(),
      ),
    )
  }
  let runtime_args : Array[@runtime.Value] = []
  for arg in args {
    let converted = @runtime.json_to_realm_value(self.interp.realm_state, arg) catch {
      @runtime.JsonBridgeFailure(message) =>
        return Err(
          make_engine_diagnostic(
            kind=FailureKind::JsonConversionError,
            message~,
            operation=Operation::CallJson,
            phase=Phase::ArgumentConversion,
            source_identity=None,
            integrity=EngineIntegrity::Reusable,
            retained_effects=RetainedEffects::MayRemain,
            pending_jobs=self.pending_jobs_snapshot(),
          ),
        )
    }
    runtime_args.push(converted)
  }
  let call_result = @runtime.observe_source_failure(self.interp.realm_state, fn() raise {
    self.interp.call_value(
      callee,
      @runtime.Undefined,
      runtime_args,
      @token.Loc::default(),
    )
  })
  let result = match call_result {
    Ok(value) => value
    Err(failure) =>
      return Err(
        runtime_engine_diagnostic(
          failure.cause(),
          operation=Operation::CallJson,
          phase=Phase::Execute,
          source_identity=failure.source_identity(),
          javascript_integrity=EngineIntegrity::Reusable,
          javascript_effects=RetainedEffects::MayRemain,
          javascript_jobs=self.pending_jobs_snapshot(),
          internal_integrity=EngineIntegrity::Discard,
        ),
      )
  }
  let json = @runtime.realm_value_to_json(self.interp.realm_state, result) catch {
    @runtime.JsonBridgeFailure(message) =>
      return Err(
        make_engine_diagnostic(
          kind=FailureKind::JsonConversionError,
          message~,
          operation=Operation::CallJson,
          phase=Phase::ResultConversion,
          source_identity=None,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::MayRemain,
          pending_jobs=self.pending_jobs_snapshot(),
        ),
      )
  }
  Ok(json)
}

///|
/// Call a JSON-boundary function under one explicitly supplied,
/// operation-scoped execution policy. The same fresh control carrier spans
/// global lookup and target execution; direct JSON copying does not execute
/// JavaScript and therefore does not consume steps.
priv enum BoundedCallFailure {
  Expected(FailureKind, String, Phase)
  JsonConversion(Phase, String)
  Observed(Phase, @runtime.SourceObservedFailure)
  Unexpected(Phase, Error)
}

///|
priv enum BoundedCallOutcome {
  Success(Json)
  Failure(BoundedCallFailure)
}

///|
/// Perform the bounded call while returning only private outcome descriptors.
/// The caller deliberately materializes diagnostics after the execution-control
/// carrier has been restored.
fn Engine::bounded_call_outcome(
  self : Engine,
  name : String,
  args : Array[Json],
) -> BoundedCallOutcome {
  let lookup_result = @runtime.observe_source_failure(self.interp.realm_state, () => {
    self.get_global_export_for_diagnostic(name)
  })
  let callee = match lookup_result {
    Ok(callee) => callee
    Err(failure) =>
      return match failure.cause() {
        MissingGlobalBinding(message) =>
          Failure(
            BoundedCallFailure::Expected(
              FailureKind::MissingGlobal,
              message,
              Phase::Lookup,
            ),
          )
        _ => Failure(BoundedCallFailure::Observed(Phase::Lookup, failure))
      }
  }
  guard @runtime.is_callable(callee) else {
    return Failure(
      BoundedCallFailure::Expected(
        FailureKind::NotCallable,
        name,
        Phase::Lookup,
      ),
    )
  }
  let runtime_args : Array[@runtime.Value] = []
  for arg in args {
    let converted = @runtime.json_to_realm_value(self.interp.realm_state, arg) catch {
      @runtime.JsonBridgeFailure(message) =>
        return Failure(
          BoundedCallFailure::JsonConversion(Phase::ArgumentConversion, message),
        )
    }
    runtime_args.push(converted)
  }
  let call_result = @runtime.observe_source_failure(self.interp.realm_state, () => {
    self.interp.call_value(
      callee,
      @runtime.Undefined,
      runtime_args,
      @token.Loc::default(),
    )
  })
  let result = match call_result {
    Ok(value) => value
    Err(failure) =>
      return Failure(BoundedCallFailure::Observed(Phase::Execute, failure))
  }
  let json = @runtime.realm_value_to_json(self.interp.realm_state, result) catch {
    @runtime.JsonBridgeFailure(message) =>
      return Failure(
        BoundedCallFailure::JsonConversion(Phase::ResultConversion, message),
      )
  }
  Success(json)
}

///|
fn bounded_call_guardrail_message(kind : FailureKind) -> String {
  match kind {
    FailureKind::Interrupted => "Execution interrupted"
    FailureKind::ExecutionLimit => "Execution limit exceeded"
    FailureKind::StackDepthLimit => @runtime.stack_depth_limit_message()
    _ => "Execution guardrail rejected the operation"
  }
}

///|
fn Engine::bounded_call_observed_diagnostic(
  self : Engine,
  phase : Phase,
  failure : @runtime.SourceObservedFailure,
) -> Diagnostic {
  let cause = failure.cause()
  let source_identity = failure.source_identity()
  match
    @runtime.execution_control_failure_code(cause).map(
      failure_kind_from_control_code,
    ) {
    Some(kind) =>
      make_engine_diagnostic(
        kind~,
        message=bounded_call_guardrail_message(kind),
        operation=Operation::CallJson,
        phase~,
        source_identity~,
        integrity=EngineIntegrity::Unknown,
        retained_effects=RetainedEffects::MayRemain,
        pending_jobs=self.pending_jobs_snapshot(),
      )
    None =>
      match cause {
        @runtime.JsException(value) if @runtime.is_engine_stack_depth_error(
            value,
          ) =>
          make_engine_diagnostic(
            kind=FailureKind::StackDepthLimit,
            message=@runtime.stack_depth_limit_message(),
            operation=Operation::CallJson,
            phase~,
            source_identity~,
            integrity=EngineIntegrity::Unknown,
            retained_effects=RetainedEffects::MayRemain,
            pending_jobs=self.pending_jobs_snapshot(),
          )
        _ =>
          runtime_engine_diagnostic(
            cause,
            operation=Operation::CallJson,
            phase~,
            source_identity~,
            javascript_integrity=EngineIntegrity::Reusable,
            javascript_effects=RetainedEffects::MayRemain,
            javascript_jobs=self.pending_jobs_snapshot(),
            internal_integrity=EngineIntegrity::Discard,
          )
      }
  }
}

///|
fn Engine::bounded_call_diagnostic(
  self : Engine,
  failure : BoundedCallFailure,
) -> Diagnostic {
  match failure {
    Expected(kind, message, phase) =>
      make_engine_diagnostic(
        kind~,
        message~,
        operation=Operation::CallJson,
        phase~,
        source_identity=None,
        integrity=EngineIntegrity::Reusable,
        retained_effects=if kind == FailureKind::MissingGlobal {
          RetainedEffects::None
        } else {
          RetainedEffects::MayRemain
        },
        pending_jobs=self.pending_jobs_snapshot(),
      )
    JsonConversion(phase, message) =>
      make_engine_diagnostic(
        kind=FailureKind::JsonConversionError,
        message~,
        operation=Operation::CallJson,
        phase~,
        source_identity=None,
        integrity=EngineIntegrity::Reusable,
        retained_effects=RetainedEffects::MayRemain,
        pending_jobs=self.pending_jobs_snapshot(),
      )
    Observed(phase, failure) =>
      self.bounded_call_observed_diagnostic(phase, failure)
    Unexpected(phase, error) =>
      runtime_engine_diagnostic(
        error,
        operation=Operation::CallJson,
        phase~,
        source_identity=None,
        javascript_integrity=EngineIntegrity::Discard,
        javascript_effects=RetainedEffects::Unknown,
        javascript_jobs=PendingJobs::Unknown,
        internal_integrity=EngineIntegrity::Discard,
      )
  }
}

///|
/// Call a JSON-boundary function under one explicitly supplied,
/// operation-scoped execution policy. The same fresh control carrier spans
/// global lookup, direct JSON conversion, target execution, and direct result
/// conversion. The direct bridge itself does not execute JavaScript.
fn Engine::call_json_with_policy(
  self : Engine,
  name : String,
  args : Array[Json],
  policy : @runtime.ExecutionPolicy,
) -> Result[Json, Diagnostic] {
  let outcome = self.interp.with_execution_policy(policy, () => {
    self.bounded_call_outcome(name, args)
  }) catch {
    error =>
      BoundedCallOutcome::Failure(
        BoundedCallFailure::Unexpected(Phase::Lookup, error),
      )
  }
  match outcome {
    Success(json) => Ok(json)
    Failure(failure) => Err(self.bounded_call_diagnostic(failure))
  }
}

///|
fn Engine::microtask_checkpoint_failure_diagnostic(
  self : Engine,
  error : Error,
  source_identity : String?,
) -> Diagnostic {
  let guardrail_kind = match
    @runtime.execution_control_failure_code(error).map(
      failure_kind_from_control_code,
    ) {
    Some(kind) => Some(kind)
    None =>
      match error {
        @runtime.JsException(value) if @runtime.is_engine_stack_depth_error(
            value,
          ) => Some(FailureKind::StackDepthLimit)
        _ => None
      }
  }
  match guardrail_kind {
    Some(kind) =>
      make_engine_diagnostic(
        kind~,
        message=execution_guardrail_message(kind),
        operation=Operation::DrainMicrotasks,
        phase=Phase::MicrotaskDispatch,
        source_identity~,
        integrity=EngineIntegrity::Discard,
        retained_effects=RetainedEffects::MayRemain,
        pending_jobs=self.pending_jobs_snapshot(),
      )
    None =>
      runtime_engine_diagnostic(
        error,
        operation=Operation::DrainMicrotasks,
        phase=Phase::MicrotaskDispatch,
        source_identity~,
        javascript_integrity=EngineIntegrity::Discard,
        javascript_effects=RetainedEffects::MayRemain,
        javascript_jobs=self.pending_jobs_snapshot(),
        internal_integrity=EngineIntegrity::Discard,
      )
  }
}

///|
/// Drain queued microtasks and return whether more remain, reporting structured
/// diagnostics on failure. When `policy` is provided, draining runs under that
/// operation-scoped budget.
fn Engine::drain_microtasks_result(
  self : Engine,
  policy? : @runtime.ExecutionPolicy,
) -> Result[Bool, Diagnostic] {
  let observed = match policy {
    Some(policy) =>
      self.interp.with_execution_policy(policy, () => {
        self.interp.run_microtasks_observed()
      }) catch {
        error =>
          return Err(self.microtask_checkpoint_failure_diagnostic(error, None))
      }
    None =>
      self.interp.run_microtasks_observed() catch {
        error =>
          return Err(self.microtask_checkpoint_failure_diagnostic(error, None))
      }
  }
  match observed {
    Ok(_) => Ok(self.has_pending_microtasks())
    Err(failure) =>
      Err(
        self.microtask_checkpoint_failure_diagnostic(
          failure.cause(),
          failure.source_identity(),
        ),
      )
  }
}

///|
fn timer_failure_phase_code(phase : @runtime.TimerRunFailurePhase) -> Phase {
  match phase {
    @runtime.TimerRunFailurePhase::TimerQueueDispatch =>
      Phase::TimerQueueDispatch
    @runtime.TimerRunFailurePhase::TimerCallback => Phase::TimerCallback
    @runtime.TimerRunFailurePhase::IntervalCallback => Phase::IntervalCallback
    @runtime.TimerRunFailurePhase::MicrotaskCheckpoint =>
      Phase::TimerMicrotaskCheckpoint
  }
}

///|
fn timer_dispatch_diagnostic(err : Error) -> Diagnostic {
  runtime_engine_diagnostic(
    err,
    operation=Operation::RunTimers,
    phase=Phase::TimerDispatch,
    source_identity=None,
    javascript_integrity=EngineIntegrity::Discard,
    javascript_effects=RetainedEffects::Unknown,
    javascript_jobs=PendingJobs::Unknown,
    internal_integrity=EngineIntegrity::Discard,
  )
}

///|
fn Engine::timer_checkpoint_failure_diagnostic(
  self : Engine,
  failure : @runtime.TimerRunFailure,
) -> Diagnostic {
  let error = failure.cause()
  let guardrail_kind = match
    @runtime.execution_control_failure_code(error).map(
      failure_kind_from_control_code,
    ) {
    Some(kind) => Some(kind)
    None =>
      match error {
        @runtime.JsException(value) if @runtime.is_engine_stack_depth_error(
            value,
          ) => Some(FailureKind::StackDepthLimit)
        _ => None
      }
  }
  let phase = timer_failure_phase_code(failure.phase())
  match guardrail_kind {
    Some(kind) =>
      make_engine_diagnostic(
        kind~,
        message=execution_guardrail_message(kind),
        operation=Operation::RunTimers,
        phase~,
        source_identity=failure.source_identity(),
        integrity=EngineIntegrity::Discard,
        retained_effects=RetainedEffects::MayRemain,
        pending_jobs=self.pending_jobs_snapshot(),
      )
    None =>
      runtime_engine_diagnostic(
        error,
        operation=Operation::RunTimers,
        phase~,
        source_identity=failure.source_identity(),
        javascript_integrity=EngineIntegrity::Discard,
        javascript_effects=RetainedEffects::MayRemain,
        javascript_jobs=self.pending_jobs_snapshot(),
        internal_integrity=EngineIntegrity::Discard,
      )
  }
}

///|
/// Run pending timers with microtask draining between callbacks, reporting
/// structured diagnostics on failure. When `policy` is provided, execution runs
/// under that operation-scoped budget.
fn Engine::run_timers_result(
  self : Engine,
  policy? : @runtime.ExecutionPolicy,
) -> Result[Unit, Diagnostic] {
  let observed = match policy {
    Some(policy) =>
      self.interp.with_execution_policy(policy, () => {
        self.interp.run_timers_observed()
      }) catch {
        err => return Err(timer_dispatch_diagnostic(err))
      }
    None =>
      self.interp.run_timers_observed() catch {
        err => return Err(timer_dispatch_diagnostic(err))
      }
  }
  match observed {
    Ok(_) => Ok(())
    Err(failure) => Err(self.timer_checkpoint_failure_diagnostic(failure))
  }
}

///|
fn run_operation_diagnostic(
  err : Error,
  phase : Phase,
  source_identity : String?,
  effects : RetainedEffects,
) -> Diagnostic {
  runtime_engine_diagnostic(
    err,
    operation=Operation::Run,
    phase~,
    source_identity~,
    javascript_integrity=EngineIntegrity::NotApplicable,
    javascript_effects=effects,
    javascript_jobs=PendingJobs::Unknown,
    internal_integrity=EngineIntegrity::NotApplicable,
  )
}

///|
/// Run a one-shot script while returning operation-aware failure details.
fn run_result(
  source : String,
  source_name? : String,
  annex_b~ : Bool = false,
) -> Result[(Array[String], String), Diagnostic] {
  let source_id = source_name
  let interp = @interpreter.new_interpreter(annex_b~)
  let program = match @parser.parse_diagnostic(source, goal=@token.Script) {
    Ok(program) => program
    Err(failure) =>
      return Err(
        make_engine_diagnostic(
          kind=FailureKind::ParseError,
          message=failure.message(),
          operation=Operation::Run,
          phase=Phase::Parse,
          source_identity=source_id,
          location=parse_failure_location(failure),
          integrity=EngineIntegrity::NotApplicable,
          retained_effects=RetainedEffects::None,
          pending_jobs=PendingJobs::Unknown,
        ),
      )
  }
  let result = @runtime.with_source_identity(interp.realm_state, source_id, fn() raise {
    interp.run(program.stmts)
  }) catch {
    err =>
      return Err(
        run_operation_diagnostic(
          err,
          Phase::Execute,
          source_id,
          RetainedEffects::MayRemain,
        ),
      )
  }
  let microtask_result = interp.run_microtasks_observed() catch {
    err =>
      return Err(
        run_operation_diagnostic(
          err,
          Phase::MicrotaskDispatch,
          None,
          RetainedEffects::Unknown,
        ),
      )
  }
  match microtask_result {
    Ok(_) => ()
    Err(failure) =>
      return Err(
        run_operation_diagnostic(
          failure.cause(),
          Phase::MicrotaskDispatch,
          failure.source_identity(),
          RetainedEffects::Unknown,
        ),
      )
  }
  let timer_result = interp.run_timers_observed() catch {
    err =>
      return Err(
        run_operation_diagnostic(
          err,
          Phase::TimerDispatch,
          None,
          RetainedEffects::Unknown,
        ),
      )
  }
  match timer_result {
    Ok(_) => ()
    Err(failure) => {
      let phase = timer_failure_phase_code(failure.phase())
      return Err(
        run_operation_diagnostic(
          failure.cause(),
          phase,
          failure.source_identity(),
          RetainedEffects::Unknown,
        ),
      )
    }
  }
  Ok((interp.host.output, result.to_string()))
}

///|
/// Evaluate JavaScript source in this Engine's persistent realm.
/// Pass `source_name` to identify the script in diagnostics, and `policy` to
/// enforce an operation-scoped execution budget.
pub fn Engine::eval(
  self : Engine,
  source : String,
  source_name? : String,
  policy? : @runtime.ExecutionPolicy,
) -> Unit raise EngineError {
  match self.eval_result(source, source_name?, policy?) {
    Ok(_) => ()
    Err(diagnostic) => raise EngineError(diagnostic)
  }
}

///|
/// Call a global JavaScript function through the strict JSON boundary.
/// Pass `policy` to enforce an operation-scoped execution budget.
pub fn Engine::call_json(
  self : Engine,
  name : String,
  args : Array[Json],
  policy? : @runtime.ExecutionPolicy,
) -> Json raise EngineError {
  match self.call_json_result(name, args, policy?) {
    Ok(json) => json
    Err(diagnostic) => raise EngineError(diagnostic)
  }
}

///|
/// Call a global JavaScript function with typed MoonBit arguments (`&ToJson`)
/// and decode its return value via `@json.FromJson`.
pub fn[R : @json.FromJson] Engine::call(
  self : Engine,
  name : String,
  args : Array[&ToJson],
  policy? : @runtime.ExecutionPolicy,
) -> R raise EngineError {
  let json_args = args.map(arg => arg.to_json())
  let result_json = self.call_json(name, json_args, policy?)
  @json.from_json(result_json) catch {
    err =>
      raise EngineError(
        make_engine_diagnostic(
          kind=FailureKind::JsonConversionError,
          message=err.to_string(),
          operation=Operation::CallJson,
          phase=Phase::ResultConversion,
          source_identity=None,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::MayRemain,
          pending_jobs=self.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
/// Define an immutable global constant and own `globalThis` property from JSON.
pub fn Engine::define_global_json(
  self : Engine,
  name : String,
  value : Json,
) -> Unit raise EngineError {
  match self.define_global_json_result(name, value) {
    Ok(_) => ()
    Err(diagnostic) => raise EngineError(diagnostic)
  }
}

///|
/// Define an immutable global constant and own `globalThis` property from any
/// `ToJson` MoonBit value.
pub fn[T : ToJson] Engine::define_global(
  self : Engine,
  name : String,
  value : T,
) -> Unit raise EngineError {
  self.define_global_json(name, value.to_json())
}

///|
/// Drain queued microtasks and return whether more remain.
/// Pass `policy` to enforce an operation-scoped execution budget.
pub fn Engine::drain_microtasks(
  self : Engine,
  policy? : @runtime.ExecutionPolicy,
) -> Bool raise EngineError {
  match self.drain_microtasks_result(policy?) {
    Ok(more) => more
    Err(diagnostic) => raise EngineError(diagnostic)
  }
}

///|
/// Run pending timers with microtask draining between callbacks.
/// Pass `policy` to enforce an operation-scoped execution budget.
pub fn Engine::run_timers(
  self : Engine,
  policy? : @runtime.ExecutionPolicy,
) -> Unit raise EngineError {
  match self.run_timers_result(policy?) {
    Ok(_) => ()
    Err(diagnostic) => raise EngineError(diagnostic)
  }
}

///|
/// Evaluate a one-shot JavaScript script, drain microtasks and timers, and
/// return `(console_output, display_result)`.
pub fn run(
  source : String,
  source_name? : String,
  annex_b~ : Bool = false,
) -> (Array[String], String) raise EngineError {
  match run_result(source, source_name?, annex_b~) {
    Ok(value) => value
    Err(diagnostic) => raise EngineError(diagnostic)
  }
}
