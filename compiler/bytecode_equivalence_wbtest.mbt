///|
const BYTECODE_CLOSURE_FACTORY_PROGRAM : String =
  #|function makeCounter(start) {
  #|  var count = start;
  #|  return function() {
  #|    count = count + 1;
  #|    return count;
  #|  };
  #|}
  #|var counters = [];
  #|for (var i = 0; i < 1000; i++) {
  #|  counters.push(makeCounter(i));
  #|}
  #|var total = 0;
  #|for (var i = 0; i < 1000; i++) {
  #|  total = total + counters[i]();
  #|}
  #|total;

///|
const BYTECODE_PIPELINE_EXEC_PROGRAM : String =
  #|(function() {
  #|  function makeCounter(start) {
  #|    var count = start;
  #|    return function() {
  #|      count = count + 1;
  #|      return count;
  #|    };
  #|  }
  #|  var counters = [];
  #|  for (var i = 0; i < 1000; i++) {
  #|    counters.push(makeCounter(i));
  #|  }
  #|  var total = 0;
  #|  for (var i = 0; i < 1000; i++) {
  #|    total = total + counters[i]();
  #|  }
  #|  return total;
  #|})();

///|
const EQUIVALENCE_SOURCE_ID = "bytecode-equivalence://fixture"

///|
priv enum QueuePolicy {
  LeavesQueuesPending
}

///|
priv struct QueueObservation {
  policy : QueuePolicy
  microtasks : Int32
  timers : Int32
}

///|
priv struct ExecutionEffects {
  host_output : Array[String]
  queues : QueueObservation
}

///|
priv struct ValueObservation {
  // Value rendering remains a leaf observation until the runtime exposes a
  // richer stable value comparator. It never selects an outcome category.
  rendered : String
}

///|
priv struct CompletionObservation {
  value : ValueObservation
  effects : ExecutionEffects
}

///|
priv struct ExceptionObservation {
  rendered : String
  class_name : String?
  name : String?
  message : String?
  source_identity : String?
}

///|
priv struct ThrowObservation {
  exception : ExceptionObservation
  effects : ExecutionEffects
}

///|
priv enum FrontendStage {
  ParserFrontend
  StaticSemanticsFrontend
}

///|
priv struct FrontendDiagnostic {
  stage : FrontendStage
  name : String
  message : String
  rendered : String
}

///|
priv enum CompilerDefectStage {
  ParserDefect
  StaticSemanticsDefect
  LoweringDefect
  HarnessDefect
}

///|
priv struct CompilerDefect {
  stage : CompilerDefectStage
  message : String
  rendered : String
}

///|
priv enum RuntimeDefectStage {
  TreeRuntimeDefect
  BytecodeRuntimeDefect
}

///|
priv struct RuntimeDefect {
  stage : RuntimeDefectStage
  message : String
  rendered : String
  effects : ExecutionEffects
}

///|
priv enum ExecutionControlPoint {
  DispatchStepObservation
  ActivationObservation
}

///|
priv enum ExecutionControlFailure {
  Interrupted
  StackDepthLimit
  ExecutionLimit
}

///|
priv struct ExecutionControlObservation {
  point : ExecutionControlPoint
  failure : ExecutionControlFailure
  effects : ExecutionEffects
}

///|
priv enum ExecutorOutcome {
  Completed(CompletionObservation)
  Threw(ThrowObservation)
  Unsupported(BytecodeUnsupported)
  FrontendFailed(FrontendDiagnostic)
  CompilerFailed(CompilerDefect)
  RuntimeFailed(RuntimeDefect)
  ControlStopped(ExecutionControlObservation)
}

///|
priv enum EquivalenceResult {
  Equivalent(ExecutorOutcome)
  UnsupportedSelected(BytecodeUnsupported)
  FrontendRejected(FrontendDiagnostic)
  CompilerOrVerifierDefect(CompilerDefect)
  RuntimeEngineDefect(RuntimeDefect)
  ObservableMismatch(ExecutorOutcome, ExecutorOutcome)
}

///|
priv suberror EquivalenceControlSignal {
  EquivalenceControlSignal(ExecutionControlPoint, ExecutionControlFailure)
}

///|
priv suberror EquivalenceSyntheticRuntimeDefect {
  EquivalenceSyntheticRuntimeDefect(String)
}

///|
impl Show for EquivalenceControlSignal with fn output(_self, logger) {
  logger.write_string("equivalence execution control stopped")
}

///|
impl Show for EquivalenceSyntheticRuntimeDefect with fn output(self, logger) {
  match self {
    EquivalenceSyntheticRuntimeDefect(message) => logger.write_string(message)
  }
}

///|
fn pending_effects(
  interp : Interpreter,
  host? : CompilerTestHost,
) -> ExecutionEffects {
  let (host_output, timers) = match host {
    Some(h) => (h.output.copy(), h.pending_timer_count())
    None => ([], 0)
  }
  {
    host_output,
    queues: {
      policy: LeavesQueuesPending,
      microtasks: interp.agent.job_queue.length(),
      timers,
    },
  }
}

///|
fn inherited_string_property(value : Value, key : String) -> String? {
  let mut current = value
  for _ in 0..<16 {
    match current {
      Object(data) =>
        match data.bag.properties.get(key) {
          Some(String_(text)) => return Some(text)
          Some(_) => return None
          None => current = data.prototype
        }
      _ => return None
    }
  }
  None
}

///|
fn exception_observation(
  value : Value,
  source_identity : String?,
) -> ExceptionObservation {
  let class_name = match value {
    Object(data) => Some(data.class_name)
    _ => None
  }
  {
    rendered: value.to_string(),
    class_name,
    name: inherited_string_property(value, "name"),
    message: inherited_string_property(value, "message"),
    source_identity,
  }
}

///|
fn frontend_diagnostic(
  stage : FrontendStage,
  name : String,
  message : String,
) -> FrontendDiagnostic {
  { stage, name, message, rendered: name + ": " + message, }
}

///|
fn compiler_defect(
  stage : CompilerDefectStage,
  error : Error,
) -> CompilerDefect {
  let rendered = error.to_string()
  let message = match @errors.name_message_if_js_error(error) {
    Some((_, message)) => message
    None => rendered
  }
  { stage, message, rendered, }
}

///|
fn runtime_defect(
  stage : RuntimeDefectStage,
  error : Error,
  effects : ExecutionEffects,
) -> RuntimeDefect {
  let rendered = error.to_string()
  let message = match error {
    BytecodeRuntimeDefectSignal(message) => message
    EquivalenceSyntheticRuntimeDefect(message) => message
    _ =>
      match @errors.name_message_if_js_error(error) {
        Some((_, message)) => message
        None => rendered
      }
  }
  { stage, message, rendered, effects, }
}

///|
fn observe_execution(
  interp : Interpreter,
  stage : RuntimeDefectStage,
  run : () -> Value raise Error,
  host? : CompilerTestHost,
) -> ExecutorOutcome {
  let observed = @runtime.observe_source_failure(interp.realm_state, () => {
    @runtime.with_source_identity(
      interp.realm_state,
      Some(EQUIVALENCE_SOURCE_ID),
      run,
    )
  })
  let effects = pending_effects(interp, host?)
  match observed {
    Ok(value) =>
      Completed({ value: { rendered: value.to_string(), }, effects, })
    Err(failure) => {
      let error = failure.cause()
      match error {
        @runtime.JsException(value) =>
          Threw({
            exception: exception_observation(value, failure.source_identity()),
            effects,
          })
        EquivalenceControlSignal(point, failure) =>
          ControlStopped({ point, failure, effects, })
        _ =>
          match @runtime.execution_control_failure_code(error) {
            Some("interrupted") =>
              ControlStopped({
                point: DispatchStepObservation,
                failure: Interrupted,
                effects,
              })
            Some("stack-depth-limit") =>
              ControlStopped({
                point: ActivationObservation,
                failure: StackDepthLimit,
                effects,
              })
            Some("execution-limit") =>
              ControlStopped({
                point: DispatchStepObservation,
                failure: ExecutionLimit,
                effects,
              })
            _ => RuntimeFailed(runtime_defect(stage, error, effects))
          }
      }
    }
  }
}

///|
fn parser_failure(error : Error) -> ExecutorOutcome {
  match error {
    @errors.SyntaxError(message~) =>
      FrontendFailed(
        frontend_diagnostic(ParserFrontend, "SyntaxError", message),
      )
    _ => CompilerFailed(compiler_defect(ParserDefect, error))
  }
}

///|
fn static_semantics_failure(error : Error) -> ExecutorOutcome {
  match error {
    @errors.SyntaxError(message~) =>
      FrontendFailed(
        frontend_diagnostic(StaticSemanticsFrontend, "SyntaxError", message),
      )
    _ => CompilerFailed(compiler_defect(StaticSemanticsDefect, error))
  }
}

///|
fn observe_bytecode_stmts_for_equivalence(
  interp : Interpreter,
  stmts : Array[@ast.Stmt],
  host? : CompilerTestHost,
) -> ExecutorOutcome {
  interp.validate_block_early_errors(
    stmts,
    @static_semantics.has_use_strict(stmts),
  ) catch {
    error => return static_semantics_failure(error)
  }
  let lowered = lower_script_to_bytecode(stmts) catch {
    @errors.SyntaxError(message~) =>
      return FrontendFailed(
        frontend_diagnostic(StaticSemanticsFrontend, "SyntaxError", message),
      )
    error => return CompilerFailed(compiler_defect(LoweringDefect, error))
  }
  match lowered {
    Err(unsupported) => Unsupported(unsupported)
    Ok(bytecode) =>
      observe_execution(
        interp,
        BytecodeRuntimeDefect,
        () => bytecode.run(interp),
        host?,
      )
  }
}

///|
fn observe_bytecode_source_with_interpreter(
  interp : Interpreter,
  src : String,
  host? : CompilerTestHost,
) -> ExecutorOutcome {
  let program = @parser.parse(src, goal=@token.Script) catch {
    error => return parser_failure(error)
  }
  observe_bytecode_stmts_for_equivalence(interp, program.stmts, host?)
}

///|
fn observe_tree_source_with_interpreter(
  interp : Interpreter,
  src : String,
  host? : CompilerTestHost,
) -> ExecutorOutcome {
  let program = @parser.parse(src, goal=@token.Script) catch {
    error => return parser_failure(error)
  }
  interp.validate_block_early_errors(
    program.stmts,
    @static_semantics.has_use_strict(program.stmts),
  ) catch {
    error => return static_semantics_failure(error)
  }
  observe_execution(
    interp,
    TreeRuntimeDefect,
    () => interp.run(program.stmts),
    host?,
  )
}

///|
fn same_string_option(left : String?, right : String?) -> Bool {
  match (left, right) {
    (None, None) => true
    (Some(left), Some(right)) => left == right
    _ => false
  }
}

///|
fn same_queue_policy(left : QueuePolicy, right : QueuePolicy) -> Bool {
  match (left, right) {
    (LeavesQueuesPending, LeavesQueuesPending) => true
  }
}

///|
fn same_effects(left : ExecutionEffects, right : ExecutionEffects) -> Bool {
  left.host_output == right.host_output &&
  same_queue_policy(left.queues.policy, right.queues.policy) &&
  left.queues.microtasks == right.queues.microtasks &&
  left.queues.timers == right.queues.timers
}

///|
fn same_control_point(
  left : ExecutionControlPoint,
  right : ExecutionControlPoint,
) -> Bool {
  match (left, right) {
    (DispatchStepObservation, DispatchStepObservation)
    | (ActivationObservation, ActivationObservation) => true
    _ => false
  }
}

///|
fn same_control_failure(
  left : ExecutionControlFailure,
  right : ExecutionControlFailure,
) -> Bool {
  match (left, right) {
    (Interrupted, Interrupted)
    | (StackDepthLimit, StackDepthLimit)
    | (ExecutionLimit, ExecutionLimit) => true
    _ => false
  }
}

///|
fn CompilerDefect::equivalence_display(self : CompilerDefect) -> String {
  // The verifier itself is deferred to issue #635, so current defects name
  // the concrete frontend/lowering/harness stage that produced them.
  match self.stage {
    ParserDefect | StaticSemanticsDefect | LoweringDefect | HarnessDefect =>
      self.rendered
  }
}

///|
fn same_executor_outcome(
  expected : ExecutorOutcome,
  actual : ExecutorOutcome,
) -> Bool {
  match (expected, actual) {
    (Completed(expected), Completed(actual)) =>
      expected.value.rendered == actual.value.rendered &&
      same_effects(expected.effects, actual.effects)
    (Threw(expected), Threw(actual)) =>
      expected.exception.rendered == actual.exception.rendered &&
      same_string_option(
        expected.exception.class_name,
        actual.exception.class_name,
      ) &&
      same_string_option(expected.exception.name, actual.exception.name) &&
      same_string_option(expected.exception.message, actual.exception.message) &&
      same_string_option(
        expected.exception.source_identity,
        actual.exception.source_identity,
      ) &&
      same_effects(expected.effects, actual.effects)
    (ControlStopped(expected), ControlStopped(actual)) =>
      same_control_point(expected.point, actual.point) &&
      same_control_failure(expected.failure, actual.failure) &&
      same_effects(expected.effects, actual.effects)
    _ => false
  }
}

///|
fn reduce_equivalence(
  expected : ExecutorOutcome?,
  actual : ExecutorOutcome,
) -> EquivalenceResult {
  match actual {
    Unsupported(unsupported) => UnsupportedSelected(unsupported)
    FrontendFailed(diagnostic) => FrontendRejected(diagnostic)
    CompilerFailed(defect) => CompilerOrVerifierDefect(defect)
    RuntimeFailed(defect) => RuntimeEngineDefect(defect)
    _ =>
      match expected {
        Some(expected) if same_executor_outcome(expected, actual) =>
          Equivalent(actual)
        Some(expected) => ObservableMismatch(expected, actual)
        None =>
          CompilerOrVerifierDefect({
            stage: HarnessDefect,
            message: "missing expected executor outcome",
            rendered: "missing expected executor outcome",
          })
      }
  }
}

///|
fn structured_bytecode_compare(src : String) -> EquivalenceResult {
  let (bc_interp, bc_host) = new_compiler_test_interpreter()
  let actual = observe_bytecode_source_with_interpreter(
    bc_interp,
    src,
    host=bc_host,
  )
  match actual {
    Completed(_) | Threw(_) | ControlStopped(_) => {
      let (tree_interp, tree_host) = new_compiler_test_interpreter()
      let expected = observe_tree_source_with_interpreter(
        tree_interp,
        src,
        host=tree_host,
      )
      reduce_equivalence(Some(expected), actual)
    }
    _ => reduce_equivalence(None, actual)
  }
}

///|
fn synthetic_completed_outcome_for_wb(
  rendered : String,
  host_output : Array[String],
) -> ExecutorOutcome {
  Completed({
    value: { rendered, },
    effects: {
      host_output: host_output.copy(),
      queues: { policy: LeavesQueuesPending, microtasks: 0, timers: 0, },
    },
  })
}

///|
fn synthetic_runtime_defect_outcome_for_wb() -> ExecutorOutcome {
  let interp = @interpreter.new_interpreter()
  observe_execution(interp, BytecodeRuntimeDefect, () => {
    raise EquivalenceSyntheticRuntimeDefect("synthetic runtime invariant")
  })
}

///|
fn synthetic_control_outcome_for_wb(
  point : ExecutionControlPoint,
  failure : ExecutionControlFailure,
) -> ExecutorOutcome {
  ControlStopped({
    point,
    failure,
    effects: {
      host_output: [],
      queues: { policy: LeavesQueuesPending, microtasks: 0, timers: 0, },
    },
  })
}

///|
fn install_step_limit_observer(interp : Interpreter) -> Unit {
  let observer : Value = Object({
    bag: PropertyBag::PropertyBag(),
    prototype: Null,
    callable: Some(
      NonConstructableCallable("[[equivalence-step-limit]]", fn(_args) raise {
        raise EquivalenceControlSignal(DispatchStepObservation, ExecutionLimit)
      }),
    ),
    class_name: "Function",
    extensible: true,
    arraybuffer_state: None,
  })
  match observer {
    @runtime.Value::Object(
      { callable: Some(@runtime.Callable::NonConstructableCallable(_, f)), .. },
    ) => interp.set_execution_control_observer(Some(f))
    _ => ()
  }
}

///|
fn structured_step_limit_comparison_for_wb(src : String) -> EquivalenceResult {
  let (bytecode_interp, bytecode_host) = new_compiler_test_interpreter()
  install_step_limit_observer(bytecode_interp)
  let actual = observe_bytecode_source_with_interpreter(
    bytecode_interp,
    src,
    host=bytecode_host,
  )
  let (tree_interp, tree_host) = new_compiler_test_interpreter()
  install_step_limit_observer(tree_interp)
  let expected = observe_tree_source_with_interpreter(
    tree_interp,
    src,
    host=tree_host,
  )
  reduce_equivalence(Some(expected), actual)
}

///|
fn execution_policy_for_equivalence_wb(
  step_budget : Int64,
  interrupted : Bool,
) -> @runtime.ExecutionPolicy raise Error {
  let interruption = @runtime.InterruptionHandle()
  if interrupted {
    interruption.request()
  }
  match @runtime.ExecutionPolicy::new(step_budget, 100000L, interruption) {
    Ok(policy) => policy
    Err(error) => fail(error.message())
  }
}

///|
fn structured_execution_policy_comparison_for_wb(
  src : String,
  step_budget : Int64,
  interrupted~ : Bool = false,
) -> EquivalenceResult raise Error {
  let (bytecode_interp, bytecode_host) = new_compiler_test_interpreter()
  let actual = bytecode_interp.with_execution_policy(
    execution_policy_for_equivalence_wb(step_budget, interrupted),
    () => {
      observe_bytecode_source_with_interpreter(
        bytecode_interp,
        src,
        host=bytecode_host,
      )
    },
  )
  let (tree_interp, tree_host) = new_compiler_test_interpreter()
  let expected = tree_interp.with_execution_policy(
    execution_policy_for_equivalence_wb(step_budget, interrupted),
    () => observe_tree_source_with_interpreter(tree_interp, src, host=tree_host),
  )
  reduce_equivalence(Some(expected), actual)
}

///|
fn BytecodeUnsupported::equivalence_display(
  self : BytecodeUnsupported,
) -> String {
  "bytecode prototype unsupported: " +
  self.reason.display_text() +
  " at line " +
  self.loc.line.to_string() +
  ", col " +
  self.loc.col.to_string()
}

///|
fn display_executor_outcome(
  outcome : ExecutorOutcome,
  include_output : Bool,
) -> String {
  let (base, effects) = match outcome {
    Completed(observation) =>
      ("value:" + observation.value.rendered, Some(observation.effects))
    Threw(observation) =>
      ("throw:" + observation.exception.rendered, Some(observation.effects))
    Unsupported(unsupported) =>
      ("error:" + unsupported.equivalence_display(), None)
    FrontendFailed(diagnostic) => {
      let prefix = match diagnostic.stage {
        ParserFrontend => "error:"
        StaticSemanticsFrontend => "throw:"
      }
      (prefix + diagnostic.rendered, None)
    }
    CompilerFailed(defect) => ("error:" + defect.equivalence_display(), None)
    RuntimeFailed(defect) => ("error:" + defect.rendered, Some(defect.effects))
    ControlStopped(observation) =>
      ("error:execution control stopped", Some(observation.effects))
  }
  if include_output {
    match effects {
      Some(effects) => base + "; output:" + effects.host_output.join("|")
      None => base + "; output:"
    }
  } else {
    base
  }
}

///|
fn display_equivalence_result(
  result : EquivalenceResult,
  include_output : Bool,
) -> String {
  match result {
    Equivalent(outcome) => display_executor_outcome(outcome, include_output)
    UnsupportedSelected(unsupported) =>
      display_executor_outcome(Unsupported(unsupported), include_output)
    FrontendRejected(diagnostic) =>
      display_executor_outcome(FrontendFailed(diagnostic), include_output)
    CompilerOrVerifierDefect(defect) =>
      display_executor_outcome(CompilerFailed(defect), include_output)
    RuntimeEngineDefect(defect) =>
      display_executor_outcome(RuntimeFailed(defect), include_output)
    ObservableMismatch(expected, actual) =>
      "expected " +
      display_executor_outcome(expected, true) +
      "; got " +
      display_executor_outcome(actual, true)
  }
}

///|
fn bytecode_outcome(src : String) -> String {
  let (interp, host) = new_compiler_test_interpreter()
  display_executor_outcome(
    observe_bytecode_source_with_interpreter(interp, src, host~),
    false,
  )
}

///|
fn bytecode_compare(src : String) -> String {
  display_equivalence_result(structured_bytecode_compare(src), false)
}

///|
fn bytecode_compare_with_output(src : String) -> String {
  display_equivalence_result(structured_bytecode_compare(src), true)
}

///|
test "equivalence harness: compare mode (supported-construct pattern)" {
  inspect(bytecode_compare("1 + 2"), content="value:3")
  inspect(bytecode_compare("var x = 10; x;"), content="value:10")
  inspect(
    bytecode_compare("function f() { return 42; } f();"),
    content="value:42",
  )
}

///|
/// Pins bytecode-vs-tree-walker agreement on `var` hoisting across every branch
/// of plan_bytecode_locals (issue #325). Each body reads a `var` *before* its
/// declaration, so the value is `undefined` only if the env/local hoist defined
/// the binding first; a broken hoist would throw a ReferenceError and diverge
/// from the tree-walker oracle. Lands before the Stage-7 precompute so the IR
/// change is guarded: the precomputed env-hoist set must reproduce these.
test "bytecode equivalence: var hoisting across local-plan branches (#325)" {
  // (a) plain var -> local slot (fast path: not captured, no arguments).
  let src_local =
    #|function f() { var before = x; var x = 5; return (before === undefined) ? ("local:" + x) : "BUG"; }
    #|f();
  inspect(bytecode_compare(src_local), content="value:local:5")
  // (b) var captured by a nested closure AND read in the current function
  //     -> env slot (captured && current_refs).
  let src_captured =
    #|function f() { var before = v; function g() { return v; } var v = 10; return (before === undefined) ? ("cap:" + g()) : "BUG"; }
    #|f();
  inspect(bytecode_compare(src_captured), content="value:cap:10")
  // (c) body references `arguments` -> refs_arguments forces vars onto env slots.
  let src_arguments =
    #|function f() { var before = w; var w = arguments[0]; return (before === undefined) ? ("arg:" + w) : "BUG"; }
    #|f(7);
  inspect(bytecode_compare(src_arguments), content="value:arg:7")
  // (d) direct eval present -> use_local_slots disabled -> local_names empty ->
  //     all vars env-hoisted (same boundary as (e) but via the eval guard).
  let src_eval =
    #|function f() { var before = x; var x = 5; var r = (before === undefined) ? ("eval:" + x) : "BUG"; eval(""); return r; }
    #|f();
  inspect(bytecode_compare(src_eval), content="value:eval:5")
  // (e) rest param -> use_local_slots disabled -> local_names empty ->
  //     EVERY var-declared name is hoisted to the env (the boundary case the
  //     precompute's filter must keep in full).
  let src_rest =
    #|function f(a, ...rest) { var before = x; var x = rest[0]; return (before === undefined) ? ("rest:" + x) : "BUG"; }
    #|f(0, 9);
  inspect(bytecode_compare(src_rest), content="value:rest:9")
  // Duplicate var names must not change the result (precompute keeps order and
  // duplicates rather than deduping).
  let src_dup =
    #|function f() { var x; var x = 3; return x; }
    #|f();
  inspect(bytecode_compare(src_dup), content="value:3")
}

///|
/// Environment-slot parity must retain one shared runtime cell across child
/// closures, captured parameters, direct eval, TDZ checks, const rejection,
/// and update-expression result ordering.
test "bytecode equivalence: runtime slot identity and lifecycle" {
  let shared_cell =
    #|function make() {
    #|  var x = 1;
    #|  function read() { return x; }
    #|  function write() { x = x + 1; return x; }
    #|  return read() + ":" + write() + ":" + read();
    #|}
    #|make();
  inspect(bytecode_compare(shared_cell), content="value:1:2:2")

  let captured_parameter =
    #|function f(value) { function read() { return value; } value = 8; return read(); }
    #|f(3);
  inspect(bytecode_compare(captured_parameter), content="value:8")

  let eval_reads_capture =
    #|function f() { var x = 1; function read() { return x; } eval("x = 5"); return read(); }
    #|f();
  inspect(bytecode_compare(eval_reads_capture), content="value:5")

  let capture_reads_eval =
    #|function f() { var x = 1; function write() { x = 7; } write(); return eval("x"); }
    #|f();
  inspect(bytecode_compare(capture_reads_eval), content="value:7")

  inspect(
    bytecode_compare("function f() { return x; let x = 1; } f();"),
    content="throw:ReferenceError: Cannot access 'x' before initialization",
  )
  inspect(
    bytecode_compare("function f() { const x = 1; x = 2; } f();"),
    content="throw:TypeError: Assignment to constant variable 'x'",
  )

  let update_results =
    #|function f() {
    #|  var x = 1;
    #|  function hold() { return x; }
    #|  var post = x++;
    #|  var pre = ++x;
    #|  return post + ":" + pre + ":" + x + ":" + hold();
    #|}
    #|f();
  inspect(bytecode_compare(update_results), content="value:1:3:3:3")
}

///|
test "bytecode constants locals and binary ops" {
  let src =
    #|var x = 1;
    #|x = x + 2;
    #|x;
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode comma expression returns right value" {
  let src =
    #|(0, "right");
  inspect(bytecode_compare(src), content="value:right")
}

///|
test "bytecode comma expression runs left side effects before right" {
  let src =
    #|var x = 0;
    #|(x = 1, x = x + 1);
    #|x;
  inspect(bytecode_compare(src), content="value:2")
}

///|
test "bytecode comma effect context still evaluates throwing left operands" {
  inspect(
    bytecode_compare("missing, 1;"),
    content="throw:ReferenceError: missing is not defined",
  )
}

///|
test "bytecode comma in assignment expression statement returns right value" {
  let src =
    #|var x = 0;
    #|x = (1, 2);
  inspect(bytecode_compare(src), content="value:2")
}

///|
test "bytecode nested grouped comma expressions preserve evaluation order" {
  let src =
    #|var order = "";
    #|var result = ((order = order + "a", order = order + "b"), (order = order + "c", order = order + "d"));
    #|order + ":" + result;
  inspect(bytecode_compare(src), content="value:abcd:abcd")
}

///|
test "bytecode template literal interpolates values" {
  let src =
    #|var x = 2;
    #|var y = true;
    #|`a${x + 1}b${y}c`;
  inspect(bytecode_compare(src), content="value:a3btruec")
}

///|
test "bytecode template literal converts substitutions before later expressions" {
  let src =
    #|var log = "";
    #|var f = function() {};
    #|f.toString = function() { log = log + "s"; return "F"; };
    #|var result = `${f}${(log = log + "e", "E")}`;
    #|result + ":" + log;
  inspect(bytecode_compare(src), content="value:FE:se")
}

///|
test "bytecode template literal captures outer bindings" {
  let src =
    #|function outer() {
    #|  var x = "cap";
    #|  return function() { return `:${x}:`; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value::cap:")
}

///|
test "bytecode tagged template passes template object and substitutions" {
  let src =
    #|function tag(strings, a, b) {
    #|  return strings[0] + "," + strings[1] + "," + strings[2] + ":" + strings.raw[0] + ":" + a + ":" + b;
    #|}
    #|tag`a${1 + 1}b${"x"}c`;
  inspect(bytecode_compare(src), content="value:a,b,c:a:2:x")
}

///|
test "bytecode tagged template evaluates tag before substitutions" {
  let src =
    #|var log = "";
    #|function getTag() {
    #|  log = log + "t";
    #|  return function(strings, value) { return log + ":" + value; };
    #|}
    #|getTag()`a${(log = log + "e", "v")}b`;
  inspect(bytecode_compare(src), content="value:te:v")
}

///|
test "bytecode tagged template captures tag and substitution bindings" {
  let src =
    #|function outer() {
    #|  var x = 3;
    #|  function tag(strings, value) { return value; }
    #|  return function() { return tag`${x}`; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode tagged template reuses objects per call site" {
  let src =
    #|var first;
    #|function tag(strings) {
    #|  if (first === undefined) { first = strings; return "first"; }
    #|  strings[0] = "x";
    #|  return (strings === first) + ":" + strings[0] + ":" + Object.isExtensible(strings);
    #|}
    #|function run(value) { return tag`a${value}b`; }
    #|run(1) + "," + run(2);
  inspect(bytecode_compare(src), content="value:first,true:a:false")
}

///|
test "bytecode member tagged template preserves receiver" {
  let src =
    #|var obj = { x: "ok", tag: function(strings) { return this.x + ":" + strings[0]; } };
    #|obj.tag`hello`;
  inspect(bytecode_compare(src), content="value:ok:hello")
}

///|
test "bytecode computed tagged template preserves receiver and evaluation order" {
  let src =
    #|var log = "";
    #|var obj = { x: 2 };
    #|obj.tag = function(strings, value) { return this.x + ":" + log + ":" + strings[0] + strings[1] + ":" + value; };
    #|function getObj() { log = log + "o"; return obj; }
    #|function key() { log = log + "k"; return "tag"; }
    #|getObj()[key()]`a${(log = log + "e", "v")}b`;
  inspect(bytecode_compare(src), content="value:2:oke:ab:v")
}

///|
test "bytecode member tagged template captures receiver bindings" {
  let src =
    #|function outer() {
    #|  var obj = { x: 4, tag: function(strings, value) { return this.x + ":" + value; } };
    #|  return function() { return obj.tag`${1}`; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:4:1")
}

///|
test "bytecode rejects optional tagged templates at parse time" {
  inspect(
    bytecode_outcome("var obj = {}; obj?.tag`a${1}b`;"),
    content="error:SyntaxError: Bad_optional_template",
  )
  inspect(
    bytecode_outcome("var obj = {}; obj?.[key]`c`;"),
    content="error:SyntaxError: Bad_optional_template",
  )
}

///|
test "bytecode regex literal uses runtime regexp semantics" {
  let src =
    #|var r = /a+/;
    #|r.test("caaat") + "," + r.test("bbb");
  inspect(bytecode_compare(src), content="value:true,false")
}

///|
test "bytecode regex literal honors flags" {
  let src =
    #|var r = /a/i;
    #|r.test("A");
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode regex literal creates a fresh object each evaluation" {
  let src =
    #|function make() { return /x/g; }
    #|make() === make();
  inspect(bytecode_compare(src), content="value:false")
}

///|
test "bytecode logical and skips rhs and returns original falsy operand" {
  let src =
    #|var rhs = 0;
    #|var result = 0 && (rhs = 1);
    #|result + "," + rhs;
  inspect(bytecode_compare(src), content="value:0,0")
}

///|
test "bytecode logical and evaluates rhs and returns rhs when lhs is truthy" {
  let src =
    #|var rhs = 0;
    #|var result = 2 && (rhs = 5);
    #|result + "," + rhs;
  inspect(bytecode_compare(src), content="value:5,5")
}

///|
test "bytecode logical or skips rhs and returns original truthy operand" {
  let src =
    #|var rhs = 0;
    #|var result = "left" || (rhs = 1);
    #|result + "," + rhs;
  inspect(bytecode_compare(src), content="value:left,0")
}

///|
test "bytecode logical or evaluates rhs and returns rhs when lhs is falsy" {
  let src =
    #|var rhs = 0;
    #|var result = false || (rhs = 7);
    #|result + "," + rhs;
  inspect(bytecode_compare(src), content="value:7,7")
}

///|
test "bytecode nullish coalescing only skips non-nullish lhs values" {
  let src =
    #|var side = 0;
    #|var a = 0 ?? (side = side + 1);
    #|var b = false ?? (side = side + 10);
    #|var c = "" ?? (side = side + 100);
    #|var d = null ?? (side = side + 1000);
    #|var e = undefined ?? (side = side + 10000);
    #|a + "," + b + "," + c + "," + d + "," + e + "," + side;
  inspect(bytecode_compare(src), content="value:0,false,,1000,11000,11000")
}

///|
test "bytecode ternary uses truthiness and returns selected branch" {
  let src =
    #|var a = 0 ? "bad" : "zero";
    #|var b = "x" ? "string" : "bad";
    #|a + "," + b;
  inspect(bytecode_compare(src), content="value:zero,string")
}

///|
test "bytecode ternary skips unselected branch side effects" {
  let src =
    #|var hits = 0;
    #|var a = true ? (hits = hits + 1) : (hits = hits + 100);
    #|var b = false ? (hits = hits + 1000) : (hits = hits + 10);
    #|a + "," + b + "," + hits;
  inspect(bytecode_compare(src), content="value:1,11,11")
}

///|
test "bytecode ternary expression statement updates completion" {
  let src =
    #|false ? "then" : "else";
  inspect(bytecode_compare(src), content="value:else")
}

///|
test "bytecode ternary eval reference keeps function environment backed" {
  let src =
    #|function f() {
    #|  var x = 1;
    #|  true ? eval("x = 2") : 0;
    #|  return x;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:2")
}

///|
test "bytecode ternary arguments reference keeps mapped arguments" {
  let src =
    #|function f(a) {
    #|  (true ? arguments : 0)[0] = 3;
    #|  return a;
    #|}
    #|f(1);
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode ternary nested function reference captures outer local" {
  let src =
    #|function outer() {
    #|  var x = 1;
    #|  return (function() { return true ? x : 0; })();
    #|}
    #|outer();
  inspect(bytecode_compare(src), content="value:1")
}

///|
test "bytecode ternary branch function captures outer local" {
  let src =
    #|function outer(flag) {
    #|  var x = 1;
    #|  var f = flag ? function() { return x; } : function() { return 0; };
    #|  return f();
    #|}
    #|outer(true);
  inspect(bytecode_compare(src), content="value:1")
}

///|
test "bytecode unary numeric logical and bitwise operators" {
  let src =
    #|var x = "2";
    #|(-x) + "," + (+true) + "," + (!0) + "," + (~1);
  inspect(bytecode_compare(src), content="value:-2,1,true,-2")
}

///|
test "bytecode void evaluates operand effects and yields undefined" {
  let src =
    #|var x = 0;
    #|var r = void (x = 42);
    #|(r === undefined) + "," + x;
  inspect(bytecode_compare(src), content="value:true,42")
}

///|
test "bytecode unary captured vars use environment fallback" {
  let src =
    #|function outer() {
    #|  var x = 2;
    #|  return function() { return -x; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:-2")
}

///|
test "bytecode delete member property removes own object property" {
  let src =
    #|var o = { x: 1, y: 2 };
    #|var r = delete o.x;
    #|r + "," + ("x" in o) + "," + o.x + "," + o.y;
  inspect(bytecode_compare(src), content="value:true,false,undefined,2")
}

///|
test "bytecode delete computed array element creates a hole" {
  let src =
    #|var xs = [1, 2, 3];
    #|var r = delete xs[1];
    #|xs.length + ":" + r + "," + (1 in xs) + "," + xs[1];
  inspect(bytecode_compare(src), content="value:3:true,false,undefined")
}

///|
test "bytecode delete computed property preserves object key order" {
  let src =
    #|var log = "";
    #|var o = { x: 1 };
    #|function obj() { log = log + "o"; return o; }
    #|function key() { log = log + "k"; return "x"; }
    #|var r = delete obj()[key()];
    #|r + ":" + log + ":" + ("x" in o);
  inspect(bytecode_compare(src), content="value:true:ok:false")
}

///|
test "bytecode delete property handles primitive and null receivers like interpreter" {
  inspect(bytecode_compare("var n = 1; delete n.x;"), content="value:true")
  inspect(
    bytecode_compare("var target = null; delete target.x;"),
    content="throw:TypeError: Cannot convert undefined or null to object",
  )
}

///|
test "bytecode delete identifiers uses shared runtime semantics" {
  let src =
    #|function f(param) { var local = 1; return (delete arguments) + "," + (delete param) + "," + (delete local); }
    #|globalThis.dynamic = 1;
    #|var dynamic_delete = delete dynamic;
    #|var missing_delete = delete missing;
    #|missing_delete + "," + f(1) + "," + dynamic_delete + "," + ("dynamic" in globalThis);
  inspect(
    bytecode_compare(src),
    content="value:true,false,false,false,true,false",
  )
}

///|
test "bytecode delete var binding matches interpreter global descriptor behavior" {
  let src =
    #|var x = 1;
    #|var r = delete x;
    #|r + "," + x;
  inspect(bytecode_compare(src), content="value:false,1")
}

///|
test "bytecode delete identifiers preserves strict mode SyntaxError" {
  let src =
    #|"use strict";
    #|delete x;
  inspect(
    bytecode_compare(src),
    content="throw:SyntaxError: Delete of an unqualified identifier in strict mode.",
  )
}

///|
test "bytecode typeof handles missing and resolved identifiers" {
  let src =
    #|var x = 1;
    #|var f = function() {};
    #|typeof missing + "," + typeof x + "," + typeof f;
  inspect(bytecode_compare(src), content="value:undefined,number,function")
}

///|
test "bytecode typeof reads function local slots" {
  let src =
    #|function f(a) {
    #|  var b = "x";
    #|  return typeof a + "," + typeof b;
    #|}
    #|f(1);
  inspect(bytecode_compare(src), content="value:number,string")
}

///|
test "bytecode typeof evaluates non-identifier operands" {
  let src =
    #|var x = 1;
    #|typeof (x + 1);
  inspect(bytecode_compare(src), content="value:number")
}

///|
test "bytecode typeof keeps lexical TDZ errors" {
  let src =
    #|typeof x;
    #|let x = 1;
  inspect(
    bytecode_compare(src),
    content="throw:ReferenceError: Cannot access 'x' before initialization",
  )
}

///|
test "bytecode typeof captures outer bindings" {
  let src =
    #|function outer() {
    #|  var x = 1;
    #|  return function() { return typeof x; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:number")
}

///|
test "bytecode jumps and branch completion" {
  let src =
    #|var x = 0;
    #|if (1 < 2) {
    #|  x = 3;
    #|} else {
    #|  x = 4;
    #|}
    #|x;
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode do while runs body before checking condition" {
  let src =
    #|var x = 0;
    #|do {
    #|  x = x + 1;
    #|} while (false);
    #|x;
  inspect(bytecode_compare(src), content="value:1")
}

///|
test "bytecode do while preserves condition order and repeats" {
  let src =
    #|var x = 0;
    #|var log = "";
    #|do {
    #|  log = log + "b";
    #|  x = x + 1;
    #|} while ((log = log + "c", x < 3));
    #|log + ":" + x;
  inspect(bytecode_compare(src), content="value:bcbcbc:3")
}

///|
test "bytecode do while statement completion comes from body" {
  let src =
    #|do {
    #|  "body";
    #|} while (false);
  inspect(bytecode_compare(src), content="value:body")
}

///|
test "bytecode do while captures outer bindings" {
  let src =
    #|function outer() {
    #|  var x = 0;
    #|  return function() {
    #|    do {
    #|      x = x + 1;
    #|    } while (false);
    #|    return x;
    #|  };
    #|}
    #|var f = outer();
    #|f() + "," + f();
  inspect(bytecode_compare(src), content="value:1,2")
}

///|
test "bytecode switch dispatch skips later case tests and falls through" {
  let src =
    #|var log = "";
    #|switch ((log = log + "d", 2)) {
    #|  case (log = log + "a", 1):
    #|    log = log + "A";
    #|    break;
    #|  case (log = log + "b", 2):
    #|    log = log + "B";
    #|  case (log = log + "c", 3):
    #|    log = log + "C";
    #|    break;
    #|  default:
    #|    log = log + "D";
    #|}
    #|log;
  inspect(bytecode_compare(src), content="value:dabBC")
}

///|
test "bytecode switch default evaluates tests then falls through from default" {
  let src =
    #|var log = "";
    #|switch (9) {
    #|  case (log = log + "a", 1):
    #|    log = log + "A";
    #|  default:
    #|    log = log + "D";
    #|  case (log = log + "b", 2):
    #|    log = log + "B";
    #|}
    #|log;
  inspect(bytecode_compare(src), content="value:abDB")
}

///|
test "bytecode switch completion and empty no-match result" {
  inspect(
    bytecode_compare("switch (1) { case 1: 'before'; break; 'after'; }"),
    content="value:before",
  )
  inspect(
    bytecode_compare("switch (3) { case 1: 'one'; }"),
    content="value:undefined",
  )
}

///|
test "bytecode switch break and continue target the right enclosing statement" {
  let src =
    #|var log = "";
    #|for (var i = 0; i < 3; i = i + 1) {
    #|  switch (i) {
    #|    case 0:
    #|      log = log + "a";
    #|      break;
    #|    case 1:
    #|      log = log + "b";
    #|      continue;
    #|    default:
    #|      log = log + "c";
    #|  }
    #|  log = log + "x";
    #|}
    #|log + ":" + i;
  inspect(bytecode_compare(src), content="value:axbcx:3")
}

///|
test "bytecode switch var declarations can be captured" {
  let src =
    #|function outer(flag) {
    #|  switch (flag) {
    #|    case true:
    #|      var x = 4;
    #|      break;
    #|  }
    #|  return function() { return x; };
    #|}
    #|outer(true)() + "," + outer(false)();
  inspect(bytecode_compare(src), content="value:4,undefined")
}

///|
test "bytecode break exits while loops" {
  let src =
    #|var i = 0;
    #|while (true) {
    #|  i = i + 1;
    #|  if (i === 3) {
    #|    break;
    #|  }
    #|}
    #|i;
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode break preserves prior loop completion" {
  let src =
    #|while (true) {
    #|  "body";
    #|  break;
    #|  "after";
    #|}
  inspect(bytecode_compare(src), content="value:body")
  let nested =
    #|while (true) {
    #|  "body";
    #|  if (true) break;
    #|}
  inspect(bytecode_compare(nested), content="value:body")
}

///|
test "bytecode continue preserves prior loop completion" {
  let src =
    #|var i = 0;
    #|while (i < 1) {
    #|  i = i + 1;
    #|  "body";
    #|  if (true) continue;
    #|  "after";
    #|}
  inspect(bytecode_compare(src), content="value:body")
}

///|
test "bytecode continue in for loops runs the update expression" {
  let src =
    #|var log = "";
    #|for (var i = 0; i < 3; i = i + 1) {
    #|  log = log + "b" + i;
    #|  continue;
    #|  log = log + "x";
    #|}
    #|log + ":" + i;
  inspect(bytecode_compare(src), content="value:b0b1b2:3")
}

///|
test "bytecode continue in do while loops still evaluates the condition" {
  let src =
    #|var i = 0;
    #|var log = "";
    #|do {
    #|  i = i + 1;
    #|  log = log + "b";
    #|  if (i < 2) {
    #|    continue;
    #|  }
    #|  log = log + "x";
    #|} while ((log = log + "c", i < 3));
    #|log + ":" + i;
  inspect(bytecode_compare(src), content="value:bcbxcbxc:3")
}

///|
test "bytecode labeled statements run unlabeled inner statements" {
  inspect(bytecode_compare("label: { 'inside'; }"), content="value:inside")
  let loop_src =
    #|label: while (true) {
    #|  "body";
    #|  break;
    #|  "after";
    #|}
  inspect(bytecode_compare(loop_src), content="value:body")
}

///|
test "bytecode labeled statements can capture outer bindings" {
  let src =
    #|function outer() {
    #|  var x = 5;
    #|  label: {
    #|    return function() { return x; };
    #|  }
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode labeled break exits labeled blocks" {
  let src =
    #|label: {
    #|  "before";
    #|  break label;
    #|  "after";
    #|}
  inspect(bytecode_compare(src), content="value:before")
}

///|
test "bytecode labeled break exits outer loops" {
  let src =
    #|var log = "";
    #|outer: while (true) {
    #|  log = log + "o";
    #|  while (true) {
    #|    log = log + "i";
    #|    break outer;
    #|  }
    #|  log = log + "x";
    #|}
    #|log;
  inspect(bytecode_compare(src), content="value:oi")
}

///|
test "bytecode labeled continue targets outer loops" {
  let src =
    #|var log = "";
    #|outer: for (var i = 0; i < 3; i = i + 1) {
    #|  log = log + "b" + i;
    #|  for (var j = 0; j < 2; j = j + 1) {
    #|    continue outer;
    #|  }
    #|  log = log + "x";
    #|}
    #|log + ":" + i;
  inspect(bytecode_compare(src), content="value:b0b1b2:3")
}

///|
test "bytecode labeled continue unwinds nested for-in iterators" {
  let src =
    #|var log = "";
    #|var k = "";
    #|var j = "";
    #|outer: for (k in { a: 1, b: 2 }) {
    #|  log = log + "o" + k;
    #|  for (j in { x: 1 }) {
    #|    log = log + "i" + j;
    #|    continue outer;
    #|  }
    #|  log = log + "x";
    #|}
    #|log + ":" + k + ":" + j;
  inspect(bytecode_compare(src), content="value:oaixobix:b:x")
}

///|
test "bytecode labeled break unwinds nested for-in iterators" {
  let src =
    #|var log = "";
    #|var k = "";
    #|var j = "";
    #|outer: for (k in { a: 1, b: 2 }) {
    #|  block: {
    #|    for (j in { x: 1 }) {
    #|      log = log + "i" + j;
    #|      break block;
    #|    }
    #|  }
    #|  log = log + "o" + k;
    #|  continue outer;
    #|}
    #|log + ":" + k + ":" + j;
  inspect(bytecode_compare(src), content="value:ixoaixob:b:x")
}

///|
test "bytecode calls and return" {
  let src =
    #|function add(a, b) {
    #|  return a + b;
    #|}
    #|add(2, 3);
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode hoists nested function declarations" {
  let src =
    #|(function() {
    #|  return f();
    #|  function f() { return 7; }
    #|})();
  inspect(bytecode_compare(src), content="value:7")
}

///|
test "bytecode function declaration identity is stable after hoist" {
  let src =
    #|(function() {
    #|  var a = f;
    #|  function f() { return 1; }
    #|  var b = f;
    #|  return a === b;
    #|})();
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode hoists captured var bindings to undefined" {
  let src =
    #|(function() {
    #|  var f = function() { return x; };
    #|  return f();
    #|  var x = 1;
    #|})();
  inspect(bytecode_compare(src), content="value:undefined")
}

///|
test "bytecode mirrors top-level var initialization to global object" {
  let src =
    #|var x = 1;
    #|globalThis.x;
  inspect(bytecode_compare(src), content="value:1")
}

///|
test "bytecode statement completion matches interpreter for declarations and skipped branches" {
  inspect(bytecode_compare("1; var x = 2;"), content="value:undefined")
  inspect(bytecode_compare("1; if (false) { 2; }"), content="value:undefined")
  inspect(
    bytecode_compare("1; while (false) { 2; }"),
    content="value:undefined",
  )
}

///|
test "bytecode sets function names for anonymous assignment targets" {
  let src =
    #|var f = function() {};
    #|f.name;
  inspect(bytecode_compare(src), content="value:f")
}

///|
test "bytecode reuses runtime name assignment semantics" {
  let src =
    #|x = 1;
    #|globalThis.x;
  inspect(bytecode_compare(src), content="value:1")
}

///|
test "bytecode member update preserves prefix and postfix results" {
  let src =
    #|var o = { x: 41 };
    #|var post = o.x++;
    #|var pre = ++o.x;
    #|post + "," + pre + "," + o.x;
  inspect(bytecode_compare(src), content="value:41,43,43")
}

///|
test "bytecode computed update canonicalizes key once" {
  let src =
    #|var log = "";
    #|var o = { x: 1 };
    #|var key = { toString: function() { log = log + "k"; return "x"; } };
    #|var post = o[key]++;
    #|post + ":" + o.x + ":" + log;
  inspect(bytecode_compare(src), content="value:1:2:k")
}

///|
test "bytecode Symbol-keyed computed mutations retain legacy property semantics" {
  let src =
    #|var key = Symbol("x");
    #|var receiver = {};
    #|receiver[key] = 2;
    #|var post = receiver[key]++;
    #|receiver[key] += 3;
    #|post + ":" + receiver[key];
  inspect(bytecode_compare(src), content="value:2:6")
}

///|
test "bytecode member update null receiver throws like interpreter" {
  let src =
    #|var target = null;
    #|target.x++;
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Cannot read properties of null (reading 'x')",
  )
}

///|
test "bytecode computed update captures outer key binding" {
  let src =
    #|function outer() {
    #|  var key = "x";
    #|  return function(o) { return ++o[key]; };
    #|}
    #|outer()({ x: 2 });
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode identifier compound assignment reuses binary semantics" {
  let src =
    #|var x = "4";
    #|x += 2;
    #|x;
  inspect(bytecode_compare(src), content="value:42")
}

///|
test "bytecode identifier compound assignment updates local slots" {
  let src =
    #|function f(a) {
    #|  var x = a;
    #|  x *= 3;
    #|  return x;
    #|}
    #|f(4);
  inspect(bytecode_compare(src), content="value:12")
}

///|
test "bytecode logical compound assignment short-circuits identifiers" {
  let src =
    #|var log = "";
    #|function rhs(v) { log = log + v; return v; }
    #|var a = 0;
    #|var b = 1;
    #|a &&= rhs("a");
    #|b &&= rhs("b");
    #|a + "," + b + "," + log;
  inspect(bytecode_compare(src), content="value:0,b,b")
}

///|
test "bytecode nullish and or compound assignment short-circuits identifiers" {
  let src =
    #|var log = "";
    #|function rhs(v) { log = log + v; return v; }
    #|var a = 1;
    #|var b = 0;
    #|var c = null;
    #|var d = "x";
    #|var e = undefined;
    #|a ||= rhs("a");
    #|b ||= rhs("b");
    #|c ??= rhs("c");
    #|d ??= rhs("d");
    #|e ??= rhs("e");
    #|a + "," + b + "," + c + "," + d + "," + e + "," + log;
  inspect(bytecode_compare(src), content="value:1,b,c,x,e,bce")
}

///|
test "bytecode identifier compound assignment captures outer bindings" {
  let src =
    #|function outer() {
    #|  var x = 1;
    #|  return function() { x += 2; return x; };
    #|}
    #|var f = outer();
    #|f() + "," + f();
  inspect(bytecode_compare(src), content="value:3,5")
}

///|
test "bytecode identifier compound assignment resolves global object bindings" {
  let src =
    #|globalThis.x = 1;
    #|x += 2;
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode identifier logical assignment resolves global object bindings" {
  let src =
    #|globalThis.a = 0;
    #|globalThis.b = 1;
    #|globalThis.c = null;
    #|a ||= 2;
    #|b &&= 3;
    #|c ??= 4;
    #|a + "," + b + "," + c;
  inspect(bytecode_compare(src), content="value:2,3,4")
}

///|
test "bytecode assignment retains an unresolvable reference across its rhs" {
  let src =
    #|"use strict";
    #|delete globalThis.x;
    #|x = (globalThis.x = 1, 2);
  inspect(
    bytecode_compare(src),
    content="throw:ReferenceError: x is not defined",
  )
}

///|
test "bytecode assignment rechecks a global object binding before put" {
  let src =
    #|"use strict";
    #|var checks = 0;
    #|var proto = new Proxy({ x: 1 }, {
    #|  has: function(target, key) {
    #|    if (key === "x") {
    #|      checks++;
    #|      print("has", checks);
    #|      return checks === 1;
    #|    }
    #|    return key in target;
    #|  }
    #|});
    #|Object.setPrototypeOf(globalThis, proto);
    #|x = 2;
  inspect(
    bytecode_compare_with_output(src),
    content="throw:ReferenceError: x is not defined; output:has 1|has 2",
  )
}

///|
test "bytecode compound assignment retains its selected object reference" {
  let src =
    #|var events = [];
    #|var target = { x: 1 };
    #|var proto = new Proxy(target, {
    #|  has: function(object, key) { if (key === "x") events.push("h"); return Reflect.has(object, key); },
    #|  get: function(object, key, receiver) { if (key === "x") events.push("g"); return Reflect.get(object, key, receiver); },
    #|  set: function(object, key, value, receiver) { if (key === "x") events.push("s"); return Reflect.set(object, key, value, receiver); }
    #|});
    #|Object.setPrototypeOf(globalThis, proto);
    #|x += (delete target.x, 2);
    #|events.join("") + ":" + String(globalThis.x) + ":" + String(target.x);
  inspect(bytecode_outcome(src), content="value:hhghs:3:undefined")
}

///|
test "bytecode logical assignment retains its selected object reference" {
  let src =
    #|var events = [];
    #|var target = { x: 0 };
    #|var proto = new Proxy(target, {
    #|  has: function(object, key) { if (key === "x") events.push("h"); return Reflect.has(object, key); },
    #|  get: function(object, key, receiver) { if (key === "x") events.push("g"); return Reflect.get(object, key, receiver); },
    #|  set: function(object, key, value, receiver) { if (key === "x") events.push("s"); return Reflect.set(object, key, value, receiver); }
    #|});
    #|Object.setPrototypeOf(globalThis, proto);
    #|x ||= (delete target.x, 2);
    #|events.join("") + ":" + String(globalThis.x) + ":" + String(target.x);
  inspect(bytecode_outcome(src), content="value:hhghs:2:undefined")
}

///|
test "bytecode identifier update uses global object accessors" {
  let src =
    #|var log = "";
    #|Object.defineProperty(globalThis, "x", {
    #|  get: function() { log += "g"; return 1; },
    #|  set: function(value) { log += "s" + value; },
    #|  configurable: true
    #|});
    #|x++;
    #|log;
  inspect(bytecode_compare(src), content="value:gs2")
}

///|
test "bytecode identifier update resolves inherited global object bindings" {
  let src =
    #|var proto = { x: 1 };
    #|Object.setPrototypeOf(globalThis, proto);
    #|x++;
    #|x + "," + globalThis.x + "," + proto.x;
  inspect(bytecode_compare(src), content="value:2,2,1")
}

///|
test "bytecode identifier update rechecks a global object binding before get" {
  let src =
    #|var log = "";
    #|var checks = 0;
    #|var proto = new Proxy({ x: 1 }, {
    #|  has: function(target, key) {
    #|    if (key === "x") {
    #|      checks++;
    #|      log += "h";
    #|      return checks === 1;
    #|    }
    #|    return key in target;
    #|  },
    #|  get: function(target, key) {
    #|    if (key === "x") { log += "g"; }
    #|    return target[key];
    #|  }
    #|});
    #|Object.setPrototypeOf(globalThis, proto);
    #|x++;
    #|log + ":" + globalThis.x;
  inspect(bytecode_compare(src), content="value:hhh:NaN")
}

///|
test "bytecode member compound assignment reuses property semantics" {
  let src =
    #|var o = { x: "4" };
    #|o.x += 2;
    #|o.x;
  inspect(bytecode_compare(src), content="value:42")
}

///|
test "bytecode computed compound assignment canonicalizes key once" {
  let src =
    #|var log = "";
    #|var o = { x: 1 };
    #|var key = { toString: function() { log = log + "k"; return "x"; } };
    #|function rhs() { log = log + "r"; return 2; }
    #|o[key] += rhs();
    #|o.x + ":" + log;
  inspect(bytecode_compare(src), content="value:3:kr")
}

///|
test "bytecode runtime-string computed mutations retain rejected-family parity" {
  let proxy_src =
    #|var trace = "";
    #|var key = "x";
    #|var target = { x: 1 };
    #|var receiver = new Proxy(target, {
    #|  get: function(t, p) { trace = trace + "g"; return t[p]; },
    #|  set: function(t, p, v) { trace = trace + "s" + v; t[p] = v; return true; }
    #|});
    #|receiver[key] = 2;
    #|var post = receiver[key]++;
    #|receiver[key] += 3;
    #|trace + ":" + post + ":" + target.x;
  inspect(bytecode_compare(proxy_src), content="value:s2gs3gs6:2:6")
  inspect(
    bytecode_compare("var key = 'x'; var receiver = null; receiver[key] = 1;"),
    content="throw:TypeError: Cannot set properties of null (setting 'x')",
  )
  inspect(
    bytecode_compare("var key = 'x'; var receiver = null; receiver[key]++;"),
    content="throw:TypeError: Cannot read properties of null (reading 'x')",
  )
  inspect(
    bytecode_compare("var key = 'x'; var receiver = null; receiver[key] += 1;"),
    content="throw:TypeError: Cannot read properties of null",
  )
}

///|
test "bytecode member compound assignment null receiver throws like interpreter" {
  let src =
    #|var target = null;
    #|target.x += 1;
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Cannot read properties of null (reading 'x')",
  )
}

///|
test "bytecode computed compound assignment captures outer key binding" {
  let src =
    #|function outer() {
    #|  var key = "x";
    #|  return function(o) { o[key] += 2; return o.x; };
    #|}
    #|outer()({ x: 1 });
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode member logical compound assignment preserves short-circuit semantics" {
  let src =
    #|var log = "";
    #|function rhs(v) { log = log + v; return v; }
    #|var o = { a: 0, b: 1, c: null, d: "x", e: undefined };
    #|var r1 = o.a &&= rhs("a");
    #|var r2 = o.b &&= rhs("b");
    #|var r3 = o.a ||= rhs("o");
    #|var r4 = o.d ||= rhs("d");
    #|var r5 = o.c ??= rhs("c");
    #|var r6 = o.e ??= rhs("e");
    #|var r7 = o.d ??= rhs("n");
    #|r1 + "," + r2 + "," + r3 + "," + r4 + "," + r5 + "," + r6 + "," + r7 + "," + log + "," + o.a + "," + o.b + "," + o.c + "," + o.d + "," + o.e;
  inspect(bytecode_compare(src), content="value:0,b,o,x,c,e,x,boce,o,b,c,x,e")
}

///|
test "bytecode computed logical compound assignment canonicalizes key once" {
  let src =
    #|var log = "";
    #|var o = { x: 0 };
    #|var key = { toString: function() { log = log + "k"; return "x"; } };
    #|function rhs() { log = log + "r"; return 2; }
    #|var a = o[key] ||= rhs();
    #|var b = o[key] &&= rhs();
    #|var c = o[key] ??= rhs();
    #|a + "," + b + "," + c + ":" + o.x + ":" + log;
  inspect(bytecode_compare(src), content="value:2,2,2:2:krkrk")
}

///|
test "bytecode member logical compound assignment null receiver throws like interpreter" {
  let src =
    #|var target = null;
    #|target.x ||= 1;
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Cannot read properties of null (reading 'x')",
  )
}

///|
test "bytecode computed logical compound assignment captures outer key binding" {
  let src =
    #|function outer() {
    #|  var key = "x";
    #|  return function(o) { o[key] ||= 3; return o.x; };
    #|}
    #|outer()({ x: 0 });
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode array literal holes preserve length and absent indices" {
  let src =
    #|var xs = [1,,3];
    #|xs.length + ":" + (0 in xs) + "," + (1 in xs) + "," + (2 in xs) + ":" + xs[1];
  inspect(bytecode_compare(src), content="value:3:true,false,true:undefined")
}

///|
test "bytecode array literal holes skip value evaluation" {
  let src =
    #|var log = "";
    #|function side(x) { log = log + x; return x; }
    #|var xs = [side("a"),,side("b")];
    #|log + ":" + xs.length + ":" + (1 in xs);
  inspect(bytecode_compare(src), content="value:ab:3:false")
}

///|
test "bytecode array literal holes fall through to prototypes" {
  let src =
    #|Array.prototype[1] = "proto";
    #|var xs = [0,,2];
    #|xs[1] + "," + (1 in xs);
  inspect(bytecode_compare(src), content="value:proto,true")
}

///|
test "bytecode array spread elements expand arrays and strings" {
  let src =
    #|var xs = [0, ...[1, 2], ..."ab"];
    #|xs.length + ":" + xs[0] + "," + xs[1] + "," + xs[2] + "," + xs[3] + xs[4];
  inspect(bytecode_compare(src), content="value:5:0,1,2,ab")
}

///|
test "bytecode array spread exhausts iterators before later elements" {
  let src =
    #|var log = "";
    #|var iterable = {};
    #|iterable[Symbol.iterator] = function() {
    #|  var done = false;
    #|  return {
    #|    next: function() {
    #|      if (done) {
    #|        return { done: true };
    #|      }
    #|      done = true;
    #|      log = log + "n";
    #|      return { value: 1, done: false };
    #|    }
    #|  };
    #|};
    #|var xs = [...iterable, (log = log + "e", 2)];
    #|log + ":" + xs[0] + "," + xs[1];
  inspect(bytecode_compare(src), content="value:ne:1,2")
}

///|
test "bytecode array spread preserves surrounding holes" {
  let src =
    #|var xs = [0,,...[2]];
    #|xs.length + ":" + (1 in xs) + "," + xs[1] + "," + xs[2];
  inspect(bytecode_compare(src), content="value:3:false,undefined,2")
}

///|
test "bytecode array spread captures outer bindings" {
  let src =
    #|function outer() {
    #|  var xs = [1, 2];
    #|  return function() {
    #|    var ys = [0, ...xs];
    #|    return ys[2];
    #|  };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:2")
}

// Stage 7 runtime literal-accumulator operations: the spread-bearing array
// literal path routes ArrayPushValue/ArrayPushSpread/ArrayPushHole through
// @runtime, and the incremental object path routes ObjectSetStatic through
// @runtime. These cases exercise all four migrated ops against the tree-walker
// oracle (issue #330 equivalence-coverage obligation).

///|
test "bytecode array literal accumulator mixes value, hole, and spread ops" {
  let src =
    #|var xs = [1, , ...[2, 3], 4];
    #|xs.length + ":" + xs[0] + "," + (1 in xs) + "," + xs[2] + "," + xs[3] + "," + xs[4];
  inspect(bytecode_compare(src), content="value:5:1,false,2,3,4")
}

///|
test "bytecode array accumulator hole still falls through to prototype with spread present" {
  let src =
    #|Array.prototype[1] = "proto";
    #|var xs = [0, , ...[2]];
    #|xs[1] + "," + (1 in xs) + ":" + xs.length;
  inspect(bytecode_compare(src), content="value:proto,true:3")
}

///|
test "bytecode object accumulator sets static data props alongside a computed key" {
  let src =
    #|var k = "c";
    #|var o = { a: 1, [k]: 2, b: 3 };
    #|o.a + "," + o.b + "," + o.c;
  inspect(bytecode_compare(src), content="value:1,3,2")
}

///|
test "bytecode object accumulator static data props keep evaluation order in incremental path" {
  let src =
    #|var log = "";
    #|function side(x) { log = log + x; return x; }
    #|var o = { a: side("a"), m() { return this.a; }, b: side("b") };
    #|log + ":" + o.a + o.b + ":" + o.m();
  inspect(bytecode_compare(src), content="value:ab:ab:a")
}

///|
test "bytecode spread call arguments expand arrays and strings" {
  let src =
    #|function join(a, b, c, d, e) {
    #|  return a + ":" + b + ":" + c + ":" + d + e;
    #|}
    #|join("x", ...[1, 2], ..."ab");
  inspect(bytecode_compare(src), content="value:x:1:2:ab")
}

///|
test "bytecode spread call arguments exhaust iterators before later args" {
  let src =
    #|var log = "";
    #|var iterable = {};
    #|iterable[Symbol.iterator] = function() {
    #|  var done = false;
    #|  return {
    #|    next: function() {
    #|      if (done) {
    #|        return { done: true };
    #|      }
    #|      done = true;
    #|      log = log + "n";
    #|      return { value: 1, done: false };
    #|    }
    #|  };
    #|};
    #|function pair(a, b) { return log + ":" + a + "," + b; }
    #|pair(...iterable, (log = log + "e", 2));
  inspect(bytecode_compare(src), content="value:ne:1,2")
}

///|
test "bytecode spread method call preserves receiver" {
  let src =
    #|var obj = { x: 4, get: function(a, b) { return this.x + a + b; } };
    #|obj.get(...[1, 2]);
  inspect(bytecode_compare(src), content="value:7")
}

///|
test "bytecode optional spread call skips arguments for nullish callees" {
  let src =
    #|var hit = 0;
    #|var fn = null;
    #|var result = fn?.(...(hit = 1, [2]));
    #|(result === undefined) + "," + hit;
  inspect(bytecode_compare(src), content="value:true,0")
}

///|
test "bytecode spread call arguments capture outer iterables" {
  let src =
    #|function outer() {
    #|  var xs = [2, 3];
    #|  return function(fn) { return fn(1, ...xs); };
    #|}
    #|outer()(function(a, b, c) { return a + b + c; });
  inspect(bytecode_compare(src), content="value:6")
}

///|
test "bytecode spread call arguments reuse runtime iterable errors" {
  let src =
    #|function f() {}
    #|f(...1);
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: number is not iterable",
  )
}

///|
test "bytecode resolves computed callees before arguments" {
  let src =
    #|var fns = [
    #|  function() { return "old"; },
    #|  function() { return "new"; }
    #|];
    #|function arg() {
    #|  fns.shift();
    #|  return 0;
    #|}
    #|fns[0](arg());
  inspect(bytecode_compare(src), content="value:old")
}

///|
test "bytecode optional member access reads present receivers and short-circuits nullish receivers" {
  let src =
    #|var present = { x: 3 };
    #|var missing = null;
    #|var a = present?.x;
    #|var b = missing?.x;
    #|a + "," + (b === undefined);
  inspect(bytecode_compare(src), content="value:3,true")
}

///|
test "bytecode optional computed member skips key evaluation for nullish receivers" {
  let src =
    #|var log = "";
    #|var base = null;
    #|var value = base?.[(log = "k", "x")];
    #|(value === undefined) + ":" + log;
  inspect(bytecode_compare(src), content="value:true:")
}

///|
test "bytecode optional call skips arguments for nullish callees" {
  let src =
    #|var hit = 0;
    #|var fn = null;
    #|var result = fn?.(hit = 1);
    #|(result === undefined) + "," + hit;
  inspect(bytecode_compare(src), content="value:true,0")
}

///|
test "bytecode optional method call preserves receivers and skips nullish functions" {
  let src =
    #|var obj = [];
    #|obj.x = 4;
    #|obj.get = function() { return this.x; };
    #|var a = obj.get?.();
    #|var hit = 0;
    #|var b = obj.missing?.(hit = 1);
    #|a + "," + (b === undefined) + "," + hit;
  inspect(bytecode_compare(src), content="value:4,true,0")
}

///|
test "bytecode optional member call throws after arguments for missing method" {
  let src =
    #|var obj = {};
    #|obj?.missing(console.log("arg"));
  inspect(
    bytecode_compare_with_output(src),
    content="throw:TypeError: is not a function; output:arg",
  )
}

///|
test "bytecode optional member calls skip property and arguments for nullish receivers" {
  let src =
    #|var hit = 0;
    #|var obj = null;
    #|var result = obj?.get(hit = 1);
    #|(result === undefined) + "," + hit;
  inspect(bytecode_compare(src), content="value:true,0")
}

///|
test "bytecode optional chaining captures outer receiver bindings" {
  let src =
    #|function outer() {
    #|  var obj = { x: 5 };
    #|  return function() { return obj?.x; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode optional chain continuation short-circuits on undefined only" {
  let src =
    #|var a = { b: null };
    #|a?.b.c(console.log("arg"));
  inspect(
    bytecode_compare_with_output(src),
    content="throw:TypeError: Cannot read properties of null (reading 'c'); output:",
  )
}

///|
test "bytecode optional chain continuation property null falls through" {
  let src =
    #|var a = { b: null };
    #|a?.b.c;
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Cannot read properties of null (reading 'c')",
  )
}

///|
test "bytecode optional chain throws when intermediate property is undefined" {
  let src =
    #|var a = { b: undefined };
    #|a?.b.c;
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Cannot read properties of undefined (reading 'c')",
  )
}

///|
test "bytecode optional chain computed key runs when intermediate property is undefined" {
  let src =
    #|var a = { b: undefined };
    #|function key() { console.log("key"); return "c"; }
    #|a?.b[key()];
  inspect(
    bytecode_compare_with_output(src),
    content="throw:TypeError: Cannot read properties of undefined (reading 'c'); output:key",
  )
}

///|
test "bytecode optional chain throws when continuation call returns undefined" {
  let src =
    #|var a = { b: function() {} };
    #|a?.b().c;
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Cannot read properties of undefined (reading 'c')",
  )
}

///|
test "bytecode optional chain base short-circuits continuation after call" {
  let src =
    #|var a = null;
    #|a?.b().c;
  inspect(bytecode_compare(src), content="value:undefined")
}

///|
test "bytecode optional chain explicit optional continuation catches null" {
  let src =
    #|var a = { b: null };
    #|a?.b?.c;
  inspect(bytecode_compare(src), content="value:undefined")
}

///|
test "bytecode optional chain base short-circuits plain continuation" {
  let src =
    #|var a = null;
    #|a?.b.c;
  inspect(bytecode_compare(src), content="value:undefined")
}

///|
test "bytecode optional chain continuation call on result of optional call" {
  let src =
    #|var a = { b: function() { return function() { return 42; }; } };
    #|a?.b()();
  inspect(bytecode_compare(src), content="value:42")
}

///|
test "bytecode optional chain continuation call on optional call result throws when short-circuited" {
  let src =
    #|var a = null;
    #|a?.b()();
  inspect(bytecode_compare(src), content="throw:TypeError: is not a function")
}

///|
test "bytecode optional chain base short-circuits plain continuation call arguments" {
  let src =
    #|var a = null;
    #|var hit = 0;
    #|a?.b.c(hit = 1);
    #|hit;
  inspect(bytecode_compare(src), content="value:0")
}

///|
test "bytecode optional chain base short-circuits optional continuation" {
  let src =
    #|var a = null;
    #|a?.b?.c;
  inspect(bytecode_compare(src), content="value:undefined")
}

///|
test "bytecode optional chain continuation preserves object key order" {
  let src =
    #|var log = "";
    #|var xs = [{ x: 5 }];
    #|function obj() { log = log + "o"; return xs; }
    #|function key() { log = log + "k"; return 0; }
    #|var value = obj()?.[key()].x;
    #|log + ":" + value;
  inspect(bytecode_compare(src), content="value:ok:5")
}

///|
test "bytecode member assignment writes through runtime property semantics" {
  let src =
    #|var xs = [];
    #|xs.label = 3;
    #|xs.label = xs.label + 4;
    #|xs.label;
  inspect(bytecode_compare(src), content="value:7")
}

///|
test "bytecode own data property shadows inherited accessor" {
  let src =
    #|var reads = 0;
    #|var stored = 0;
    #|var proto = {};
    #|Object.defineProperty(proto, "x", {
    #|  get: function() { reads = reads + 1; return 7; },
    #|  set: function(v) { stored = v; }
    #|});
    #|var obj = { x: 1 };
    #|Object.setPrototypeOf(obj, proto);
    #|var first = obj.x;
    #|obj.x = 99;
    #|first + "," + obj.x + "," + reads + "," + stored;
  inspect(bytecode_compare(src), content="value:1,99,0,0")
}

///|
test "bytecode computed assignment preserves object key value order" {
  let src =
    #|var log = "";
    #|var xs = [];
    #|function obj() { log = log + "o"; return xs; }
    #|function key() { log = log + "k"; return 0; }
    #|function val() { log = log + "v"; return 9; }
    #|obj()[key()] = val();
    #|log + ":" + xs[0];
  inspect(bytecode_compare(src), content="value:okv:9")
}

///|
test "bytecode member assignment null receiver throws like interpreter" {
  let src =
    #|var target = null;
    #|target.x = 1;
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Cannot set properties of null (setting 'x')",
  )
}

///|
test "bytecode computed assignment captures outer key binding" {
  let src =
    #|function outer() {
    #|  var key = 0;
    #|  return function(xs) {
    #|    xs[key] = 5;
    #|    return xs[0];
    #|  };
    #|}
    #|outer()([]);
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode object literal evaluates static data properties" {
  let src =
    #|var o = { a: 1, b: 2 };
    #|o.a + o.b;
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode object literal preserves value evaluation order" {
  let src =
    #|var log = "";
    #|function side(x) { log = log + x; return x; }
    #|var o = { a: side("a"), b: side("b") };
    #|log + ":" + o.a + o.b;
  inspect(bytecode_compare(src), content="value:ab:ab")
}

///|
test "bytecode object literal uses the runtime object prototype" {
  let src =
    #|"toString" in {};
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode object literal sets anonymous function property names" {
  let src =
    #|var o = { f: function() {} };
    #|o.f.name;
  inspect(bytecode_compare(src), content="value:f")
}

///|
test "bytecode object literal captures outer bindings" {
  let src =
    #|function outer() {
    #|  var x = 7;
    #|  return function() { return { value: x }.value; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:7")
}

///|
test "bytecode object literal methods preserve receiver and names" {
  let src =
    #|var o = {
    #|  x: 4,
    #|  m() { return this.x + ":" + this.m.name; }
    #|};
    #|o.m();
  inspect(bytecode_compare(src), content="value:4:m")
}

///|
test "bytecode object literal methods do not create self-name bindings" {
  let src =
    #|var m = "outer";
    #|var o = { m() { return (m === "outer") + ":" + this.m.name; } };
    #|o.m();
  inspect(bytecode_compare(src), content="value:true:m")
}

///|
test "bytecode object literal method local declarations shadow outer bindings" {
  let src =
    #|var m = "outer";
    #|var o = { m() { var m; return m; } };
    #|o.m();
  inspect(bytecode_compare(src), content="value:undefined")
}

///|
test "bytecode object literal methods let nested closures capture outer bindings" {
  let src =
    #|var m = "outer";
    #|var o = { m() { return function() { return m; }; } };
    #|o.m()();
  inspect(bytecode_compare(src), content="value:outer")
}

///|
test "bytecode object literal rest methods do not create self-name bindings" {
  let src =
    #|var m = "outer";
    #|var o = { m(...args) { return m + ":" + args.length; } };
    #|o.m(1, 2);
  inspect(bytecode_compare(src), content="value:outer:2")
}

///|
test "bytecode object literal accessors do not create self-name bindings" {
  let src =
    #|var x = "outer";
    #|var o = { get x() { return x === "outer"; } };
    #|o.x;
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode object literal methods capture outer bindings" {
  let src =
    #|function outer() {
    #|  var x = 5;
    #|  return { m() { return x + 1; } };
    #|}
    #|outer().m();
  inspect(bytecode_compare(src), content="value:6")
}

///|
test "bytecode object literal methods do not expose prototype properties" {
  let src =
    #|var o = { m() { return 1; } };
    #|("prototype" in o.m) + "," + typeof o.m;
  inspect(bytecode_compare(src), content="value:false,function")
}

///|
test "bytecode object literal computed methods preserve receiver and inferred names" {
  let src =
    #|var key = "m";
    #|var o = {
    #|  x: 4,
    #|  [key]() { return this.x + ":" + this.m.name; }
    #|};
    #|o.m();
  inspect(bytecode_compare(src), content="value:4:m")
}

///|
test "bytecode object literal computed methods canonicalize keys before later values" {
  let src =
    #|var log = "";
    #|var key = { toString: function() { log = log + "k"; return "m"; } };
    #|var o = {
    #|  [key]() { return log; },
    #|  after: (log = log + "v", 0)
    #|};
    #|o.m() + ":" + log;
  inspect(bytecode_compare(src), content="value:kv:kv")
}

///|
test "bytecode object literal computed symbol methods" {
  let src =
    #|var sym = Symbol("m");
    #|var o = { [sym]() { return this === o; } };
    #|o[sym].name + ":" + o[sym]();
  inspect(bytecode_compare(src), content="value:[m]:true")
}

///|
test "bytecode object literal static accessors use descriptors and receivers" {
  let src =
    #|var log = "";
    #|var o = {
    #|  value: 1,
    #|  get x() { log = log + "g"; return this.value + 1; },
    #|  set x(v) { log = log + "s" + v; this.value = v; }
    #|};
    #|var desc = Object.getOwnPropertyDescriptor(o, "x");
    #|var read = o.x;
    #|o.x = 5;
    #|read + ":" + desc.get.name + "," + desc.set.name + ":" + o.value + ":" + log;
  inspect(bytecode_compare(src), content="value:2:get x,set x:5:gs5")
}

///|
test "bytecode object literal static accessors capture outer bindings" {
  let src =
    #|function outer() {
    #|  var value = 3;
    #|  return {
    #|    get x() { return value; },
    #|    set x(next) { value = next; }
    #|  };
    #|}
    #|var o = outer();
    #|var before = o.x;
    #|o.x = 7;
    #|before + "," + o.x;
  inspect(bytecode_compare(src), content="value:3,7")
}

///|
test "bytecode object literal computed accessors use descriptors receivers and key order" {
  let src =
    #|var log = "";
    #|var key = { toString: function() { log = log + "k"; return "x"; } };
    #|var o = {
    #|  value: 1,
    #|  get [key]() { log = log + "g"; return this.value + 2; },
    #|  set [key](v) { log = log + "s" + v; this.value = v; },
    #|  after: (log = log + "a", 0)
    #|};
    #|var desc = Object.getOwnPropertyDescriptor(o, "x");
    #|var read = o.x;
    #|o.x = 6;
    #|read + ":" + desc.get.name + "," + desc.set.name + ":" + o.value + ":" + log;
  inspect(bytecode_compare(src), content="value:3:get x,set x:6:kkags6")
}

///|
test "bytecode object literal computed accessors capture keys and bodies" {
  let src =
    #|function outer() {
    #|  var key = "x";
    #|  var value = 3;
    #|  return {
    #|    get [key]() { return value; },
    #|    set [key](next) { value = next; }
    #|  };
    #|}
    #|var o = outer();
    #|var before = o.x;
    #|o.x = 9;
    #|before + "," + o.x;
  inspect(bytecode_compare(src), content="value:3,9")
}

///|
test "bytecode object methods read super properties" {
  let src =
    #|var proto = { x: 3 };
    #|var o = { __proto__: proto, own: 4, m() { return super.x + this.own; } };
    #|o.m();
  inspect(bytecode_compare(src), content="value:7")
}

///|
test "bytecode object methods read super accessors with the current receiver" {
  let src =
    #|var key = "value";
    #|var proto = { get value() { return this.x; } };
    #|var o = { __proto__: proto, x: 7, m() { return super.value + "," + super[key]; } };
    #|o.m();
  inspect(bytecode_compare(src), content="value:7,7")
}

///|
test "bytecode object methods call super methods with the current receiver" {
  let src =
    #|var proto = { getX: function() { return this.x + ":" + this.flag; } };
    #|var o = { __proto__: proto, x: 5, flag: "ok", m() { return super.getX(); } };
    #|o.m();
  inspect(bytecode_compare(src), content="value:5:ok")
}

///|
test "bytecode object methods call computed super methods in order" {
  let src =
    #|var log = "";
    #|var proto = { f: function(v) { return this.x + ":" + v + ":" + log; } };
    #|var o = { __proto__: proto, x: 2, m() { return super[(log = log + "k", "f")]((log = log + "a", "v")); } };
    #|o.m();
  inspect(bytecode_compare(src), content="value:2:v:ka")
}

///|
test "bytecode object methods capture super computed keys" {
  let src =
    #|function outer() {
    #|  var key = "x";
    #|  var proto = { x: 9 };
    #|  return { __proto__: proto, m() { return super[key]; } };
    #|}
    #|outer().m();
  inspect(bytecode_compare(src), content="value:9")
}

///|
test "bytecode super property outside methods shares runtime errors" {
  inspect(
    bytecode_compare("super.x;"),
    content="throw:ReferenceError: super.prop used but no [[SuperPrototype]] in scope at line 1",
  )
  inspect(
    bytecode_compare("super['x'];"),
    content="throw:ReferenceError: super[expr] used but no [[SuperPrototype]] in scope at line 1",
  )
}

///|
test "bytecode object spread copies enumerable own properties in order" {
  let src =
    #|var a = { x: 1, y: 2 };
    #|var b = { y: 20, z: 30 };
    #|var o = { first: 0, ...a, y: 3, ...b };
    #|o.first + ":" + o.x + "," + o.y + "," + o.z;
  inspect(bytecode_compare(src), content="value:0:1,20,30")
}

///|
test "bytecode object spread orders integer keys and invokes symbol getters" {
  let src =
    #|var calls = [];
    #|var source = {
    #|  get z() { calls.push("z"); return 2; },
    #|  get a() { calls.push("a"); return 3; }
    #|};
    #|Object.defineProperty(source, "1", {
    #|  get: function() { calls.push("1"); return 1; },
    #|  enumerable: true
    #|});
    #|var sym = Symbol("key");
    #|Object.defineProperty(source, sym, {
    #|  get: function() { calls.push("symbol"); return 4; },
    #|  enumerable: true
    #|});
    #|var copy = { ...source };
    #|var replacement = { get x() { return 0; }, ...{ x: 5 } };
    #|var desc = Object.getOwnPropertyDescriptor(replacement, "x");
    #|calls.join(",") + ":" + Object.keys(copy).join(",") + ":" + copy[sym] +
    #|  ":" + replacement.x + ":" + (desc.get === undefined) + ":" + desc.writable;
  inspect(
    bytecode_compare(src),
    content="value:1,z,a,symbol:1,z,a:4:5:true:true",
  )
}

///|
test "bytecode object spread skips non-enumerable properties and invokes getters" {
  let src =
    #|var log = "";
    #|var source = { a: 1 };
    #|Object.defineProperty(source, "hidden", { value: 2, enumerable: false });
    #|Object.defineProperty(source, "x", {
    #|  get: function() { log = log + "g"; return 4; },
    #|  enumerable: true
    #|});
    #|var o = { before: (log = log + "b", 0), ...source, after: log };
    #|o.a + "," + o.x + "," + ("hidden" in o) + "," + o.after + "," + log;
  inspect(bytecode_compare(src), content="value:1,4,false,bg,bg")
}

///|
test "bytecode object spread handles nullish and primitive sources" {
  let src =
    #|var o = { ...null, ...undefined, ...1, ...true, ..."ab" };
    #|o[0] + o[1] + "," + ("x" in o);
  inspect(bytecode_compare(src), content="value:ab,false")
}

///|
test "bytecode object spread captures outer source bindings" {
  let src =
    #|function outer() {
    #|  var source = { x: 7 };
    #|  return function() { return ({ ...source }).x; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:7")
}

///|
test "bytecode object literal __proto__ sets object and null prototypes" {
  let src =
    #|var proto = { inherited: 4 };
    #|var a = { __proto__: proto, own: 1 };
    #|var b = { __proto__: null, own: 2 };
    #|(Object.getPrototypeOf(a) === proto) + "," + a.inherited + "," + a.own + "," + (Object.getPrototypeOf(b) === null) + "," + ("toString" in b);
  inspect(bytecode_compare(src), content="value:true,4,1,true,false")
}

///|
test "bytecode object literal primitive __proto__ remains a data property" {
  let src =
    #|var o = { __proto__: 1, x: 2 };
    #|(Object.getPrototypeOf(o) === Object.prototype) + "," + o.__proto__ + "," + o.x;
  inspect(bytecode_compare(src), content="value:true,1,2")
}

///|
test "bytecode object literal __proto__ works with spread and captures" {
  let src =
    #|function outer() {
    #|  var proto = { p: 5 };
    #|  return function() {
    #|    var o = { before: 1, ...{ x: 2 }, __proto__: proto, after: 3 };
    #|    return (Object.getPrototypeOf(o) === proto) + "," + o.p + "," + o.x + "," + o.after;
    #|  };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:true,5,2,3")
}

///|
test "bytecode object literal computed properties define data properties" {
  let src =
    #|var key = "x";
    #|var o = { [key]: 4, y: 5 };
    #|o.x + "," + o.y;
  inspect(bytecode_compare(src), content="value:4,5")
}

///|
test "bytecode object literal computed keys canonicalize before values" {
  let src =
    #|var log = "";
    #|var key = { toString: function() { log = log + "k"; return "x"; } };
    #|function val() { log = log + "v"; return 7; }
    #|var o = { [key]: val() };
    #|log + ":" + o.x;
  inspect(bytecode_compare(src), content="value:kv:7")
}

///|
test "bytecode object literal computed symbol keys" {
  let src =
    #|var sym = Symbol("s");
    #|var o = { [sym]: 9 };
    #|o[sym];
  inspect(bytecode_compare(src), content="value:9")
}

///|
test "bytecode object literal computed __proto__ remains data property" {
  let src =
    #|var proto = { p: 1 };
    #|var o = { ["__proto__"]: proto, x: 2 };
    #|(Object.getPrototypeOf(o) === Object.prototype) + "," + (o.__proto__ === proto) + "," + o.x;
  inspect(bytecode_compare(src), content="value:true,true,2")
}

///|
test "bytecode object literal __proto__ shorthand defines own data property" {
  let src =
    #|var p = { inherited: 1 };
    #|var __proto__ = p;
    #|var o = { __proto__ };
    #|(Object.getPrototypeOf(o) === Object.prototype) + "," + (Object.getPrototypeOf(o) === p) + "," + Object.prototype.hasOwnProperty.call(o, "__proto__") + "," + (o.__proto__ === p) + "," + ("inherited" in o);
  inspect(bytecode_compare(src), content="value:true,false,true,true,false")
}

///|
test "bytecode object literal __proto__ shorthand handles null and primitive values" {
  let src =
    #|var __proto__ = null;
    #|var a = { __proto__ };
    #|__proto__ = 42;
    #|var b = { __proto__ };
    #|(Object.getPrototypeOf(a) === Object.prototype) + "," + Object.prototype.hasOwnProperty.call(a, "__proto__") + "," + (a.__proto__ === null) + "," + (Object.getPrototypeOf(b) === Object.prototype) + "," + Object.prototype.hasOwnProperty.call(b, "__proto__") + "," + b.__proto__;
  inspect(bytecode_compare(src), content="value:true,true,true,true,true,42")
}

///|
test "bytecode object literal __proto__ shorthand mixed with colon, spread, and strict mode" {
  let src =
    #|var proto = { tag: "p" };
    #|var ownVal = { tag: "o" };
    #|var __proto__ = ownVal;
    #|var a = { __proto__, __proto__: proto };
    #|var b = { __proto__: proto, __proto__ };
    #|var c = { ...{ k: 1 }, __proto__ };
    #|var s = (function() { "use strict"; let __proto__ = proto; return { __proto__ }; })();
    #|(Object.getPrototypeOf(a) === proto) + "," + (a.__proto__ === ownVal) + "," + a.tag + "," +
    #|  (Object.getPrototypeOf(b) === proto) + "," + (b.__proto__ === ownVal) + "," + b.tag + "," +
    #|  (Object.getPrototypeOf(c) === Object.prototype) + "," + (c.__proto__ === ownVal) + "," + c.k + "," +
    #|  (Object.getPrototypeOf(s) === Object.prototype) + "," + (s.__proto__ === proto);
  inspect(
    bytecode_compare(src),
    content="value:true,true,p,true,true,p,true,true,1,true,true",
  )
}

///|
test "bytecode object literal computed properties capture outer keys" {
  let src =
    #|function outer() {
    #|  var key = "x";
    #|  return function() { return ({ [key]: 6 }).x; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:6")
}

///|
test "bytecode new expression constructs bytecode functions" {
  let src =
    #|function C(x) {
    #|  this.x = x;
    #|}
    #|var o = new C(4);
    #|o.x + "," + (o.constructor === C);
  inspect(bytecode_compare(src), content="value:4,true")
}

///|
test "bytecode new expression ignores primitive constructor return" {
  let src =
    #|function C() {
    #|  this.x = 1;
    #|  return 9;
    #|}
    #|new C().x;
  inspect(bytecode_compare(src), content="value:1")
}

///|
test "bytecode new expression preserves object constructor return" {
  let src =
    #|function C() {
    #|  return [1, 2, 3];
    #|}
    #|var o = new C();
    #|o.length + "," + o[1];
  inspect(bytecode_compare(src), content="value:3,2")
}

///|
test "bytecode new expression reuses builtin constructor semantics" {
  let src =
    #|var xs = new Array(2);
    #|xs.length;
  inspect(bytecode_compare(src), content="value:2")
}

///|
test "bytecode new expression captures outer constructor binding" {
  let src =
    #|function outer() {
    #|  var C = function() { this.x = 5; };
    #|  return function() { return new C().x; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode spread new expression constructs with expanded arguments" {
  let src =
    #|function C(a, b) { this.sum = a + b; }
    #|new C(...[2, 3]).sum;
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode top-level this resolves global object" {
  let src =
    #|this === globalThis;
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode this uses call receiver and sloppy global fallback" {
  let src =
    #|var obj = [];
    #|obj.x = 4;
    #|obj.get = function() { return this.x; };
    #|function plain() { return this === globalThis; }
    #|obj.get() + "," + plain();
  inspect(bytecode_compare(src), content="value:4,true")
}

///|
test "bytecode strict function call keeps undefined this" {
  let src =
    #|function strictThis() {
    #|  "use strict";
    #|  return this === undefined;
    #|}
    #|strictThis();
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode new.target sees constructor calls" {
  let src =
    #|function C() {
    #|  this.isCtor = new.target === C;
    #|}
    #|new C().isCtor;
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode new.target is undefined in ordinary calls" {
  let src =
    #|function f() {
    #|  return new.target === undefined;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode new.target respects Reflect.construct newTarget" {
  let src =
    #|function F() {
    #|  return new.target;
    #|}
    #|function G() {}
    #|Reflect.construct(F, [], G) === G;
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode Reflect.construct uses newTarget prototype" {
  let src =
    #|function Base() {}
    #|function Other() {}
    #|var calls = 0;
    #|var proto = { marker: 42 };
    #|var NewTarget = new Proxy(Other, { get: function(target, prop, receiver) { if (prop === "prototype") { calls = calls + 1; return proto; } return Reflect.get(target, prop, receiver); } });
    #|var o = Reflect.construct(Base, [], NewTarget);
    #|var PrimitiveProto = new Proxy(Other, { get: function(target, prop, receiver) { if (prop === "prototype") { return 1; } return Reflect.get(target, prop, receiver); } });
    #|var fallback = Reflect.construct(Base, [], PrimitiveProto);
    #|calls + "," + o.marker + "," + (Object.getPrototypeOf(o) === proto) + "," + (Object.getPrototypeOf(fallback) === Object.prototype);
  inspect(bytecode_compare(src), content="value:1,42,true,true")
}

///|
test "bytecode named function expressions bind self name inside function only" {
  let src =
    #|var f = function g(n) {
    #|  if (n === 0) {
    #|    return g;
    #|  }
    #|  return g(n - 1);
    #|};
    #|var outside = typeof g;
    #|(f(2) === f) + "," + outside + "," + f.name;
  inspect(bytecode_compare(src), content="value:true,undefined,g")
}

///|
test "bytecode named function expressions do not overwrite outer bindings" {
  // Non-strict: assignment to NFE self-name is silently ignored; outer binding unchanged.
  let src =
    #|var g = "outer";
    #|var f = function g() { g = "inner"; return typeof g; };
    #|f() + "," + g;
  inspect(bytecode_compare(src), content="value:function,outer")
}

///|
test "bytecode named function expressions throw TypeError on reassignment in strict mode" {
  // Strict: assignment to NFE self-name must throw TypeError (S=false, §9.1.1.1)
  let src =
    #|"use strict";
    #|var f = function g() { g = 1; return g; };
    #|f();
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Assignment to constant variable 'g'",
  )
}

///|
test "bytecode named function expressions throw TypeError on update in strict mode" {
  // Strict: update-assign (g++) to NFE self-name must throw TypeError.
  // update_compiled_name called env.assign (strict=false); fixed to assign_with_strict.
  let src =
    #|"use strict";
    #|var f = function g() { g++; };
    #|f();
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Assignment to constant variable 'g'",
  )
}

///|
test "bytecode nested closures capture named function expression self binding" {
  let src =
    #|var f = function g() {
    #|  return function() { return g === f; };
    #|};
    #|f()();
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode arrow functions capture lexical bindings" {
  let src =
    #|function outer(a) {
    #|  var b = a + 1;
    #|  return () => b + 1;
    #|}
    #|outer(2)();
  inspect(bytecode_compare(src), content="value:4")
}

///|
test "bytecode arrow functions preserve lexical this" {
  let src =
    #|var obj = {
    #|  x: 5,
    #|  make: function() { return () => this.x; }
    #|};
    #|var f = obj.make();
    #|f();
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode arrow functions preserve lexical new.target" {
  let src =
    #|function C() {
    #|  var f = () => new.target === C;
    #|  this.ok = f();
    #|}
    #|var top = () => new.target === undefined;
    #|new C().ok + "," + top();
  inspect(bytecode_compare(src), content="value:true,true")
}

///|
test "bytecode arrow function names are inferred from bindings" {
  let src =
    #|var f = () => 1;
    #|f.name + ":" + f();
  inspect(bytecode_compare(src), content="value:f:1")
}

///|
test "bytecode rest arrow functions collect trailing arguments" {
  let src =
    #|var f = (first, ...rest) => first + ":" + rest.length + ":" + rest[0] + ":" + rest[1];
    #|f(1, 2, 3);
  inspect(bytecode_compare(src), content="value:1:2:2:3")
}

///|
test "bytecode rest arrow functions preserve lexical arguments" {
  let src =
    #|function outer(a) {
    #|  return (...rest) => arguments[0] + ":" + rest.length;
    #|}
    #|outer("outer")(1, 2);
  inspect(bytecode_compare(src), content="value:outer:2")
}

///|
test "bytecode rest arrow parameters can shadow arguments" {
  let src =
    #|((...arguments) => arguments.length + ":" + arguments[1])(4, 5);
  inspect(bytecode_compare(src), content="value:2:5")
}

///|
test "bytecode rest arrow functions capture rest bindings" {
  let src =
    #|var make = (...xs) => function() { return xs[1]; };
    #|make(4, 5)();
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode ordinary rest functions collect trailing arguments" {
  let src =
    #|function f(first, ...rest) {
    #|  return f.length + ":" + first + ":" + rest.length + ":" + rest[0] + ":" + rest[1];
    #|}
    #|f(1, 2, 3);
  inspect(bytecode_compare(src), content="value:1:1:2:2:3")
}

///|
test "bytecode ordinary rest functions keep arguments objects unmapped" {
  let src =
    #|function f(a, ...rest) {
    #|  arguments[0] = 9;
    #|  rest[0] = 8;
    #|  return a + ":" + arguments[0] + ":" + rest[0];
    #|}
    #|f(1, 2);
  inspect(bytecode_compare(src), content="value:1:9:8")
}

///|
test "bytecode ordinary rest functions allow rest arguments shadowing" {
  let src =
    #|(function(...arguments) {
    #|  return arguments.length + ":" + arguments[1];
    #|})(4, 5);
  inspect(bytecode_compare(src), content="value:2:5")
}

///|
test "bytecode ordinary rest functions capture rest bindings" {
  let src =
    #|function make(...xs) {
    #|  return function() { return xs[1]; };
    #|}
    #|make(4, 5)();
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode rest constructors bind rest arrays" {
  let src =
    #|function C(label, ...xs) {
    #|  this.value = label + ":" + xs[1];
    #|}
    #|new C("v", 1, 2).value;
  inspect(bytecode_compare(src), content="value:v:2")
}

///|
test "bytecode object methods support rest parameters" {
  let src =
    #|var o = {
    #|  base: 10,
    #|  m(first, ...rest) {
    #|    return this.base + first + ":" + rest.length + ":" + rest[0] + ":" + this.m.length;
    #|  }
    #|};
    #|o.m(1, 2, 3);
  inspect(bytecode_compare(src), content="value:11:2:2:1")
}

///|
test "bytecode computed object methods support rest parameters" {
  let src =
    #|var key = "m";
    #|var o = {
    #|  base: 3,
    #|  [key](...rest) {
    #|    return this.base + rest[1] + ":" + this.m.name;
    #|  }
    #|};
    #|o.m(1, 4);
  inspect(bytecode_compare(src), content="value:7:m")
}

///|
test "bytecode object method rest parameters use unmapped arguments" {
  let src =
    #|var o = {
    #|  m(a, ...rest) {
    #|    arguments[0] = 9;
    #|    rest[0] = 8;
    #|    return a + ":" + arguments[0] + ":" + rest[0];
    #|  }
    #|};
    #|o.m(1, 2);
  inspect(bytecode_compare(src), content="value:1:9:8")
}

///|
test "bytecode object method rest parameters capture rest bindings" {
  let src =
    #|var o = {
    #|  make(...xs) {
    #|    return function() { return xs[1]; };
    #|  }
    #|};
    #|o.make(4, 5)();
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode arguments object exposes call arguments" {
  let src =
    #|function f() {
    #|  return arguments.length + ":" + arguments[0] + "," + arguments[1];
    #|}
    #|f("a", "b");
  inspect(bytecode_compare(src), content="value:2:a,b")
}

///|
test "bytecode arguments object stays mapped to simple parameters" {
  let src =
    #|function f(a) {
    #|  arguments[0] = 5;
    #|  a = a + 1;
    #|  return arguments[0] + "," + a;
    #|}
    #|f(1);
  inspect(bytecode_compare(src), content="value:6,6")
}

///|
test "bytecode arrow functions capture outer arguments object" {
  let src =
    #|function outer(a) {
    #|  var read = () => arguments[0];
    #|  a = 4;
    #|  return read();
    #|}
    #|outer(1);
  inspect(bytecode_compare(src), content="value:4")
}

///|
test "bytecode nested ordinary functions use their own arguments object" {
  let src =
    #|function outer(a) {
    #|  var b = a;
    #|  function inner() { return arguments[0]; }
    #|  return b + ":" + inner(2);
    #|}
    #|outer(1);
  inspect(bytecode_compare(src), content="value:1:2")
}

///|
test "bytecode arguments parameter shadows arguments object" {
  let src =
    #|function f(arguments) {
    #|  return arguments;
    #|}
    #|f(7);
  inspect(bytecode_compare(src), content="value:7")
}

///|
test "bytecode var arguments declaration preserves arguments object without initializer" {
  let src =
    #|function f() {
    #|  var before = arguments.length;
    #|  var arguments;
    #|  return before + ":" + arguments.length;
    #|}
    #|f(1, 2);
  inspect(bytecode_compare(src), content="value:2:2")
}

///|
test "bytecode var redeclaration of mapped parameter updates arguments object" {
  let src =
    #|function f(a) {
    #|  var a = 9;
    #|  return a + ":" + arguments[0];
    #|}
    #|f(1);
  inspect(bytecode_compare(src), content="value:9:9")
}

///|
test "bytecode arguments callee points at the compiled function" {
  let src =
    #|function f(n) {
    #|  if (n === 0) {
    #|    return "done";
    #|  }
    #|  return arguments.callee(n - 1);
    #|}
    #|f(2);
  inspect(bytecode_compare(src), content="value:done")
}

///|
test "bytecode array destructuring assignment swaps identifiers" {
  let src =
    #|var a = 1;
    #|var b = 2;
    #|[a, b] = [b, a];
    #|a + "," + b;
  inspect(bytecode_compare(src), content="value:2,1")
}

///|
test "bytecode object destructuring assignment handles rest properties" {
  let src =
    #|var a = 0;
    #|var rest;
    #|({ x: a, ...rest } = { x: 3, y: 4 });
    #|a + ":" + rest.y + "," + ("x" in rest);
  inspect(bytecode_compare(src), content="value:3:4,false")
}

///|
test "bytecode destructuring assignment updates function bindings" {
  let src =
    #|function f() {
    #|  var x = 0;
    #|  [x] = [3];
    #|  return x;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode destructuring assignment captures outer targets" {
  let src =
    #|function outer() {
    #|  var x = 0;
    #|  return function() {
    #|    [x] = [x + 1];
    #|    return x;
    #|  };
    #|}
    #|var f = outer();
    #|f() + "," + f();
  inspect(bytecode_compare(src), content="value:1,2")
}

///|
test "bytecode var destructuring declarations bind identifiers" {
  let src =
    #|var [a,,b] = [1, 2, 3];
    #|var { x: c, ...rest } = { x: 4, y: 5 };
    #|a + "," + b + "," + c + ":" + rest.y + "," + ("x" in rest);
  inspect(bytecode_compare(src), content="value:1,3,4:5,false")
}

///|
test "bytecode var destructuring declarations update function bindings" {
  let src =
    #|function f(a) {
    #|  var [a] = [3];
    #|  return a;
    #|}
    #|f(1);
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode var destructuring declarations can be captured" {
  let src =
    #|function outer() {
    #|  var [x] = [4];
    #|  return function() { return x; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:4")
}

///|
test "bytecode destructuring plan preserves nested values and RHS identity" {
  let src =
    #|var rhs = { outer: { inner: 7 }, keep: 8, extra: 9 };
    #|var value;
    #|var rest;
    #|value = ({ outer: { inner: value }, ...rest } = rhs);
    #|value === rhs && value.outer.inner + ":" + rest.keep + ":" + rest.extra;
  inspect(bytecode_compare(src), content="value:7:8:9")
}

///|
test "bytecode destructuring plan preserves holes and iterator close order" {
  let src =
    #|var trace = "";
    #|var step = 0;
    #|var iterable = {};
    #|iterable[Symbol.iterator] = function() {
    #|  return {
    #|    next: function() { step = step + 1; trace = trace + "s"; return { value: step, done: step > 3 }; },
    #|    return: function() { trace = trace + "c"; return {}; }
    #|  };
    #|};
    #|var a;
    #|var b;
    #|[a, , b] = iterable;
    #|trace + ":" + a + ":" + b;
  inspect(bytecode_compare(src), content="value:sssc:1:3")
}

///|
test "bytecode empty destructuring plan still acquires and closes iterator" {
  let src =
    #|var trace = "";
    #|var iterable = {};
    #|iterable[Symbol.iterator] = function() {
    #|  trace = trace + "i";
    #|  return { next: function() { trace = trace + "n"; return { done: true }; }, return: function() { trace = trace + "r"; return {}; } };
    #|};
    #|[] = iterable;
    #|trace;
  inspect(bytecode_compare(src), content="value:ir")
}

///|
test "bytecode destructuring plan preserves proxy rest order and symbols" {
  let src =
    #|var trace = [];
    #|var symbol = Symbol("s");
    #|var target = { a: 1, b: 2 };
    #|target[symbol] = 3;
    #|var source = new Proxy(target, {
    #|  get: function(t, key) { trace.push("get:" + String(key)); return t[key]; },
    #|  ownKeys: function(t) { trace.push("ownKeys"); return Reflect.ownKeys(t); },
    #|  getOwnPropertyDescriptor: function(t, key) { trace.push("desc:" + String(key)); return Object.getOwnPropertyDescriptor(t, key); }
    #|});
    #|var a;
    #|var rest;
    #|({ a: a, ...rest } = source);
    #|trace.join("|") + ":" + a + ":" + rest.b + ":" + rest[symbol];
  inspect(
    bytecode_compare(src),
    content="value:get:a|ownKeys|desc:b|get:b|desc:Symbol(s)|get:Symbol(s):1:2:3",
  )
}

///|
test "bytecode destructuring plan delegates binding errors to runtime" {
  inspect(
    bytecode_compare(
      "var rhs = [1]; [missing_plan_name] = rhs; typeof missing_plan_name + ':' + missing_plan_name;",
    ),
    content="value:number:1",
  )
  inspect(
    bytecode_compare("\"use strict\"; [strict_plan_name] = [1];"),
    content="throw:ReferenceError: strict_plan_name is not defined",
  )
  inspect(
    bytecode_compare("[tdz_plan_name] = [1]; let tdz_plan_name;"),
    content="throw:ReferenceError: Cannot access 'tdz_plan_name' before initialization",
  )
  inspect(
    bytecode_compare("const const_plan_name = 0; [const_plan_name] = [1];"),
    content="throw:TypeError: Assignment to constant variable 'const_plan_name'",
  )
}

///|
test "bytecode destructuring plan closes iterators on abrupt assignment" {
  let assignment_src =
    #|var assignment_trace = "";
    #|var assignment_iterable = {};
    #|assignment_iterable[Symbol.iterator] = function() {
    #|  return {
    #|    next: function() { console.log("next"); return { value: 1, done: false }; },
    #|    return: function() { console.log("return"); return {}; }
    #|  };
    #|};
    #|const assignment_target = 0;
    #|[assignment_target] = assignment_iterable;
  inspect(
    bytecode_compare_with_output(assignment_src),
    content="throw:TypeError: Assignment to constant variable 'assignment_target'; output:next|return",
  )

  let next_src =
    #|var next_iterable = {};
    #|next_iterable[Symbol.iterator] = function() {
    #|  return {
    #|    next: function() { console.log("next"); throw new Error("next"); },
    #|    return: function() { console.log("return"); return {}; }
    #|  };
    #|};
    #|var next_target;
    #|[next_target] = next_iterable;
  inspect(
    bytecode_compare_with_output(next_src),
    content="throw:Error: next; output:next",
  )
}

///|
test "bytecode console log writes through shared host output helper" {
  let src =
    #|console.log(1, "two");
    #|console.log(true);
  inspect(
    bytecode_compare_with_output(src),
    content="value:undefined; output:1 two|true",
  )
}

///|
test "bytecode console member expression returns callable log function" {
  let src =
    #|var log = console.log;
    #|log("saved");
    #|"done";
  inspect(bytecode_compare_with_output(src), content="value:done; output:saved")
}

///|
test "bytecode console warn matches ordinary interpreter method behavior" {
  let src =
    #|console.warn(1);
  inspect(bytecode_compare(src), content="value:undefined")
}

///|
test "bytecode captured vars use environment-backed slots" {
  let src =
    #|function outer(a) {
    #|  var b = a;
    #|  return function() { return b; };
    #|}
    #|outer(1)();
  inspect(bytecode_compare(src), content="value:1")
}

///|
test "bytecode captured params use environment-backed slots" {
  let src =
    #|function outer(a) {
    #|  function read() { return a; }
    #|  a = a + 1;
    #|  return read();
    #|}
    #|outer(1);
  inspect(bytecode_compare(src), content="value:2")
}

///|
test "bytecode closure captures parent binding" {
  let src =
    #|function makeCounter(start) {
    #|  var count = start;
    #|  return function() {
    #|    count = count + 1;
    #|    return count;
    #|  };
    #|}
    #|var counter = makeCounter(2);
    #|counter();
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode hoists function body lexical bindings before execution" {
  let src =
    #|var x = 2;
    #|function f() {
    #|  return x;
    #|  let x = 1;
    #|}
    #|f();
  inspect(
    bytecode_compare(src),
    content="throw:ReferenceError: Cannot access 'x' before initialization",
  )
}

///|
test "bytecode direct eval runs in caller environment" {
  let src =
    #|function f() {
    #|  var x = 1;
    #|  var result = eval("x = x + 2; x;");
    #|  return result + ":" + x;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:3:3")
}

///|
test "bytecode direct eval var declarations leak to caller var scope" {
  let src =
    #|function f() {
    #|  eval("var y = 4;");
    #|  return y;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:4")
}

///|
test "bytecode direct eval respects shadowed eval bindings" {
  let src =
    #|function f() {
    #|  var eval = function(code) { return "shadow:" + code; };
    #|  return eval("x");
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:shadow:x")
}

///|
test "bytecode direct eval supports spread arguments" {
  let src =
    #|function f() {
    #|  var x = 1;
    #|  eval(...["x = 5"]);
    #|  return x;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:5")
}

///|
test "bytecode direct eval can read caller arguments object" {
  let src =
    #|function f(a) {
    #|  return eval("arguments[0]");
    #|}
    #|f(6);
  inspect(bytecode_compare(src), content="value:6")
}

///|
test "bytecode direct eval inherits caller strictness" {
  let src =
    #|function f() {
    #|  "use strict";
    #|  eval("var y = 2;");
    #|  return typeof y;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:undefined")
}

///|
test "bytecode strict direct eval keeps global var declarations isolated" {
  let src =
    #|"use strict";
    #|eval("var strict_eval_global = 7;");
    #|strict_eval_global = 9;
  inspect(
    bytecode_compare(src),
    content="throw:ReferenceError: strict_eval_global is not defined",
  )
}

///|
test "bytecode direct eval stops super context at ordinary functions" {
  let property_src =
    #|var obj = {
    #|  property: function() { eval("super.value"); }
    #|};
    #|obj.property();
  inspect(
    bytecode_compare(property_src),
    content="throw:SyntaxError: 'super' property access is not allowed here — eval source contains super.x outside a method",
  )
  let nested_src =
    #|var obj = {
    #|  method() {
    #|    function nested() { eval("super.value"); }
    #|    nested();
    #|  }
    #|};
    #|obj.method();
  inspect(
    bytecode_compare(nested_src),
    content="throw:SyntaxError: 'super' property access is not allowed here — eval source contains super.x outside a method",
  )
  let arrow_src =
    #|var proto = { value: 42 };
    #|var obj = {
    #|  __proto__: proto,
    #|  method() { return (() => eval("super.value"))(); }
    #|};
    #|obj.method();
  inspect(bytecode_compare(arrow_src), content="value:42")
}

///|
test "bytecode nested direct eval can update outer bindings" {
  let src =
    #|function outer() {
    #|  var x = 1;
    #|  function inner() { eval("x = 7"); }
    #|  inner();
    #|  return x;
    #|}
    #|outer();
  inspect(bytecode_compare(src), content="value:7")
}

///|
test "bytecode block var declarations bind in the outer scope" {
  let src =
    #|var x = 1;
    #|{
    #|  var x = 2;
    #|}
    #|x;
  inspect(bytecode_compare(src), content="value:2")
}

///|
test "bytecode block var declarations use function-local slots" {
  let src =
    #|function f() {
    #|  {
    #|    var x = 3;
    #|  }
    #|  return x;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:3")
}

///|
test "bytecode block var declaration completion matches interpreter" {
  inspect(bytecode_compare("{ var x = 1; }"), content="value:undefined")
  inspect(bytecode_compare("{ var x = 1; 'done'; }"), content="value:done")
  inspect(bytecode_compare("{ 'before'; var x = 1; }"), content="value:before")
}

///|
test "bytecode block var declarations can be captured" {
  let src =
    #|function outer() {
    #|  {
    #|    var x = 4;
    #|  }
    #|  return function() { return x; };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:4")
}

///|
test "bytecode control-flow var declarations preserve prior completion" {
  let src =
    #|if (true) {
    #|  1;
    #|  var x = 2;
    #|}
  inspect(bytecode_compare(src), content="value:1")
}

///|
test "bytecode control-flow var declarations are hoisted when skipped" {
  let src =
    #|var before = typeof x;
    #|if (false) {
    #|  var x = 2;
    #|}
    #|before + "," + x;
  inspect(bytecode_compare(src), content="value:undefined,undefined")
}

///|
test "bytecode loop var declarations use function-local slots" {
  let src =
    #|function f() {
    #|  var i = 0;
    #|  while (i < 3) {
    #|    var x = i;
    #|    i = i + 1;
    #|  }
    #|  return x;
    #|}
    #|f();
  inspect(bytecode_compare(src), content="value:2")
}

///|
test "bytecode control-flow var declarations can be captured" {
  let src =
    #|function outer(flag) {
    #|  if (flag) {
    #|    var x = 4;
    #|  }
    #|  return function() { return x; };
    #|}
    #|outer(true)() + "," + outer(false)();
  inspect(bytecode_compare(src), content="value:4,undefined")
}

///|
test "bytecode for-in assignment iterates enumerable keys" {
  let src =
    #|var obj = { a: 1, b: 2 };
    #|var k = "";
    #|var out = "";
    #|for (k in obj) {
    #|  out = out + k + obj[k];
    #|}
    #|out + ":" + k;
  inspect(bytecode_compare(src), content="value:a1b2:b")
}

///|
test "bytecode for-in assignment reuses runtime key enumeration" {
  let src =
    #|var proto = { p: 3 };
    #|var obj = { a: 1 };
    #|Object.defineProperty(obj, "hidden", { value: 2, enumerable: false });
    #|Object.setPrototypeOf(obj, proto);
    #|var k;
    #|var out = "";
    #|for (k in obj) {
    #|  out = out + k;
    #|}
    #|out;
  inspect(bytecode_compare(src), content="value:ap")
}

///|
test "bytecode for-in assignment supports break continue and completion" {
  let src =
    #|var obj = { a: 1, b: 2, c: 3 };
    #|var k;
    #|var out = "";
    #|for (k in obj) {
    #|  out = out + k;
    #|  if (k === "a") continue;
    #|  "body";
    #|  if (k === "b") break;
    #|  out = out + "x";
    #|}
  inspect(bytecode_compare(src), content="value:body")
}

///|
test "bytecode for-in assignment captures outer target and object" {
  let src =
    #|function outer() {
    #|  var obj = { a: 1 };
    #|  var k = "";
    #|  return function() {
    #|    for (k in obj) {}
    #|    return k;
    #|  };
    #|}
    #|outer()();
  inspect(bytecode_compare(src), content="value:a")
}

///|
test "bytecode for-in member assignment writes each key through property assignment" {
  let src =
    #|var target = { last: "" };
    #|for (target.last in { a: 1, b: 2 }) {
    #|}
    #|target.last;
  inspect(bytecode_compare(src), content="value:b")
}

///|
test "bytecode for-in computed assignment preserves target evaluation order" {
  let src =
    #|var log = "";
    #|var target = {};
    #|function getTarget() { log = log + "t"; return target; }
    #|function getKey() { log = log + "k"; return "slot"; }
    #|for (getTarget()[getKey()] in { a: 1, b: 2 }) {
    #|  log = log + target.slot;
    #|}
    #|log + ":" + target.slot;
  inspect(bytecode_compare(src), content="value:tkatkb:b")
}

///|
test "bytecode for-in computed assignment captures outer target and key" {
  let src =
    #|function outer() {
    #|  var target = {};
    #|  var key = "slot";
    #|  return function(src) {
    #|    for (target[key] in src) {}
    #|    return target.slot;
    #|  };
    #|}
    #|outer()({ x: 1 });
  inspect(bytecode_compare(src), content="value:x")
}

///|
test "bytecode for-in destructuring assignment targets receive keys" {
  let src =
    #|var first = "";
    #|var second = "";
    #|for ([first, second] in { ab: 1, cd: 2 }) {
    #|}
    #|first + second;
  inspect(bytecode_compare(src), content="value:cd")
}

///|
test "bytecode for-in destructuring assignment supports loop control completion" {
  let src =
    #|var first = "";
    #|for ([first] in { ab: 1, cd: 2 }) {
    #|  "body";
    #|  break;
    #|}
  inspect(bytecode_compare(src), content="value:body")
}

///|
test "bytecode for-in destructuring assignment captures outer targets" {
  let src =
    #|function outer() {
    #|  var first = "";
    #|  return function(src) {
    #|    for ([first] in src) {}
    #|    return first;
    #|  };
    #|}
    #|outer()({ xy: 1 });
  inspect(bytecode_compare(src), content="value:x")
}

///|
test "bytecode in operator finds own array index property" {
  let src =
    #|var xs = [10];
    #|0 in xs;
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode in operator walks array prototype chain" {
  let src =
    #|"push" in [];
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode in operator rejects primitive rhs like interpreter" {
  let src =
    #|"x" in 1;
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Cannot use 'in' operator to search for 'x' in number",
  )
}

///|
test "bytecode instanceof uses runtime prototype chain semantics" {
  let src =
    #|function C() {}
    #|var o = new C();
    #|o instanceof C;
  inspect(bytecode_compare(src), content="value:true")
}

///|
test "bytecode instanceof returns false for primitive lhs" {
  let src =
    #|1 instanceof function() {};
  inspect(bytecode_compare(src), content="value:false")
}

///|
test "bytecode instanceof reuses runtime rhs error semantics" {
  let src =
    #|({}) instanceof {};
  inspect(
    bytecode_compare(src),
    content="throw:TypeError: Right-hand side of 'instanceof' is not callable",
  )
}

///|
test "bytecode instanceof honors Symbol.hasInstance" {
  let src =
    #|var C = {};
    #|C[Symbol.hasInstance] = function(value) { return value === 7; };
    #|(7 instanceof C) + "," + (8 instanceof C);
  inspect(bytecode_compare(src), content="value:true,false")
}

///|
test "bytecode closure factory workload" {
  inspect(
    bytecode_compare(BYTECODE_CLOSURE_FACTORY_PROGRAM),
    content="value:500500",
  )
}

///|
test "bytecode pipeline evaluate workload" {
  inspect(
    bytecode_compare(BYTECODE_PIPELINE_EXEC_PROGRAM),
    content="value:500500",
  )
}

///|
// Fast-path regression: sloppy-mode duplicate params use last-wins semantics.
// The fast path iterates params forward so the second occurrence overwrites the
// first in the locals array — matching the slow path's env.assign last-wins.
test "bytecode call frame fast path duplicate param last wins" {
  let src =
    #|(function(a, a) { return a; })(1, 2);
  inspect(bytecode_compare(src), content="value:2")
}

///|
// Fast-path regression: params that are captured (env-slot) must still reach
// the closure through the env; only uncaptured params go via direct array write.
test "bytecode call frame fast path captured param via closure" {
  let src =
    #|(function(a) { return (function() { return a; })(); })(42);
  inspect(bytecode_compare(src), content="value:42")
}

///|
test "bytecode object literal shorthand does not infer function name" {
  let src =
    #|const __proto__ = (0, function() {});
    #|const f = (0, function() {});
    #|const o1 = { __proto__, f };
    #|const o2 = { ...{}, __proto__, f };
    #|const o3 = { f: (0, function() {}) };
    #|const o4 = { f: function() {} };
    #|(o1.__proto__.name === "") + "," +
    #|  (o1.f.name === "") + "," +
    #|  (o2.__proto__.name === "") + "," +
    #|  (o2.f.name === "") + "," +
    #|  (o3.f.name === "") + "," +
    #|  (o4.f.name === "f");
  inspect(bytecode_compare(src), content="value:true,true,true,true,true,true")
}
