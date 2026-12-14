///|
/// Read bytes from an ArrayBuffer for DataView operations.
/// Handles endianness (little_endian parameter).
fn dataview_get_int8(bytes : FixedArray[Byte], offset : Int32) -> Value {
  Value::Number((bytes[offset].to_int() << 24 >> 24).to_double())
}

///|
fn dataview_get_uint8(bytes : FixedArray[Byte], offset : Int32) -> Value {
  Value::Number(bytes[offset].to_double())
}

///|
fn dataview_get_int16(
  bytes : FixedArray[Byte],
  offset : Int32,
  little_endian : Bool,
) -> Value {
  let lo = if little_endian {
    bytes[offset].to_int()
  } else {
    bytes[offset + 1].to_int()
  }
  let hi = if little_endian {
    bytes[offset + 1].to_int()
  } else {
    bytes[offset].to_int()
  }
  let v = lo | (hi << 8)
  Value::Number((v << 16 >> 16).to_double())
}

///|
fn dataview_get_uint16(
  bytes : FixedArray[Byte],
  offset : Int32,
  little_endian : Bool,
) -> Value {
  let lo = if little_endian {
    bytes[offset].to_int()
  } else {
    bytes[offset + 1].to_int()
  }
  let hi = if little_endian {
    bytes[offset + 1].to_int()
  } else {
    bytes[offset].to_int()
  }
  Value::Number((lo | (hi << 8)).to_double())
}

///|
fn dataview_get_int32(
  bytes : FixedArray[Byte],
  offset : Int32,
  little_endian : Bool,
) -> Value {
  let b0 = if little_endian {
    bytes[offset].to_int()
  } else {
    bytes[offset + 3].to_int()
  }
  let b1 = if little_endian {
    bytes[offset + 1].to_int()
  } else {
    bytes[offset + 2].to_int()
  }
  let b2 = if little_endian {
    bytes[offset + 2].to_int()
  } else {
    bytes[offset + 1].to_int()
  }
  let b3 = if little_endian {
    bytes[offset + 3].to_int()
  } else {
    bytes[offset].to_int()
  }
  let v = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
  Value::Number(v.to_double())
}

///|
fn dataview_get_uint32(
  bytes : FixedArray[Byte],
  offset : Int32,
  little_endian : Bool,
) -> Value {
  let b0 = if little_endian {
    bytes[offset].to_uint()
  } else {
    bytes[offset + 3].to_uint()
  }
  let b1 = if little_endian {
    bytes[offset + 1].to_uint()
  } else {
    bytes[offset + 2].to_uint()
  }
  let b2 = if little_endian {
    bytes[offset + 2].to_uint()
  } else {
    bytes[offset + 1].to_uint()
  }
  let b3 = if little_endian {
    bytes[offset + 3].to_uint()
  } else {
    bytes[offset].to_uint()
  }
  let v = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
  Value::Number(v.to_double())
}

///|
fn dataview_get_float32(
  bytes : FixedArray[Byte],
  offset : Int32,
  little_endian : Bool,
) -> Value {
  let b0 = if little_endian {
    bytes[offset].to_int()
  } else {
    bytes[offset + 3].to_int()
  }
  let b1 = if little_endian {
    bytes[offset + 1].to_int()
  } else {
    bytes[offset + 2].to_int()
  }
  let b2 = if little_endian {
    bytes[offset + 2].to_int()
  } else {
    bytes[offset + 1].to_int()
  }
  let b3 = if little_endian {
    bytes[offset + 3].to_int()
  } else {
    bytes[offset].to_int()
  }
  let bits = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
  Value::Number(Float::reinterpret_from_int(bits).to_double())
}

///|
fn dataview_get_float64(
  bytes : FixedArray[Byte],
  offset : Int32,
  little_endian : Bool,
) -> Value {
  let mut bits = 0UL
  if little_endian {
    for i = 0; i < 8; i = i + 1 {
      bits = bits | (bytes[offset + i].to_uint64() << (i * 8))
    }
  } else {
    for i = 0; i < 8; i = i + 1 {
      bits = bits | (bytes[offset + i].to_uint64() << ((7 - i) * 8))
    }
  }
  Value::Number(bits.reinterpret_as_double())
}

///|
/// Set bytes in an ArrayBuffer for DataView operations.
fn dataview_set_int8(
  bytes : FixedArray[Byte],
  offset : Int32,
  value : Double,
) -> Unit {
  bytes[offset] = @runtime.to_int32(value).to_byte()
}

///|
fn dataview_set_uint8(
  bytes : FixedArray[Byte],
  offset : Int32,
  value : Double,
) -> Unit {
  bytes[offset] = @runtime.to_int32(value).to_byte()
}

///|
fn dataview_set_int16(
  bytes : FixedArray[Byte],
  offset : Int32,
  value : Double,
  little_endian : Bool,
) -> Unit {
  let v = @runtime.to_int32(value)
  if little_endian {
    bytes[offset] = v.to_byte()
    bytes[offset + 1] = (v >> 8).to_byte()
  } else {
    bytes[offset] = (v >> 8).to_byte()
    bytes[offset + 1] = v.to_byte()
  }
}

///|
fn dataview_set_uint16(
  bytes : FixedArray[Byte],
  offset : Int32,
  value : Double,
  little_endian : Bool,
) -> Unit {
  let v = @runtime.to_int32(value)
  if little_endian {
    bytes[offset] = v.to_byte()
    bytes[offset + 1] = (v >> 8).to_byte()
  } else {
    bytes[offset] = (v >> 8).to_byte()
    bytes[offset + 1] = v.to_byte()
  }
}

///|
fn dataview_set_int32(
  bytes : FixedArray[Byte],
  offset : Int32,
  value : Double,
  little_endian : Bool,
) -> Unit {
  let v = @runtime.to_int32(value)
  if little_endian {
    bytes[offset] = v.to_byte()
    bytes[offset + 1] = (v >> 8).to_byte()
    bytes[offset + 2] = (v >> 16).to_byte()
    bytes[offset + 3] = (v >> 24).to_byte()
  } else {
    bytes[offset] = (v >> 24).to_byte()
    bytes[offset + 1] = (v >> 16).to_byte()
    bytes[offset + 2] = (v >> 8).to_byte()
    bytes[offset + 3] = v.to_byte()
  }
}

///|
fn dataview_set_uint32(
  bytes : FixedArray[Byte],
  offset : Int32,
  value : Double,
  little_endian : Bool,
) -> Unit {
  let v = @runtime.to_int32(value)
  if little_endian {
    bytes[offset] = v.to_byte()
    bytes[offset + 1] = (v >> 8).to_byte()
    bytes[offset + 2] = (v >> 16).to_byte()
    bytes[offset + 3] = (v >> 24).to_byte()
  } else {
    bytes[offset] = (v >> 24).to_byte()
    bytes[offset + 1] = (v >> 16).to_byte()
    bytes[offset + 2] = (v >> 8).to_byte()
    bytes[offset + 3] = v.to_byte()
  }
}

///|
fn dataview_set_float32(
  bytes : FixedArray[Byte],
  offset : Int32,
  value : Double,
  little_endian : Bool,
) -> Unit {
  let bits = if value.is_nan() {
    0x7FC00000
  } else {
    Float::from_double(value).reinterpret_as_int()
  }
  if little_endian {
    bytes[offset] = bits.to_byte()
    bytes[offset + 1] = (bits >> 8).to_byte()
    bytes[offset + 2] = (bits >> 16).to_byte()
    bytes[offset + 3] = (bits >> 24).to_byte()
  } else {
    bytes[offset] = (bits >> 24).to_byte()
    bytes[offset + 1] = (bits >> 16).to_byte()
    bytes[offset + 2] = (bits >> 8).to_byte()
    bytes[offset + 3] = bits.to_byte()
  }
}

///|
fn dataview_set_float64(
  bytes : FixedArray[Byte],
  offset : Int32,
  value : Double,
  little_endian : Bool,
) -> Unit {
  let bits = value.reinterpret_as_uint64()
  if little_endian {
    for i = 0; i < 8; i = i + 1 {
      bytes[offset + i] = (bits >> (i * 8)).to_byte()
    }
  } else {
    for i = 0; i < 8; i = i + 1 {
      bytes[offset + i] = (bits >> ((7 - i) * 8)).to_byte()
    }
  }
}

///|
/// Helper to get the littleEndian bool argument.
fn get_little_endian(args : Array[Value], arg_index : Int32) -> Bool {
  if args.length() > arg_index {
    @runtime.is_truthy(args[arg_index])
  } else {
    false
  }
}

///|
/// Helper to validate DataView access.
fn validate_dataview_access(
  data : ObjectData,
  byte_offset : Int64,
  element_size : Int32,
) -> (FixedArray[Byte], Int32) raise Error {
  guard data.kind is DataView(dv) else {
    raise @errors.TypeError(
      message="Method called on incompatible receiver: not a DataView",
    )
  }
  if dv.buffer.detached {
    raise @errors.TypeError(
      message="Cannot perform DataView operation on a detached ArrayBuffer",
    )
  }
  if byte_offset < 0L ||
    byte_offset + element_size.to_int64() > dv.byte_length.to_int64() {
    raise @errors.RangeError(
      message="Offset is outside the bounds of the DataView",
    )
  }
  (dv.buffer.bytes, (dv.byte_offset.to_int64() + byte_offset).to_int())
}

///|
fn make_unimplemented_dataview_bigint_method(
  name : String,
  length : Int32,
) -> Value {
  @runtime.make_method_func(name~, length~, fn(_this_val, _args) raise {
    raise @errors.TypeError(
      message="DataView BigInt methods are not implemented",
    )
  })
}

///|
fn install_unimplemented_dataview_bigint_methods(
  props : Map[String, Value],
) -> Unit {
  let method_specs : Array[(String, Int32)] = [
    ("getBigInt64", 1),
    ("getBigUint64", 1),
    ("setBigInt64", 2),
    ("setBigUint64", 2),
  ]
  for spec in method_specs {
    let (name, length) = spec
    props[name] = make_unimplemented_dataview_bigint_method(name, length)
  }
}

///|
pub fn setup_dataview_builtins(
  env : Environment,
  well_known_symbols : @runtime.WellKnownSymbols,
  realm_state : @runtime.RealmState,
) -> Unit {
  let obj_proto = realm_state.get_obj_proto()
  let tostringtag_sym = well_known_symbols.to_string_tag

  // DataView.prototype
  let dv_proto_props : Map[String, Value] = Map([])
  let dv_proto_descs : Map[String, PropDescriptor] = Map([])

  // Getters: buffer, byteLength, byteOffset
  for getter_name in ["buffer", "byteLength", "byteOffset"] {
    dv_proto_props[getter_name] = Undefined
    dv_proto_descs[getter_name] = {
      writable: false,
      enumerable: false,
      configurable: true,
      getter: Some(
        @runtime.make_method_func(name="get \{getter_name}", length=0, fn(
          this_val,
          _args,
        ) raise {
          guard this_val is Object({ kind: DataView(dv), .. }) else {
            raise @errors.TypeError(
              message="get DataView.prototype.\{getter_name} called on incompatible receiver",
            )
          }
          if getter_name == "buffer" {
            return dv.viewed_buffer
          }
          if dv.buffer.detached {
            raise @errors.TypeError(
              message="Cannot access DataView property on a detached ArrayBuffer",
            )
          }
          match getter_name {
            "byteLength" => Value::Number(dv.byte_length.to_double())
            "byteOffset" => Value::Number(dv.byte_offset.to_double())
            _ => Value::Number(0.0)
          }
        }),
      ),
      setter: None,
      is_accessor: true,
    }
  }

  // getInt8(byteOffset)
  dv_proto_props["getInt8"] = @runtime.make_interp_method_func(
    name="getInt8",
    length=1,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 1)
          dataview_get_int8(bytes, actual_offset)
        }
        _ => raise @errors.TypeError(message="getInt8 called on non-DataView")
      }
    },
  )

  // getUint8(byteOffset)
  dv_proto_props["getUint8"] = @runtime.make_interp_method_func(
    name="getUint8",
    length=1,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 1)
          dataview_get_uint8(bytes, actual_offset)
        }
        _ => raise @errors.TypeError(message="getUint8 called on non-DataView")
      }
    },
  )

  // getInt16(byteOffset [, littleEndian])
  dv_proto_props["getInt16"] = @runtime.make_interp_method_func(
    name="getInt16",
    length=1,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let le = get_little_endian(args, 1)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 2)
          dataview_get_int16(bytes, actual_offset, le)
        }
        _ => raise @errors.TypeError(message="getInt16 called on non-DataView")
      }
    },
  )

  // getUint16(byteOffset [, littleEndian])
  dv_proto_props["getUint16"] = @runtime.make_interp_method_func(
    name="getUint16",
    length=1,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let le = get_little_endian(args, 1)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 2)
          dataview_get_uint16(bytes, actual_offset, le)
        }
        _ => raise @errors.TypeError(message="getUint16 called on non-DataView")
      }
    },
  )

  // getInt32(byteOffset [, littleEndian])
  dv_proto_props["getInt32"] = @runtime.make_interp_method_func(
    name="getInt32",
    length=1,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let le = get_little_endian(args, 1)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 4)
          dataview_get_int32(bytes, actual_offset, le)
        }
        _ => raise @errors.TypeError(message="getInt32 called on non-DataView")
      }
    },
  )

  // getUint32(byteOffset [, littleEndian])
  dv_proto_props["getUint32"] = @runtime.make_interp_method_func(
    name="getUint32",
    length=1,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let le = get_little_endian(args, 1)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 4)
          dataview_get_uint32(bytes, actual_offset, le)
        }
        _ => raise @errors.TypeError(message="getUint32 called on non-DataView")
      }
    },
  )

  // getFloat32(byteOffset [, littleEndian])
  dv_proto_props["getFloat32"] = @runtime.make_interp_method_func(
    name="getFloat32",
    length=1,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let le = get_little_endian(args, 1)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 4)
          dataview_get_float32(bytes, actual_offset, le)
        }
        _ =>
          raise @errors.TypeError(message="getFloat32 called on non-DataView")
      }
    },
  )

  // getFloat64(byteOffset [, littleEndian])
  dv_proto_props["getFloat64"] = @runtime.make_interp_method_func(
    name="getFloat64",
    length=1,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let le = get_little_endian(args, 1)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 8)
          dataview_get_float64(bytes, actual_offset, le)
        }
        _ =>
          raise @errors.TypeError(message="getFloat64 called on non-DataView")
      }
    },
  )

  install_unimplemented_dataview_bigint_methods(dv_proto_props)

  // setInt8(byteOffset, value)
  dv_proto_props["setInt8"] = @runtime.make_interp_method_func(
    name="setInt8",
    length=2,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let value = if args.length() > 1 {
            interp.to_number(args[1])
          } else {
            0.0
          }
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 1)
          dataview_set_int8(bytes, actual_offset, value)
          Undefined
        }
        _ => raise @errors.TypeError(message="setInt8 called on non-DataView")
      }
    },
  )

  // setUint8(byteOffset, value)
  dv_proto_props["setUint8"] = @runtime.make_interp_method_func(
    name="setUint8",
    length=2,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let value = if args.length() > 1 {
            interp.to_number(args[1])
          } else {
            0.0
          }
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 1)
          dataview_set_uint8(bytes, actual_offset, value)
          Undefined
        }
        _ => raise @errors.TypeError(message="setUint8 called on non-DataView")
      }
    },
  )

  // setInt16(byteOffset, value [, littleEndian])
  dv_proto_props["setInt16"] = @runtime.make_interp_method_func(
    name="setInt16",
    length=2,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let value = if args.length() > 1 {
            interp.to_number(args[1])
          } else {
            0.0
          }
          let le = get_little_endian(args, 2)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 2)
          dataview_set_int16(bytes, actual_offset, value, le)
          Undefined
        }
        _ => raise @errors.TypeError(message="setInt16 called on non-DataView")
      }
    },
  )

  // setUint16(byteOffset, value [, littleEndian])
  dv_proto_props["setUint16"] = @runtime.make_interp_method_func(
    name="setUint16",
    length=2,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let value = if args.length() > 1 {
            interp.to_number(args[1])
          } else {
            0.0
          }
          let le = get_little_endian(args, 2)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 2)
          dataview_set_uint16(bytes, actual_offset, value, le)
          Undefined
        }
        _ => raise @errors.TypeError(message="setUint16 called on non-DataView")
      }
    },
  )

  // setInt32(byteOffset, value [, littleEndian])
  dv_proto_props["setInt32"] = @runtime.make_interp_method_func(
    name="setInt32",
    length=2,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let value = if args.length() > 1 {
            interp.to_number(args[1])
          } else {
            0.0
          }
          let le = get_little_endian(args, 2)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 4)
          dataview_set_int32(bytes, actual_offset, value, le)
          Undefined
        }
        _ => raise @errors.TypeError(message="setInt32 called on non-DataView")
      }
    },
  )

  // setUint32(byteOffset, value [, littleEndian])
  dv_proto_props["setUint32"] = @runtime.make_interp_method_func(
    name="setUint32",
    length=2,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let value = if args.length() > 1 {
            interp.to_number(args[1])
          } else {
            0.0
          }
          let le = get_little_endian(args, 2)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 4)
          dataview_set_uint32(bytes, actual_offset, value, le)
          Undefined
        }
        _ => raise @errors.TypeError(message="setUint32 called on non-DataView")
      }
    },
  )

  // setFloat32(byteOffset, value [, littleEndian])
  dv_proto_props["setFloat32"] = @runtime.make_interp_method_func(
    name="setFloat32",
    length=2,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let value = if args.length() > 1 {
            interp.to_number(args[1])
          } else {
            interp.to_number(Undefined)
          }
          let le = get_little_endian(args, 2)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 4)
          dataview_set_float32(bytes, actual_offset, value, le)
          Undefined
        }
        _ =>
          raise @errors.TypeError(message="setFloat32 called on non-DataView")
      }
    },
  )

  // setFloat64(byteOffset, value [, littleEndian])
  dv_proto_props["setFloat64"] = @runtime.make_interp_method_func(
    name="setFloat64",
    length=2,
    fn(interp, this_val, args) raise {
      match this_val {
        Object(data) => {
          let offset = if args.length() > 0 {
            interp.to_index(args[0])
          } else {
            0
          }
          let value = if args.length() > 1 {
            interp.to_number(args[1])
          } else {
            interp.to_number(Undefined)
          }
          let le = get_little_endian(args, 2)
          let (bytes, actual_offset) = validate_dataview_access(data, offset, 8)
          dataview_set_float64(bytes, actual_offset, value, le)
          Undefined
        }
        _ =>
          raise @errors.TypeError(message="setFloat64 called on non-DataView")
      }
    },
  )

  // Non-enumerable descriptors for all DataView prototype methods
  let method_desc : PropDescriptor = {
    writable: true,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  dv_proto_descs["getInt8"] = method_desc
  dv_proto_descs["getUint8"] = method_desc
  dv_proto_descs["getInt16"] = method_desc
  dv_proto_descs["getUint16"] = method_desc
  dv_proto_descs["getInt32"] = method_desc
  dv_proto_descs["getUint32"] = method_desc
  dv_proto_descs["getFloat32"] = method_desc
  dv_proto_descs["getFloat64"] = method_desc
  dv_proto_descs["getBigInt64"] = method_desc
  dv_proto_descs["getBigUint64"] = method_desc
  dv_proto_descs["setInt8"] = method_desc
  dv_proto_descs["setUint8"] = method_desc
  dv_proto_descs["setInt16"] = method_desc
  dv_proto_descs["setUint16"] = method_desc
  dv_proto_descs["setInt32"] = method_desc
  dv_proto_descs["setUint32"] = method_desc
  dv_proto_descs["setFloat32"] = method_desc
  dv_proto_descs["setFloat64"] = method_desc
  dv_proto_descs["setBigInt64"] = method_desc
  dv_proto_descs["setBigUint64"] = method_desc

  // Symbol.toStringTag
  let dv_proto_sym_props : Map[Int32, Value] = Map([])
  dv_proto_sym_props[tostringtag_sym.id] = Value::String_("DataView")
  let dv_proto_sym_descs : Map[Int32, PropDescriptor] = Map([])
  dv_proto_sym_descs[tostringtag_sym.id] = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }

  let dv_proto : Value = Value::Object({
    bag: {
      properties: dv_proto_props,
      symbol_properties: dv_proto_sym_props,
      descriptors: dv_proto_descs,
      symbol_descriptors: dv_proto_sym_descs,
      internal_slots: Map([]),
      host_slots: Map([]),
    },
    prototype: obj_proto,
    kind: Ordinary,
    class_name: "Object",
    extensible: true,
  })

  // DataView constructor
  let nf_desc : PropDescriptor = {
    writable: false,
    enumerable: false,
    configurable: true,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  let dv_ctor_props : Map[String, Value] = Map([])
  dv_ctor_props["prototype"] = dv_proto
  dv_ctor_props["name"] = Value::String_("DataView")
  dv_ctor_props["length"] = Value::Number(1.0)
  let dv_ctor_descs : Map[String, PropDescriptor] = Map([])
  dv_ctor_descs["prototype"] = {
    writable: false,
    enumerable: false,
    configurable: false,
    getter: None,
    setter: None,
    is_accessor: false,
  }
  dv_ctor_descs["name"] = nf_desc
  dv_ctor_descs["length"] = nf_desc

  let dv_ctor : Value = Value::Object({
    bag: {
      properties: dv_ctor_props,
      symbol_properties: Map([]),
      descriptors: dv_ctor_descs,
      symbol_descriptors: Map([]),
      internal_slots: Map([]),
      host_slots: Map([]),
    },
    prototype: Null,
    kind: Callable(
      InterpreterCallableWithContext("DataView", fn(
        interp,
        context,
        _this_val,
        args,
      ) raise {
        if !context.is_constructing() {
          raise @errors.TypeError(message="Constructor DataView requires 'new'")
        }
        if args.length() == 0 {
          raise @errors.TypeError(
            message="First argument to DataView constructor must be an ArrayBuffer",
          )
        }
        let buffer = args[0]
        guard buffer is Object({ kind: ArrayBuffer(ab_data), .. }) else {
          raise @errors.TypeError(
            message="First argument to DataView constructor must be an ArrayBuffer",
          )
        }
        let byte_offset = if args.length() > 1 {
          match args[1] {
            Undefined => 0L
            _ => interp.to_index(args[1])
          }
        } else {
          0L
        }
        if ab_data.detached {
          raise @errors.TypeError(
            message="Cannot construct DataView with a detached ArrayBuffer",
          )
        }
        let buf_byte_length64 = ab_data.bytes.length().to_int64()
        if byte_offset > buf_byte_length64 {
          raise @errors.RangeError(
            message="Start offset \{byte_offset} is outside the bounds of the buffer",
          )
        }
        let byte_length = if args.length() > 2 {
          match args[2] {
            Undefined => buf_byte_length64 - byte_offset
            _ => {
              let n = interp.to_index(args[2])
              if byte_offset + n > buf_byte_length64 {
                raise @errors.RangeError(message="Invalid DataView length \{n}")
              }
              n
            }
          }
        } else {
          buf_byte_length64 - byte_offset
        }
        let loc = @token.Loc::default()
        let proto = match context.new_target() {
          Some(new_target) => {
            let prototype = interp.get_property(new_target, "prototype", loc)
            if @runtime.is_object_value(prototype) {
              prototype
            } else {
              dv_proto
            }
          }
          None => dv_proto
        }
        if ab_data.detached {
          raise @errors.TypeError(
            message="Cannot construct DataView with a detached ArrayBuffer",
          )
        }
        @runtime.make_object(
          Map([]),
          proto,
          DataView({
            buffer: ab_data,
            viewed_buffer: buffer,
            byte_offset: byte_offset.to_int(),
            byte_length: byte_length.to_int(),
          }),
          "DataView",
          Map([]),
          true,
        )
      }),
    ),
    class_name: "Function",
    extensible: true,
  })

  // Link constructor
  match dv_proto {
    Object(data) =>
      @runtime.install_builtin_method(data, "constructor", dv_ctor)
    _ => ()
  }

  env.def_builtin("DataView", dv_ctor)
}
