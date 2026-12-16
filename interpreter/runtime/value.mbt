///|
pub(all) struct FuncData {
  name : String?
  params : Array[String]
  body : Array[@ast.Stmt]
  closure : Environment
  strict : Bool
  // True only for named FunctionExpression per §15.2.5: such functions
  // get a dedicated funcEnv (between outer env and call-time param env)
  // holding an immutable self-name binding. Methods, class methods,
  // function declarations, and anonymous functions do NOT get this
  // binding — `name` is used only for `.name` display in those cases.
  has_name_binding : Bool
  // True for method-shorthand definitions in object literals
  // (e.g. `{ m() {} }`). Per ES §15.4.5 MethodDefinitionEvaluation,
  // such functions have no [[Construct]] internal method and must throw
  // TypeError when called via `new`. Class methods use a separate path.
  is_method : Bool
  source_text : String?
  // Optional executor-neutral capability retained by candidate-owned
  // function values for independent child materialization.
  materializer : FunctionMaterializer?
}

///|
pub(all) struct FuncDataExt {
  name : String?
  params : Array[@ast.Param]
  rest_param : String?
  body : Array[@ast.Stmt]
  closure : Environment
  strict : Bool
  has_name_binding : Bool
  // True for method-shorthand definitions in object literals
  // (e.g. `{ m() {} }`). Per ES §15.4.5 MethodDefinitionEvaluation,
  // such functions have no [[Construct]] internal method and must throw
  // TypeError when called via `new`. Class methods use a separate path.
  is_method : Bool
  source_text : String?
  // Optional executor-neutral capability retained by candidate-owned
  // function values for independent child materialization.
  materializer : FunctionMaterializer?
}

///|
pub(all) enum CallContext {
  Call
  Construct
  ConstructWithTarget(Value)
}

///|
pub fn CallContext::is_constructing(self : CallContext) -> Bool {
  match self {
    Call => false
    Construct | ConstructWithTarget(_) => true
  }
}

///|
pub fn CallContext::new_target(self : CallContext) -> Value? {
  match self {
    ConstructWithTarget(value) => Some(value)
    _ => None
  }
}

///|
pub(all) enum Callable {
  UserFunc(FuncData)
  ArrowFunc(FuncData)
  UserFuncExt(FuncDataExt)
  ArrowFuncExt(FuncDataExt)
  NativeCallable(String, (Array[Value]) -> Value raise Error)
  NativeCallableWithContext(
    String,
    (CallContext, Array[Value]) -> Value raise Error,
  )
  NonConstructableCallable(String, (Array[Value]) -> Value raise Error) // like NativeCallable but throws on new
  BoundFunc(Value, Value, Array[Value]) // (target, this_val, bound_args)
  // .call proxy captures a target function. `Undefined` is reserved for the
  // exact Function.prototype.call intrinsic; fallback proxies always capture
  // a callable object.
  FuncCallMethod(Value)
  FuncApplyMethod(Value) // .apply proxy: captures target function
  MethodCallable(String, (Value, Array[Value]) -> Value raise Error) // this-aware native method
  InterpreterCallable(
    String,
    (Interpreter, Value, Array[Value]) -> Value raise Error,
    source_text~ : String?,
  ) // needs interpreter for callback invocation
  InterpreterCallableWithContext(
    String,
    (Interpreter, CallContext, Value, Array[Value]) -> Value raise Error,
  )
  ExecutorCallable(ExecutorCallableData)
  NonConstructableInterpreterCallable(
    String,
    (Interpreter, Array[Value]) -> Value raise Error,
  ) // like InterpreterCallable but throws TypeError on new
  ConstructorOnlyCallable(
    String,
    (Interpreter, Array[Value]) -> Value raise Error,
  ) // like InterpreterCallable but throws on call without new
  ClassConstructor(ClassConstructorData)
}

///|
/// Named fields for a class constructor callable.
/// Replaces the former anonymous 6-tuple so call sites are self-documenting
/// and future fields (e.g. instance fields, private names) can be added
/// without positional reasoning.

///|
/// A single instance field initializer, captured at class definition time.
pub(all) struct ClassFieldInit {
  key : Value // already-evaluated key (String_ for string keys, Symbol for symbol keys)
  initializer : @ast.Expr? // None if no `= expr`; evaluated with `this` = new instance
  closure : Environment // lexical closure for evaluating the initializer
  materializer : FunctionMaterializer? // candidate capability owned by the defining source
}

///|
priv enum InstanceFieldEntry {
  PublicInstanceField(ClassFieldInit)
  PrivateInstanceField(ClassFieldInit)
}

///|
pub(all) struct ClassConstructorData {
  name : String // class name
  proto : Value // prototype object given to new instances
  super_ctor : Value? // super constructor when class uses `extends`
  ctor_fn : (Array[@ast.Param], String?, Array[@ast.Stmt])? // (params, rest_name, body); None = no explicit ctor
  closure : Environment // lexical environment where the class was defined
  priv instance_fields : Array[InstanceFieldEntry] // public + private instance field initializers in source order
  materializer : FunctionMaterializer? // defining-source capability for deferred constructor execution
  source_text : String?
  priv private_brand : PrivateBrand // Brand for private field/method access checks
  priv mut has_private_methods : Bool
}

///|
/// ECMA-262 §6.2.6 Property Descriptor stored in `PropertyBag.descriptors` and
/// `PropertyBagAux.symbol_descriptors`. Splits Data and Accessor descriptors
/// into distinct algebraic variants so illegal combinations (such as an
/// accessor with `writable: true` or a data property with a getter/setter)
/// are unrepresentable at compile time.
pub(all) enum PropDescriptor {
  Data(writable~ : Bool, enumerable~ : Bool, configurable~ : Bool)
  Accessor(
    getter~ : Value?,
    setter~ : Value?,
    enumerable~ : Bool,
    configurable~ : Bool,
  )
}

///|
pub fn PropDescriptor::is_enumerable(self : PropDescriptor) -> Bool {
  match self {
    Data(enumerable~, ..) | Accessor(enumerable~, ..) => enumerable
  }
}

///|
pub fn PropDescriptor::is_configurable(self : PropDescriptor) -> Bool {
  match self {
    Data(configurable~, ..) | Accessor(configurable~, ..) => configurable
  }
}

///|
/// Lazily allocated auxiliary maps for `PropertyBag`.
priv struct PropertyBagAux {
  mut symbol_properties : Map[Int32, Value]?
  mut symbol_descriptors : Map[Int32, PropDescriptor]?
  mut private_brands : Map[Int32, Map[String, Value]]?
  mut host_slots : Map[Int32, Value]?
}

///|
/// Unified named/symbol property + descriptor storage embedded in every
/// exotic Value variant. Consolidates what used to be four parallel fields
/// so descriptor invariants are enforced in one place. Auxiliary maps
/// (symbols, symbol descriptors, private brands, host slots) are allocated
/// lazily on first write via `aux`.
pub(all) struct PropertyBag {
  properties : Map[String, Value] // User-visible string-keyed properties only
  descriptors : Map[String, PropDescriptor]
  priv mut aux : PropertyBagAux?
}

///|
/// Construct an empty PropertyBag (only `properties` and `descriptors` allocated).
pub fn PropertyBag::PropertyBag() -> PropertyBag {
  { properties: Map([]), descriptors: Map([]), aux: None, }
}

///|
/// Mutable backing byte storage for an ECMA-262 ArrayBuffer, shared directly by
/// TypedArray and DataView views and reclaimed by GC when unreachable.
pub(all) struct ArrayBufferData {
  mut bytes : FixedArray[Byte]
  mut detached : Bool
}

///|
/// ECMA-262 TypedArray element kind (ECMA-262 Table 71).
#derive(Eq, Debug)
pub(all) enum TypedArrayKind {
  Int8
  Uint8
  Uint8Clamped
  Int16
  Uint16
  Int32
  Uint32
  Float32
  Float64
  BigInt64
  BigUint64
}

///|
/// Element size in bytes for this TypedArray kind.
pub fn TypedArrayKind::bytes_per_element(self : TypedArrayKind) -> Int32 {
  match self {
    Int8 | Uint8 | Uint8Clamped => 1
    Int16 | Uint16 => 2
    Int32 | Uint32 | Float32 => 4
    Float64 | BigInt64 | BigUint64 => 8
  }
}

///|
/// Canonical ECMA-262 `[[TypedArrayName]]` string for this kind.
pub fn TypedArrayKind::name(self : TypedArrayKind) -> String {
  match self {
    Int8 => "Int8Array"
    Uint8 => "Uint8Array"
    Uint8Clamped => "Uint8ClampedArray"
    Int16 => "Int16Array"
    Uint16 => "Uint16Array"
    Int32 => "Int32Array"
    Uint32 => "Uint32Array"
    Float32 => "Float32Array"
    Float64 => "Float64Array"
    BigInt64 => "BigInt64Array"
    BigUint64 => "BigUint64Array"
  }
}

///|
/// ECMA-262 TypedArray view state (ECMA-262 §10.4.5).
pub(all) struct TypedArrayData {
  buffer : ArrayBufferData
  viewed_buffer : Value
  kind : TypedArrayKind
  byte_offset : Int32
  byte_length : Int32
  array_length : Int32
}

///|
/// ECMA-262 DataView view state (ECMA-262 §25.3).
pub(all) struct DataViewData {
  buffer : ArrayBufferData
  viewed_buffer : Value
  byte_offset : Int32
  byte_length : Int32
}

///|
/// ECMA-262 Date internal [[DateValue]] slot (milliseconds since Unix epoch).
pub(all) struct DateData {
  mut value : Double
}

///|
/// ECMA-262 Async-from-Sync Iterator internal slots (ECMA-262 §27.1.4.2).
pub(all) struct AsyncFromSyncIteratorData {
  sync_iterator : Value
  sync_next_method : Value
}

///|
/// ECMA-262 iteration kind for Array and Map iterators.
#derive(Eq, Debug)
pub(all) enum CollectionIterationKind {
  Keys
  Values
  Entries
}

///|
/// ECMA-262 iteration kind for Set iterators (ECMA-262 §24.2.5.1).
#derive(Eq, Debug)
pub(all) enum SetIterationKind {
  Values
  Entries
}

///|
/// Semantic kind of an `ObjectData` instance, unifying mutually exclusive
/// ECMA-262 internal-slot payloads into a single algebraic data type so
/// illegal combinations are unrepresentable and backing stores are directly
/// GC-collectible without side tables.
pub(all) enum ObjectKind {
  /// Plain JS object without special internal-slot payload.
  Ordinary
  /// Function or class constructor carrying its `Callable` implementation.
  Callable(Callable)
  /// ArrayBuffer owning its `ArrayBufferData` backing store directly.
  ArrayBuffer(ArrayBufferData)
  /// TypedArray view referencing an `ArrayBufferData` backing store directly.
  TypedArray(TypedArrayData)
  /// DataView referencing an `ArrayBufferData` backing store directly.
  DataView(DataViewData)
  /// Generator or AsyncGenerator instance owning its `GeneratorObject` directly.
  Generator(GeneratorObject)
  /// Boxed String exotic object carrying immutable [[StringData]].
  StringObject(String)
  /// Boxed Number object carrying immutable [[NumberData]].
  NumberObject(Double)
  /// Boxed Boolean object carrying immutable [[BooleanData]].
  BooleanObject(Bool)
  /// Boxed Symbol object carrying immutable [[SymbolData]].
  SymbolObject(SymbolData)
  /// Date object carrying mutable [[DateValue]] milliseconds since epoch.
  Date(DateData)
  /// Async-from-Sync Iterator carrying [[SyncIteratorRecord]].
  AsyncFromSyncIterator(AsyncFromSyncIteratorData)
  /// Array Iterator carrying [[IteratedArrayLike]], [[ArrayLikeNextIndex]], and [[ArrayLikeIterationKind]] (ECMA-262 §23.1.5.1).
  ArrayIterator(
    mut iterated~ : Value?,
    mut next_index~ : Int64,
    kind~ : CollectionIterationKind,
  )
  /// String Iterator carrying [[IteratedString]] and [[StringIteratorNextIndex]] (ECMA-262 §22.1.5.1).
  StringIterator(mut iterated~ : String?, mut next_index~ : Int32)
  /// Map Iterator carrying [[IteratedMap]], [[MapNextIndex]], and [[MapIterationKind]] (ECMA-262 §24.1.5.1).
  MapIterator(
    mut iterated~ : MapData?,
    mut next_index~ : Int32,
    kind~ : CollectionIterationKind,
  )
  /// Set Iterator carrying [[IteratedSet]], [[SetNextIndex]], and [[SetIterationKind]] (ECMA-262 §24.2.5.1).
  SetIterator(
    mut iterated~ : SetData?,
    mut next_index~ : Int32,
    kind~ : SetIterationKind,
  )
  /// RegExp String Iterator carrying [[IteratingRegExp]], [[IteratedString]], flags, and [[Done]] (ECMA-262 §22.2.9.1).
  RegExpStringIterator(
    regexp~ : Value,
    input~ : String,
    global~ : Bool,
    full_unicode~ : Bool,
    mut done~ : Bool,
  )
}

///|
pub(all) struct ObjectData {
  bag : PropertyBag
  mut prototype : Value // Mutable to support Object.setPrototypeOf()
  kind : ObjectKind
  class_name : String
  mut extensible : Bool
}

///|
pub(all) struct ArrayData {
  elements : Array[Value]
  bag : PropertyBag
  // §10.4.2.4: tracks whether Array `length` is writable. Starts `true`;
  // set to `false` by Object.defineProperty(arr, "length", {writable: false}).
  mut length_writable : Bool
  // Tracks deleted (hole) indices so ordinary_get_own_property and
  // has_array_property correctly report them absent after `delete arr[i]`.
  holes : Map[Int32, Unit]
  // §10.4.2 [[Extensible]]: false after Object.preventExtensions/seal/freeze.
  mut extensible : Bool
}

///|
/// Three-state update for an accessor descriptor's `[[Get]]` or `[[Set]]` slot
/// in a `PartialDescriptor`, distinguishing an omitted attribute (`Absent`)
/// from an explicit `undefined` (`Clear`) and a callable (`Func`).
pub(all) enum AccessorUpdate {
  Absent
  Clear
  Func(Value)
}

///|
/// Apply this accessor update to an existing stored slot (`None` if absent).
fn AccessorUpdate::apply(self : AccessorUpdate, current : Value?) -> Value? {
  match self {
    Absent => current
    Clear => None
    Func(v) => Some(v)
  }
}

///|
/// Partial property descriptor for VAP (§10.1.6.3 `ValidateAndApplyPropertyDescriptor`)
/// inputs. Splits Generic, Data, and Accessor partials into distinct algebraic
/// variants matching ECMA-262 §6.2.5.4 so illegal hybrid descriptors (combining
/// `value`/`writable` with `get`/`set`) are unrepresentable at compile time.
pub(all) enum PartialDescriptor {
  Generic(enumerable~ : Bool?, configurable~ : Bool?)
  Data(
    value~ : Value?,
    writable~ : Bool?,
    enumerable~ : Bool?,
    configurable~ : Bool?,
  )
  Accessor(
    getter~ : AccessorUpdate,
    setter~ : AccessorUpdate,
    enumerable~ : Bool?,
    configurable~ : Bool?,
  )
}

///|
pub fn PartialDescriptor::generic(
  enumerable? : Bool,
  configurable? : Bool,
) -> PartialDescriptor {
  Generic(enumerable~, configurable~)
}

///|
pub fn PartialDescriptor::data(
  value? : Value,
  writable? : Bool,
  enumerable? : Bool,
  configurable? : Bool,
) -> PartialDescriptor {
  Data(value~, writable~, enumerable~, configurable~)
}

///|
pub fn PartialDescriptor::accessor(
  getter~ : AccessorUpdate = Absent,
  setter~ : AccessorUpdate = Absent,
  enumerable? : Bool,
  configurable? : Bool,
) -> PartialDescriptor {
  Accessor(getter~, setter~, enumerable~, configurable~)
}

///|
/// Build a PartialDescriptor representing the "no attributes specified" case.
pub fn PartialDescriptor::empty() -> PartialDescriptor {
  PartialDescriptor::generic()
}

///|
/// Build a PartialDescriptor representing ES §7.3.5 `CreateDataPropertyOrThrow`
/// — every data attribute explicit with defaults `writable/enumerable/configurable = true`.
/// Used by the `[[Set]]` landing rule §10.1.9.2 step 3.f.
pub fn PartialDescriptor::data_default(v : Value) -> PartialDescriptor {
  PartialDescriptor::data(
    value=v,
    writable=true,
    enumerable=true,
    configurable=true,
  )
}

///|
/// Build a PartialDescriptor with only `value` set. Used by the `[[Set]]`
/// landing rule §10.1.9.2 step 3.e (existing writable-data descriptor: call
/// `[[DefineOwnProperty]]` with just { [[Value]]: V }).
pub fn PartialDescriptor::value_only(v : Value) -> PartialDescriptor {
  PartialDescriptor::data(value=v)
}

///|
pub fn PartialDescriptor::enumerable(self : PartialDescriptor) -> Bool? {
  match self {
    Generic(enumerable~, ..)
    | Data(enumerable~, ..)
    | Accessor(enumerable~, ..) => enumerable
  }
}

///|
pub fn PartialDescriptor::configurable(self : PartialDescriptor) -> Bool? {
  match self {
    Generic(configurable~, ..)
    | Data(configurable~, ..)
    | Accessor(configurable~, ..) => configurable
  }
}

///|
pub fn PartialDescriptor::data_value(self : PartialDescriptor) -> Value? {
  match self {
    Data(value~, ..) => value
    Generic(..) | Accessor(..) => None
  }
}

///|
/// Symbol data structure - each symbol has a unique ID and optional description
pub(all) struct SymbolData {
  id : Int32 // Unique identifier for this symbol
  description : String? // Optional description (the argument to Symbol())
}

///|
/// Map data structure - stores key-value pairs with insertion order preservation
/// Uses SameValueZero for key comparison (NaN === NaN, +0 === -0)
pub(all) struct MapData {
  entries : Array[(Value, Value)] // Array of (key, value) pairs
  entry_ids : Array[Int32] // Stable record identities for live-iteration semantics
  mut next_entry_id : Int32
  // None = use realm's Map.prototype; Some(Null) = explicit null; Some(v) = override
  mut prototype : Value?
  // Expando properties: stores instance fields from subclasses (class D extends Map)
  bag : PropertyBag
  mut extensible : Bool
}

///|
/// Construct MapData with entries and an empty property bag (no expando properties).
pub fn MapData::MapData(
  entries : Array[(Value, Value)],
  prototype~ : Value? = None,
) -> MapData {
  let entry_ids : Array[Int32] = []
  for i in 0..<entries.length() {
    entry_ids.push(i)
  }
  {
    entries,
    entry_ids,
    next_entry_id: entries.length(),
    prototype,
    bag: PropertyBag(),
    extensible: true,
  }
}

///|
/// Set data structure - stores unique values with insertion order preservation
/// Uses SameValueZero for value comparison (NaN === NaN, +0 === -0)
pub(all) struct SetData {
  values : Array[Value] // Array of unique values (includes tombstoned slots when Some(tombstones))
  // tombstones is Some while tombstone mode is active (set by make_set_iterator or
  // forEach). delete/clear tombstone instead of compacting when Some, so that stored
  // numeric cursor indices remain valid across concurrent iterators.
  // Compaction ONLY happens at forEach exit when tombstones_pre_existed=false.
  // Iterator exhaustion does NOT compact — multiple live iterators share the same
  // tombstone set and compacting on one would corrupt the other's stored cursor.
  mut tombstones : @set.Set[Int32]?
  // Counts active forEach calls. forEach uses this to guard the compaction it owns:
  // a nested for..of that exhausts inside a forEach body checks iteration_depth>0
  // to avoid compacting while the forEach cursor is still walking.
  mut iteration_depth : Int32
  // None = use realm's Set.prototype; Some(Null) = explicit null; Some(v) = override
  mut prototype : Value?
  // Expando properties: stores instance fields from subclasses (class D extends Set)
  bag : PropertyBag
  mut extensible : Bool
}

///|
/// Construct SetData with values and an empty property bag (no expando properties).
pub fn SetData::SetData(
  values : Array[Value],
  prototype~ : Value? = None,
) -> SetData {
  {
    values,
    tombstones: None,
    iteration_depth: 0,
    prototype,
    bag: PropertyBag(),
    extensible: true,
  }
}

///|
/// Live element count — values.length() minus tombstoned slots.
pub fn SetData::effective_size(self : SetData) -> Int32 {
  let ts_count = match self.tombstones {
    None => 0
    Some(ts) => ts.length()
  }
  self.values.length() - ts_count
}

///|
/// Promise state per ECMAScript spec
priv enum PromiseState {
  Pending(
    fulfill_reactions~ : Array[PromiseReaction],
    reject_reactions~ : Array[PromiseReaction],
  )
  Fulfilled(Value)
  Rejected(Value)
}

///|
/// Promise reaction record - stores callbacks for promise resolution.
priv enum PromiseReaction {
  Chained(
    handler~ : Value?,
    resolve~ : Value,
    reject~ : Value,
    kind~ : PromiseReactionType,
  )
  Observe(handler~ : Value)
}

///|
priv enum PromiseReactionType {
  Fulfill
  Reject
}

///|
/// Promise data structure per ECMAScript spec (abstract outside runtime).
pub struct PromiseData {
  priv mut state : PromiseState
  priv mut is_handled : Bool // Whether .catch or second arg to .then was provided
  priv bag : PropertyBag
  priv mut extensible : Bool
  // None = use realm's Promise.prototype; Some(Null) = explicit null; Some(v) = override
  priv mut prototype : Value?
}

///|
/// Create a new pending promise data structure
pub fn new_promise_data(prototype? : Value) -> PromiseData {
  {
    state: Pending(fulfill_reactions=[], reject_reactions=[]),
    is_handled: false,
    bag: PropertyBag(),
    extensible: true,
    prototype,
  }
}

///|
pub fn PromiseData::get_prototype(
  self : PromiseData,
  realm_state : RealmState,
) -> Value {
  self.prototype.unwrap_or_else(fn() { realm_state.get_promise_proto() })
}

///|
pub fn PromiseData::set_prototype(self : PromiseData, proto : Value) -> Unit {
  self.prototype = Some(proto)
}

///|
pub fn PromiseData::property_bag(self : PromiseData) -> PropertyBag {
  self.bag
}

///|
/// Proxy data structure - wraps a target and handler for meta-programming
pub(all) struct ProxyData {
  mut target : Value? // None when revoked
  mut handler : Value? // None when revoked
  is_callable : Bool // Set at creation time, persists after revocation
  is_constructor : Bool // Set at creation time, persists after revocation
}

///|
pub(all) enum Value {
  Number(Double)
  String_(String)
  Bool(Bool)
  Null
  Undefined
  Object(ObjectData)
  Array(ArrayData)
  Symbol(SymbolData)
  Map(MapData)
  Set(SetData)
  Promise(PromiseData)
  Proxy(ProxyData)
}

///|
// Engine-private negative symbol IDs are reserved in docs/development.md.
// -1 and -2 are Array exotic override slots stored in PropertyBag symbol maps;
// they must not collide with function realm metadata or traversal markers.
const ARRAY_LENGTH_OVERRIDE_SYMBOL_ID = -1

///|
const ARRAY_PROTOTYPE_OVERRIDE_SYMBOL_ID = -2

///|
fn default_data_descriptor() -> PropDescriptor {
  Data(writable=true, enumerable=true, configurable=true)
}

///|
/// Store sparse Array length state in the ArrayData PropertyBag. This keeps
/// Array exotic state attached to the array object instead of a module-level
/// identity side table, using a non-forgeable internal symbol id so ordinary
/// string-keyed property lookup cannot observe it.
pub fn set_array_length_override(arr : ArrayData, len : Int64) -> Unit {
  arr.bag.set_symbol(ARRAY_LENGTH_OVERRIDE_SYMBOL_ID, Number(len.to_double()))
}

///|
pub fn get_array_length_override(arr : ArrayData) -> Int64? {
  match arr.bag.get_symbol(ARRAY_LENGTH_OVERRIDE_SYMBOL_ID) {
    Some(Number(n)) => Some(n.to_int64())
    _ => None
  }
}

///|
pub fn clear_array_length_override(arr : ArrayData) -> Unit {
  arr.bag.delete_symbol(ARRAY_LENGTH_OVERRIDE_SYMBOL_ID)
  arr.bag.delete_symbol_descriptor(ARRAY_LENGTH_OVERRIDE_SYMBOL_ID)
}

///|
pub fn set_array_prototype_override(arr : ArrayData, proto : Value) -> Unit {
  arr.bag.set_symbol(ARRAY_PROTOTYPE_OVERRIDE_SYMBOL_ID, proto)
}

///|
pub fn get_array_prototype_override(arr : ArrayData) -> Value? {
  arr.bag.get_symbol(ARRAY_PROTOTYPE_OVERRIDE_SYMBOL_ID)
}

///|
pub fn set_array_named_prop(
  arr : ArrayData,
  key : String,
  value : Value,
) -> Unit {
  arr.bag.properties[key] = value
  if !arr.bag.descriptors.contains(key) {
    arr.bag.descriptors[key] = default_data_descriptor()
  }
}

///|
pub fn get_array_named_prop(arr : ArrayData, key : String) -> Value? {
  arr.bag.properties.get(key)
}

///|
pub fn set_array_symbol_prop(
  arr : ArrayData,
  sym_id : Int32,
  value : Value,
) -> Unit {
  arr.bag.set_symbol(sym_id, value)
  if !arr.bag.has_symbol_descriptor(sym_id) {
    arr.bag.set_symbol_descriptor(sym_id, default_data_descriptor())
  }
}

///|
pub fn get_array_symbol_prop(arr : ArrayData, sym_id : Int32) -> Value? {
  arr.bag.get_symbol(sym_id)
}

///|
pub fn set_array_iterator_override(
  arr : ArrayData,
  well_known_symbols~ : WellKnownSymbols,
  getter : Value?,
  value : Value?,
) -> Unit {
  let iterator_sym = well_known_symbols.iterator
  match value {
    Some(v) => arr.bag.set_symbol(iterator_sym.id, v)
    None => arr.bag.delete_symbol(iterator_sym.id)
  }
  arr.bag.set_symbol_descriptor(
    iterator_sym.id,
    match getter {
      Some(_) =>
        Accessor(getter~, setter=None, enumerable=false, configurable=true)
      None => Data(writable=true, enumerable=false, configurable=true)
    },
  )
}

///|
pub fn get_array_iterator_override(
  arr : ArrayData,
  well_known_symbols~ : WellKnownSymbols,
) -> (Value?, Value?) {
  let iterator_sym = well_known_symbols.iterator
  let getter = match arr.bag.get_symbol_descriptor(iterator_sym.id) {
    Some(Accessor(getter~, ..)) => getter
    _ => None
  }
  let value = arr.bag.get_symbol(iterator_sym.id)
  (getter, value)
}

///|
pub suberror JsException {
  JsException(Value)
}

///|
pub impl Show for Value with fn output(self, logger) {
  match self {
    Number(n) => {
      // Format integers without decimal point
      let i = n.to_int()
      if i.to_double() == n && !n.is_inf() && !n.is_nan() {
        logger.write_string(i.to_string())
      } else {
        logger.write_string(n.to_string())
      }
    }
    String_(s) => logger.write_string(s)
    Bool(b) => logger.write_string(b.to_string())
    Null => logger.write_string("null")
    Undefined => logger.write_string("undefined")
    Object(data) =>
      match data.kind {
        Callable(UserFunc(func)) =>
          match func.name {
            Some(n) => logger.write_string("function \{n}() { [code] }")
            None => logger.write_string("function() { [code] }")
          }
        Callable(ArrowFunc(_) | ArrowFuncExt(_)) =>
          logger.write_string("() => { [code] }")
        Callable(UserFuncExt(func)) =>
          match func.name {
            Some(n) => logger.write_string("function \{n}() { [code] }")
            None => logger.write_string("function() { [code] }")
          }
        Callable(BoundFunc(_, _, _)) =>
          logger.write_string("function bound() { [native code] }")
        Callable(NativeCallable(name, _) | NativeCallableWithContext(name, _)) =>
          logger.write_string("function \{name}() { [native code] }")
        Callable(NonConstructableCallable(name, _)) =>
          logger.write_string("function \{name}() { [native code] }")
        Callable(FuncCallMethod(_)) =>
          logger.write_string("function call() { [native code] }")
        Callable(FuncApplyMethod(_)) =>
          logger.write_string("function apply() { [native code] }")
        Callable(MethodCallable(name, _)) =>
          logger.write_string("function \{name}() { [native code] }")
        Callable(
          InterpreterCallable(name, _, ..)
          | InterpreterCallableWithContext(name, _),
        ) => logger.write_string("function \{name}() { [native code] }")
        Callable(ExecutorCallable(executable)) =>
          logger.write_string(
            "function \{executable.name()}() { [native code] }",
          )
        Callable(NonConstructableInterpreterCallable(name, _)) =>
          logger.write_string("function \{name}() { [native code] }")
        Callable(ConstructorOnlyCallable(name, _)) =>
          logger.write_string("function \{name}() { [native code] }")
        Callable(ClassConstructor({ name, .. })) =>
          logger.write_string("class \{name} { [code] }")
        StringObject(s) => logger.write_string(s)
        NumberObject(n) => Number(n).output(logger)
        BooleanObject(b) => logger.write_string(b.to_string())
        _ =>
          if data.class_name.has_suffix("Error") {
            let name = match data.bag.properties.get("name") {
              Some(String_(s)) => s
              _ => data.class_name
            }
            let msg = match data.bag.properties.get("message") {
              Some(String_(s)) => s
              _ => ""
            }
            if msg == "" {
              logger.write_string(name)
            } else {
              logger.write_string(name + ": " + msg)
            }
          } else {
            logger.write_string("[object \{data.class_name}]")
          }
      }
    Array(data) =>
      logger.write_string(
        data.elements
        .map(fn(v) {
          match v {
            Undefined | Null => ""
            _ => v.to_string()
          }
        })
        .join(","),
      )
    Symbol(sym) =>
      match sym.description {
        Some(desc) => logger.write_string("Symbol(\{desc})")
        None => logger.write_string("Symbol()")
      }
    Map(_) => logger.write_string("[object Map]")
    Set(_) => logger.write_string("[object Set]")
    Promise(_) => logger.write_string("[object Promise]")
    Proxy(proxy_data) =>
      if proxy_data.is_callable {
        logger.write_string("function proxy() { [native code] }")
      } else {
        logger.write_string("[object Object]")
      }
  }
}

///|
pub extend Value with Show::{output, to_string}
