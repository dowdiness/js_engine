///|
fn trim_start(s : String) -> String {
  let chars = s.to_array()
  let mut start = 0
  while start < chars.length() {
    if is_es_whitespace(chars[start]) {
      start = start + 1
    } else {
      break
    }
  }
  if start == 0 {
    return s
  }
  let buf = StringBuilder()
  for i = start; i < chars.length(); i = i + 1 {
    buf.write_char(chars[i])
  }
  buf.to_string()
}

///|
fn char_to_digit(c : Char, radix : Int32) -> Int32 {
  let code = c.to_int()
  let digit = if code >= 48 && code <= 57 {
    // '0' - '9'
    code - 48
  } else if code >= 65 && code <= 90 {
    // 'A' - 'Z'
    code - 65 + 10
  } else if code >= 97 && code <= 122 {
    // 'a' - 'z'
    code - 97 + 10
  } else {
    -1
  }
  if digit >= 0 && digit < radix {
    digit
  } else {
    -1
  }
}

///|
fn number_this_value(
  this_val : Value,
  method_name : String,
) -> Double raise Error {
  match this_val {
    Value::Number(v) => v
    Object(data) =>
      if data.class_name == "Number" {
        match data.bag.internal_slots.get(@runtime.NumberData) {
          Some(Value::Number(v)) => v
          _ =>
            raise @errors.TypeError(
              message="Number.prototype.\{method_name} requires that 'this' be a Number",
            )
        }
      } else {
        raise @errors.TypeError(
          message="Number.prototype.\{method_name} requires that 'this' be a Number",
        )
      }
    _ =>
      raise @errors.TypeError(
        message="Number.prototype.\{method_name} requires that 'this' be a Number",
      )
  }
}

///|
fn number_to_string(n : Double) -> String raise Error {
  @runtime.to_js_string(Value::Number(n))
}

///|
fn setup_number_builtins(
  env : Environment,
  realm_state : @runtime.RealmState,
) -> Unit {
  let nf_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let number_proto_props : Map[String, Value] = Map([])
  number_proto_props["toFixed"] = @runtime.make_interp_method_func(
    realm_state=Some(realm_state),
    name="toFixed",
    length=1,
    fn(interp, this_val, args) raise {
      let n = number_this_value(this_val, "toFixed")
      let digits = if args.length() > 0 {
        interp.to_number(args[0]).to_int()
      } else {
        0
      }
      if digits < 0 || digits > 100 {
        raise @errors.RangeError(
          message="toFixed() digits argument must be between 0 and 100",
        )
      }
      if n.is_nan() {
        return Value::String_("NaN")
      }
      if n.is_inf() {
        return Value::String_(if n > 0.0 { "Infinity" } else { "-Infinity" })
      }
      // Simple implementation using multiplier approach
      if digits == 0 {
        let rounded = if n >= 0.0 {
          (n + 0.5).floor()
        } else {
          -(-n + 0.5).floor()
        }
        return Value::String_(rounded.to_int().to_string())
      }
      let multiplier = @math.pow(10.0, digits.to_double())
      let shifted = n * multiplier
      let rounded = if shifted >= 0.0 {
        (shifted + 0.5).floor()
      } else {
        -(-shifted + 0.5).floor()
      }
      let rounded_abs = rounded.abs()
      let int_part_abs = (rounded_abs / multiplier).floor()
      let frac_abs = rounded_abs - int_part_abs * multiplier
      let buf = StringBuilder()
      if rounded < 0.0 || (n < 0.0 && rounded == 0.0) {
        buf.write_string("-")
      }
      buf.write_string(int_part_abs.to_int().to_string())
      buf.write_string(".")
      let frac_str = frac_abs.to_int().to_string()
      // Pad with leading zeros
      for _i = 0; _i < digits - frac_str.length(); _i = _i + 1 {
        buf.write_string("0")
      }
      buf.write_string(frac_str)
      Value::String_(buf.to_string())
    },
  )
  number_proto_props["toString"] = @runtime.make_interp_method_func(
    realm_state=Some(realm_state),
    name="toString",
    length=1,
    fn(interp, this_val, args) raise {
      let n = number_this_value(this_val, "toString")
      let radix = if args.length() > 0 && !(args[0] is Undefined) {
        let r = interp.to_number(args[0]).to_int()
        if r < 2 || r > 36 {
          raise @errors.RangeError(
            message="toString() radix must be between 2 and 36",
          )
        }
        r
      } else {
        10
      }
      if n.is_nan() {
        return Value::String_("NaN")
      }
      if n.is_inf() {
        return Value::String_(if n > 0.0 { "Infinity" } else { "-Infinity" })
      }
      if radix == 10 {
        return Value::String_(number_to_string(n))
      }
      // Integer to string in given radix
      let is_neg = n < 0.0
      let mut val = n.abs().floor()
      if val == 0.0 {
        return Value::String_("0")
      }
      let chars : Array[Char] = []
      let digits = "0123456789abcdefghijklmnopqrstuvwxyz"
      let digit_chars = digits.to_array()
      while val > 0.0 {
        let remainder = (val % radix.to_double()).to_int()
        chars.push(digit_chars[remainder])
        val = (val / radix.to_double()).floor()
      }
      chars.rev_in_place()
      let buf = StringBuilder()
      if is_neg {
        buf.write_string("-")
      }
      for c in chars {
        buf.write_char(c)
      }
      Value::String_(buf.to_string())
    },
  )
  number_proto_props["valueOf"] = @runtime.make_method_func(
    realm_state=Some(realm_state),
    name="valueOf",
    length=0,
    fn(this_val, _args) raise {
      Value::Number(number_this_value(this_val, "valueOf"))
    },
  )
  number_proto_props["toPrecision"] = @runtime.make_interp_method_func(
    realm_state=Some(realm_state),
    name="toPrecision",
    length=1,
    fn(interp, this_val, args) raise {
      let n = number_this_value(this_val, "toPrecision")
      // If no argument or undefined, just return toString result
      if args.length() == 0 {
        return Value::String_(number_to_string(n))
      }
      match args[0] {
        Undefined => return Value::String_(number_to_string(n))
        _ => ()
      }
      let precision = interp.to_number(args[0]).to_int()
      if precision < 1 || precision > 100 {
        raise @errors.RangeError(
          message="toPrecision() argument must be between 1 and 100",
        )
      }
      if n.is_nan() {
        return Value::String_("NaN")
      }
      if n.is_inf() {
        return Value::String_(if n > 0.0 { "Infinity" } else { "-Infinity" })
      }
      // Use exponential format when needed
      let is_neg = n < 0.0
      let abs_n = n.abs()
      if abs_n == 0.0 {
        let buf = StringBuilder()
        if is_neg {
          buf.write_string("-")
        }
        buf.write_char('0')
        if precision > 1 {
          buf.write_char('.')
          for _i = 1; _i < precision; _i = _i + 1 {
            buf.write_char('0')
          }
        }
        return Value::String_(buf.to_string())
      }
      // Calculate exponent
      let log_val = @math.log10(abs_n)
      let mut exp = log_val.floor().to_int()
      // If exponent >= precision or < -6, use exponential notation
      if exp >= precision || exp < -6 {
        // Use exponential notation
        let mut mantissa = abs_n / @math.pow(10.0, exp.to_double())
        // Round mantissa and check for overflow
        let mult = @math.pow(10.0, (precision - 1).to_double())
        let rounded_mantissa = (mantissa * mult + 0.5).floor() / mult
        // If rounding caused overflow (mantissa >= 10), adjust
        if rounded_mantissa >= 10.0 {
          mantissa = rounded_mantissa / 10.0
          exp = exp + 1
        } else {
          mantissa = rounded_mantissa
        }
        let buf = StringBuilder()
        if is_neg {
          buf.write_string("-")
        }
        // Format mantissa with precision-1 decimal places
        let mantissa_str = format_number_precision(mantissa, precision)
        buf.write_string(mantissa_str)
        buf.write_char('e')
        if exp >= 0 {
          buf.write_char('+')
        }
        buf.write_string(exp.to_string())
        return Value::String_(buf.to_string())
      }
      // Use fixed notation
      let decimal_places = precision - exp - 1
      let buf = StringBuilder()
      if is_neg {
        buf.write_string("-")
      }
      if decimal_places >= 0 {
        let multiplier = @math.pow(10.0, decimal_places.to_double())
        let shifted = abs_n * multiplier
        let rounded = (shifted + 0.5).floor()
        let int_val = rounded.to_int64()
        let int_str = int_val.to_string()
        let int_len = int_str.length()
        if int_len <= decimal_places {
          buf.write_string("0.")
          for _i = 0; _i < decimal_places - int_len; _i = _i + 1 {
            buf.write_char('0')
          }
          buf.write_string(int_str)
        } else {
          let int_part_len = int_len - decimal_places
          let chars = int_str.to_array()
          for i = 0; i < int_part_len; i = i + 1 {
            buf.write_char(chars[i])
          }
          if decimal_places > 0 {
            buf.write_char('.')
            for i = int_part_len; i < int_len; i = i + 1 {
              buf.write_char(chars[i])
            }
          }
        }
      } else {
        let multiplier = @math.pow(10.0, (-decimal_places).to_double())
        let shifted = abs_n / multiplier
        let rounded = (shifted + 0.5).floor()
        buf.write_string((rounded * multiplier).to_int().to_string())
      }
      Value::String_(buf.to_string())
    },
  )
  number_proto_props["toExponential"] = @runtime.make_interp_method_func(
    realm_state=Some(realm_state),
    name="toExponential",
    length=1,
    fn(interp, this_val, args) raise {
      let n = number_this_value(this_val, "toExponential")
      if n.is_nan() {
        return Value::String_("NaN")
      }
      if n.is_inf() {
        return Value::String_(if n > 0.0 { "Infinity" } else { "-Infinity" })
      }
      let is_neg = n < 0.0
      let abs_n = n.abs()
      // Handle zero specially
      if abs_n == 0.0 {
        let buf = StringBuilder()
        if is_neg {
          buf.write_string("-")
        }
        buf.write_char('0')
        if args.length() > 0 {
          match args[0] {
            Undefined => ()
            _ => {
              let frac_digits = interp.to_number(args[0]).to_int()
              if frac_digits < 0 || frac_digits > 100 {
                raise @errors.RangeError(
                  message="toExponential() argument must be between 0 and 100",
                )
              }
              if frac_digits > 0 {
                buf.write_char('.')
                for _i = 0; _i < frac_digits; _i = _i + 1 {
                  buf.write_char('0')
                }
              }
            }
          }
        }
        buf.write_string("e+0")
        return Value::String_(buf.to_string())
      }
      let is_undef_frac = args.length() == 0 || args[0] is Undefined
      if is_undef_frac {
        let formatted = format_exponential_shortest(abs_n)
        return Value::String_(if is_neg { "-" + formatted } else { formatted })
      }
      // Calculate exponent
      let log_val = @math.log10(abs_n)
      let mut exp = log_val.floor().to_int()
      let mut mantissa = abs_n / @math.pow(10.0, exp.to_double())
      let buf = StringBuilder()
      if is_neg {
        buf.write_string("-")
      }
      // Format mantissa
      if args.length() > 0 {
        match args[0] {
          Undefined => buf.write_string(mantissa.to_string())
          _ => {
            let frac_digits = interp.to_number(args[0]).to_int()
            if frac_digits < 0 || frac_digits > 100 {
              raise @errors.RangeError(
                message="toExponential() argument must be between 0 and 100",
              )
            }
            // Round mantissa and check for overflow
            let precision = frac_digits + 1
            let mult = @math.pow(10.0, (precision - 1).to_double())
            let rounded_mantissa = (mantissa * mult + 0.5).floor() / mult
            // If rounding caused overflow (mantissa >= 10), adjust
            if rounded_mantissa >= 10.0 {
              mantissa = rounded_mantissa / 10.0
              exp = exp + 1
            } else {
              mantissa = rounded_mantissa
            }
            let mantissa_str = format_number_precision(mantissa, precision)
            buf.write_string(mantissa_str)
          }
        }
      } else {
        buf.write_string(mantissa.to_string())
      }
      buf.write_char('e')
      if exp >= 0 {
        buf.write_char('+')
      }
      buf.write_string(exp.to_string())
      Value::String_(buf.to_string())
    },
  )
  number_proto_props["toLocaleString"] = @runtime.make_method_func(
    realm_state=Some(realm_state),
    name="toLocaleString",
    length=0,
    fn(this_val, _args) raise {
      let n = number_this_value(this_val, "toLocaleString")
      // Simple implementation: delegate to toString()
      // Full locale support would require Intl.NumberFormat (out of scope)
      Value::String_(number_to_string(n))
    },
  )
  let num_method_desc = @runtime.builtin_method_desc()
  let number_proto_descs : Map[String, PropDescriptor] = Map([])
  number_proto_descs["toString"] = num_method_desc
  number_proto_descs["toLocaleString"] = num_method_desc
  number_proto_descs["toFixed"] = num_method_desc
  number_proto_descs["toExponential"] = num_method_desc
  number_proto_descs["toPrecision"] = num_method_desc
  number_proto_descs["valueOf"] = num_method_desc
  number_proto_descs["constructor"] = num_method_desc
  let number_proto : Value = Value::Object({
    bag: {
      properties: number_proto_props,
      symbol_properties: Map([]),
      descriptors: number_proto_descs,
      symbol_descriptors: Map([]),
      internal_slots: Map::from_array([
        (@runtime.NumberData, Value::Number(0.0)),
      ]),
      host_slots: Map([]),
    },
    prototype: @runtime.get_obj_proto(realm_state=Some(realm_state)),
    callable: None,
    class_name: "Number",
    extensible: true,
    arraybuffer_state: None,
  })
  // Store Number.prototype for ToObject wrapping
  env.def_builtin("[[NumberPrototype]]", number_proto)
  let number_props : Map[String, Value] = Map([])
  number_props["prototype"] = number_proto
  number_props["MAX_SAFE_INTEGER"] = Value::Number(9007199254740991.0)
  number_props["MIN_SAFE_INTEGER"] = Value::Number(-9007199254740991.0)
  number_props["EPSILON"] = Value::Number(2.220446049250313e-16)
  number_props["MAX_VALUE"] = Value::Number(1.7976931348623157e+308)
  number_props["MIN_VALUE"] = Value::Number(5.0e-324)
  number_props["POSITIVE_INFINITY"] = Value::Number(1.0 / 0.0)
  number_props["NEGATIVE_INFINITY"] = Value::Number(-1.0 / 0.0)
  number_props["NaN"] = Value::Number(0.0 / 0.0)
  number_props["isNaN"] = @runtime.make_native_func(
    realm_state=Some(realm_state),
    name="isNaN",
    length=1,
    fn(args) {
      let val = if args.length() > 0 { args[0] } else { Undefined }
      match val {
        Value::Number(n) => Bool(n.is_nan())
        _ => Value::Bool(false) // Number.isNaN does NOT coerce
      }
    },
  )
  number_props["isFinite"] = @runtime.make_native_func(
    realm_state=Some(realm_state),
    name="isFinite",
    length=1,
    fn(args) {
      let val = if args.length() > 0 { args[0] } else { Undefined }
      match val {
        Value::Number(n) => Bool(!n.is_nan() && !n.is_inf())
        _ => Value::Bool(false) // Number.isFinite does NOT coerce
      }
    },
  )
  number_props["isInteger"] = @runtime.make_native_func(
    realm_state=Some(realm_state),
    name="isInteger",
    length=1,
    fn(args) {
      let val = if args.length() > 0 { args[0] } else { Undefined }
      match val {
        Value::Number(n) =>
          if n.is_nan() || n.is_inf() {
            Value::Bool(false)
          } else {
            Bool(n.floor() == n)
          }
        _ => Value::Bool(false)
      }
    },
  )
  number_props["isSafeInteger"] = @runtime.make_native_func(
    realm_state=Some(realm_state),
    name="isSafeInteger",
    length=1,
    fn(args) {
      // Number.isSafeInteger() - check if value is a safe integer
      // Safe integers are integers in range -(2^53-1) to 2^53-1
      let val = if args.length() > 0 { args[0] } else { Undefined }
      match val {
        Value::Number(n) =>
          if n.is_nan() || n.is_inf() {
            Value::Bool(false)
          } else if n.floor() != n {
            Value::Bool(false)
          } else {
            let max_safe = 9007199254740991.0
            Bool(n >= -max_safe && n <= max_safe)
          }
        _ => Value::Bool(false)
      }
    },
  )
  number_props["parseInt"] = env.get("parseInt") catch { _ => Undefined }
  number_props["parseFloat"] = env.get("parseFloat") catch { _ => Undefined }
  number_props["name"] = Value::String_("Number")
  number_props["length"] = Value::Number(1.0)
  // Non-writable, non-enumerable, non-configurable descriptors for constants
  let const_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let number_descs : Map[String, PropDescriptor] = Map([])
  number_descs["name"] = nf_desc
  number_descs["length"] = nf_desc
  number_descs["MAX_SAFE_INTEGER"] = const_desc
  number_descs["MIN_SAFE_INTEGER"] = const_desc
  number_descs["EPSILON"] = const_desc
  number_descs["MAX_VALUE"] = const_desc
  number_descs["MIN_VALUE"] = const_desc
  number_descs["POSITIVE_INFINITY"] = const_desc
  number_descs["NEGATIVE_INFINITY"] = const_desc
  number_descs["NaN"] = const_desc
  number_descs["prototype"] = {
    writable: false,
    enumerable: false,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let num_method_desc = @runtime.builtin_method_desc()
  number_descs["isNaN"] = num_method_desc
  number_descs["isFinite"] = num_method_desc
  number_descs["isInteger"] = num_method_desc
  number_descs["isSafeInteger"] = num_method_desc
  number_descs["parseInt"] = num_method_desc
  number_descs["parseFloat"] = num_method_desc
  let number_ctor : Value = Value::Object({
    bag: {
      properties: number_props,
      symbol_properties: Map([]),
      descriptors: number_descs,
      symbol_descriptors: Map([]),
      internal_slots: Map([]),
      host_slots: Map([]),
    },
    prototype: Null,
    callable: Some(
      InterpreterCallableWithContext("Number", fn(
        interp,
        context,
        _this_val,
        args,
      ) raise {
        // Per spec: Value::Number() with no args returns +0, not NaN
        let n = if args.length() > 0 { interp.to_number(args[0]) } else { 0.0 }
        if context.is_constructing() {
          // new Value::Number(value) → boxed Number object
          let instance_proto = builtin_constructor_prototype(
            interp,
            context,
            number_proto,
            @token.Loc::default(),
            intrinsic_name="Number",
          )
          Value::Object({
            bag: {
              properties: Map([]),
              symbol_properties: Map([]),
              descriptors: Map([]),
              symbol_descriptors: Map([]),
              internal_slots: Map::from_array([
                (@runtime.NumberData, Value::Number(n)),
              ]),
              host_slots: Map([]),
            },
            prototype: instance_proto,
            callable: None,
            class_name: "Number",
            extensible: true,
            arraybuffer_state: None,
          })
        } else {
          Value::Number(n)
        }
      }),
    ),
    class_name: "Function",
    extensible: true,
    arraybuffer_state: None,
  })
  @runtime.install_realm_pinned_builtin_constructor(
    env,
    realm_state.number_prototype,
    "Number",
    number_ctor,
    number_proto,
    prototype_install=@runtime.BuiltinCtorPrototypeInstall::PreBagged,
    wire_proto_constructor=true,
  )
}

///|

///|
pub fn get_number_method(
  _num_val : Value,
  prop : String,
  realm_state : @runtime.RealmState,
) -> Value {
  match prop {
    "toFixed" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toFixed",
        length=1,
        fn(interp, this_val, args) raise {
          let n = number_this_value(this_val, "toFixed")
          let digits = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          if digits < 0 || digits > 100 {
            raise @errors.RangeError(
              message="toFixed() digits argument must be between 0 and 100",
            )
          }
          if n.is_nan() {
            return Value::String_("NaN")
          }
          if n.is_inf() {
            return Value::String_(
              if n > 0.0 {
                "Infinity"
              } else {
                "-Infinity"
              },
            )
          }
          if digits == 0 {
            let rounded = if n >= 0.0 {
              (n + 0.5).floor()
            } else {
              -(-n + 0.5).floor()
            }
            return Value::String_(rounded.to_int().to_string())
          }
          let multiplier = @math.pow(10.0, digits.to_double())
          let shifted = n * multiplier
          let rounded = if shifted >= 0.0 {
            (shifted + 0.5).floor()
          } else {
            -(-shifted + 0.5).floor()
          }
          let rounded_abs = rounded.abs()
          let int_part_abs = (rounded_abs / multiplier).floor()
          let frac_abs = rounded_abs - int_part_abs * multiplier
          let buf = StringBuilder()
          if rounded < 0.0 || (n < 0.0 && rounded == 0.0) {
            buf.write_string("-")
          }
          buf.write_string(int_part_abs.to_int().to_string())
          buf.write_string(".")
          let frac_str = frac_abs.to_int().to_string()
          for _i = 0; _i < digits - frac_str.length(); _i = _i + 1 {
            buf.write_string("0")
          }
          buf.write_string(frac_str)
          Value::String_(buf.to_string())
        },
      )
    "toString" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toString",
        length=1,
        fn(interp, this_val, args) raise {
          let n = number_this_value(this_val, "toString")
          let radix = if args.length() > 0 && !(args[0] is Undefined) {
            interp.to_number(args[0]).to_int()
          } else {
            10
          }
          if radix < 2 || radix > 36 {
            raise @errors.RangeError(
              message="toString() radix must be between 2 and 36",
            )
          }
          if n.is_nan() {
            return Value::String_("NaN")
          }
          if n.is_inf() {
            return Value::String_(
              if n > 0.0 {
                "Infinity"
              } else {
                "-Infinity"
              },
            )
          }
          if radix == 10 {
            return Value::String_(number_to_string(n))
          }
          let is_neg = n < 0.0
          let mut val = n.abs().floor()
          if val == 0.0 {
            return Value::String_("0")
          }
          let digits_arr : Array[Char] = []
          let digit_str = "0123456789abcdefghijklmnopqrstuvwxyz"
          let digit_chars = digit_str.to_array()
          while val > 0.0 {
            let remainder = (val % radix.to_double()).to_int()
            digits_arr.push(digit_chars[remainder])
            val = (val / radix.to_double()).floor()
          }
          digits_arr.rev_in_place()
          let buf = StringBuilder()
          if is_neg {
            buf.write_string("-")
          }
          for c in digits_arr {
            buf.write_char(c)
          }
          Value::String_(buf.to_string())
        },
      )
    "valueOf" =>
      @runtime.make_method_func(
        realm_state=Some(realm_state),
        name="valueOf",
        length=0,
        fn(this_val, _args) raise {
          Value::Number(number_this_value(this_val, "valueOf"))
        },
      )
    "toPrecision" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toPrecision",
        length=1,
        fn(interp, this_val, args) raise {
          let n = number_this_value(this_val, "toPrecision")
          if args.length() == 0 {
            return Value::String_(number_to_string(n))
          }
          match args[0] {
            Undefined => return Value::String_(number_to_string(n))
            _ => ()
          }
          let precision = interp.to_number(args[0]).to_int()
          if precision < 1 || precision > 100 {
            raise @errors.RangeError(
              message="toPrecision() argument must be between 1 and 100",
            )
          }
          if n.is_nan() {
            return Value::String_("NaN")
          }
          if n.is_inf() {
            return Value::String_(
              if n > 0.0 {
                "Infinity"
              } else {
                "-Infinity"
              },
            )
          }
          let is_neg = n < 0.0
          let abs_n = n.abs()
          if abs_n == 0.0 {
            let buf = StringBuilder()
            if is_neg {
              buf.write_string("-")
            }
            buf.write_char('0')
            if precision > 1 {
              buf.write_char('.')
              for _i = 1; _i < precision; _i = _i + 1 {
                buf.write_char('0')
              }
            }
            return Value::String_(buf.to_string())
          }
          let log_val = @math.log10(abs_n)
          let mut exp = log_val.floor().to_int()
          if exp >= precision || exp < -6 {
            let mut mantissa = abs_n / @math.pow(10.0, exp.to_double())
            // Round mantissa and check for overflow
            let mult = @math.pow(10.0, (precision - 1).to_double())
            let rounded_mantissa = (mantissa * mult + 0.5).floor() / mult
            if rounded_mantissa >= 10.0 {
              mantissa = rounded_mantissa / 10.0
              exp = exp + 1
            } else {
              mantissa = rounded_mantissa
            }
            let buf = StringBuilder()
            if is_neg {
              buf.write_string("-")
            }
            let mantissa_str = format_number_precision(mantissa, precision)
            buf.write_string(mantissa_str)
            buf.write_char('e')
            if exp >= 0 {
              buf.write_char('+')
            }
            buf.write_string(exp.to_string())
            return Value::String_(buf.to_string())
          }
          let decimal_places = precision - exp - 1
          let buf = StringBuilder()
          if is_neg {
            buf.write_string("-")
          }
          if decimal_places >= 0 {
            let multiplier = @math.pow(10.0, decimal_places.to_double())
            let shifted = abs_n * multiplier
            let rounded = (shifted + 0.5).floor()
            let int_val = rounded.to_int64()
            let int_str = int_val.to_string()
            let int_len = int_str.length()
            if int_len <= decimal_places {
              buf.write_string("0.")
              for _i = 0; _i < decimal_places - int_len; _i = _i + 1 {
                buf.write_char('0')
              }
              buf.write_string(int_str)
            } else {
              let int_part_len = int_len - decimal_places
              let chars = int_str.to_array()
              for i = 0; i < int_part_len; i = i + 1 {
                buf.write_char(chars[i])
              }
              if decimal_places > 0 {
                buf.write_char('.')
                for i = int_part_len; i < int_len; i = i + 1 {
                  buf.write_char(chars[i])
                }
              }
            }
          } else {
            let multiplier = @math.pow(10.0, (-decimal_places).to_double())
            let shifted = abs_n / multiplier
            let rounded = (shifted + 0.5).floor()
            buf.write_string((rounded * multiplier).to_int().to_string())
          }
          Value::String_(buf.to_string())
        },
      )
    "toExponential" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toExponential",
        length=1,
        fn(interp, this_val, args) raise {
          let n = number_this_value(this_val, "toExponential")
          if n.is_nan() {
            return Value::String_("NaN")
          }
          if n.is_inf() {
            return Value::String_(
              if n > 0.0 {
                "Infinity"
              } else {
                "-Infinity"
              },
            )
          }
          let is_neg = n < 0.0
          let abs_n = n.abs()
          if abs_n == 0.0 {
            let buf = StringBuilder()
            if is_neg {
              buf.write_string("-")
            }
            buf.write_char('0')
            if args.length() > 0 {
              match args[0] {
                Undefined => ()
                _ => {
                  let frac_digits = interp.to_number(args[0]).to_int()
                  if frac_digits < 0 || frac_digits > 100 {
                    raise @errors.RangeError(
                      message="toExponential() argument must be between 0 and 100",
                    )
                  }
                  if frac_digits > 0 {
                    buf.write_char('.')
                    for _i = 0; _i < frac_digits; _i = _i + 1 {
                      buf.write_char('0')
                    }
                  }
                }
              }
            }
            buf.write_string("e+0")
            return Value::String_(buf.to_string())
          }
          let is_undef_frac = args.length() == 0 || args[0] is Undefined
          if is_undef_frac {
            let formatted = format_exponential_shortest(abs_n)
            return Value::String_(
              if is_neg {
                "-" + formatted
              } else {
                formatted
              },
            )
          }
          let log_val = @math.log10(abs_n)
          let mut exp = log_val.floor().to_int()
          let mut mantissa = abs_n / @math.pow(10.0, exp.to_double())
          let buf = StringBuilder()
          if is_neg {
            buf.write_string("-")
          }
          if args.length() > 0 {
            match args[0] {
              Undefined => buf.write_string(mantissa.to_string())
              _ => {
                let frac_digits = interp.to_number(args[0]).to_int()
                if frac_digits < 0 || frac_digits > 100 {
                  raise @errors.RangeError(
                    message="toExponential() argument must be between 0 and 100",
                  )
                }
                // Round mantissa and check for overflow
                let precision = frac_digits + 1
                let mult = @math.pow(10.0, (precision - 1).to_double())
                let rounded_mantissa = (mantissa * mult + 0.5).floor() / mult
                if rounded_mantissa >= 10.0 {
                  mantissa = rounded_mantissa / 10.0
                  exp = exp + 1
                } else {
                  mantissa = rounded_mantissa
                }
                let mantissa_str = format_number_precision(mantissa, precision)
                buf.write_string(mantissa_str)
              }
            }
          } else {
            buf.write_string(mantissa.to_string())
          }
          buf.write_char('e')
          if exp >= 0 {
            buf.write_char('+')
          }
          buf.write_string(exp.to_string())
          Value::String_(buf.to_string())
        },
      )
    _ => Undefined
  }
}

///|
fn format_exponential_shortest(abs_n : Double) -> String raise Error {
  let s = number_to_string(abs_n)
  let chars = s.to_array()
  let len = chars.length()
  let mut e_idx = len
  for i = 0; i < len; i = i + 1 {
    if chars[i] == 'e' || chars[i] == 'E' {
      e_idx = i
      break
    }
  }
  let mut base_exp = 0
  if e_idx < len {
    let mut sign = 1
    let mut j = e_idx + 1
    if j < len && chars[j] == '+' {
      j = j + 1
    } else if j < len && chars[j] == '-' {
      sign = -1
      j = j + 1
    }
    while j < len {
      base_exp = base_exp * 10 + (chars[j].to_int() - '0'.to_int())
      j = j + 1
    }
    base_exp = base_exp * sign
  }
  let digits : Array[Char] = []
  let mut dot_pos = -1
  for i = 0; i < e_idx; i = i + 1 {
    if chars[i] == '.' {
      dot_pos = digits.length()
    } else {
      digits.push(chars[i])
    }
  }
  if dot_pos == -1 {
    dot_pos = digits.length()
  }
  let mut first_nz = 0
  while first_nz < digits.length() && digits[first_nz] == '0' {
    first_nz = first_nz + 1
  }
  let mut last_nz = digits.length() - 1
  while last_nz > first_nz && digits[last_nz] == '0' {
    last_nz = last_nz - 1
  }
  let exp = base_exp + (dot_pos - first_nz - 1)
  let buf = StringBuilder()
  buf.write_char(digits[first_nz])
  if last_nz > first_nz {
    buf.write_char('.')
    for i = first_nz + 1; i <= last_nz; i = i + 1 {
      buf.write_char(digits[i])
    }
  }
  buf.write_char('e')
  if exp >= 0 {
    buf.write_char('+')
  }
  buf.write_string(exp.to_string())
  buf.to_string()
}

///|
fn format_number_precision(n : Double, precision : Int32) -> String {
  // Format a number with exactly `precision` significant digits
  // Used for toPrecision and toExponential
  // Returns mantissa only (e.g., "1.23" for 1.23, NOT including exponent)
  if precision <= 0 {
    return "0"
  }
  let abs_n = n.abs()
  if abs_n == 0.0 {
    let buf = StringBuilder()
    buf.write_char('0')
    if precision > 1 {
      buf.write_char('.')
      for _i = 1; _i < precision; _i = _i + 1 {
        buf.write_char('0')
      }
    }
    return buf.to_string()
  }
  // Round to precision significant digits
  let multiplier = @math.pow(10.0, (precision - 1).to_double())
  let shifted = abs_n * multiplier
  let rounded = (shifted + 0.5).floor()
  let int_val = rounded.to_int64()
  let int_str = int_val.to_string()
  let int_chars = int_str.to_array()
  // Handle rounding overflow (e.g., 9.99 with precision 2 rounds to 100)
  // When this happens, int_chars.length() > precision, and we need to truncate
  let actual_chars = if int_chars.length() > precision {
    // Rounding caused a carry, truncate to precision digits
    // The extra digit is always trailing (e.g., "100" -> "10" for precision 2)
    let truncated : Array[Char] = []
    for i = 0; i < precision; i = i + 1 {
      truncated.push(int_chars[i])
    }
    truncated
  } else {
    int_chars
  }
  let buf = StringBuilder()
  if actual_chars.length() == 1 {
    buf.write_char(actual_chars[0])
    if precision > 1 {
      buf.write_char('.')
      for _i = 1; _i < precision; _i = _i + 1 {
        buf.write_char('0')
      }
    }
  } else {
    buf.write_char(actual_chars[0])
    if actual_chars.length() > 1 {
      buf.write_char('.')
      for i = 1; i < actual_chars.length(); i = i + 1 {
        buf.write_char(actual_chars[i])
      }
    }
    // Pad with zeros if needed to reach precision
    let digits_so_far = actual_chars.length()
    if digits_so_far < precision {
      for _i = digits_so_far; _i < precision; _i = _i + 1 {
        buf.write_char('0')
      }
    }
  }
  buf.to_string()
}
