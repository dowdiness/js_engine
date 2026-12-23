///|
/// Public, immutable policy inputs for an explicitly bounded evaluation.
/// Fields remain private so callers can only obtain validated values.
struct ExecutionPolicy {
  inner : @runtime.ExecutionPolicy
}

///|
/// Opaque validation details for an invalid bounded-evaluation policy.
struct ExecutionPolicyError {
  inner : @runtime.ExecutionPolicyError
}

///|
/// A monotonic, shared host interruption request.
struct InterruptionHandle {
  inner : @runtime.InterruptionHandle
}

///|
pub fn InterruptionHandle::InterruptionHandle() -> InterruptionHandle {
  { inner: @runtime.InterruptionHandle(), }
}

///|
pub fn InterruptionHandle::request(self : InterruptionHandle) -> Unit {
  self.inner.request()
}

///|
pub fn InterruptionHandle::is_requested(self : InterruptionHandle) -> Bool {
  self.inner.is_requested()
}

///|
pub fn ExecutionPolicy::new(
  step_budget : Int64,
  stack_depth_limit : Int64,
  interruption : InterruptionHandle,
) -> Result[ExecutionPolicy, ExecutionPolicyError] {
  match
    @runtime.ExecutionPolicy::new(
      step_budget,
      stack_depth_limit,
      interruption.inner,
    ) {
    Ok(inner) => Ok({ inner, })
    Err(inner) => Err({ inner, })
  }
}

///|
pub fn ExecutionPolicyError::parameter_code(
  self : ExecutionPolicyError,
) -> String {
  self.inner.parameter_code()
}

///|
pub fn ExecutionPolicyError::message(self : ExecutionPolicyError) -> String {
  self.inner.message()
}

///|
fn ExecutionPolicy::to_runtime(
  self : ExecutionPolicy,
) -> @runtime.ExecutionPolicy {
  self.inner
}
