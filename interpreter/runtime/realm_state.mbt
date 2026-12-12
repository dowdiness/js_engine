///|
/// Lazy iterator prototype caches owned by a RealmState.
pub(all) struct RuntimeIteratorPrototypeCaches {
  iterator_proto : Ref[Value?]
  array_iterator_proto : Ref[Value?]
  string_iterator_proto : Ref[Value?]
  map_iterator_proto : Ref[Value?]
  set_iterator_proto : Ref[Value?]
  regexp_string_iterator_proto : Ref[Value?]
  async_iterator_proto : Ref[Value?]
  async_from_sync_iterator_proto : Ref[Value?]
}

///|
fn RuntimeIteratorPrototypeCaches::RuntimeIteratorPrototypeCaches() -> RuntimeIteratorPrototypeCaches {
  {
    iterator_proto: { val: None, },
    array_iterator_proto: { val: None, },
    string_iterator_proto: { val: None, },
    map_iterator_proto: { val: None, },
    set_iterator_proto: { val: None, },
    regexp_string_iterator_proto: { val: None, },
    async_iterator_proto: { val: None, },
    async_from_sync_iterator_proto: { val: None, },
  }
}

///|
/// Per-realm engine state owned by an Interpreter.
///
/// Realm-scoped mutable engine state belongs here or in an explicit nested
/// owner record, not in module-level caches. This includes intrinsic/prototype
/// caches, symbol registries, backing stores, and side tables whose lifetime is
/// the lifetime of a realm.
pub(all) struct RealmState {
  symbols : SymbolState
  well_known_symbols : WellKnownSymbols
  runtime_iterator_prototypes : RuntimeIteratorPrototypeCaches
  // Single Ref holds all active cross-realm prototype/registry overrides.
  // None means no cross-realm context is active; Some(protos) means at least
  // one override is set. Collapsing the individual values into one means the
  // "any active?" check is `active_overrides.val is Some(_)` — one Ref read —
  // with no separate Bool cache that could become stale.
  active_overrides : Ref[FunctionRealmProtos?]
  // Source identity active while evaluating or invoking attributable code.
  // Function factories copy this into engine-private function metadata.
  active_source_identity : Ref[String?]
  // Shared, engine-private lookup table for this realm's intrinsic constructor
  // prototypes. Function metadata retains this object so GetFunctionRealm-style
  // fallback can recover `%Name.prototype%` without another realm environment.
  constructor_prototype_registry : Value
  // Exact native Proxy constructor registered by the runtime factory. Managed
  // execution compares identity against this private per-realm capability.
  priv canonical_proxy_constructor : Ref[Value?]
  // Exact Array.prototype.forEach function captured before user mutation.
  // Managed execution compares identity against this private per-realm
  // capability rather than the mutable property currently exposed to JS.
  priv canonical_array_for_each : Ref[Value?]
  priv canonical_array_map : Ref[Value?]
  // Resolve the private execution-control carrier once on the unbounded hot
  // path. Scoped bounded execution replaces and restores this cache together
  // with the reserved environment binding.
  // Detailed operations enable this only while atomically observing a failure.
  // The error object distinguishes unhandled propagation from a later throw.
  observing_source_failure : Ref[Bool]
  observed_source_failure : Ref[Error?]
  observed_source_identity : Ref[String?]
  mut object_prototype : Value?
  mut function_prototype : Value?
  mut string_prototype : Value?
  mut number_prototype : Value?
  mut boolean_prototype : Value?
  mut symbol_prototype : Value?
  mut array_prototype : Value?
  mut map_prototype : Value?
  mut set_prototype : Value?
  mut regexp_prototype : Value?
  mut promise_prototype : Value?
  mut promise_constructor : Value?
  mut weakmap_prototype : Value?
  mut weakset_prototype : Value?
  mut arraybuffer_prototype : Value?
  mut generator_prototype : Value?
  mut generator_function_prototype : Value?
  mut async_function_prototype : Value?
  mut async_generator_prototype : Value?
  mut async_generator_function_prototype : Value?
  arraybuffer_state : ArrayBufferState
  weakmap_id_counter : Ref[Int32]
  weakmap_storage : Map[Int32, Array[(Value, Value)]]
  weakmap_id_table : Array[(ObjectData, Int32)]
  weakset_id_counter : Ref[Int32]
  weakset_storage : Map[Int32, Array[Value]]
  weakset_id_table : Array[(ObjectData, Int32)]
}

///|
#alias(new)
pub fn RealmState::RealmState() -> RealmState {
  let symbols = SymbolState::new()
  RealmState::from_symbols(symbols)
}

///|
pub fn RealmState::from_symbols(symbols : SymbolState) -> RealmState {
  let arraybuffer_state = ArrayBufferState()
  let constructor_prototype_registry = Object({
    bag: PropertyBag(),
    prototype: Null,
    callable: None,
    class_name: "ConstructorPrototypeRegistry",
    extensible: false,
    arraybuffer_state: None,
  })
  {
    symbols,
    well_known_symbols: symbols.well_known_symbols(),
    runtime_iterator_prototypes: RuntimeIteratorPrototypeCaches(),
    active_overrides: { val: None, },
    active_source_identity: { val: None, },
    constructor_prototype_registry,
    canonical_proxy_constructor: { val: None, },
    canonical_array_for_each: { val: None, },
    canonical_array_map: { val: None, },
    observing_source_failure: { val: false, },
    observed_source_failure: { val: None, },
    observed_source_identity: { val: None, },
    object_prototype: None,
    function_prototype: None,
    string_prototype: None,
    number_prototype: None,
    boolean_prototype: None,
    symbol_prototype: None,
    array_prototype: None,
    map_prototype: None,
    set_prototype: None,
    regexp_prototype: None,
    promise_prototype: None,
    promise_constructor: None,
    weakmap_prototype: None,
    weakset_prototype: None,
    arraybuffer_prototype: None,
    generator_prototype: None,
    generator_function_prototype: None,
    async_function_prototype: None,
    async_generator_prototype: None,
    async_generator_function_prototype: None,
    arraybuffer_state,
    weakmap_id_counter: { val: 0, },
    weakmap_storage: Map([]),
    weakmap_id_table: [],
    weakset_id_counter: { val: 0, },
    weakset_storage: Map([]),
    weakset_id_table: [],
  }
}

///|
/// Record a builtin constructor's intrinsic prototype in this realm's private
/// table. The table is shared by functions created before and after setup.
pub fn RealmState::register_constructor_prototype(
  self : RealmState,
  name : String,
  constructor_value : Value,
) -> Unit {
  match constructor_value {
    Object(constructor_data) if constructor_data.callable is Some(_) =>
      match constructor_data.bag.properties.get("prototype") {
        Some(prototype) if is_object_value(prototype) =>
          match self.constructor_prototype_registry {
            Object(registry) => registry.bag.properties[name] = prototype
            _ => ()
          }
        _ => ()
      }
    _ => ()
  }
}

///|
/// Typed slot selector for realm-pinned intrinsic prototypes.
pub(all) enum IntrinsicPrototype {
  ObjectProto
  FunctionProto
  StringProto
  NumberProto
  BooleanProto
  SymbolProto
  ArrayProto
  MapProto
  SetProto
  RegExpProto
  PromiseProto
  WeakMapProto
  WeakSetProto
  ArrayBufferProto
  GeneratorProto
  GeneratorFunctionProto
  AsyncFunctionProto
  AsyncGeneratorProto
  AsyncGeneratorFunctionProto
}

///|
/// Pin an intrinsic prototype directly on `RealmState` without `Ref` boxing.
pub fn RealmState::set_intrinsic_prototype(
  self : RealmState,
  slot : IntrinsicPrototype,
  proto : Value,
) -> Unit {
  match slot {
    ObjectProto => self.object_prototype = Some(proto)
    FunctionProto => self.function_prototype = Some(proto)
    StringProto => self.string_prototype = Some(proto)
    NumberProto => self.number_prototype = Some(proto)
    BooleanProto => self.boolean_prototype = Some(proto)
    SymbolProto => self.symbol_prototype = Some(proto)
    ArrayProto => self.array_prototype = Some(proto)
    MapProto => self.map_prototype = Some(proto)
    SetProto => self.set_prototype = Some(proto)
    RegExpProto => self.regexp_prototype = Some(proto)
    PromiseProto => self.promise_prototype = Some(proto)
    WeakMapProto => self.weakmap_prototype = Some(proto)
    WeakSetProto => self.weakset_prototype = Some(proto)
    ArrayBufferProto => self.arraybuffer_prototype = Some(proto)
    GeneratorProto => self.generator_prototype = Some(proto)
    GeneratorFunctionProto => self.generator_function_prototype = Some(proto)
    AsyncFunctionProto => self.async_function_prototype = Some(proto)
    AsyncGeneratorProto => self.async_generator_prototype = Some(proto)
    AsyncGeneratorFunctionProto =>
      self.async_generator_function_prototype = Some(proto)
  }
}

///|
/// Visit every initialized intrinsic prototype owned by this realm (including
/// non-global intrinsics like `%AsyncFunction.prototype%` and `%GeneratorPrototype%`).
pub fn RealmState::for_each_intrinsic_prototype(
  self : RealmState,
  f : (Value) -> Unit,
) -> Unit {
  for
    proto in [
      self.object_prototype,
      self.function_prototype,
      self.string_prototype,
      self.number_prototype,
      self.boolean_prototype,
      self.symbol_prototype,
      self.array_prototype,
      self.map_prototype,
      self.set_prototype,
      self.regexp_prototype,
      self.promise_prototype,
      self.weakmap_prototype,
      self.weakset_prototype,
      self.arraybuffer_prototype,
      self.generator_prototype,
      self.generator_function_prototype,
      self.async_function_prototype,
      self.async_generator_prototype,
      self.async_generator_function_prototype,
      self.runtime_iterator_prototypes.async_iterator_proto.val,
    ] {
    if proto is Some(value) {
      f(value)
    }
  }
}

///|
pub fn RealmState::get_obj_proto(self : RealmState) -> Value {
  self.object_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_func_proto(self : RealmState) -> Value {
  self.function_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_string_proto(self : RealmState) -> Value {
  self.string_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_number_proto(self : RealmState) -> Value {
  self.number_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_boolean_proto(self : RealmState) -> Value {
  self.boolean_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_symbol_proto(self : RealmState) -> Value {
  self.symbol_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_array_proto(self : RealmState) -> Value {
  self.array_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_map_proto(self : RealmState) -> Value {
  self.map_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_set_proto(self : RealmState) -> Value {
  self.set_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_promise_proto(self : RealmState) -> Value {
  self.promise_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_promise_ctor(self : RealmState) -> Value {
  self.promise_constructor.unwrap_or(Undefined)
}

///|
pub fn RealmState::get_weakmap_proto(self : RealmState) -> Value {
  self.weakmap_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_weakset_proto(self : RealmState) -> Value {
  self.weakset_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_generator_proto(self : RealmState) -> Value {
  self.generator_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_generator_function_proto(self : RealmState) -> Value {
  self.generator_function_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_async_function_proto(self : RealmState) -> Value {
  self.async_function_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_async_generator_proto(self : RealmState) -> Value {
  self.async_generator_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_async_generator_function_proto(
  self : RealmState,
) -> Value {
  self.async_generator_function_prototype.unwrap_or(Null)
}

///|
pub fn RealmState::get_async_iterator_proto(self : RealmState) -> Value {
  match self.runtime_iterator_prototypes.async_iterator_proto.val {
    Some(proto) => proto
    None => {
      let proto = make_async_iterator_proto_value(self.well_known_symbols, self)
      self.runtime_iterator_prototypes.async_iterator_proto.val = Some(proto)
      proto
    }
  }
}

///|
pub fn RealmState::get_async_from_sync_iterator_proto(
  self : RealmState,
) -> Value {
  match self.runtime_iterator_prototypes.async_from_sync_iterator_proto.val {
    Some(proto) => proto
    None => {
      let proto = make_async_from_sync_iterator_proto_value(
        self.well_known_symbols,
        self,
      )
      self.runtime_iterator_prototypes.async_from_sync_iterator_proto.val = Some(
        proto,
      )
      proto
    }
  }
}

///|
pub fn RealmState::get_arraybuffer_proto(self : RealmState) -> Value {
  self.arraybuffer_prototype.unwrap_or(Null)
}

///|
/// Maximum in-memory backing store size for an ArrayBuffer (16 MiB).
pub const MAX_ARRAYBUFFER_BYTE_LENGTH : Int32 = 16777216

///|
/// Failure modes when extracting raw `Bytes` from a JS `ArrayBuffer` value.
pub(all) enum ArrayBufferExtractError {
  NotArrayBuffer
  Detached
}

///|
fn make_arraybuffer_with_backing(
  realm_state : RealmState,
  backing : Array[Int32],
  prototype : Value,
) -> Value {
  let state = realm_state.arraybuffer_state
  let id = state.id_counter.val
  state.id_counter.val = id + 1
  let byte_length = backing.length()
  state.store[id] = backing
  Value::Object({
    bag: {
      properties: Map([]),
      symbol_properties: Map([]),
      descriptors: Map([]),
      symbol_descriptors: Map([]),
      internal_slots: Map::from_array([
        (ArrayBufferID, Value::Number(id.to_double())),
        (ArrayBufferByteLength, Value::Number(byte_length.to_double())),
      ]),
      host_slots: Map([]),
    },
    prototype,
    callable: None,
    class_name: "ArrayBuffer",
    extensible: true,
    arraybuffer_state: Some(state),
  })
}

///|
/// Allocate a zero-initialized ECMA-262 `ArrayBuffer`.
/// Returns `None` if `byte_length` is negative or exceeds `MAX_ARRAYBUFFER_BYTE_LENGTH`.
pub fn make_arraybuffer_object(
  realm_state : RealmState,
  byte_length : Int32,
  prototype : Value,
) -> Value? {
  if byte_length < 0 || byte_length > MAX_ARRAYBUFFER_BYTE_LENGTH {
    return None
  }
  Some(
    make_arraybuffer_with_backing(
      realm_state,
      Array::make(byte_length, 0),
      prototype,
    ),
  )
}

///|
/// Allocate an ECMA-262 `ArrayBuffer` initialized directly from a `BytesView`.
/// Returns `None` if `bytes.length()` exceeds `MAX_ARRAYBUFFER_BYTE_LENGTH`.
pub fn make_arraybuffer_from_bytes(
  realm_state : RealmState,
  bytes : BytesView,
) -> Value? {
  let byte_length = bytes.length()
  if byte_length < 0 || byte_length > MAX_ARRAYBUFFER_BYTE_LENGTH {
    return None
  }
  Some(
    make_arraybuffer_with_backing(
      realm_state,
      Array::makei(byte_length, fn(i) { bytes[i].to_int() }),
      realm_state.get_arraybuffer_proto(),
    ),
  )
}

///|
/// Extract a copy of an `ArrayBuffer`'s backing bytes as a MoonBit `Bytes`.
pub fn extract_arraybuffer_bytes(
  value : Value,
  fallback_realm_state : RealmState,
) -> Result[Bytes, ArrayBufferExtractError] {
  guard value is Object(data) && data.class_name == "ArrayBuffer" else {
    return Err(NotArrayBuffer)
  }
  guard data.bag.internal_slots.get(ArrayBufferID) is Some(Number(n)) else {
    return Err(NotArrayBuffer)
  }
  let id = n.to_int()
  let state = data.arraybuffer_state.unwrap_or(
    fallback_realm_state.arraybuffer_state,
  )
  if state.detached.contains(id) {
    return Err(Detached)
  }
  match state.store.get(id) {
    Some(buf) =>
      Ok(Bytes::makei(buf.length(), fn(i) { (buf[i] & 0xFF).to_byte() }))
    None => Err(Detached)
  }
}

///|
/// Detach an `ArrayBuffer` object (ECMA-262 §25.1.2.3).
/// Returns `true` if `value` is an `ArrayBuffer`, `false` otherwise.
pub fn detach_arraybuffer_value(
  value : Value,
  fallback_realm_state : RealmState,
) -> Bool {
  guard value is Object(data) && data.class_name == "ArrayBuffer" else {
    return false
  }
  guard data.bag.internal_slots.get(ArrayBufferID) is Some(Number(n)) else {
    return false
  }
  let state = data.arraybuffer_state.unwrap_or(
    fallback_realm_state.arraybuffer_state,
  )
  state.detached[n.to_int()] = true
  true
}
