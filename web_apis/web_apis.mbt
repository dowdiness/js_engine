///|
/// Public WHATWG Web Platform APIs (`console`, `setTimeout`/`clearTimeout`,
/// `setInterval`/`clearInterval`, `queueMicrotask`) layered purely on top of
/// the ECMA-262 `@js_engine.Realm` embedding API.

///|
/// Output severity level emitted by `console` methods.
#derive(Eq, Debug)
pub(all) enum ConsoleOutputKind {
  Log
  Debug
  Info
  Warn
  Error
}

///|
pub impl Show for ConsoleOutputKind with fn output(self, logger) {
  let name = match self {
    Log => "Log"
    Debug => "Debug"
    Info => "Info"
    Warn => "Warn"
    Error => "Error"
  }
  logger.write_string(name)
}

///|
/// A single structured console message emitted by JavaScript.
#derive(Eq, Debug)
pub struct ConsoleOutput {
  kind : ConsoleOutputKind
  text : String
}

///|
pub impl Show for ConsoleOutput with fn output(self, logger) {
  logger.write_string("\{self.kind}: \{self.text}")
}

///|
/// Destination mode for `install_console`.
pub(all) enum ConsoleMode {
  Capture
  Sink((ConsoleOutputKind, String) -> Unit raise)
}

///|
/// Handle to a `console` installation on a `@js_engine.Realm`.
struct Console {
  entries : Array[ConsoleOutput]
}

///|
/// Return all captured console lines (text only) without clearing the buffer.
pub fn Console::output(self : Console) -> Array[String] {
  self.entries.map(entry => entry.text)
}

///|
/// Return all captured console lines (text only) and clear the buffer.
pub fn Console::take_output(self : Console) -> Array[String] {
  let out = self.entries.map(entry => entry.text)
  self.entries.clear()
  out
}

///|
/// Return all captured structured console entries and clear the buffer.
pub fn Console::take_entries(self : Console) -> Array[ConsoleOutput] {
  let out = self.entries.copy()
  self.entries.clear()
  out
}

///|
/// Discard all buffered console entries.
pub fn Console::clear(self : Console) -> Unit {
  self.entries.clear()
}

///|
fn make_console_method(
  realm : @js_engine.Realm,
  name : String,
  kind : ConsoleOutputKind,
  emit : (ConsoleOutputKind, String) -> Unit raise,
) -> @js_engine.Value raise @js_engine.EngineError {
  realm.create_function(name~, fn(ctx, args) raise {
    let parts = args.map(value => value.to_string())
    emit(kind, parts.join(" "))
    ctx.realm().undefined()
  })
}

///|
/// Install the WHATWG Console Standard `console` object onto `realm`.
pub fn install_console(
  realm : @js_engine.Realm,
  mode~ : ConsoleMode = ConsoleMode::Capture,
) -> Console raise @js_engine.EngineError {
  let entries : Array[ConsoleOutput] = []
  let emit : (ConsoleOutputKind, String) -> Unit raise = match mode {
    Capture => fn(kind, text) { entries.push({ kind, text, }) }
    Sink(sink) => sink
  }
  let console_obj = realm.create_object()
  console_obj["log"] = make_console_method(realm, "log", Log, emit)
  console_obj["debug"] = make_console_method(realm, "debug", Debug, emit)
  console_obj["info"] = make_console_method(realm, "info", Info, emit)
  console_obj["warn"] = make_console_method(realm, "warn", Warn, emit)
  console_obj["error"] = make_console_method(realm, "error", Error, emit)
  console_obj["assert"] = realm.create_function(name="assert", fn(
    ctx,
    args,
  ) raise {
    match args {
      [cond, ..] if cond.is_truthy() => ()
      [] | [_] => emit(ConsoleOutputKind::Error, "Assertion failed")
      [_, msg, .. rest] => {
        let parts : Array[String] = match msg.kind() {
          @js_engine.ValueKind::String =>
            ["Assertion failed: " + msg.to_string()]
          _ => ["Assertion failed", msg.to_string()]
        }
        for arg in rest {
          parts.push(arg.to_string())
        }
        emit(ConsoleOutputKind::Error, parts.join(" "))
      }
    }
    ctx.realm().undefined()
  })
  realm["console"] = console_obj
  { entries, }
}

///|
const MAX_VIRTUAL_TIME : Int64 = 9223372036854775807L

///|
/// Largest IEEE-754 `Double` strictly less than `2^63`, keeping `Double::to_int64`
/// in range across native, JS, Wasm, and Wasm-GC targets.
const MAX_SAFE_INT64_DOUBLE : Double = 9223372036854774784.0

///|
fn saturating_add_nonneg(base : Int64, delta : Int64) -> Int64 {
  if delta >= MAX_VIRTUAL_TIME - base {
    MAX_VIRTUAL_TIME
  } else {
    base + delta
  }
}

///|
priv struct TimerEntry {
  id : Int32
  callback : @js_engine.Value
  args : Array[@js_engine.Value]
  deadline : Int64
  repeat_period : Int64?
  insertion_order : Int64
}

///|
/// Handle to a WHATWG HTML Timer installation (`setTimeout`, `clearTimeout`,
/// `setInterval`, `clearInterval`) on a `@js_engine.Realm`.
///
/// Timers are ordered by absolute virtual deadlines (`now + delay`) on an
/// internal monotonic millisecond clock, with insertion order breaking ties.
struct Timers {
  realm : @js_engine.Realm
  queue : Array[TimerEntry]
  cancelled : Map[Int32, Bool]
  mut now : Int64
  mut next_id : Int32
  mut next_order : Int64
}

///|
fn Timers::schedule(
  self : Timers,
  callback : @js_engine.Value,
  extra_args : Array[@js_engine.Value],
  delay : Int64,
  repeat_period : Int64?,
) -> Int32 {
  let id = self.next_id
  self.next_id += 1
  self.cancelled.remove(id)
  let order = self.next_order
  self.next_order += 1L
  let deadline = saturating_add_nonneg(self.now, delay)
  self.queue.push({
    id,
    callback,
    args: extra_args,
    deadline,
    repeat_period,
    insertion_order: order,
  })
  id
}

///|
fn Timers::cancel(self : Timers, id : Int32) -> Unit {
  self.cancelled[id] = true
}

///|
fn Timers::prune_cancelled(self : Timers) -> Unit {
  self.queue.retain(entry => !self.cancelled.contains(entry.id))
}

///|
fn Timers::pop_earliest(self : Timers) -> TimerEntry? {
  self.prune_cancelled()
  if self.queue.length() == 0 {
    return None
  }
  let mut best_idx = 0
  for i = 1; i < self.queue.length(); i = i + 1 {
    let candidate = self.queue[i]
    let current = self.queue[best_idx]
    if candidate.deadline < current.deadline ||
      (
        candidate.deadline == current.deadline &&
        candidate.insertion_order < current.insertion_order
      ) {
      best_idx = i
    }
  }
  Some(self.queue.remove(best_idx))
}

///|
/// Return whether at least one uncancelled timer is queued.
pub fn Timers::has_pending(self : Timers) -> Bool {
  self.prune_cancelled()
  self.queue.length() > 0
}

///|
/// Return the number of uncancelled timers currently queued.
pub fn Timers::pending_count(self : Timers) -> Int32 {
  self.prune_cancelled()
  self.queue.length()
}

///|
/// Remove all pending timers.
pub fn Timers::clear(self : Timers) -> Unit {
  self.queue.clear()
  self.cancelled.clear()
}

///|
fn Timers::run_one_unscoped(self : Timers) -> Bool raise @js_engine.EngineError {
  if !self.has_pending() {
    return false
  }
  self.realm.agent().check_budget()
  guard self.pop_earliest() is Some(entry) else { return false }
  if entry.deadline > self.now {
    self.now = entry.deadline
  }
  let call_args : Array[&@js_engine.IntoValue] = []
  for a in entry.args {
    call_args.push(a)
  }
  ignore(entry.callback.call(call_args))
  ignore(self.realm.agent().drain_jobs())
  if entry.repeat_period is Some(period) && !self.cancelled.contains(entry.id) {
    let order = self.next_order
    self.next_order += 1L
    self.queue.push({
      ..entry,
      deadline: saturating_add_nonneg(self.now, period),
      insertion_order: order,
    })
  }
  true
}

///|
/// Fire the timer with the earliest absolute virtual deadline (breaking ties by
/// insertion order), advance the scheduler's monotonic virtual clock to that
/// deadline, and drain the Agent's Job Queue. Returns `true` if a timer was
/// executed, `false` if no timers were pending.
pub fn Timers::run_next(
  self : Timers,
  policy? : @js_engine.ExecutionPolicy,
) -> Bool raise @js_engine.EngineError {
  match policy {
    Some(p) => self.realm.agent().with_policy(p, () => self.run_one_unscoped())
    None => self.run_one_unscoped()
  }
}

///|
/// Drain all pending timers in ascending absolute virtual-deadline order
/// (firing each callback followed by a Job Queue checkpoint) until no
/// uncancelled timers remain or `policy` terminates execution.
pub fn Timers::run_all(
  self : Timers,
  policy? : @js_engine.ExecutionPolicy,
) -> Unit raise @js_engine.EngineError {
  let run_loop = fn() raise @js_engine.EngineError {
    while self.run_one_unscoped() {
      ()
    }
  }
  match policy {
    Some(p) => self.realm.agent().with_policy(p, run_loop)
    None => run_loop()
  }
}

///|
fn throw_js_type_error(
  ctx : @js_engine.CallContext,
  type_error_ctor : @js_engine.Value,
  message : String,
) -> @js_engine.Value raise {
  let err_val = ctx.construct(type_error_ctor, [message])
  ctx.throw_value(err_val)
}

///|
fn parse_timer_delay(args : Array[@js_engine.Value]) -> Int64 {
  match args.get(1) {
    Some(arg) if arg.kind() == @js_engine.ValueKind::Number => {
      let n = arg.as_number() catch { _ => return 0L }
      if n.is_nan() || n <= 0.0 {
        0L
      } else if n >= MAX_SAFE_INT64_DOUBLE {
        MAX_VIRTUAL_TIME
      } else {
        n.to_int64()
      }
    }
    _ => 0L
  }
}

///|
/// Install the WHATWG HTML Timer APIs (`setTimeout`, `clearTimeout`,
/// `setInterval`, `clearInterval`) onto `realm`.
pub fn install_timers(
  realm : @js_engine.Realm,
) -> Timers raise @js_engine.EngineError {
  let timers : Timers = {
    realm,
    queue: [],
    cancelled: Map([]),
    now: 0L,
    next_id: 1,
    next_order: 0L,
  }
  let type_error_ctor = realm["TypeError"]
  realm.define_function("setTimeout", fn(ctx, args) raise {
    let callback = args.get(0).unwrap_or_else(() => ctx.realm().undefined())
    if callback.kind() != @js_engine.ValueKind::Function {
      return throw_js_type_error(
        ctx, type_error_ctor, "setTimeout requires a function as first argument",
      )
    }
    let delay = parse_timer_delay(args)
    let extra_args : Array[@js_engine.Value] = []
    for i = 2; i < args.length(); i = i + 1 {
      extra_args.push(args[i])
    }
    let id = timers.schedule(callback, extra_args, delay, None)
    @js_engine.IntoValue::into_value(id, ctx.realm())
  })
  realm.define_function("clearTimeout", fn(ctx, args) raise {
    if args.get(0) is Some(arg) && arg.kind() == @js_engine.ValueKind::Number {
      let n = arg.as_number() catch { _ => return ctx.realm().undefined() }
      timers.cancel(n.to_int())
    }
    ctx.realm().undefined()
  })
  realm.define_function("setInterval", fn(ctx, args) raise {
    let callback = args.get(0).unwrap_or_else(() => ctx.realm().undefined())
    if callback.kind() != @js_engine.ValueKind::Function {
      return throw_js_type_error(
        ctx, type_error_ctor, "setInterval requires a function as first argument",
      )
    }
    let delay = parse_timer_delay(args)
    let extra_args : Array[@js_engine.Value] = []
    for i = 2; i < args.length(); i = i + 1 {
      extra_args.push(args[i])
    }
    let id = timers.schedule(callback, extra_args, delay, Some(delay))
    @js_engine.IntoValue::into_value(id, ctx.realm())
  })
  realm.define_function("clearInterval", fn(ctx, args) raise {
    if args.get(0) is Some(arg) && arg.kind() == @js_engine.ValueKind::Number {
      let n = arg.as_number() catch { _ => return ctx.realm().undefined() }
      timers.cancel(n.to_int())
    }
    ctx.realm().undefined()
  })
  timers
}

///|
/// Install the WHATWG HTML `queueMicrotask` global function onto `realm`.
pub fn install_queue_microtask(
  realm : @js_engine.Realm,
) -> Unit raise @js_engine.EngineError {
  let type_error_ctor = realm["TypeError"]
  realm.define_function("queueMicrotask", fn(ctx, args) raise {
    let callback = args.get(0).unwrap_or_else(() => ctx.realm().undefined())
    if callback.kind() != @js_engine.ValueKind::Function {
      return throw_js_type_error(
        ctx, type_error_ctor, "queueMicrotask requires a function argument",
      )
    }
    ctx.realm().enqueue_job(callback)
    ctx.realm().undefined()
  })
}

///|
/// Install `console`, timers (`setTimeout`/`clearTimeout`/`setInterval`/`clearInterval`),
/// and `queueMicrotask` onto `realm`.
pub fn install_all(
  realm : @js_engine.Realm,
  console_mode~ : ConsoleMode = ConsoleMode::Capture,
) -> (Console, Timers) raise @js_engine.EngineError {
  let console = install_console(realm, mode=console_mode)
  let timers = install_timers(realm)
  install_queue_microtask(realm)
  (console, timers)
}
