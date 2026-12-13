///|
fn register_error_ctor(
  env : Environment,
  realm_state : @runtime.RealmState,
  name : String,
  parent_proto : Value,
) -> Value {
  let nf_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let proto_props : Map[String, Value] = Map([])
  proto_props["name"] = Value::String_(name)
  proto_props["message"] = Value::String_("")
  proto_props["toString"] = @runtime.make_interp_method_func(
    name="toString",
    length=0,
    fn(interp, this_val, _args) raise {
      // Per ES §20.5.3.4: Get(O, "name") / Get(O, "message") walk the prototype
      // chain and invoke accessors. Own-property-only lookup would miss the
      // name that lives on <ErrorType>.prototype.
      guard @runtime.is_object_value(this_val) else {
        raise @errors.TypeError(
          message="Error.prototype.toString requires that 'this' be an Object",
        )
      }
      let loc = @token.Loc::default()
      let name_val = interp.get_property(this_val, "name", loc)
      let name_str = match name_val {
        Undefined => "Error"
        Value::String_(s) => s
        other => interp.to_js_string(other)
      }
      let msg_val = interp.get_property(this_val, "message", loc)
      let msg_str = match msg_val {
        Undefined => ""
        Value::String_(s) => s
        other => interp.to_js_string(other)
      }
      if name_str == "" {
        Value::String_(msg_str)
      } else if msg_str == "" {
        Value::String_(name_str)
      } else {
        Value::String_(name_str + ": " + msg_str)
      }
    },
  )
  let proto_desc : PropDescriptor = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  // Error.prototype class_name should be "Object" per spec (not error type name)
  let proto_obj : Value = Value::Object({
    bag: {
      properties: proto_props,
      symbol_properties: Map([]),
      descriptors: {
        "name": proto_desc,
        "message": proto_desc,
        "toString": proto_desc,
      },
      symbol_descriptors: Map([]),
      internal_slots: Map([]),
      host_slots: Map([]),
    },
    prototype: parent_proto,
    callable: None,
    class_name: "Object",
    extensible: true,
    arraybuffer_state: None,
  })
  // Determine the parent constructor's [[Prototype]] for the error constructor
  // For Error itself, it should be Function.prototype (Null for now, set later)
  // For NativeErrors, it should be the Error constructor
  let ctor_proto : Value = if name == "Error" {
    Null
  } else {
    match env.bindings.get("Error") {
      Some(binding) => binding.value
      None => Null
    }
  }
  let proto_nw_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  env.def_builtin(
    name,
    Value::Object({
      bag: {
        properties: {
          "prototype": proto_obj,
          "name": Value::String_(name),
          "length": Value::Number(1.0),
        },
        symbol_properties: Map([]),
        descriptors: {
          "name": nf_desc,
          "length": nf_desc,
          "prototype": proto_nw_desc,
        },
        symbol_descriptors: Map([]),
        internal_slots: Map([]),
        host_slots: Map([]),
      },
      prototype: ctor_proto,
      callable: Some(
        InterpreterCallableWithContext(name, fn(
          interp,
          context,
          _this_val,
          args,
        ) raise {
          // Error allocates before message/options processing, so an abrupt
          // newTarget.prototype getter must prevent those conversions.
          let instance_proto = builtin_constructor_prototype(
            interp,
            context,
            proto_obj,
            @token.Loc::default(),
            intrinsic_name=name,
          )
          let has_message = args.length() > 0 && !(args[0] is Undefined)
          let message = if has_message {
            match args[0] {
              Value::String_(s) => s
              other => other.to_string()
            }
          } else {
            ""
          }
          let err_props : Map[String, Value] = Map([])
          if has_message {
            err_props["message"] = Value::String_(message)
          }
          err_props["stack"] = Value::String_(name + ": " + message)
          let err_desc : PropDescriptor = {
            writable: true,
            enumerable: false,
            configurable: true,
            getter: None,
            setter: None,
            is_accessor: false,
          }
          let err_descs : Map[String, PropDescriptor] = { "stack": err_desc }
          if has_message {
            err_descs["message"] = err_desc
          }
          // Handle options parameter for cause
          if args.length() > 1 {
            match args[1] {
              Object(opts_data) =>
                if opts_data.bag.properties.contains("cause") {
                  err_props["cause"] = opts_data.bag.properties["cause"]
                  err_descs["cause"] = err_desc
                }
              _ => ()
            }
          }
          Value::Object({
            bag: {
              properties: err_props,
              symbol_properties: Map([]),
              descriptors: err_descs,
              symbol_descriptors: Map([]),
              internal_slots: Map([]),
              host_slots: Map([]),
            },
            prototype: instance_proto,
            callable: None,
            class_name: name,
            extensible: true,
            arraybuffer_state: None,
          })
        }),
      ),
      class_name: "Function",
      extensible: true,
      arraybuffer_state: None,
    }),
  )
  // Register this name in the realm's error registry so that Error.isError
  // can check membership without a hardcoded allowlist.
  realm_state.error_class_names.insert(name)
  // Set ErrorType.prototype.constructor = ErrorType
  match proto_obj {
    Object(data) => {
      let ctor = env.get(name) catch { _ => Undefined }
      @runtime.install_builtin_method(data, "constructor", ctor)
    }
    _ => ()
  }
  proto_obj
}

///|
fn register_aggregate_error_ctor(
  env : Environment,
  realm_state : @runtime.RealmState,
  parent_proto : Value,
) -> Value {
  let nf_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let name = "AggregateError"
  let proto_props : Map[String, Value] = Map([])
  proto_props["name"] = Value::String_(name)
  proto_props["message"] = Value::String_("")
  proto_props["toString"] = @runtime.make_interp_method_func(
    name="toString",
    length=0,
    fn(interp, this_val, _args) raise {
      match this_val {
        Object(_) => ()
        _ =>
          raise @errors.TypeError(
            message="Error.prototype.toString requires that 'this' be an Object",
          )
      }
      let loc = @token.Loc::default()
      let name_val = interp.get_property(this_val, "name", loc)
      let name_str = match name_val {
        Undefined => "Error"
        Value::String_(s) => s
        other => other.to_string()
      }
      let msg_val = interp.get_property(this_val, "message", loc)
      let msg_str = match msg_val {
        Undefined => ""
        Value::String_(s) => s
        other => other.to_string()
      }
      if name_str == "" {
        Value::String_(msg_str)
      } else if msg_str == "" {
        Value::String_(name_str)
      } else {
        Value::String_(name_str + ": " + msg_str)
      }
    },
  )
  let proto_desc : PropDescriptor = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let proto_obj : Value = Value::Object({
    bag: {
      properties: proto_props,
      symbol_properties: Map([]),
      descriptors: {
        "name": proto_desc,
        "message": proto_desc,
        "toString": proto_desc,
      },
      symbol_descriptors: Map([]),
      internal_slots: Map([]),
      host_slots: Map([]),
    },
    prototype: parent_proto,
    callable: None,
    class_name: "Object",
    extensible: true,
    arraybuffer_state: None,
  })
  // AggregateError constructor's [[Prototype]] should be the Error constructor
  let ctor_proto : Value = match env.bindings.get("Error") {
    Some(binding) => binding.value
    None => Null
  }
  let proto_nw_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  env.def_builtin(
    name,
    Value::Object({
      bag: {
        properties: {
          "prototype": proto_obj,
          "length": Value::Number(2.0),
          "name": Value::String_(name),
        },
        symbol_properties: Map([]),
        descriptors: {
          "name": nf_desc,
          "length": nf_desc,
          "prototype": proto_nw_desc,
        },
        symbol_descriptors: Map([]),
        internal_slots: Map([]),
        host_slots: Map([]),
      },
      prototype: ctor_proto,
      callable: Some(
        InterpreterCallableWithContext(name, fn(
          interp,
          context,
          _this_val,
          args,
        ) raise {
          let instance_proto = builtin_constructor_prototype(
            interp,
            context,
            proto_obj,
            @token.Loc::default(),
            intrinsic_name=name,
          )
          let errors_value : Value = if args.length() > 0 {
            args[0]
          } else {
            @runtime.make_array([])
          }
          let message = if args.length() > 1 {
            match args[1] {
              Value::String_(s) => s
              Undefined => ""
              other => other.to_string()
            }
          } else {
            ""
          }
          let err_props : Map[String, Value] = Map([])
          err_props["errors"] = errors_value
          err_props["message"] = Value::String_(message)
          err_props["name"] = Value::String_(name)
          err_props["stack"] = Value::String_(name + ": " + message)
          // Handle options parameter for cause
          if args.length() > 2 {
            match args[2] {
              Object(opts_data) =>
                if opts_data.bag.properties.contains("cause") {
                  err_props["cause"] = opts_data.bag.properties["cause"]
                }
              _ => ()
            }
          }
          let err_desc : PropDescriptor = {
            writable: true,
            enumerable: false,
            configurable: true,
            getter: None,
            setter: None,
            is_accessor: false,
          }
          let err_descs : Map[String, PropDescriptor] = {
            "message": err_desc,
            "name": err_desc,
            "stack": err_desc,
          }
          if err_props.contains("cause") {
            err_descs["cause"] = err_desc
          }
          Value::Object({
            bag: {
              properties: err_props,
              symbol_properties: Map([]),
              descriptors: err_descs,
              symbol_descriptors: Map([]),
              internal_slots: Map([]),
              host_slots: Map([]),
            },
            prototype: instance_proto,
            callable: None,
            class_name: name,
            extensible: true,
            arraybuffer_state: None,
          })
        }),
      ),
      class_name: "Function",
      extensible: true,
      arraybuffer_state: None,
    }),
  )
  // Register AggregateError in the realm's error registry so that
  // Error.isError can check membership without a hardcoded allowlist.
  realm_state.error_class_names.insert(name)
  match proto_obj {
    Object(data) => {
      let ctor = env.get(name) catch { _ => Undefined }
      @runtime.install_builtin_method(data, "constructor", ctor)
    }
    _ => ()
  }
  proto_obj
}
