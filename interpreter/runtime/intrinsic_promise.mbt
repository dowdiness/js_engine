///|
/// Canonical ECMA-262 Promise abstract operations, independent of mutable
/// global properties (`globalThis.Promise`, `Promise.resolve`, `Promise.prototype.then`).

///|
/// Abstract PromiseCapability Record (§27.2.1.1).
/// Guarantees `resolve` and `reject` are callable functions.
pub struct PromiseCapability {
  priv promise : Value
  priv resolve : Value
  priv reject : Value
}

///|
/// Create an intrinsic PromiseCapability (`%Promise%`) using the realm's `%Promise.prototype%`.
pub fn PromiseCapability::intrinsic(
  interp : Interpreter,
  realm_state? : RealmState,
) -> PromiseCapability {
  let realm = realm_state.unwrap_or(interp.realm_state)
  let data = new_promise_data(prototype?=realm.promise_prototype)
  let (resolve, reject) = create_resolving_functions(interp, data)
  { promise: Promise(data), resolve, reject, }
}

///|
/// Construct a PromiseCapability from a custom constructor's executor outputs (§27.2.1.5).
pub fn PromiseCapability::from_custom(
  promise~ : Value,
  resolve~ : Value,
  reject~ : Value,
) -> PromiseCapability raise Error {
  guard is_function_value(resolve) else {
    raise @errors.TypeError(message="Promise resolve function is not callable")
  }
  guard is_function_value(reject) else {
    raise @errors.TypeError(message="Promise reject function is not callable")
  }
  { promise, resolve, reject, }
}

///|
pub fn PromiseCapability::promise(self : PromiseCapability) -> Value {
  self.promise
}

///|
pub fn PromiseCapability::resolve_fn(self : PromiseCapability) -> Value {
  self.resolve
}

///|
pub fn PromiseCapability::reject_fn(self : PromiseCapability) -> Value {
  self.reject
}

///|
/// §27.2.4.7.1 PromiseResolve(%Promise%, x).
/// Returns `x`'s internal PromiseData directly when `x` is a native Promise
/// whose `constructor` is %Promise%; otherwise wraps `x` in a new intrinsic Promise.
fn promise_resolve_intrinsic(
  interp : Interpreter,
  value : Value,
  realm_state? : RealmState,
) -> PromiseData raise Error {
  let realm = realm_state.unwrap_or(interp.realm_state)
  let loc = @token.Loc::default()
  if value is Value::Promise(data) {
    match realm.promise_constructor {
      Some(intrinsic_ctor) => {
        let ctor = interp.get_property(value, "constructor", loc)
        if strict_equal(ctor, intrinsic_ctor) {
          return data
        }
      }
      None => return data
    }
  }
  let data = new_promise_data(prototype?=realm.promise_prototype)
  let (resolve, _) = create_resolving_functions(interp, data)
  let _ = interp.call_value(resolve, Undefined, [value], loc)
  data
}

///|
/// §27.2.5.4.1 PerformPromiseThen(promise, onFulfilled, onRejected [, resultCapability]).
/// Single source of truth for attaching fulfill/reject reactions to a native Promise.
pub fn perform_promise_then(
  interp : Interpreter,
  promise_data : PromiseData,
  on_fulfilled? : Value,
  on_rejected? : Value,
  capability? : PromiseCapability,
) -> Unit {
  let (fulfill_reaction, reject_reaction) : (PromiseReaction?, PromiseReaction?) = match
    capability {
    Some(cap) =>
      (
        Some(
          Chained(
            handler=on_fulfilled,
            resolve=cap.resolve,
            reject=cap.reject,
            kind=Fulfill,
          ),
        ),
        Some(
          Chained(
            handler=on_rejected,
            resolve=cap.resolve,
            reject=cap.reject,
            kind=Reject,
          ),
        ),
      )
    None =>
      (
        on_fulfilled.map(fn(handler) { Observe(handler~) }),
        on_rejected.map(fn(handler) { Observe(handler~) }),
      )
  }
  interp.mark_promise_handled(promise_data)
  match promise_data.state {
    Pending(fulfill_reactions~, reject_reactions~) => {
      if fulfill_reaction is Some(reaction) {
        fulfill_reactions.push(reaction)
      }
      if reject_reaction is Some(reaction) {
        reject_reactions.push(reaction)
      }
    }
    Fulfilled(value) =>
      if fulfill_reaction is Some(reaction) {
        enqueue_promise_reaction_job(interp, reaction, value)
      }
    Rejected(reason) =>
      if reject_reaction is Some(reaction) {
        enqueue_promise_reaction_job(interp, reaction, reason)
      }
  }
}

///|
/// §27.7.5.3 Await(value): PromiseResolve(%Promise%, value) followed by
/// PerformPromiseThen without a result capability.
pub fn await_intrinsic_promise(
  interp : Interpreter,
  value : Value,
  on_fulfill : Value,
  on_reject : Value,
  realm_state? : RealmState,
) -> Unit raise Error {
  let promise_data = promise_resolve_intrinsic(interp, value, realm_state?)
  perform_promise_then(
    interp,
    promise_data,
    on_fulfilled=on_fulfill,
    on_rejected=on_reject,
  )
}

///|
/// Create an already-fulfilled intrinsic Promise using the realm's `%Promise.prototype%`.
fn make_fulfilled_intrinsic_promise(
  interp : Interpreter,
  value : Value,
) -> Value {
  let promise_data = new_promise_data(
    prototype?=interp.realm_state.promise_prototype,
  )
  fulfill_promise(interp, promise_data, value)
  Promise(promise_data)
}

///|
/// Create an already-rejected intrinsic Promise using the realm's `%Promise.prototype%`.
fn make_rejected_intrinsic_promise(
  interp : Interpreter,
  reason : Value,
) -> Value {
  let promise_data = new_promise_data(
    prototype?=interp.realm_state.promise_prototype,
  )
  reject_promise(interp, promise_data, reason)
  Promise(promise_data)
}
