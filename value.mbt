///|
/// An Agent/Realm-bound opaque JavaScript value handle (ECMA-262 §6.1).
#valtype
struct Value {
  realm : Realm
  raw : @runtime.Value
}

///|
/// ECMAScript language type classification for a `Value`.
#derive(Eq, Debug)
pub(all) enum ValueKind {
  Undefined
  Null
  Boolean
  Number
  String
  Symbol
  Object
  Function
}

///|
pub extend ValueKind with Eq::{equal, not_equal}

///|
pub extend ValueKind with @debug.Debug::{to_repr}

///|
pub impl Show for ValueKind with fn output(self, logger) {
  let code = match self {
    Undefined => "undefined"
    Null => "null"
    Boolean => "boolean"
    Number => "number"
    String => "string"
    Symbol => "symbol"
    Object => "object"
    Function => "function"
  }
  logger.write_string(code)
}

///|
pub extend ValueKind with Show::{output, to_string}

///|
/// Convert a MoonBit value into a Realm-bound JavaScript `Value`.
pub(open) trait IntoValue {
  fn into_value(Self, Realm) -> Value raise EngineError
}

///|
/// Extract a MoonBit value from a JavaScript `Value`.
pub(open) trait FromValue {
  fn from_value(Value) -> Self raise EngineError
}

///|
pub impl IntoValue for Value with fn into_value(self, realm) raise EngineError {
  realm.agent.require_same_agent(self)
  self
}

///|
pub impl IntoValue for Unit with fn into_value(_self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  realm.undefined()
}

///|
pub impl[T : IntoValue] IntoValue for T? with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  match self {
    Some(v) => v.into_value(realm)
    None => realm.undefined()
  }
}

///|
pub impl IntoValue for Bool with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  { realm, raw: @runtime.Bool(self), }
}

///|
/// Minimum IEEE-754 binary64 safe integer (`-(2^53 - 1)`, `Number.MIN_SAFE_INTEGER`).
pub const MIN_SAFE_INTEGER : Int64 = -9007199254740991L

///|
/// Maximum IEEE-754 binary64 safe integer (`2^53 - 1`, `Number.MAX_SAFE_INTEGER`).
pub const MAX_SAFE_INTEGER : Int64 = 9007199254740991L

///|
const MIN_INT32_DOUBLE : Double = -2147483648.0

///|
const MAX_INT32_DOUBLE : Double = 2147483647.0

///|
const MIN_SAFE_INTEGER_DOUBLE : Double = -9007199254740991.0

///|
const MAX_SAFE_INTEGER_DOUBLE : Double = 9007199254740991.0

///|
priv suberror IntegerConversionError {
  NotFinite(Double)
  NotInteger(Double)
  OutOfInt32Range(Double)
  OutOfSafeIntegerRange(Double)
  Int64OutsideSafeRange(Int64)
}

///|
fn IntegerConversionError::message(self : IntegerConversionError) -> String {
  match self {
    NotFinite(n) => "Cannot convert non-finite number \{n} to an integer"
    NotInteger(n) => "Cannot convert non-integer number \{n} to an integer"
    OutOfInt32Range(n) =>
      "Number \{n} is outside the Int32 range [-2147483648, 2147483647]"
    OutOfSafeIntegerRange(n) =>
      "Number \{n} is outside the IEEE-754 safe integer range [-9007199254740991, 9007199254740991]"
    Int64OutsideSafeRange(n) =>
      "Int64 \{n} is outside the IEEE-754 safe integer range [-9007199254740991, 9007199254740991]"
  }
}

///|
fn[T] raise_integer_conversion_error(
  realm : Realm,
  err : IntegerConversionError,
) -> T raise EngineError {
  raise ConversionFailed(
    make_diagnostic(
      kind=FailureKind::TypeError,
      message=err.message(),
      operation=Operation::Convert,
      phase=Phase::Conversion,
      integrity=EngineIntegrity::Reusable,
      retained_effects=RetainedEffects::None,
      pending_jobs=realm.agent.pending_jobs_snapshot(),
    ),
  )
}

///|
fn checked_int64_to_double(n : Int64) -> Double raise IntegerConversionError {
  if n < MIN_SAFE_INTEGER || n > MAX_SAFE_INTEGER {
    raise Int64OutsideSafeRange(n)
  }
  n.to_double()
}

///|
fn checked_double_to_int32(n : Double) -> Int32 raise IntegerConversionError {
  if n.is_nan() || n.is_inf() {
    raise NotFinite(n)
  }
  if n.trunc() != n {
    raise NotInteger(n)
  }
  if n < MIN_INT32_DOUBLE || n > MAX_INT32_DOUBLE {
    raise OutOfInt32Range(n)
  }
  n.to_int()
}

///|
fn checked_double_to_int64(n : Double) -> Int64 raise IntegerConversionError {
  if n.is_nan() || n.is_inf() {
    raise NotFinite(n)
  }
  if n.trunc() != n {
    raise NotInteger(n)
  }
  if n < MIN_SAFE_INTEGER_DOUBLE || n > MAX_SAFE_INTEGER_DOUBLE {
    raise OutOfSafeIntegerRange(n)
  }
  n.to_int64()
}

///|
pub impl IntoValue for Int32 with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  { realm, raw: @runtime.Number(self.to_double()), }
}

///|
pub impl IntoValue for Int64 with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  let n = checked_int64_to_double(self) catch {
    err => raise_integer_conversion_error(realm, err)
  }
  { realm, raw: @runtime.Number(n), }
}

///|
pub impl IntoValue for Double with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  { realm, raw: @runtime.Number(self), }
}

///|
pub impl IntoValue for String with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  { realm, raw: @runtime.String_(self), }
}

///|
pub impl IntoValue for Json with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  let raw = @runtime.json_to_realm_value(realm.interp.realm_state, self) catch {
    @runtime.JsonBridgeFailure(message) =>
      raise ConversionFailed(
        make_diagnostic(
          kind=FailureKind::TypeError,
          message~,
          operation=Operation::Convert,
          phase=Phase::Conversion,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=realm.agent.pending_jobs_snapshot(),
        ),
      )
  }
  { realm, raw, }
}

///|
pub impl[T : IntoValue] IntoValue for Array[T] with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  let elements : Array[@runtime.Value] = []
  for item in self {
    let val = item.into_value(realm)
    realm.agent.require_same_agent(val)
    elements.push(val.raw)
  }
  let proto = realm.interp.realm_state.get_array_proto()
  { realm, raw: @runtime.make_array_with_prototype(elements, proto), }
}

///|
pub impl[T : IntoValue] IntoValue for Map[String, T] with fn into_value(
  self,
  realm,
) raise EngineError {
  let obj = realm.create_object()
  for k, v in self {
    let val = v.into_value(realm)
    obj.set(k, val)
  }
  obj
}

///|
/// Convert a MoonBit `BytesView` into an ECMA-262 `ArrayBuffer` in `realm`.
pub impl IntoValue for BytesView with fn into_value(self, realm) raise EngineError {
  realm.agent.require_live(Operation::Convert)
  match @runtime.make_arraybuffer_from_bytes(realm.interp.realm_state, self) {
    Some(raw) => { realm, raw, }
    None =>
      raise ConversionFailed(
        make_diagnostic(
          kind=FailureKind::TypeError,
          message="ArrayBuffer allocation size is too large",
          operation=Operation::Convert,
          phase=Phase::Conversion,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=realm.agent.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
/// Convert a MoonBit `Bytes` into an ECMA-262 `ArrayBuffer` in `realm`.
pub impl IntoValue for Bytes with fn into_value(self, realm) raise EngineError {
  IntoValue::into_value(self[:], realm)
}

///|
pub impl FromValue for Value with fn from_value(value) raise EngineError {
  value
}

///|
pub impl FromValue for Unit with fn from_value(value) raise EngineError {
  value.realm.agent.require_live(Operation::Convert)
  match value.raw {
    @runtime.Undefined => ()
    _ => raise TypeMismatch(expected="undefined", actual=value.kind())
  }
}

///|
pub impl[T : FromValue] FromValue for T? with fn from_value(value) raise EngineError {
  value.realm.agent.require_live(Operation::Convert)
  match value.raw {
    @runtime.Undefined | @runtime.Null => None
    _ => Some(FromValue::from_value(value))
  }
}

///|
pub impl FromValue for Bool with fn from_value(value) raise EngineError {
  value.as_bool()
}

///|
pub impl FromValue for Int32 with fn from_value(value) raise EngineError {
  value.as_int()
}

///|
pub impl FromValue for Int64 with fn from_value(value) raise EngineError {
  value.as_int64()
}

///|
pub impl FromValue for Double with fn from_value(value) raise EngineError {
  value.as_number()
}

///|
pub impl FromValue for String with fn from_value(value) raise EngineError {
  value.as_string()
}

///|
pub impl FromValue for Json with fn from_value(value) raise EngineError {
  value.to_json()
}

///|
pub impl[T : FromValue] FromValue for Array[T] with fn from_value(value) raise EngineError {
  let items = value.to_array()
  let out : Array[T] = []
  for item in items {
    out.push(FromValue::from_value(item))
  }
  out
}

///|
pub impl[T : FromValue] FromValue for Map[String, T] with fn from_value(value) raise EngineError {
  let keys = value.own_keys()
  let out : Map[String, T] = Map([])
  for key in keys {
    out[key] = FromValue::from_value(value.get(key))
  }
  out
}

///|
/// Extract a copy of an ECMA-262 `ArrayBuffer`'s bytes into a MoonBit `Bytes`.
pub impl FromValue for Bytes with fn from_value(value) raise EngineError {
  value.realm.agent.require_live(Operation::Convert)
  match @runtime.extract_arraybuffer_bytes(value.raw) {
    Ok(bytes) => bytes
    Err(@runtime.NotArrayBuffer) =>
      raise TypeMismatch(expected="ArrayBuffer", actual=value.kind())
    Err(@runtime.Detached) =>
      raise ConversionFailed(
        make_diagnostic(
          kind=FailureKind::TypeError,
          message="Cannot convert a detached ArrayBuffer to Bytes",
          operation=Operation::Convert,
          phase=Phase::Conversion,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=value.realm.agent.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
/// Return the `Realm` associated with this `Value`.
pub fn Value::realm(self : Value) -> Realm {
  self.realm
}

///|
/// Return the ECMAScript language type of this `Value`.
pub fn Value::kind(self : Value) -> ValueKind {
  match self.raw {
    @runtime.Undefined => ValueKind::Undefined
    @runtime.Null => ValueKind::Null
    @runtime.Bool(_) => ValueKind::Boolean
    @runtime.Number(_) => ValueKind::Number
    @runtime.String_(_) => ValueKind::String
    @runtime.Symbol(_) => ValueKind::Symbol
    @runtime.Object(data) =>
      match data.kind {
        Callable(_) => ValueKind::Function
        _ => ValueKind::Object
      }
    @runtime.Proxy(data) =>
      if @runtime.is_callable(@runtime.Proxy(data)) {
        ValueKind::Function
      } else {
        ValueKind::Object
      }
    @runtime.Array(_)
    | @runtime.Map(_)
    | @runtime.Set(_)
    | @runtime.Promise(_) => ValueKind::Object
  }
}

///|
pub fn Value::is_undefined(self : Value) -> Bool {
  self.raw is @runtime.Undefined
}

///|
pub fn Value::is_null(self : Value) -> Bool {
  self.raw is @runtime.Null
}

///|
/// Return ECMAScript `ToBoolean(self)` without invoking JS code.
pub fn Value::is_truthy(self : Value) -> Bool {
  @runtime.is_truthy(self.raw)
}

///|
pub fn Value::as_bool(self : Value) -> Bool raise EngineError {
  self.realm.agent.require_live(Operation::Convert)
  match self.raw {
    @runtime.Bool(b) => b
    _ => raise TypeMismatch(expected="boolean", actual=self.kind())
  }
}

///|
pub fn Value::as_number(self : Value) -> Double raise EngineError {
  self.realm.agent.require_live(Operation::Convert)
  match self.raw {
    @runtime.Number(n) => n
    _ => raise TypeMismatch(expected="number", actual=self.kind())
  }
}

///|
/// Extract a finite, exact integer JavaScript `Number` in the `Int32` range
/// `[-2147483648, 2147483647]` (accepting `-0.0` as `0`).
pub fn Value::as_int(self : Value) -> Int32 raise EngineError {
  let n = self.as_number()
  checked_double_to_int32(n) catch {
    err => raise_integer_conversion_error(self.realm, err)
  }
}

///|
/// Extract a finite, exact integer JavaScript `Number` in the IEEE-754 safe
/// integer range `[MIN_SAFE_INTEGER, MAX_SAFE_INTEGER]` (accepting `-0.0` as `0L`).
pub fn Value::as_int64(self : Value) -> Int64 raise EngineError {
  let n = self.as_number()
  checked_double_to_int64(n) catch {
    err => raise_integer_conversion_error(self.realm, err)
  }
}

///|
pub fn Value::as_string(self : Value) -> String raise EngineError {
  self.realm.agent.require_live(Operation::Convert)
  match self.raw {
    @runtime.String_(s) => s
    _ => raise TypeMismatch(expected="string", actual=self.kind())
  }
}

///|
/// Convert this JavaScript `Value` into a MoonBit `Json` value.
pub fn Value::to_json(self : Value) -> Json raise EngineError {
  self.realm.agent.require_live(Operation::Convert)
  @runtime.realm_value_to_json(self.realm.interp.realm_state, self.raw) catch {
    @runtime.JsonBridgeFailure(message) =>
      raise ConversionFailed(
        make_diagnostic(
          kind=FailureKind::TypeError,
          message~,
          operation=Operation::Convert,
          phase=Phase::Conversion,
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=self.realm.agent.pending_jobs_snapshot(),
        ),
      )
  }
}

///|
pub impl Show for Value with fn output(self, logger) {
  logger.write_string(self.raw.to_string())
}

///|
pub extend Value with Show::{output, to_string}

///|
/// ECMAScript Strict Equality Comparison (`===`, §7.2.15).
pub fn Value::strict_equal(self : Value, other : Value) -> Bool {
  @runtime.strict_equal(self.raw, other.raw)
}

///|
/// ECMAScript `SameValue` (§7.2.10): `NaN` equals `NaN`, `+0` != `-0`.
pub fn Value::same_value(self : Value, other : Value) -> Bool {
  match (self.raw, other.raw) {
    (@runtime.Number(a), @runtime.Number(b)) =>
      if a.is_nan() && b.is_nan() {
        true
      } else if a == 0.0 && b == 0.0 {
        1.0 / a == 1.0 / b
      } else {
        a == b
      }
    _ => @runtime.strict_equal(self.raw, other.raw)
  }
}

///|
/// Read-only snapshot of a JavaScript Promise's internal `[[PromiseState]]`
/// and `[[PromiseResult]]` slots (ECMA-262 §27.2.6).
#valtype
pub enum PromiseState {
  Pending
  Fulfilled(Value)
  Rejected(Value)
}

///|
pub impl Show for PromiseState with fn output(self, logger) {
  match self {
    Pending => logger.write_string("Promise { <pending> }")
    Fulfilled(value) => {
      logger.write_string("Promise { ")
      value.output(logger)
      logger.write_string(" }")
    }
    Rejected(reason) => {
      logger.write_string("Promise { <rejected> ")
      reason.output(logger)
      logger.write_string(" }")
    }
  }
}

///|
pub extend PromiseState with Show::{output, to_string}

///|
/// Inspect this `Value`'s internal `[[PromiseState]]` slot without running
/// guest JavaScript, invoking getters or thenables, draining jobs, or
/// marking a rejection as handled.
///
/// Returns `None` for non-Promise values (including ordinary objects and
/// thenables). Raises `EngineError::InvalidState` if the owning `Agent` is
/// closed or faulted.
pub fn Value::promise_state(self : Value) -> PromiseState? raise EngineError {
  self.realm.agent.require_live(Operation::InspectPromise)
  match self.raw.promise_settlement() {
    None => None
    Some(Pending) => Some(PromiseState::Pending)
    Some(Fulfilled(raw)) =>
      Some(PromiseState::Fulfilled({ realm: self.realm, raw, }))
    Some(Rejected(raw)) =>
      Some(PromiseState::Rejected({ realm: self.realm, raw, }))
  }
}

///|
fn host_loc() -> @token.Loc {
  @token.Loc::default()
}

///|
/// Read a property from this `Value` (`value["prop"]`).
#alias("_[_]")
pub fn Value::get(self : Value, key : String) -> Value raise EngineError {
  let raw = self.realm.run_live_op(
    operation=Operation::GetProperty,
    phase=Phase::Lookup,
    fn() raise { self.realm.interp.get_property(self.raw, key, host_loc()) },
  )
  { realm: self.realm, raw, }
}

///|
/// Read a property from this `Value` and decode it via `FromValue`.
pub fn[R : FromValue] Value::get_as(
  self : Value,
  key : String,
) -> R raise EngineError {
  FromValue::from_value(self.get(key))
}

///|
/// Set a property on this `Value` (`value["prop"] = v`).
#alias("_[_]=_")
pub fn[T : IntoValue] Value::set(
  self : Value,
  key : String,
  value : T,
) -> Unit raise EngineError {
  self.realm.agent.require_live(Operation::SetProperty)
  let js_val = value.into_value(self.realm)
  self.realm.agent.require_same_agent(js_val)
  self.realm.run_live_op(
    operation=Operation::SetProperty,
    phase=Phase::Execute,
    fn() raise {
      ignore(
        self.realm.interp.set_property(
          self.raw,
          key,
          js_val.raw,
          host_loc(),
          strict=true,
        ),
      )
    },
  )
}

///|
/// Return the own string/symbol property keys of this `Value`.
pub fn Value::own_keys(self : Value) -> Array[String] raise EngineError {
  let raw_keys = self.realm.run_live_op(
    operation=Operation::GetProperty,
    phase=Phase::Lookup,
    fn() raise { self.realm.interp.own_property_keys(self.raw) },
  )
  raw_keys.map(k => k.to_string())
}

///|
/// Convert an Array or array-like `Value` into a MoonBit `Array[Value]`.
pub fn Value::to_array(self : Value) -> Array[Value] raise EngineError {
  let raw_items = self.realm.run_live_op(
    operation=Operation::Convert,
    phase=Phase::Conversion,
    fn() raise { self.realm.interp.create_list_from_array_like(self.raw) },
  )
  raw_items.map(raw => Value::{ realm: self.realm, raw, })
}

///|
fn convert_call_args(
  realm : Realm,
  args : ArrayView[&IntoValue],
) -> Array[@runtime.Value] raise EngineError {
  let raw_args : Array[@runtime.Value] = []
  for arg in args {
    let val = arg.into_value(realm)
    realm.agent.require_same_agent(val)
    raw_args.push(val.raw)
  }
  raw_args
}

///|
/// Call this `Value` as a JavaScript function.
pub fn Value::call(
  self : Value,
  args : ArrayView[&IntoValue],
  this? : Value,
  policy? : ExecutionPolicy,
) -> Value raise EngineError {
  self.realm.agent.require_available(Operation::Call)
  let this_raw = match this {
    Some(t) => {
      self.realm.agent.require_same_agent(t)
      t.raw
    }
    None => @runtime.Undefined
  }
  let raw_args = convert_call_args(self.realm, args)
  let eff_policy = self.realm.agent.effective_policy(policy)
  let raw = self.realm.run_agent_turn(
    operation=Operation::Call,
    phase=Phase::Execute,
    source_name=None,
    policy=eff_policy,
    fn() raise {
      self.realm.interp.call_value(self.raw, this_raw, raw_args, host_loc())
    },
  )
  { realm: self.realm, raw, }
}

///|
/// Call this `Value` as a JavaScript function and decode the result via `FromValue`.
pub fn[R : FromValue] Value::call_as(
  self : Value,
  args : ArrayView[&IntoValue],
  this? : Value,
  policy? : ExecutionPolicy,
) -> R raise EngineError {
  let result = self.call(args, this?, policy?)
  FromValue::from_value(result)
}

///|
/// Look up `name` on `self` and invoke it with `self` as `this`.
pub fn Value::call_method(
  self : Value,
  name : String,
  args : ArrayView[&IntoValue],
  policy? : ExecutionPolicy,
) -> Value raise EngineError {
  self.realm.agent.require_available(Operation::Call)
  let raw_args = convert_call_args(self.realm, args)
  let eff_policy = self.realm.agent.effective_policy(policy)
  let raw = self.realm.run_agent_turn(
    operation=Operation::Call,
    phase=Phase::Execute,
    source_name=None,
    policy=eff_policy,
    fn() raise {
      let callee = self.realm.interp.get_property(self.raw, name, host_loc())
      self.realm.interp.call_value(callee, self.raw, raw_args, host_loc())
    },
  )
  { realm: self.realm, raw, }
}

///|
/// Invoke this `Value` as a constructor (`new self(...args)`).
pub fn Value::construct(
  self : Value,
  args : ArrayView[&IntoValue],
  policy? : ExecutionPolicy,
) -> Value raise EngineError {
  self.realm.agent.require_available(Operation::Construct)
  let raw_args = convert_call_args(self.realm, args)
  let eff_policy = self.realm.agent.effective_policy(policy)
  let raw = self.realm.run_agent_turn(
    operation=Operation::Construct,
    phase=Phase::Execute,
    source_name=None,
    policy=eff_policy,
    fn() raise {
      self.realm.interp.construct_value(self.raw, raw_args, host_loc())
    },
  )
  { realm: self.realm, raw, }
}

///|
priv struct CallbackFrame {
  realm : Realm
  id : Int32
  mut active : Bool
}

///|
/// Re-entrant execution context passed to host functions defined via
/// `Realm::define_function` or `Realm::create_function`.
#valtype
struct CallContext {
  frame : CallbackFrame
}

///|
fn CallContext::require_active(
  self : CallContext,
  operation : Operation,
) -> Realm raise EngineError {
  let realm = self.frame.realm
  let matches_current = match realm.agent.current_frame {
    Some(id) => id == self.frame.id
    None => false
  }
  guard self.frame.active && matches_current else { raise ExpiredCallback }
  realm.agent.require_live(operation)
  realm
}

///|
/// Return the `Realm` for the active host callback.
pub fn CallContext::realm(self : CallContext) -> Realm raise EngineError {
  self.require_active(Operation::Call)
}

///|
/// Read a property on `target` inside an active host callback.
pub fn CallContext::get(
  self : CallContext,
  target : Value,
  key : String,
) -> Value raise EngineError {
  let realm = self.require_active(Operation::GetProperty)
  realm.agent.require_same_agent(target)
  let raw = realm.interp.get_property(target.raw, key, host_loc()) catch {
    err =>
      raise realm.agent.classify_error(
        Some(realm),
        err,
        operation=Operation::GetProperty,
        phase=Phase::Callback,
        source_name=None,
      )
  }
  { realm, raw, }
}

///|
/// Set a property on `target` inside an active host callback.
pub fn[T : IntoValue] CallContext::set(
  self : CallContext,
  target : Value,
  key : String,
  value : T,
) -> Unit raise EngineError {
  let realm = self.require_active(Operation::SetProperty)
  realm.agent.require_same_agent(target)
  let js_val = value.into_value(realm)
  realm.agent.require_same_agent(js_val)
  ignore(
    realm.interp.set_property(
      target.raw,
      key,
      js_val.raw,
      host_loc(),
      strict=true,
    ) catch {
      err =>
        raise realm.agent.classify_error(
          Some(realm),
          err,
          operation=Operation::SetProperty,
          phase=Phase::Callback,
          source_name=None,
        )
    },
  )
}

///|
/// Create a new isolated Realm belonging to the active Agent inside a host callback.
pub fn CallContext::create_realm(self : CallContext) -> Realm raise EngineError {
  let realm = self.require_active(Operation::CreateRealm)
  let interp = @interpreter.new_interpreter(
    annex_b=realm.agent.annex_b,
    agent=realm.agent.runtime_agent,
    setup_test262_harness=false,
  )
  { agent: realm.agent, interp, }
}

///|
/// Re-entrantly parse and evaluate classic JavaScript source inside an active
/// host callback, optionally targeting another Realm belonging to the same Agent.
pub fn CallContext::eval(
  self : CallContext,
  source : String,
  realm? : Realm,
) -> Value raise EngineError {
  let active = self.require_active(Operation::EvaluateScript)
  let target = match realm {
    Some(r) => {
      guard physical_equal(r.agent, active.agent) else { raise ForeignValue }
      r
    }
    None => active
  }
  let program = match @parser.parse_diagnostic(source, goal=@token.Script) {
    Ok(program) => program
    Err(failure) =>
      raise ParseFailed(
        make_diagnostic(
          kind=FailureKind::ParseError,
          message=failure.message(),
          operation=Operation::ParseScript,
          phase=Phase::Parse,
          source_name=None,
          location=Some(parse_failure_location(failure)),
          integrity=EngineIntegrity::Reusable,
          retained_effects=RetainedEffects::None,
          pending_jobs=target.agent.pending_jobs_snapshot(),
        ),
      )
  }
  let raw = target.exec_stmts(program.stmts) catch {
    err =>
      raise target.agent.classify_error(
        Some(target),
        err,
        operation=Operation::EvaluateScript,
        phase=Phase::Callback,
        source_name=None,
      )
  }
  { realm: target, raw, }
}

///|
/// Re-entrantly call a JavaScript function inside an active host callback.
pub fn CallContext::call(
  self : CallContext,
  callee : Value,
  args : ArrayView[&IntoValue],
  this? : Value,
) -> Value raise EngineError {
  let realm = self.require_active(Operation::Call)
  realm.agent.require_same_agent(callee)
  let this_raw = match this {
    Some(t) => {
      realm.agent.require_same_agent(t)
      t.raw
    }
    None => @runtime.Undefined
  }
  let raw_args = convert_call_args(realm, args)
  let raw = realm.interp.call_value(callee.raw, this_raw, raw_args, host_loc()) catch {
    err =>
      raise realm.agent.classify_error(
        Some(realm),
        err,
        operation=Operation::Call,
        phase=Phase::Callback,
        source_name=None,
      )
  }
  { realm, raw, }
}

///|
/// Re-entrantly invoke a method on `target` inside an active host callback.
pub fn CallContext::call_method(
  self : CallContext,
  target : Value,
  name : String,
  args : ArrayView[&IntoValue],
) -> Value raise EngineError {
  let realm = self.require_active(Operation::Call)
  realm.agent.require_same_agent(target)
  let raw_args = convert_call_args(realm, args)
  let raw = try {
    let callee = realm.interp.get_property(target.raw, name, host_loc())
    realm.interp.call_value(callee, target.raw, raw_args, host_loc())
  } catch {
    err =>
      raise realm.agent.classify_error(
        Some(realm),
        err,
        operation=Operation::Call,
        phase=Phase::Callback,
        source_name=None,
      )
  }
  { realm, raw, }
}

///|
/// Re-entrantly invoke a JavaScript constructor (`new callee(...args)`) inside
/// an active host callback.
pub fn CallContext::construct(
  self : CallContext,
  callee : Value,
  args : ArrayView[&IntoValue],
) -> Value raise EngineError {
  let realm = self.require_active(Operation::Construct)
  realm.agent.require_same_agent(callee)
  let raw_args = convert_call_args(realm, args)
  let raw = realm.interp.construct_value(callee.raw, raw_args, host_loc()) catch {
    err =>
      raise realm.agent.classify_error(
        Some(realm),
        err,
        operation=Operation::Construct,
        phase=Phase::Callback,
        source_name=None,
      )
  }
  { realm, raw, }
}

///|
/// Throw a JavaScript exception value from an active host callback.
pub fn[T] CallContext::throw_value(
  self : CallContext,
  value : Value,
) -> T raise EngineError {
  let realm = self.require_active(Operation::Call)
  realm.agent.require_same_agent(value)
  let diag = make_diagnostic(
    kind=FailureKind::JavaScriptException,
    message=format_thrown_value(value.raw),
    operation=Operation::Call,
    phase=Phase::Callback,
    integrity=EngineIntegrity::Reusable,
    retained_effects=RetainedEffects::MayRemain,
    pending_jobs=realm.agent.pending_jobs_snapshot(),
  )
  raise Thrown(value, diag)
}

///|
/// Terminate execution permanently with a host-supplied cause from an active
/// host callback (transitions the Agent to `Faulted`).
pub fn[T] CallContext::terminate(
  self : CallContext,
  cause : Error,
) -> T raise EngineError {
  let realm = self.require_active(Operation::Call)
  realm.interp.terminate_hosted_execution(cause) catch {
    _ => ()
  }
  realm.agent.fault(cause)
  let diag = make_diagnostic(
    kind=FailureKind::ExecutionTermination,
    message=cause.to_string(),
    operation=Operation::Call,
    phase=Phase::Callback,
    integrity=EngineIntegrity::Discard,
    retained_effects=RetainedEffects::MayRemain,
    pending_jobs=realm.agent.pending_jobs_snapshot(),
  )
  raise Terminated(cause, diag)
}
