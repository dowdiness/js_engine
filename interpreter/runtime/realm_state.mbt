///|
/// Lazy iterator prototype caches owned by a RealmState.
pub(all) struct RuntimeIteratorPrototypeCaches {
  mut iterator_proto : Value?
  mut array_iterator_proto : Value?
  mut string_iterator_proto : Value?
  mut map_iterator_proto : Value?
  mut set_iterator_proto : Value?
  mut regexp_string_iterator_proto : Value?
  mut async_iterator_proto : Value?
  mut async_from_sync_iterator_proto : Value?
}

///|
fn RuntimeIteratorPrototypeCaches::RuntimeIteratorPrototypeCaches() -> RuntimeIteratorPrototypeCaches {
  {
    iterator_proto: None,
    array_iterator_proto: None,
    string_iterator_proto: None,
    map_iterator_proto: None,
    set_iterator_proto: None,
    regexp_string_iterator_proto: None,
    async_iterator_proto: None,
    async_from_sync_iterator_proto: None,
  }
}

///|
/// Active source-failure observation scope owned by a RealmState.
pub(all) struct SourceFailureObserver {
  mut observed : (Error, String?)?
}

///|
/// Backing store for a realm's WeakMap or WeakSet instances.
pub(all) struct WeakCollectionState[V] {
  mut next_id : Int32
  storage : Map[Int32, Array[V]]
  id_table : Array[(ObjectData, Int32)]
}

///|
fn[V] WeakCollectionState::WeakCollectionState() -> WeakCollectionState[V] {
  { next_id: 0, storage: Map([]), id_table: [], }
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
  // Holds all active cross-realm prototype/registry overrides.
  // None means no cross-realm context is active; Some(protos) means at least
  // one override is set.
  mut active_overrides : FunctionRealmProtos?
  // Source identity active while evaluating or invoking attributable code.
  // Function factories copy this into engine-private function metadata.
  mut active_source_identity : String?
  // Shared, engine-private lookup table for this realm's intrinsic constructor
  // prototypes. Function metadata retains this object so GetFunctionRealm-style
  // fallback can recover `%Name.prototype%` without another realm environment.
  constructor_prototype_registry : Value
  // Exact native Proxy constructor registered by the runtime factory. Managed
  // execution compares identity against this private per-realm capability.
  priv mut canonical_proxy_constructor : Value?
  // Exact Array.prototype.forEach / map functions captured before user mutation.
  // Managed execution compares identity against this private per-realm
  // capability rather than the mutable property currently exposed to JS.
  priv mut canonical_array_for_each : Value?
  priv mut canonical_array_map : Value?
  // Active only while atomically observing source provenance of a failure.
  // None means no observation scope is active.
  mut source_failure_observer : SourceFailureObserver?
  // Intrinsic %ThrowTypeError% function (ECMA-262 §10.2.4) owned by this realm.
  mut throw_type_error : Value?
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
  // Abstract %TypedArray% base constructor (ECMA-262 §23.2.1).
  mut typedarray_constructor : Value?
  // Concrete TypedArray constructors keyed by [[TypedArrayName]] (e.g. "Int8Array").
  typedarray_constructors : Map[String, Value]
  // Cached tagged template objects keyed by parse site (ECMA-262 §13.2.8.4 [[TemplateMap]]).
  template_object_cache : Map[String, Value]
  // Registry of class_names that carry [[ErrorData]] semantics (consumed by Error.isError).
  error_class_names : @set.Set[String]
  arraybuffer_state : ArrayBufferState
  weakmap : WeakCollectionState[(Value, Value)]
  weakset : WeakCollectionState[Value]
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
    kind: Ordinary,
    class_name: "ConstructorPrototypeRegistry",
    extensible: false,
  })
  {
    symbols,
    well_known_symbols: symbols.well_known_symbols,
    runtime_iterator_prototypes: RuntimeIteratorPrototypeCaches(),
    active_overrides: None,
    active_source_identity: None,
    constructor_prototype_registry,
    canonical_proxy_constructor: None,
    canonical_array_for_each: None,
    canonical_array_map: None,
    source_failure_observer: None,
    throw_type_error: None,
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
    typedarray_constructor: None,
    typedarray_constructors: Map([]),
    template_object_cache: Map([]),
    error_class_names: Set([]),
    arraybuffer_state,
    weakmap: WeakCollectionState(),
    weakset: WeakCollectionState(),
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
    Object(constructor_data) if constructor_data.kind is Callable(_) =>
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
/// Typed slot selector for realm-pinned builtin constructor prototypes.
pub(all) enum IntrinsicPrototype {
  StringProto
  NumberProto
  BooleanProto
  SymbolProto
  ArrayProto
  MapProto
  SetProto
  PromiseProto
  WeakMapProto
  WeakSetProto
}

///|
/// Pin a builtin constructor's intrinsic prototype directly on `RealmState`.
pub fn RealmState::set_intrinsic_prototype(
  self : RealmState,
  slot : IntrinsicPrototype,
  proto : Value,
) -> Unit {
  match slot {
    StringProto => self.string_prototype = Some(proto)
    NumberProto => self.number_prototype = Some(proto)
    BooleanProto => self.boolean_prototype = Some(proto)
    SymbolProto => self.symbol_prototype = Some(proto)
    ArrayProto => self.array_prototype = Some(proto)
    MapProto => self.map_prototype = Some(proto)
    SetProto => self.set_prototype = Some(proto)
    PromiseProto => self.promise_prototype = Some(proto)
    WeakMapProto => self.weakmap_prototype = Some(proto)
    WeakSetProto => self.weakset_prototype = Some(proto)
  }
}

///|
/// Visit every initialized realm-owned intrinsic object (prototypes,
/// `%ThrowTypeError%`, `%TypedArray%`, and concrete TypedArray constructors)
/// so realm stamping covers intrinsics not directly exposed on the global object.
pub fn RealmState::for_each_realm_intrinsic(
  self : RealmState,
  f : (Value) -> Unit,
) -> Unit {
  for
    intrinsic in [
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
      self.runtime_iterator_prototypes.async_iterator_proto,
      self.throw_type_error,
      self.typedarray_constructor,
    ] {
    if intrinsic is Some(value) {
      f(value)
    }
  }
  self.typedarray_constructors.each(fn(_name, ctor) { f(ctor) })
}

///|
pub fn RealmState::get_typedarray_ctor(
  self : RealmState,
  name : String,
) -> Value? {
  self.typedarray_constructors.get(name)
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
  match self.runtime_iterator_prototypes.async_iterator_proto {
    Some(proto) => proto
    None => {
      let proto = make_async_iterator_proto_value(self.well_known_symbols, self)
      self.runtime_iterator_prototypes.async_iterator_proto = Some(proto)
      proto
    }
  }
}

///|
pub fn RealmState::get_async_from_sync_iterator_proto(
  self : RealmState,
) -> Value {
  match self.runtime_iterator_prototypes.async_from_sync_iterator_proto {
    Some(proto) => proto
    None => {
      let proto = make_async_from_sync_iterator_proto_value(
        self.well_known_symbols,
        self,
      )
      self.runtime_iterator_prototypes.async_from_sync_iterator_proto = Some(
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
  let id = state.id_counter
  state.id_counter = id + 1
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
    class_name: "ArrayBuffer",
    extensible: true,
    kind: ArrayBufferBacked(state),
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
  let state = match data.kind {
    ArrayBufferBacked(state) => state
    _ => fallback_realm_state.arraybuffer_state
  }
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
  let state = match data.kind {
    ArrayBufferBacked(state) => state
    _ => fallback_realm_state.arraybuffer_state
  }
  state.detached[n.to_int()] = true
  true
}
