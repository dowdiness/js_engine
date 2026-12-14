///|
fn module_export_entry_is_live_cell(value : Value) -> Bool {
  match value {
    Object(data) => data.class_name == "ModuleExportCell"
    _ => false
  }
}

///|
/// A private thunk for exported bindings that exist during module
/// instantiation but have not been initialized yet. Namespace access resolves
/// this marker to the ReferenceError required for TDZ exports.
fn make_module_tdz_marker(export_name : String) -> Value {
  Object({
    bag: PropertyBag(),
    prototype: Null,
    kind: Callable(
      NonConstructableCallable("tdz \{export_name}", fn(_args) raise {
        raise @errors.ReferenceError(
          message="Cannot access '\{export_name}' before initialization",
        )
      }),
    ),
    class_name: "ModuleTDZ",
    extensible: false,
  })
}

///|
/// A private cell used while a module is evaluating. It lets module namespace
/// getters observe the current value of a local export before final exports are
/// materialized into plain values.
fn make_module_export_cell(
  export_name : String,
  local_name : String,
  env : Environment,
) -> Value {
  Object({
    bag: PropertyBag(),
    prototype: Null,
    kind: Callable(
      NonConstructableCallable("get export \{export_name}", fn(_args) raise {
        env.get(local_name)
      }),
    ),
    class_name: "ModuleExportCell",
    extensible: false,
  })
}

///|
fn make_module_import_cell(
  export_name : String,
  module_exports : Map[String, Value],
) -> Value {
  Object({
    bag: PropertyBag(),
    prototype: Null,
    kind: Callable(
      NonConstructableCallable("get import \{export_name}", fn(_args) raise {
        match module_exports.get(export_name) {
          Some(value) => resolve_module_export_value(value)
          None =>
            raise @errors.SyntaxError(
              message="Module does not export '\{export_name}'",
            )
        }
      }),
    ),
    class_name: "ModuleExportCell",
    extensible: false,
  })
}

///|
fn resolve_module_export_value(value : Value) -> Value raise Error {
  match value {
    Object(data) if data.class_name == "ModuleExportCell" ||
      data.class_name == "ModuleTDZ" =>
      match data.kind {
        Callable(NonConstructableCallable(_, get_value)) => get_value([])
        _ => Undefined
      }
    _ => value
  }
}

///|
fn make_module_namespace_getter(
  module_exports : Map[String, Value],
  export_name : String,
) -> Value {
  make_native_func(name="get \{export_name}", length=0, fn(_args) raise {
    match module_exports.get(export_name) {
      Some(value) => resolve_module_export_value(value)
      None => Undefined
    }
  })
}

///|
fn Interpreter::create_module_namespace_object(
  self : Interpreter,
  module_exports : Map[String, Value],
) -> Value {
  for entry in self.module_namespace_cache {
    if physical_equal(entry.0, module_exports) {
      return entry.1
    }
  }
  let ns_props : Map[String, Value] = Map([])
  let ns_descs : Map[String, PropDescriptor] = Map([])
  module_exports.each(fn(k, _v) {
    ns_props[k] = Undefined
    ns_descs[k] = {
      writable: false,
      enumerable: true,
      configurable: false,
      getter: Some(make_module_namespace_getter(module_exports, k)),
      setter: None,
      is_accessor: true,
    }
  })
  let symbol_props : Map[Int32, Value] = Map([])
  let symbol_descs : Map[Int32, PropDescriptor] = Map([])
  let tag_sym = self.realm_state.well_known_symbols.to_string_tag
  symbol_props[tag_sym.id] = String_("Module")
  symbol_descs[tag_sym.id] = {
    writable: false,
    enumerable: false,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let ns_obj : Value = Object({
    bag: make_property_bag(
      properties=ns_props,
      descriptors=ns_descs,
      symbol_properties=symbol_props,
      symbol_descriptors=symbol_descs,
    ),
    prototype: Null,
    kind: Ordinary,
    class_name: "Module",
    extensible: false,
  })
  self.module_namespace_cache.push((module_exports, ns_obj))
  ns_obj
}

///|
fn module_namespace_export_descriptor() -> PropDescriptor {
  {
    writable: true,
    enumerable: true,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }
}

///|
/// Observed lexical collection for interpreter-owned namespace traversal;
/// sorting is bookkeeping after every namespace key has been charged.
fn module_namespace_own_string_keys_observed(
  interp : Interpreter,
  data : ObjectData,
) -> Array[String] raise Error {
  let keys : Array[String] = []
  data.bag.properties.each(fn(k, _) raise {
    interp.observe_execution_step()
    keys.push(k)
  })
  keys.sort_by(fn(a, b) { a.lexical_compare(b) })
  keys
}

///|
fn Interpreter::module_namespace_get_own_property_pair(
  self : Interpreter,
  data : ObjectData,
  prop_key : Value,
) -> (PropDescriptor, Value)? raise Error {
  match prop_key {
    String_(key) =>
      if data.bag.properties.contains(key) {
        Some(
          (
            module_namespace_export_descriptor(),
            self.get_property(Object(data), key, @token.Loc::default()),
          ),
        )
      } else {
        None
      }
    _ => ordinary_get_own_property_pair(Object(data), prop_key)
  }
}

///|
fn Interpreter::module_namespace_define_own_property(
  self : Interpreter,
  data : ObjectData,
  prop_key : Value,
  partial : PartialDescriptor,
) -> Bool? raise Error {
  match prop_key {
    String_(key) => {
      if !data.bag.properties.contains(key) {
        return Some(false)
      }
      match partial.configurable {
        Some(true) => return Some(false)
        _ => ()
      }
      match partial.enumerable {
        Some(false) => return Some(false)
        _ => ()
      }
      match partial.writable {
        Some(false) => return Some(false)
        _ => ()
      }
      if partial.is_accessor() {
        return Some(false)
      }
      match partial.value {
        Some(value) => {
          let current = self.get_property(
            Object(data),
            key,
            @token.Loc::default(),
          )
          Some(same_value(current, value))
        }
        None => Some(true)
      }
    }
    _ => None
  }
}

///|
priv struct ModuleRunRecord {
  specifier : String
  stmts : Array[@ast.Stmt]
  exports : Map[String, Value]
  env : Environment
}
