///|
fn interpreter_callable_is_constructor(data : ObjectData) -> Bool {
  data.bag.properties.contains("prototype") &&
  data.class_name != "AsyncFunction" &&
  data.class_name != "GeneratorFunction" &&
  data.class_name != "AsyncGeneratorFunction"
}

///|
/// Check if a Value is a constructor (has [[Construct]] internal method)
pub fn is_constructor_value(v : Value) -> Bool {
  match v {
    Object(data) =>
      match data.kind {
        Callable(UserFunc(fd)) => !fd.is_method
        Callable(UserFuncExt(fd)) => !fd.is_method
        Callable(NativeCallable(_, _)) => true
        Callable(NativeCallableWithContext(_, _)) => true
        Callable(ClassConstructor(_)) => true
        Callable(ConstructorOnlyCallable(_, _)) => true
        Callable(BoundFunc(target, _, _)) => is_constructor_value(target)
        Callable(NonConstructableCallable(_, _)) => false
        Callable(NonConstructableInterpreterCallable(_, _)) => false
        Callable(MethodCallable(_, _)) => false
        Callable(
          InterpreterCallable(_, _)
          | InterpreterCallableWithContext(_, _),
        ) =>
          // InterpreterCallable is a constructor if it has a prototype property
          // (builtin constructors like Map, Set, Promise have prototype).
          // Generator functions are the spec-visible exception: they have a
          // prototype property but no [[Construct]].
          interpreter_callable_is_constructor(data)
        Callable(ExecutorCallable(executable)) => executable.is_constructable()
        Callable(
          ArrowFunc(_)
          | ArrowFuncExt(_)
          | FuncCallMethod(_)
          | FuncApplyMethod(_),
        ) => false
        _ => false
      }
    Proxy(pd) => pd.is_constructor
    _ => false
  }
}

///|
/// Check if a Value is a function (has a callable)
pub fn is_function_value(v : Value) -> Bool {
  match v {
    Object(data) => data.kind is Callable(_)
    _ => false
  }
}

///|
/// Check if a Value is an object per ES Type(v) is Object (§6.1.7).
/// Returns true for any Value variant that represents a JavaScript object
/// reference; false for language primitives (Number, String_, Bool, Null,
/// Undefined, Symbol, BigInt).
pub fn is_object_value(v : Value) -> Bool {
  match v {
    Object(_) | Array(_) | Map(_) | Set(_) | Promise(_) | Proxy(_) => true
    _ => false
  }
}

///|
/// Per-interpreter symbol state: ID counter, all-symbols table,
/// and the Symbol.for() / Symbol.keyFor() registry.
/// Passed through setup functions so that closures can capture it
/// without needing an Interpreter reference.
pub(all) struct SymbolState {
  mut symbol_id_counter : Int32
  all_symbols : Map[Int32, SymbolData]
  global_symbol_registry : Map[String, SymbolData]
  symbol_registry_reverse : Map[Int32, String]
  well_known_symbols : WellKnownSymbols
}

///|
pub fn SymbolState::new(initial_id~ : Int32 = 0) -> SymbolState {
  let all_symbols : Map[Int32, SymbolData] = Map([])
  let mut next_id : Int32 = initial_id
  fn alloc(desc : String) -> SymbolData {
    let id = next_id
    next_id += 1
    let sym : SymbolData = { id, description: Some(desc), }
    all_symbols[id] = sym
    sym
  }
  let well_known_symbols : WellKnownSymbols = {
    iterator: alloc("Symbol.iterator"),
    to_primitive: alloc("Symbol.toPrimitive"),
    to_string_tag: alloc("Symbol.toStringTag"),
    has_instance: alloc("Symbol.hasInstance"),
    is_concat_spreadable: alloc("Symbol.isConcatSpreadable"),
    species: alloc("Symbol.species"),
    match_sym: alloc("Symbol.match"),
    match_all: alloc("Symbol.matchAll"),
    replace: alloc("Symbol.replace"),
    search: alloc("Symbol.search"),
    split: alloc("Symbol.split"),
    unscopables: alloc("Symbol.unscopables"),
    async_iterator: alloc("Symbol.asyncIterator"),
  }
  {
    symbol_id_counter: next_id,
    all_symbols,
    global_symbol_registry: Map([]),
    symbol_registry_reverse: Map([]),
    well_known_symbols,
  }
}

///|
/// Create a new symbol with a unique ID, registering it in this SymbolState.
pub fn SymbolState::new_symbol(
  self : SymbolState,
  description : String?,
) -> SymbolData {
  let id = self.symbol_id_counter
  self.symbol_id_counter = id + 1
  let sym : SymbolData = { id, description, }
  self.all_symbols[id] = sym
  sym
}

///|
/// Get a symbol by its ID from this SymbolState.
pub fn SymbolState::get_symbol_by_id(
  self : SymbolState,
  id : Int32,
) -> SymbolData? {
  self.all_symbols.get(id)
}

///|
/// Realm-owned well-known symbol identities.
///
/// These values are allocated from the realm's SymbolState before user code can
/// create symbols, preserving the existing well-known symbol IDs while moving
/// ownership out of per-symbol module globals.
pub(all) struct WellKnownSymbols {
  iterator : SymbolData
  async_iterator : SymbolData
  has_instance : SymbolData
  is_concat_spreadable : SymbolData
  to_primitive : SymbolData
  to_string_tag : SymbolData
  match_sym : SymbolData
  match_all : SymbolData
  replace : SymbolData
  search : SymbolData
  species : SymbolData
  split : SymbolData
  unscopables : SymbolData
}

///|
/// Get the Symbol.toStringTag value by walking the prototype chain.
/// Checks symbol properties and evaluates getter descriptors if present.
/// Per spec, errors thrown by @@toStringTag getters propagate to the caller.
pub fn get_tostringtag_value(
  data : ObjectData,
  well_known_symbols : WellKnownSymbols,
) -> String? raise Error {
  let sym = well_known_symbols.to_string_tag
  // Walk the object and its prototype chain
  let mut current : Value = Object(data)
  while true {
    match current {
      Object(obj_data) => {
        // Check for getter descriptor on symbol property
        match obj_data.bag.symbol_descriptors.get(sym.id) {
          Some(desc) =>
            match desc.getter {
              Some(getter_fn) =>
                // Call the getter with the original object as `this`
                match getter_fn {
                  Object(getter_data) =>
                    match getter_data.kind {
                      Callable(MethodCallable(_, f)) => {
                        let result = f(Object(data), [])
                        match result {
                          String_(s) => return Some(s)
                          _ => return None
                        }
                      }
                      Callable(
                        NativeCallable(_, f)
                        | NonConstructableCallable(_, f),
                      ) => {
                        let result = f([Object(data)])
                        match result {
                          String_(s) => return Some(s)
                          _ => return None
                        }
                      }
                      Callable(NativeCallableWithContext(_, f)) => {
                        let result = f(Call, [Object(data)])
                        match result {
                          String_(s) => return Some(s)
                          _ => return None
                        }
                      }
                      _ => return None
                    }
                  _ => return None
                }
              None => ()
            }
          None => ()
        }
        // Check direct symbol property value
        match obj_data.bag.symbol_properties.get(sym.id) {
          Some(String_(s)) => return Some(s)
          Some(_) => return None // non-string toStringTag, short-circuit per spec
          None => ()
        }
        current = obj_data.prototype
      }
      _ => break
    }
  }
  None
}
