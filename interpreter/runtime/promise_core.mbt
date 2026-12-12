///|
/// Enqueue a microtask to be executed when the current execution context completes.
/// This implements HostEnqueuePromiseJob from the ECMAScript spec.
pub fn Interpreter::enqueue_microtask(
  self : Interpreter,
  callback : Value,
  args : Array[Value],
) -> Unit {
  microtask_policy_enqueue(self.agent.job_queue, {
    callback,
    args,
    interp: Some(self),
  })
}

///|
/// A microtask-run failure paired with trustworthy callback provenance.
pub struct MicrotaskRunFailure {
  cause_ : Error
  source_identity_ : String?
  interp_ : Interpreter?
}

///|
fn MicrotaskRunFailure::MicrotaskRunFailure(
  cause : Error,
  source_identity : String?,
  interp : Interpreter?,
) -> MicrotaskRunFailure {
  { cause_: cause, source_identity_: source_identity, interp_: interp, }
}

///|
pub fn MicrotaskRunFailure::cause(self : MicrotaskRunFailure) -> Error {
  self.cause_
}

///|
pub fn MicrotaskRunFailure::source_identity(
  self : MicrotaskRunFailure,
) -> String? {
  self.source_identity_
}

///|
pub fn MicrotaskRunFailure::interp(self : MicrotaskRunFailure) -> Interpreter? {
  self.interp_
}

///|
fn drain_jobs_observed_impl(
  agent : AgentState,
  fallback_interp : Interpreter?,
  on_enter_realm : ((Interpreter) -> Unit)?,
) -> Result[Unit, MicrotaskRunFailure] raise Error {
  let policy = MicrotaskQueuePolicy(agent.job_queue)
  while true {
    match policy.readiness() {
      MicrotaskQueueEmpty => break
      MicrotaskObservationRequired => ()
    }
    errdefer policy.reject_dispatch_observation()
    match fallback_interp {
      Some(interp) => interp.observe_execution_step()
      None => agent.check_execution_step()
    }
    let task = match policy.select_next() {
      Some(task) => task
      None => fail("microtask queue readiness changed before selection")
    }
    // Call the callback with queued arguments. Applicable activation
    // observation belongs to call_value; queue dispatch must not charge it a
    // second time.
    match task.callback {
      Object(obj_data) =>
        match obj_data.callable {
          Some(_) =>
            match (task.interp, fallback_interp) {
              (Some(interp), _) | (None, Some(interp)) => {
                if on_enter_realm is Some(enter) {
                  enter(interp)
                }
                let loc = @token.Loc::default()
                let call_result = with_cleared_active_callee_realm(
                  interp.realm_state,
                  fn() {
                    observe_source_failure(interp.realm_state, fn() raise {
                      interp.call_value(
                        task.callback,
                        Undefined,
                        task.args,
                        loc,
                      )
                    })
                  },
                )
                match call_result {
                  Ok(_) => ()
                  Err(failure) => {
                    policy.fail_selected()
                    return Err(
                      MicrotaskRunFailure(
                        failure.cause(),
                        failure.source_identity(),
                        Some(interp),
                      ),
                    )
                  }
                }
              }
              (None, None) => ()
            }
          None => ()
        }
      _ => ()
    }
    policy.complete_selected()
  }
  policy.complete_drain()
  Ok(())
}

///|
/// Run all pending microtasks on this Agent's Job Queue while retaining
/// callback provenance and executing Realm on failure.
pub fn AgentState::drain_jobs_observed(
  self : AgentState,
  on_enter_realm? : (Interpreter) -> Unit,
) -> Result[Unit, MicrotaskRunFailure] raise Error {
  drain_jobs_observed_impl(self, None, on_enter_realm)
}

///|
/// Run all pending microtasks while retaining callback provenance on failure.
pub fn Interpreter::drain_jobs_observed(
  self : Interpreter,
) -> Result[Unit, MicrotaskRunFailure] raise Error {
  drain_jobs_observed_impl(self.agent, Some(self), None)
}

///|
/// Run all pending microtasks until the queue is empty.
/// This is called after each task (script execution) completes.
/// Implements the microtask checkpoint from WHATWG Event Loop spec.
pub fn Interpreter::drain_jobs(self : Interpreter) -> Unit raise Error {
  match self.drain_jobs_observed() {
    Ok(_) => ()
    Err(failure) => raise failure.cause()
  }
}

///|
/// ES object-like values that participate in thenable assimilation.
pub fn is_thenable_object_candidate(value : Value) -> Bool {
  match value {
    Object(_) | Array(_) | Map(_) | Set(_) | Promise(_) | Proxy(_) => true
    _ => false
  }
}

///|
/// Fulfill a promise with the given value.
/// Triggers all fulfill reactions as microtasks.
pub fn fulfill_promise(
  interp : Interpreter,
  promise_data : PromiseData,
  value : Value,
) -> Unit {
  // Can only transition from Pending
  guard promise_data.state is Pending else { return }
  promise_data.state = Fulfilled
  promise_data.result = value

  // Trigger all fulfill reactions
  for reaction in promise_data.fulfill_reactions {
    enqueue_promise_reaction_job(interp, reaction, value)
  }

  // Clear reaction queues
  promise_data.fulfill_reactions.clear()
  promise_data.reject_reactions.clear()
}

///|
/// Reject a promise with the given reason.
/// Triggers all reject reactions as microtasks.
pub fn reject_promise(
  interp : Interpreter,
  promise_data : PromiseData,
  reason : Value,
) -> Unit {
  // Can only transition from Pending
  guard promise_data.state is Pending else { return }
  promise_data.state = Rejected
  promise_data.result = reason

  // §27.2.1.9 HostPromiseRejectionTracker(promise, "reject") when unhandled
  if !promise_data.is_handled {
    interp.agent.notify_promise_rejection(Promise(promise_data), Reject)
  }

  // Trigger all reject reactions
  for reaction in promise_data.reject_reactions {
    enqueue_promise_reaction_job(interp, reaction, reason)
  }

  // Clear reaction queues
  promise_data.fulfill_reactions.clear()
  promise_data.reject_reactions.clear()
}

///|
/// Enqueue a promise reaction job (microtask).
/// This implements NewPromiseReactionJob from ECMAScript spec.
pub fn enqueue_promise_reaction_job(
  interp : Interpreter,
  reaction : PromiseReaction,
  argument : Value,
) -> Unit {
  // #745 still owns observation, selection, consumption, and FIFO. The
  // selected callback is a private one-shot executor callable; the queued
  // argument remains in the generic Microtask carrier.
  let job_callback = make_promise_reaction_job(interp, reaction)
  interp.enqueue_microtask(job_callback, [argument])
}

///|
/// Create resolve and reject capability functions for a promise.
/// Returns (resolve_func, reject_func).
pub fn create_resolving_functions(
  interp : Interpreter,
  promise_data : PromiseData,
) -> (Value, Value) {
  make_promise_resolving_functions(interp, promise_data)
}
