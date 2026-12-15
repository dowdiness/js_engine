///|
pub fn RealmState::set_array_proto_values_intrinsic(
  self : RealmState,
  values_fn : Value,
) -> Unit {
  self.array_proto_values_intrinsic = Some(values_fn)
}

///|
pub fn RealmState::get_array_proto_values_intrinsic(
  self : RealmState,
) -> Value? {
  self.array_proto_values_intrinsic
}

///|
fn make_iterator_result_object(value : Value, done : Bool) -> Value {
  Object({
    bag: make_property_bag(properties={ "value": value, "done": Bool(done) }),
    prototype: Null,
    kind: Ordinary,
    class_name: "Object",
    extensible: true,
  })
}

///|
fn make_iterator_result_object_with_proto(
  value : Value,
  done : Bool,
  proto : Value,
) -> Value {
  Object({
    bag: make_property_bag(properties={ "value": value, "done": Bool(done) }),
    prototype: proto,
    kind: Ordinary,
    class_name: "Object",
    extensible: true,
  })
}

///|
fn array_iterator_type_error() -> Value raise Error {
  raise @errors.TypeError(
    message="Array Iterator.prototype.next requires that |this| be an Array Iterator",
  )
}

///|
fn array_iterator_result_value(
  kind : CollectionIterationKind,
  current : Int64,
  target : Value,
  interp : Interpreter,
) -> Value raise Error {
  match kind {
    Keys => Number(current.to_double())
    Values => get_array_like_element_interp(interp, target, current)
    Entries =>
      make_array([
        Number(current.to_double()),
        get_array_like_element_interp(interp, target, current),
      ])
  }
}

///|
/// Construct a built-in iterator object with an empty `PropertyBag` and a typed
/// `ObjectKind` payload, avoiding eager `PropertyBagAux` allocation.
pub fn make_builtin_iterator(
  prototype~ : Value,
  kind~ : ObjectKind,
  class_name~ : String,
) -> Value {
  Object({ bag: PropertyBag(), prototype, kind, class_name, extensible: true, })
}

///|
fn array_iterator_next(
  interp : Interpreter,
  this_val : Value,
) -> Value raise Error {
  guard this_val is Object({ kind: ArrayIterator(kind~, ..) as iter, .. }) else {
    return array_iterator_type_error()
  }
  guard iter.iterated is Some(target) else {
    return make_iterator_result_object(Undefined, true)
  }
  let current = iter.next_index
  let total : Int64 = match target {
    Object({ kind: TypedArray(ta), .. }) => {
      if ta.buffer.detached {
        raise @errors.TypeError(
          message="Cannot iterate over a detached ArrayBuffer",
        )
      }
      ta.array_length.to_int64()
    }
    _ => to_array_like_length_interp(target, interp)
  }
  if current >= total {
    iter.iterated = None
    return make_iterator_result_object(Undefined, true)
  }
  iter.next_index = current + 1L
  let value = array_iterator_result_value(kind, current, target, interp)
  make_iterator_result_object(value, false)
}

///|
/// Per ES spec, %IteratorPrototype% has [Symbol.iterator] that returns `this`
/// and its [[Prototype]] is %Object.prototype% (§27.1.2).
fn make_iterator_proto_value(
  well_known_symbols : WellKnownSymbols,
  realm_state : RealmState,
) -> Value {
  let iterator_sym = well_known_symbols.iterator
  let proto_sym_props : Map[Int32, Value] = Map([])
  proto_sym_props[iterator_sym.id] = make_method_func(
    name="[Symbol.iterator]",
    length=0,
    realm_state=Some(realm_state),
    fn(this_val, _args) { this_val },
  )
  let proto_sym_descs : Map[Int32, PropDescriptor] = Map([])
  proto_sym_descs[iterator_sym.id] = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  Object({
    bag: make_property_bag(
      symbol_properties=proto_sym_props,
      symbol_descriptors=proto_sym_descs,
    ),
    prototype: realm_state.get_obj_proto(),
    kind: Ordinary,
    class_name: "Iterator",
    extensible: true,
  })
}

///|
/// Get or create the realm-owned %IteratorPrototype%.
pub fn RealmState::get_iterator_proto(self : RealmState) -> Value {
  match self.runtime_iterator_prototypes.iterator_proto {
    Some(proto) => proto
    None => {
      let proto = make_iterator_proto_value(self.well_known_symbols, self)
      self.runtime_iterator_prototypes.iterator_proto = Some(proto)
      proto
    }
  }
}

///|
/// Build a standard realm-owned `%*IteratorPrototype%` inheriting from
/// `%IteratorPrototype%` with `next` and `[Symbol.toStringTag]`.
pub fn RealmState::make_iterator_proto(
  self : RealmState,
  name : String,
  next_fn : Value,
) -> Value {
  let tostringtag_sym = self.well_known_symbols.to_string_tag
  let sym_props : Map[Int32, Value] = Map([])
  sym_props[tostringtag_sym.id] = String_(name)
  let sym_descs : Map[Int32, PropDescriptor] = Map([])
  sym_descs[tostringtag_sym.id] = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  Object({
    bag: make_property_bag(
      properties={ "next": next_fn },
      descriptors={
        "next": {
          writable: true,
          enumerable: false,
          configurable: true,
          getter: None,
          setter: None,
          is_accessor: false,
        },
      },
      symbol_properties=sym_props,
      symbol_descriptors=sym_descs,
    ),
    prototype: self.get_iterator_proto(),
    kind: Ordinary,
    class_name: name,
    extensible: true,
  })
}

///|
/// Get or create the realm-owned %ArrayIteratorPrototype%.
pub fn RealmState::get_array_iterator_proto(self : RealmState) -> Value {
  match self.runtime_iterator_prototypes.array_iterator_proto {
    Some(proto) => proto
    None => {
      let proto = self.make_iterator_proto(
        "Array Iterator",
        make_interp_method_func(name="next", length=0, realm_state=Some(self), fn(
          interp,
          this_val,
          _args,
        ) raise {
          array_iterator_next(interp, this_val)
        }),
      )
      self.runtime_iterator_prototypes.array_iterator_proto = Some(proto)
      proto
    }
  }
}

///|
/// Create an Array Iterator object with a live target and iteration kind.
fn make_array_iterator_value_with_proto(
  arr_iter_proto : Value,
  target : Value,
  kind : CollectionIterationKind,
) -> Value {
  make_builtin_iterator(
    prototype=arr_iter_proto,
    kind=ArrayIterator(iterated=Some(target), next_index=0L, kind~),
    class_name="Array Iterator",
  )
}

///|
pub fn RealmState::make_array_iterator_value(
  self : RealmState,
  arr : ArrayData,
) -> Value {
  make_array_iterator_value_with_proto(
    self.get_array_iterator_proto(),
    Array(arr),
    Values,
  )
}

///|
fn RealmState::make_array_iterator_for_value(
  self : RealmState,
  val : Value,
  kind : CollectionIterationKind,
) -> Value raise Error {
  match val {
    Null | Undefined =>
      raise @errors.TypeError(
        message="Cannot convert undefined or null to object",
      )
    _ => ()
  }
  make_array_iterator_value_with_proto(
    self.get_array_iterator_proto(),
    val,
    kind,
  )
}

///|
/// Create an array-like values iterator for objects with a `length` property.
pub fn RealmState::make_array_like_iterator_value(
  self : RealmState,
  val : Value,
) -> Value raise Error {
  self.make_array_values_iterator_value(val)
}

///|
pub fn RealmState::make_array_keys_iterator_value(
  self : RealmState,
  val : Value,
) -> Value raise Error {
  self.make_array_iterator_for_value(val, Keys)
}

///|
pub fn RealmState::make_array_values_iterator_value(
  self : RealmState,
  val : Value,
) -> Value raise Error {
  self.make_array_iterator_for_value(val, Values)
}

///|
pub fn RealmState::make_array_entries_iterator_value(
  self : RealmState,
  val : Value,
) -> Value raise Error {
  self.make_array_iterator_for_value(val, Entries)
}

///|
fn string_iterator_type_error() -> Value raise Error {
  raise @errors.TypeError(
    message="String Iterator.prototype.next requires that |this| be a String Iterator",
  )
}

///|
// §22.1.5.2.1 %StringIteratorPrototype%.next()
fn string_iterator_next(this_val : Value) -> Value raise Error {
  guard this_val is Object({ kind: StringIterator(..) as iter, .. }) else {
    return string_iterator_type_error()
  }
  // §22.1.5.2.1 step 7: [[IteratedString]] is undefined → already done
  guard iter.iterated is Some(s) else {
    return create_iter_result(Undefined, true)
  }
  let index = iter.next_index
  let len = s.length()
  guard index < len else {
    iter.iterated = None
    return create_iter_result(Undefined, true)
  }
  // WTF-16 code-unit step: consume a valid surrogate pair as 2 units while
  // preserving unpaired lone surrogates as single units per §22.1.5.2.1.
  let next_index = match s[index] {
    0xD800..<=0xDBFF if index + 1 < len && s[index + 1] is (0xDC00..<=0xDFFF) =>
      index + 2
    _ => index + 1
  }
  iter.next_index = next_index
  create_iter_result(
    String_(s.unsafe_substring(start=index, end=next_index)),
    false,
  )
}

///|
/// Get or create the realm-owned %StringIteratorPrototype%.
pub fn RealmState::get_string_iterator_proto(self : RealmState) -> Value {
  match self.runtime_iterator_prototypes.string_iterator_proto {
    Some(proto) => proto
    None => {
      let proto = self.make_iterator_proto(
        "String Iterator",
        make_method_func(name="next", length=0, realm_state=Some(self), fn(
          this_val,
          _args,
        ) raise {
          string_iterator_next(this_val)
        }),
      )
      self.runtime_iterator_prototypes.string_iterator_proto = Some(proto)
      proto
    }
  }
}

///|
// §22.1.5.1 CreateStringIterator: stores [[IteratedString]] and
// [[StringIteratorNextIndex]] directly in ObjectKind::StringIterator.
fn make_string_iterator_value_with_proto(
  str_iter_proto : Value,
  s : String,
) -> Value {
  make_builtin_iterator(
    prototype=str_iter_proto,
    kind=StringIterator(iterated=Some(s), next_index=0),
    class_name="String Iterator",
  )
}

///|
pub fn RealmState::make_string_iterator_value(
  self : RealmState,
  s : String,
) -> Value {
  make_string_iterator_value_with_proto(self.get_string_iterator_proto(), s)
}

///|
fn make_async_iterator_proto_value(
  well_known_symbols : WellKnownSymbols,
  realm_state : RealmState,
) -> Value {
  let async_iterator_sym = well_known_symbols.async_iterator
  let async_iter_sym_props : Map[Int32, Value] = Map([])
  async_iter_sym_props[async_iterator_sym.id] = make_method_func(
    name="[Symbol.asyncIterator]",
    length=0,
    realm_state=Some(realm_state),
    fn(this_val, _args) { this_val },
  )
  let async_iter_sym_descs : Map[Int32, PropDescriptor] = Map([])
  async_iter_sym_descs[async_iterator_sym.id] = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  Object({
    bag: make_property_bag(
      symbol_properties=async_iter_sym_props,
      symbol_descriptors=async_iter_sym_descs,
    ),
    prototype: realm_state.get_obj_proto(),
    kind: Ordinary,
    class_name: "AsyncIterator",
    extensible: true,
  })
}

///|
/// Optionally close the sync iterator when closeOnRejection is true and done is false.
/// ThrowCompletion path only (§7.4.11 step 5) — close errors are discarded.
fn try_close_on_rejection(
  ip : Interpreter,
  sync_iterator : Value,
  loc : @token.Loc,
  done : Bool,
  close_on_rejection : Bool,
) -> Unit {
  if !done && close_on_rejection {
    ip.iterator_close_throw(sync_iterator, loc)
  }
}

///|
/// AsyncFromSyncIteratorContinuation (§27.1.4.1.1)
/// Resolves the sync iterator result value through a Promise chain,
/// and optionally closes the sync iterator on rejection.
/// closeOnRejection=true: close sync iterator before rejecting the promise.
/// closeOnRejection=false: only the onFulfilled handler is attached.
fn async_from_sync_continuation(
  ip : Interpreter,
  result : Value,
  sync_iterator : Value,
  close_on_rejection : Bool,
) -> Value {
  let loc = @token.Loc::default()

  // Steps 1-2: IteratorComplete(result)
  let done = extract_iterator_done(ip, result, loc) catch {
    e => return make_rejected_intrinsic_promise(ip, ip.error_to_js_value(e))
  }

  // Steps 3-4: IteratorValue(result)
  let value = extract_iterator_value(ip, result, loc) catch {
    e => return make_rejected_intrinsic_promise(ip, ip.error_to_js_value(e))
  }

  // Step 5: PromiseResolve(%Promise%, value)
  let resolved = promise_resolve_intrinsic(ip, value) catch {
    e => {
      // Step 6: If abrupt, done is false, and closeOnRejection is true → close iterator
      try_close_on_rejection(ip, sync_iterator, loc, done, close_on_rejection)
      // Step 7: IfAbruptRejectPromise
      return make_rejected_intrinsic_promise(ip, ip.error_to_js_value(e))
    }
  }

  // Create onFulfilled — common for both paths (steps 12a/13)
  let on_fulfill = make_interp_method_func(
    name="",
    length=1,
    realm_state=Some(ip.realm_state),
    fn(i : Interpreter, _this : Value, args : Array[Value]) -> Value {
      let v = if args.length() > 0 { args[0] } else { Undefined }
      make_iterator_result_object_with_proto(
        v,
        done,
        i.realm_state.get_obj_proto(),
      )
    },
  )

  // Steps 12-14: onRejected depends on closeOnRejection and done
  let on_reject : Value? = if done || !close_on_rejection {
    // Step 12: onRejected is undefined
    None
  } else {
    // Step 13: Create onRejected that closes the iterator first
    Some(
      make_interp_method_func(
        name="",
        length=1,
        realm_state=Some(ip.realm_state),
        fn(i : Interpreter, _this : Value, args : Array[Value]) -> Value raise {
          let e = if args.length() > 0 { args[0] } else { Undefined }
          // Step 13.a.i: Return ? IteratorClose(syncIteratorRecord, ThrowCompletion(error))
          i.iterator_close_throw(sync_iterator, loc)
          raise JsException(e)
        },
      ),
    )
  }
  let capability = PromiseCapability::intrinsic(ip)
  // Step 14: PerformPromiseThen(promise, onFulfilled, onRejected, resultCapability)
  perform_promise_then(
    ip,
    resolved,
    on_fulfilled=on_fulfill,
    on_rejected?=on_reject,
    capability~,
  )
  capability.promise
}

///|
fn Interpreter::error_to_js_value(self : Interpreter, e : Error) -> Value {
  match e {
    JsException(v) => v
    _ => js_error_to_value_with_env(e, Some(self.global))
  }
}

///|
fn extract_iterator_done(
  ip : Interpreter,
  result : Value,
  loc : @token.Loc,
) -> Bool raise Error {
  let done_val = ip.get_property(result, "done", loc)
  is_truthy(done_val)
}

///|
fn extract_iterator_value(
  ip : Interpreter,
  result : Value,
  loc : @token.Loc,
) -> Value raise Error {
  ip.get_property(result, "value", loc)
}

///|
/// Helper: wrap a raise-bound operation with promise-based error handling.
/// Catches any raise and returns a rejected promise instead.
fn reject_on_error(ip : Interpreter, action : () -> Value raise Error) -> Value {
  action() catch {
    e => make_rejected_intrinsic_promise(ip, ip.error_to_js_value(e))
  }
}

///|
/// %AsyncFromSyncIteratorPrototype%.next ( value )
fn async_from_sync_next(
  ip : Interpreter,
  this_val : Value,
  args : Array[Value],
) -> Value {
  reject_on_error(ip, fn() -> Value raise Error {
    let { sync_iterator, sync_next_method: sync_next, } = match this_val {
      Object({ kind: AsyncFromSyncIterator(record), .. }) => record
      _ =>
        raise @errors.TypeError(
          message="%AsyncFromSyncIteratorPrototype%.next called on incompatible receiver",
        )
    }
    let loc = @token.Loc::default()
    let next_args = if args.length() > 0 { [args[0]] } else { [] }
    let result = ip.call_value(sync_next, sync_iterator, next_args, loc)
    guard is_object_value(result) else {
      raise @errors.TypeError(message="Iterator result is not an object")
    }
    async_from_sync_continuation(ip, result, sync_iterator, true)
  })
}

///|
/// %AsyncFromSyncIteratorPrototype%.return ( value )
fn async_from_sync_return(
  ip : Interpreter,
  this_val : Value,
  args : Array[Value],
) -> Value {
  let arg = if args.length() > 0 { args[0] } else { Undefined }
  reject_on_error(ip, fn() -> Value raise Error {
    let sync_iterator = match this_val {
      Object({ kind: AsyncFromSyncIterator({ sync_iterator, .. }), .. }) =>
        sync_iterator
      _ =>
        raise @errors.TypeError(
          message="%AsyncFromSyncIteratorPrototype%.return called on incompatible receiver",
        )
    }
    let loc = @token.Loc::default()
    let return_method = ip.get_property(sync_iterator, "return", loc)
    match return_method {
      Undefined | Null => {
        let obj_proto = ip.realm_state.get_obj_proto()
        let result = make_iterator_result_object_with_proto(
          arg, true, obj_proto,
        )
        make_fulfilled_intrinsic_promise(ip, result)
      }
      _ => {
        let call_result = if args.length() > 0 {
          ip.call_value(return_method, sync_iterator, [arg], loc)
        } else {
          ip.call_value(return_method, sync_iterator, [], loc)
        }
        guard is_object_value(call_result) else {
          raise @errors.TypeError(message="Iterator result is not an object")
        }
        async_from_sync_continuation(ip, call_result, sync_iterator, false)
      }
    }
  })
}

///|
/// %AsyncFromSyncIteratorPrototype%.throw ( value )
fn async_from_sync_throw(
  ip : Interpreter,
  this_val : Value,
  args : Array[Value],
) -> Value {
  let arg = if args.length() > 0 { args[0] } else { Undefined }
  reject_on_error(ip, fn() -> Value raise Error {
    let sync_iterator = match this_val {
      Object({ kind: AsyncFromSyncIterator({ sync_iterator, .. }), .. }) =>
        sync_iterator
      _ =>
        raise @errors.TypeError(
          message="%AsyncFromSyncIteratorPrototype%.throw called on incompatible receiver",
        )
    }
    let loc = @token.Loc::default()
    let throw_method = ip.get_property(sync_iterator, "throw", loc)
    match throw_method {
      Undefined | Null => {
        // Step 7a: IteratorClose(syncIteratorRecord, closeCompletion)
        ip.iterator_close(sync_iterator, loc)
        // If close succeeded, reject with TypeError (step 7b-c)
        raise @errors.TypeError(
          message="%AsyncFromSyncIteratorPrototype%.throw: sync iterator has no throw method",
        )
      }
      _ => {
        let call_result = ip.call_value(throw_method, sync_iterator, [arg], loc)
        guard is_object_value(call_result) else {
          raise @errors.TypeError(message="Iterator result is not an object")
        }
        async_from_sync_continuation(ip, call_result, sync_iterator, true)
      }
    }
  })
}

///|
fn make_async_from_sync_iterator_proto_value(
  well_known_symbols : WellKnownSymbols,
  realm_state : RealmState,
) -> Value {
  let tostringtag_sym = well_known_symbols.to_string_tag
  let async_iterator_sym = well_known_symbols.async_iterator
  let proto_props : Map[String, Value] = Map([])
  let proto_descs : Map[String, PropDescriptor] = Map([])
  let method_desc : PropDescriptor = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  proto_props["next"] = make_interp_method_func(
    name="next",
    length=1,
    realm_state=Some(realm_state),
    fn(ip : Interpreter, this_val : Value, args : Array[Value]) -> Value {
      async_from_sync_next(ip, this_val, args)
    },
  )
  proto_descs["next"] = { ..method_desc, }
  proto_props["return"] = make_interp_method_func(
    name="return",
    length=1,
    realm_state=Some(realm_state),
    fn(ip : Interpreter, this_val : Value, args : Array[Value]) -> Value {
      async_from_sync_return(ip, this_val, args)
    },
  )
  proto_descs["return"] = { ..method_desc, }
  proto_props["throw"] = make_interp_method_func(
    name="throw",
    length=1,
    realm_state=Some(realm_state),
    fn(ip : Interpreter, this_val : Value, args : Array[Value]) -> Value {
      async_from_sync_throw(ip, this_val, args)
    },
  )
  proto_descs["throw"] = { ..method_desc, }
  let sym_props : Map[Int32, Value] = Map([])
  let sym_descs : Map[Int32, PropDescriptor] = Map([])
  sym_props[async_iterator_sym.id] = make_method_func(
    name="[Symbol.asyncIterator]",
    length=0,
    realm_state=Some(realm_state),
    fn(this_val, _args) { this_val },
  )
  sym_descs[async_iterator_sym.id] = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  sym_props[tostringtag_sym.id] = String_("Async-from-Sync Iterator")
  sym_descs[tostringtag_sym.id] = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  Object({
    bag: make_property_bag(
      properties=proto_props,
      descriptors=proto_descs,
      symbol_properties=sym_props,
      symbol_descriptors=sym_descs,
    ),
    prototype: realm_state.get_async_iterator_proto(),
    kind: Ordinary,
    class_name: "Async-from-Sync Iterator",
    extensible: true,
  })
}

///|
/// Create an Async-from-Sync Iterator wrapper per ES262 §27.1.4.
/// Wraps a sync iterator record so it can be used with for-await-of.
/// The instance inherits next/return/throw from %AsyncFromSyncIteratorPrototype%
/// and stores sync iterator data in internal slots.
fn create_async_from_sync_iterator(
  interp : Interpreter,
  sync_iterator : Value,
  sync_next_method : Value,
  _loc : @token.Loc,
) -> Value {
  let async_iter_sym = interp.realm_state.well_known_symbols.async_iterator
  let async_sym_props : Map[Int32, Value] = Map([])
  let async_sym_descs : Map[Int32, PropDescriptor] = Map([])
  async_sym_props[async_iter_sym.id] = make_method_func(
    name="[Symbol.asyncIterator]",
    length=0,
    realm_state=Some(interp.realm_state),
    fn(this_val, _args) { this_val },
  )
  async_sym_descs[async_iter_sym.id] = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let async_from_sync_proto = interp.realm_state.get_async_from_sync_iterator_proto()
  Object({
    bag: make_property_bag(
      symbol_properties=async_sym_props,
      symbol_descriptors=async_sym_descs,
    ),
    prototype: async_from_sync_proto,
    kind: AsyncFromSyncIterator({ sync_iterator, sync_next_method, }),
    class_name: "Async-from-Sync Iterator",
    extensible: true,
  })
}
