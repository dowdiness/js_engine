///|
/// Canonical ECMA-262 Promise abstract operations, independent of mutable
/// global properties (`globalThis.Promise`, `Promise.resolve`, `Promise.prototype.then`).

///|
/// Create an intrinsic Promise capability (`Promise`, `resolve`, `reject`)
/// using the realm's `%Promise.prototype%`.
pub fn new_intrinsic_promise_capability(
  interp : Interpreter,
  realm_state? : RealmState,
) -> (Value, Value, Value) {
  let realm = realm_state.unwrap_or(interp.realm_state)
  let data = new_promise_data()
  data.prototype = realm.promise_prototype
  let (resolve, reject) = create_resolving_functions(interp, data)
  (Promise(data), resolve, reject)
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
  let data = new_promise_data()
  data.prototype = realm.promise_prototype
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
  on_fulfilled : Value?,
  on_rejected : Value?,
  capability~ : (Value, Value)? = None,
) -> Unit {
  let fulfill_reaction : PromiseReaction = {
    handler: on_fulfilled,
    capability,
    reaction_type: Fulfill,
  }
  let reject_reaction : PromiseReaction = {
    handler: on_rejected,
    capability,
    reaction_type: Reject,
  }
  interp.mark_promise_handled(promise_data)
  match promise_data.state {
    Pending => {
      promise_data.fulfill_reactions.push(fulfill_reaction)
      promise_data.reject_reactions.push(reject_reaction)
    }
    Fulfilled =>
      enqueue_promise_reaction_job(
        interp,
        fulfill_reaction,
        promise_data.result,
      )
    Rejected =>
      enqueue_promise_reaction_job(interp, reject_reaction, promise_data.result)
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
  perform_promise_then(interp, promise_data, Some(on_fulfill), Some(on_reject))
}

///|
/// Create an already-fulfilled intrinsic Promise using the realm's `%Promise.prototype%`.
fn make_fulfilled_intrinsic_promise(
  interp : Interpreter,
  value : Value,
) -> Value {
  let promise_data = new_promise_data()
  promise_data.prototype = interp.realm_state.promise_prototype
  fulfill_promise(interp, promise_data, value)
  Promise(promise_data)
}

///|
/// Create an already-rejected intrinsic Promise using the realm's `%Promise.prototype%`.
fn make_rejected_intrinsic_promise(
  interp : Interpreter,
  reason : Value,
) -> Value {
  let promise_data = new_promise_data()
  promise_data.prototype = interp.realm_state.promise_prototype
  reject_promise(interp, promise_data, reason)
  Promise(promise_data)
}
