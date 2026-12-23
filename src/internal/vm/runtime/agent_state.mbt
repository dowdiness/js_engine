///|
/// ECMA-262 §27.2.1.9 HostPromiseRejectionTracker operation kind.
#derive(Eq)
pub(all) enum RejectionOperation {
  Reject
  Handle
}

///|
pub extend RejectionOperation with Eq::{equal, not_equal}

///|
pub impl Show for RejectionOperation with fn output(self, logger) {
  match self {
    Reject => logger.write_string("reject")
    Handle => logger.write_string("handle")
  }
}

///|
pub extend RejectionOperation with Show::{output, to_string}

///|
/// ECMA-262 Host Hooks owned by an Agent (§9.7, §16.2.1.8, §19.2.1.1.1, §27.2.1.9).
pub(all) struct RuntimeHostHooks {
  /// §16.2.1.8 HostLoadImportedModule: resolves a module specifier (with optional referrer)
  /// to its exported bindings map.
  load_imported_module : ((String?, String) -> Map[String, Value] raise Error)?
  /// §27.2.1.9 HostPromiseRejectionTracker: observes unhandled promise rejections
  /// and late handler attachments.
  promise_rejection_tracker : ((Value, RejectionOperation) -> Unit)?
  /// §19.2.1.1.1 HostEnsureCanCompileStrings: allows the host to reject dynamic
  /// code compilation (`eval`, `Function`, `GeneratorFunction`, `AsyncFunction`,
  /// `AsyncGeneratorFunction`).
  ensure_can_compile_strings : (() -> Unit raise Error)?
}

///|
pub fn RuntimeHostHooks::default() -> RuntimeHostHooks {
  {
    load_imported_module: None,
    promise_rejection_tracker: None,
    ensure_can_compile_strings: None,
  }
}

///|
/// ECMA-262 §9.7 Agent state shared across all Realms belonging to the same Agent.
///
/// Owns the single Agent-wide Job Queue (§9.5) and ECMA-262 Host Hooks so
/// multiple Realms created within the same Agent share microtask ordering and
/// host policy while maintaining completely isolated `RealmState` and globals.

///|
/// Active execution-control carrier for an Agent.
/// Production turns use `Managed(ExecutionControl)` directly with zero closure
/// allocation; whitebox observation tests can attach a custom `Observer`.
pub enum ActiveExecutionControl {
  Managed(ExecutionControl)
  Observer((ExecutionControlSignal) -> Unit raise Error)
}

///|

///|
/// Injected parser port for ECMA-262 dynamic source compilation (`eval`,
/// `Function`, `GeneratorFunction`, `AsyncFunction`, `AsyncGeneratorFunction`).
/// Keeps `runtime` and `builtins` decoupled from `internal/frontend/parser`.
pub(all) struct SourceParser {
  parse_script : (String) -> Array[@ast.Stmt] raise
  parse_dynamic_function : (String, String, Bool, Bool) -> @ast.DynamicFunctionAst raise
}

///|
pub(all) struct AgentState {
  job_queue : Array[Microtask]
  host_hooks : RuntimeHostHooks
  source_parser : SourceParser?
  mut execution_control : ActiveExecutionControl?
}

///|
pub fn AgentState::new(
  host_hooks~ : RuntimeHostHooks = RuntimeHostHooks::default(),
  source_parser? : SourceParser,
) -> AgentState {
  { job_queue: [], host_hooks, source_parser, execution_control: None, }
}

///|
pub fn Interpreter::parse_script(
  self : Interpreter,
  source : String,
) -> Array[@ast.Stmt] raise Error {
  guard self.agent.source_parser is Some(parser) else {
    raise @errors.InternalError(
      message="Dynamic script parsing requires a configured SourceParser on AgentState",
    )
  }
  (parser.parse_script)(source)
}

///|
pub fn Interpreter::parse_dynamic_function(
  self : Interpreter,
  params : String,
  body : String,
  is_async~ : Bool = false,
  is_generator~ : Bool = false,
) -> @ast.DynamicFunctionAst raise Error {
  guard self.agent.source_parser is Some(parser) else {
    raise @errors.InternalError(
      message="Dynamic function parsing requires a configured SourceParser on AgentState",
    )
  }
  (parser.parse_dynamic_function)(params, body, is_async, is_generator)
}

///|
fn AgentState::managed_execution_control(
  self : AgentState,
) -> ExecutionControl? {
  match self.execution_control {
    Some(Managed(control)) => Some(control)
    Some(Observer(_)) | None => None
  }
}

///|
pub fn AgentState::has_pending_jobs(self : AgentState) -> Bool {
  self.job_queue.length() > 0
}

///|
pub fn AgentState::notify_promise_rejection(
  self : AgentState,
  promise : Value,
  operation : RejectionOperation,
) -> Unit {
  if self.host_hooks.promise_rejection_tracker is Some(tracker) {
    tracker(promise, operation)
  }
}

///|
pub fn AgentState::ensure_can_compile_strings(
  self : AgentState,
) -> Unit raise Error {
  if self.host_hooks.ensure_can_compile_strings is Some(check) {
    check()
  }
}

///|
/// Return the AgentState shared by this Realm's Interpreter.
pub fn Interpreter::agent(self : Interpreter) -> AgentState {
  self.agent
}

///|
/// Return whether this Realm's Agent has pending jobs in its Job Queue.
pub fn Interpreter::has_pending_jobs(self : Interpreter) -> Bool {
  self.agent.has_pending_jobs()
}

///|
/// Invoke ECMA-262 §19.2.1.1.1 HostEnsureCanCompileStrings before dynamic
/// string compilation (`eval`, `Function`, etc.).
pub fn Interpreter::ensure_can_compile_strings(
  self : Interpreter,
) -> Unit raise Error {
  self.agent.ensure_can_compile_strings()
}

///|
/// Mark a promise as handled and notify §27.2.1.9 HostPromiseRejectionTracker
/// with `Handle` if it was already rejected without a handler.
pub fn Interpreter::mark_promise_handled(
  self : Interpreter,
  promise_data : PromiseData,
) -> Unit {
  if !promise_data.is_handled {
    promise_data.is_handled = true
    if promise_data.state is Rejected(_) {
      self.agent.notify_promise_rejection(Promise(promise_data), Handle)
    }
  }
}

///|
/// Resolve a module specifier via the Realm's module registry or the Agent's
/// ECMA-262 §16.2.1.8 HostLoadImportedModule hook, caching loaded exports.
fn Interpreter::resolve_module_exports(
  self : Interpreter,
  specifier : String,
  loc : @token.Loc,
  referrer~ : String? = None,
) -> Map[String, Value] raise Error {
  match self.module_registry.get(specifier) {
    Some(exports) => exports
    None =>
      match self.agent.host_hooks.load_imported_module {
        Some(load) => {
          let exports = load(referrer, specifier)
          self.module_registry[specifier] = exports
          exports
        }
        None =>
          raise @errors.SyntaxError(
            message="Cannot find module '\{specifier}' at line \{loc.line}, col \{loc.col}",
          )
      }
  }
}
