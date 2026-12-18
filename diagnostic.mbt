///|
/// High-level category of a failure reported in a `Diagnostic`.
#derive(Eq, Debug)
pub(all) enum FailureKind {
  ParseError
  JavaScriptException
  ExecutionLimit
  StackDepthLimit
  Interrupted
  TypeError
  GlobalConflict
  HostFailure
  ExecutionTermination
  InvalidState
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
    TypeError => "type-error"
    GlobalConflict => "global-conflict"
    HostFailure => "host-failure"
    ExecutionTermination => "execution-termination"
    InvalidState => "invalid-state"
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
  CreateRealm
  CloseAgent
  ParseScript
  EvaluateScript
  ParseModule
  EvaluateModule
  DrainJobs
  DefineGlobal
  DefineFunction
  GetProperty
  SetProperty
  Call
  Construct
  Convert
  InspectPromise
}

///|
pub extend Operation with Eq::{equal, not_equal}

///|
pub extend Operation with @debug.Debug::{to_repr}

///|
pub impl Show for Operation with fn output(self, logger) {
  let code = match self {
    CreateRealm => "create-realm"
    CloseAgent => "close-agent"
    ParseScript => "parse-script"
    EvaluateScript => "evaluate-script"
    ParseModule => "parse-module"
    EvaluateModule => "evaluate-module"
    DrainJobs => "drain-jobs"
    DefineGlobal => "define-global"
    DefineFunction => "define-function"
    GetProperty => "get-property"
    SetProperty => "set-property"
    Call => "call"
    Construct => "construct"
    Convert => "convert"
    InspectPromise => "inspect-promise"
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
  Define
  Lookup
  Conversion
  Execute
  Callback
  JobDispatch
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
    Define => "define"
    Lookup => "lookup"
    Conversion => "conversion"
    Execute => "execute"
    Callback => "callback"
    JobDispatch => "job-dispatch"
  }
  logger.write_string(code)
}

///|
pub extend Phase with Show::{output, to_string}

///|
/// Whether the Agent/Realm remains reusable after a failure.
#derive(Eq, Debug)
pub(all) enum EngineIntegrity {
  Reusable
  Discard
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
  }
  logger.write_string(code)
}

///|
pub extend EngineIntegrity with Show::{output, to_string}

///|
/// Whether partial JavaScript side effects may remain after a failure.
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
/// Whether the Agent Job Queue still holds pending jobs at the failure boundary.
#derive(Eq, Debug)
pub(all) enum PendingJobs {
  None
  Present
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
  }
  logger.write_string(code)
}

///|
pub extend PendingJobs with Show::{output, to_string}

///|
/// A 1-based source position within a script or module.
#valtype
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
/// A half-open source range. The end position is absent when unavailable.
#valtype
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
/// Structured, operation-aware diagnostic for a failed engine operation.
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
/// Unified error type raised by all `Agent`, `Realm`, and `Value` operations.
pub(all) suberror EngineError {
  ParseFailed(Diagnostic)
  Thrown(Value, Diagnostic)
  Terminated(Error, Diagnostic)
  HostFailed(Error, Diagnostic)
  InvalidState(AgentState, Diagnostic)
  ConversionFailed(Diagnostic)
  GlobalConflict(Diagnostic)
  TypeMismatch(expected~ : String, actual~ : ValueKind)
  ForeignValue
  ExpiredCallback
}

///|
pub impl Show for EngineError with fn output(self, logger) {
  match self {
    ParseFailed(diag)
    | Thrown(_, diag)
    | Terminated(_, diag)
    | HostFailed(_, diag)
    | InvalidState(_, diag)
    | ConversionFailed(diag)
    | GlobalConflict(diag) => diag.output(logger)
    TypeMismatch(expected~, actual~) =>
      logger.write_string(
        "type-mismatch: expected \{expected}, got \{actual.to_string()}",
      )
    ForeignValue =>
      logger.write_string("foreign-value: value belongs to a different Agent")
    ExpiredCallback =>
      logger.write_string(
        "expired-callback: CallContext used outside its active host callback",
      )
  }
}

///|
pub extend EngineError with Show::{output, to_string}

///|
/// Extract the structured `Diagnostic` when the error carries one.
pub fn EngineError::diagnostic(self : EngineError) -> Diagnostic? {
  match self {
    ParseFailed(diag)
    | Thrown(_, diag)
    | Terminated(_, diag)
    | HostFailed(_, diag)
    | InvalidState(_, diag)
    | ConversionFailed(diag)
    | GlobalConflict(diag) => Some(diag)
    TypeMismatch(..) | ForeignValue | ExpiredCallback => None
  }
}

///|
fn make_diagnostic(
  kind~ : FailureKind,
  message~ : String,
  operation~ : Operation,
  phase~ : Phase,
  source_name~ : String? = None,
  location~ : SourceLocation? = None,
  integrity~ : EngineIntegrity = EngineIntegrity::Reusable,
  retained_effects~ : RetainedEffects = RetainedEffects::None,
  pending_jobs~ : PendingJobs = PendingJobs::None,
) -> Diagnostic {
  {
    kind,
    message,
    operation,
    phase,
    source_name,
    location,
    integrity,
    retained_effects,
    pending_jobs,
  }
}

///|
fn parse_failure_location(failure : @parser.ParseFailure) -> SourceLocation? {
  match failure.source_span() {
    Some(span) => {
      let s = span.start()
      let e = span.end()
      Some({
        start: { line: s.line, column: s.col, offset: s.offset, },
        end: Some({ line: e.line, column: e.col, offset: e.offset, }),
      })
    }
    None => runtime_failure_location(failure.source_loc())
  }
}

///|
fn runtime_failure_location(loc : @token.Loc?) -> SourceLocation? {
  match loc {
    None => None
    Some(l) =>
      Some({
        start: { line: l.line, column: l.col, offset: l.offset, },
        end: None,
      })
  }
}

///|
fn execution_guardrail_message(kind : FailureKind) -> String {
  match kind {
    Interrupted => "Execution interrupted"
    ExecutionLimit => "Execution limit exceeded"
    StackDepthLimit => @runtime.stack_depth_limit_message()
    _ => "Execution guardrail rejected the operation"
  }
}

///|
fn format_thrown_value(value : @runtime.Value) -> String {
  match value {
    @runtime.Object(data) => {
      let name = match data.bag.properties.get("name") {
        Some(@runtime.String_(s)) => Some(s)
        _ => None
      }
      let msg = match data.bag.properties.get("message") {
        Some(@runtime.String_(s)) => Some(s)
        _ => None
      }
      match (name, msg) {
        (Some(n), Some(m)) if m.length() > 0 => n + ": " + m
        (Some(n), _) => n
        _ => value.to_string()
      }
    }
    _ => value.to_string()
  }
}
