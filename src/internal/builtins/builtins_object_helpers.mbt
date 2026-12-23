///|
/// ToObject (ES spec 7.1.13): convert primitives to their wrapper objects.
/// Throws TypeError for null/undefined. Objects/Arrays/etc pass through unchanged.
fn to_object(
  val : Value,
  interp : Interpreter,
  realm_state~ : @runtime.RealmState? = None,
) -> Value raise Error {
  let realm = realm_state.unwrap_or(interp.realm_state)
  match val {
    Null | Undefined =>
      raise @errors.TypeError(
        message="Cannot convert undefined or null to object",
      )
    Object(_) | Array(_) | Map(_) | Set(_) | Promise(_) | Proxy(_) => val
    _ => {
      if val is Value::String_(s) {
        for _ in 0..<s.length() {
          interp.observe_execution_step()
        }
      }
      @runtime.box_primitive_to_object(val, realm)
    }
  }
}

///|
/// Build a data property descriptor object {value, writable, enumerable, configurable}.
pub fn make_data_desc_obj(
  value : Value,
  writable : Bool,
  enumerable : Bool,
  configurable : Bool,
  realm_state~ : @runtime.RealmState? = None,
) -> Value {
  Value::Object({
    bag: @runtime.make_property_bag(properties={
      "value": value,
      "writable": Value::Bool(writable),
      "enumerable": Value::Bool(enumerable),
      "configurable": Value::Bool(configurable),
    }),
    prototype: @runtime.get_obj_proto(realm_state~),
    kind: Ordinary,
    class_name: "Object",
    extensible: true,
  })
}

///|
/// Build an accessor property descriptor object {get, set, enumerable, configurable}.
pub fn make_accessor_desc_obj(
  getter_val : Value,
  setter_val : Value,
  enumerable : Bool,
  configurable : Bool,
  realm_state~ : @runtime.RealmState? = None,
) -> Value {
  Value::Object({
    bag: @runtime.make_property_bag(properties={
      "get": getter_val,
      "set": setter_val,
      "enumerable": Value::Bool(enumerable),
      "configurable": Value::Bool(configurable),
    }),
    prototype: @runtime.get_obj_proto(realm_state~),
    kind: Ordinary,
    class_name: "Object",
    extensible: true,
  })
}
