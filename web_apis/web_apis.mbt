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
pub struct Console {
  priv entries : Array[ConsoleOutput]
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
    let parts = args.map(value => value.to_display_string())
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
    if args.length() == 0 || !args[0].is_truthy() {
      let parts : Array[String] = []
      if args.length() < 2 {
        parts.push("Assertion failed")
      } else {
        match args[1].kind() {
          @js_engine.ValueKind::String =>
            parts.push("Assertion failed: " + args[1].to_display_string())
          _ => {
            parts.push("Assertion failed")
            parts.push(args[1].to_display_string())
          }
        }
        for i = 2; i < args.length(); i = i + 1 {
          parts.push(args[i].to_display_string())
        }
      }
      emit(ConsoleOutputKind::Error, parts.join(" "))
    }
    ctx.realm().undefined()
  })
  realm["console"] = console_obj
  { entries, }
}

///|
priv struct TimerEntry {
  id : Int32
  callback : @js_engine.Value
  args : Array[@js_engine.Value]
  delay : Int32
  period : Int32
  is_interval : Bool
  insertion_order : Int32
}

///|
/// Handle to a WHATWG HTML Timer installation (`setTimeout`, `clearTimeout`,
/// `setInterval`, `clearInterval`) on a `@js_engine.Realm`.
pub struct Timers {
  priv realm : @js_engine.Realm
  priv queue : Array[TimerEntry]
  priv cancelled : Map[Int32, Bool]
  priv mut next_id : Int32
  priv mut next_order : Int32
}

///|
fn Timers::schedule(
  self : Timers,
  callback : @js_engine.Value,
  extra_args : Array[@js_engine.Value],
  delay : Int32,
  period : Int32,
  is_interval : Bool,
) -> Int32 {
  let id = self.next_id
  self.next_id += 1
  self.cancelled.remove(id)
  let order = self.next_order
  self.next_order += 1
  self.queue.push({
    id,
    callback,
    args: extra_args,
    delay,
    period,
    is_interval,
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
  let kept : Array[TimerEntry] = []
  for entry in self.queue {
    if !self.cancelled.contains(entry.id) {
      kept.push(entry)
    }
  }
  self.queue.clear()
  for entry in kept {
    self.queue.push(entry)
  }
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
    if candidate.delay < current.delay ||
      (
        candidate.delay == current.delay &&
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
  self.realm.check_budget()
  guard self.pop_earliest() is Some(entry) else { return false }
  let call_args : Array[&@js_engine.IntoValue] = []
  for a in entry.args {
    call_args.push(a)
  }
  ignore(entry.callback.call(call_args))
  ignore(self.realm.agent().drain_jobs())
  if entry.is_interval && !self.cancelled.contains(entry.id) {
    let order = self.next_order
    self.next_order += 1
    self.queue.push({
      id: entry.id,
      callback: entry.callback,
      args: entry.args,
      delay: entry.period,
      period: entry.period,
      is_interval: true,
      insertion_order: order,
    })
  }
  true
}

///|
/// Fire the next earliest timer callback and drain the Agent's Job Queue.
/// Returns `true` if a timer was executed, `false` if no timers were pending.
pub fn Timers::run_next(
  self : Timers,
  policy? : @js_engine.ExecutionPolicy,
) -> Bool raise @js_engine.EngineError {
  match policy {
    Some(p) => self.realm.with_policy(p, () => self.run_one_unscoped())
    None => self.run_one_unscoped()
  }
}

///|
/// Drain all pending timers (firing each callback followed by a Job Queue
/// checkpoint) until no uncancelled timers remain or `policy` terminates
/// execution.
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
    Some(p) => self.realm.with_policy(p, run_loop)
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
  ctx.realm().undefined()
}

///|
fn parse_timer_delay(args : Array[@js_engine.Value]) -> Int32 {
  if args.length() > 1 && args[1].kind() == @js_engine.ValueKind::Number {
    let n = args[1].as_number() catch { _ => return 0 }
    let d = n.to_int()
    if d < 0 {
      0
    } else {
      d
    }
  } else {
    0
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
    next_id: 1,
    next_order: 0,
  }
  let type_error_ctor = realm["TypeError"]
  realm.define_function("setTimeout", fn(ctx, args) raise {
    let callback = if args.length() > 0 {
      args[0]
    } else {
      ctx.realm().undefined()
    }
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
    let id = timers.schedule(callback, extra_args, delay, 0, false)
    @js_engine.IntoValue::into_value(id, ctx.realm())
  })
  realm.define_function("clearTimeout", fn(ctx, args) raise {
    if args.length() > 0 && args[0].kind() == @js_engine.ValueKind::Number {
      let n = args[0].as_number() catch { _ => return ctx.realm().undefined() }
      timers.cancel(n.to_int())
    }
    ctx.realm().undefined()
  })
  realm.define_function("setInterval", fn(ctx, args) raise {
    let callback = if args.length() > 0 {
      args[0]
    } else {
      ctx.realm().undefined()
    }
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
    let id = timers.schedule(callback, extra_args, delay, delay, true)
    @js_engine.IntoValue::into_value(id, ctx.realm())
  })
  realm.define_function("clearInterval", fn(ctx, args) raise {
    if args.length() > 0 && args[0].kind() == @js_engine.ValueKind::Number {
      let n = args[0].as_number() catch { _ => return ctx.realm().undefined() }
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
    let callback = if args.length() > 0 {
      args[0]
    } else {
      ctx.realm().undefined()
    }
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
