///|
/// Opaque policy and interruption controls for the staged bounded-evaluation
/// facade. Runtime owns their invariants; the root package is the consumer API.
pub using @runtime {
  type ExecutionPolicy,
  type ExecutionPolicyError,
  type InterruptionHandle,
}

///|
/// A persistent JavaScript realm for repeated evaluation and JSON calls.
pub struct Engine {
  priv interp : @interpreter.Interpreter
}

///|
pub fn Engine::Engine(annex_b~ : Bool = false) -> Engine {
  { interp: @interpreter.new_interpreter(annex_b~), }
}

///|
pub fn Engine::take_output(self : Engine) -> Array[String] {
  let output = self.interp.host.output.copy()
  self.interp.host.output.clear()
  output
}

///|
pub fn Engine::has_pending_microtasks(self : Engine) -> Bool {
  self.interp.host.microtask_queue.length() > 0
}

///|
pub fn Engine::has_pending_timers(self : Engine) -> Bool {
  self.interp.host.timer_queue.length() > 0
}

///|
/// Run a JavaScript module source and return its exports
/// The module is executed in strict mode and its exports are collected
pub fn run_module(
  source : String,
  annex_b~ : Bool = false,
) -> (Array[String], Map[String, @interpreter.Value]) raise Error {
  let interp = @interpreter.new_interpreter(annex_b~)
  let prog = @parser.parse(source, goal=@token.Module)
  let exports = interp.run_module(prog.stmts)
  interp.run_microtasks()
  interp.run_timers()
  (interp.host.output, exports)
}

///|
/// Run multiple modules with dependency resolution.
/// The runtime graph runner pre-registers every module specifier before
/// instantiation/evaluation, so callers do not need to order modules by
/// dependency. Returns the exports of the last module.
pub fn run_modules(
  modules : Array[(String, String)],
  annex_b~ : Bool = false,
) -> (Array[String], Map[String, @interpreter.Value]) raise Error {
  let interp = @interpreter.new_interpreter(annex_b~)
  let last_exports = interp.run_modules(modules)
  interp.run_microtasks()
  interp.run_timers()
  (interp.host.output, last_exports)
}
