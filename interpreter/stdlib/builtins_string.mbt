///|
fn string_unit_at_observed(
  interp : Interpreter,
  value : String,
  index : Int32,
) -> Int32 raise Error {
  interp.observe_execution_step()
  value.at(index).to_int()
}

///|
fn string_write_unit_observed(
  interp : Interpreter,
  buf : StringBuilder,
  unit : Int32,
) -> Unit raise Error {
  interp.observe_execution_step()
  buf.write_char(unit.unsafe_to_char())
}

///|
fn string_append_observed(
  interp : Interpreter,
  buf : StringBuilder,
  value : String,
) -> Unit raise Error {
  for i = 0; i < value.length(); i = i + 1 {
    let unit = string_unit_at_observed(interp, value, i)
    string_write_unit_observed(interp, buf, unit)
  }
}

///|
fn string_append_range_observed(
  interp : Interpreter,
  buf : StringBuilder,
  value : String,
  start : Int32,
  end : Int32,
) -> Unit raise Error {
  guard start < end else { return }
  for i = start; i < end; i = i + 1 {
    let unit = string_unit_at_observed(interp, value, i)
    string_write_unit_observed(interp, buf, unit)
  }
}

///|
fn string_copy_range_observed(
  interp : Interpreter,
  value : String,
  start : Int32,
  end : Int32,
) -> String raise Error {
  let buf = StringBuilder()
  string_append_range_observed(interp, buf, value, start, end)
  buf.to_string()
}

///|
fn string_match_at_observed(
  interp : Interpreter,
  value : String,
  value_start : Int32,
  search : String,
  search_start : Int32,
  length : Int32,
) -> Bool raise Error {
  for j = 0; j < length; j = j + 1 {
    let value_unit = string_unit_at_observed(interp, value, value_start + j)
    let search_unit = string_unit_at_observed(interp, search, search_start + j)
    if value_unit != search_unit {
      return false
    }
  }
  true
}

///|
fn string_code_point_at_observed(
  interp : Interpreter,
  value : String,
  index : Int32,
) -> (Int32, Int32) raise Error {
  let first = string_unit_at_observed(interp, value, index)
  if first >= 0xD800 && first <= 0xDBFF && index + 1 < value.length() {
    let second = string_unit_at_observed(interp, value, index + 1)
    if second >= 0xDC00 && second <= 0xDFFF {
      let code_point = (first - 0xD800) * 0x400 + (second - 0xDC00) + 0x10000
      return (code_point, 2)
    }
  }
  (first, 1)
}

///|
fn string_code_point_before_observed(
  interp : Interpreter,
  value : String,
  end : Int32,
) -> (Int32, Int32) raise Error {
  let last = string_unit_at_observed(interp, value, end - 1)
  if last >= 0xDC00 && last <= 0xDFFF && end >= 2 {
    let first = string_unit_at_observed(interp, value, end - 2)
    if first >= 0xD800 && first <= 0xDBFF {
      let code_point = (first - 0xD800) * 0x400 + (last - 0xDC00) + 0x10000
      return (code_point, 2)
    }
  }
  (last, 1)
}

///|
fn string_write_code_point_observed(
  interp : Interpreter,
  buf : StringBuilder,
  code_point : Int32,
) -> Unit raise Error {
  if code_point <= 0xFFFF {
    string_write_unit_observed(interp, buf, code_point)
  } else {
    let adjusted = code_point - 0x10000
    let high = 0xD800 + (adjusted >> 10)
    let low = 0xDC00 + (adjusted & 0x3FF)
    string_write_unit_observed(interp, buf, high)
    string_write_unit_observed(interp, buf, low)
  }
}

///|
fn string_case_convert_observed(
  interp : Interpreter,
  value : String,
  uppercase : Bool,
) -> String raise Error {
  let buf = StringBuilder()
  let mut index = 0
  while index < value.length() {
    let (code_point, unit_count) = string_code_point_at_observed(
      interp, value, index,
    )
    let mapped = if uppercase {
      unicode_to_upper(code_point)
    } else {
      unicode_to_lower(code_point)
    }
    string_write_code_point_observed(interp, buf, mapped)
    index += unit_count
  }
  buf.to_string()
}

///|
fn string_trim_start_observed(
  interp : Interpreter,
  value : String,
) -> String raise Error {
  let length = value.length()
  let mut start = 0
  while start < length {
    let (code_point, unit_count) = string_code_point_at_observed(
      interp, value, start,
    )
    if @runtime.is_es_whitespace_cp(code_point) {
      start += unit_count
    } else {
      break
    }
  }
  if start == 0 {
    value
  } else {
    string_copy_range_observed(interp, value, start, length)
  }
}

///|
fn string_trim_end_observed(
  interp : Interpreter,
  value : String,
) -> String raise Error {
  let length = value.length()
  let mut end = length
  while end > 0 {
    let (code_point, unit_count) = string_code_point_before_observed(
      interp, value, end,
    )
    if @runtime.is_es_whitespace_cp(code_point) {
      end -= unit_count
    } else {
      break
    }
  }
  if end == length {
    value
  } else {
    string_copy_range_observed(interp, value, 0, end)
  }
}

///|
fn string_trim_observed(
  interp : Interpreter,
  value : String,
) -> String raise Error {
  let length = value.length()
  let mut start = 0
  while start < length {
    let (code_point, unit_count) = string_code_point_at_observed(
      interp, value, start,
    )
    if @runtime.is_es_whitespace_cp(code_point) {
      start += unit_count
    } else {
      break
    }
  }
  let mut end = length
  while end > start {
    let (code_point, unit_count) = string_code_point_before_observed(
      interp, value, end,
    )
    if @runtime.is_es_whitespace_cp(code_point) {
      end -= unit_count
    } else {
      break
    }
  }
  if start == 0 && end == length {
    value
  } else {
    string_copy_range_observed(interp, value, start, end)
  }
}

///|
/// GetSubstitution - handles replacement patterns like $&, $`, $', $$, $<n> for string replace.
fn get_substitution(
  interp : Interpreter,
  replacement : String,
  matched : String,
  str : String,
  position : Int32,
) -> String raise Error {
  let buf = StringBuilder()
  let mut i = 0
  while i < replacement.length() {
    let current = string_unit_at_observed(interp, replacement, i)
    if current == 0x24 && i + 1 < replacement.length() {
      let next = string_unit_at_observed(interp, replacement, i + 1)
      if next == 0x24 {
        string_write_unit_observed(interp, buf, 0x24)
        i += 2
        continue
      } else if next == 0x26 {
        string_append_observed(interp, buf, matched)
        i += 2
        continue
      } else if next == 0x60 {
        // $` = portion of str before matched
        let end = if position < str.length() { position } else { str.length() }
        string_append_range_observed(interp, buf, str, 0, end)
        i += 2
        continue
      } else if next == 0x27 {
        // $' = portion of str after matched
        let after = position + matched.length()
        string_append_range_observed(interp, buf, str, after, str.length())
        i += 2
        continue
      } else if next >= 0x30 && next <= 0x39 {
        // $1-$99 group references - for string replace these are undefined
        // (only relevant for regex replace, not string replace)
        string_write_unit_observed(interp, buf, current)
        string_write_unit_observed(interp, buf, next)
        i += 2
        continue
      }
    }
    string_write_unit_observed(interp, buf, current)
    i += 1
  }
  buf.to_string()
}

///|
/// Convert a MoonBit string (sequence of Unicode code points) to an array
/// of UTF-16 code units.  Supplementary characters (code point > 0xFFFF) are
/// split into a surrogate pair (high surrogate + low surrogate).
fn string_to_utf16(s : String) -> Array[Int32] {
  let units : Array[Int32] = []
  let cps = s.to_array()
  for ch in cps {
    let cp = ch.to_int()
    if cp > 0xFFFF {
      // Encode as surrogate pair
      let adjusted = cp - 0x10000
      let high = 0xD800 + (adjusted >> 10)
      let low = 0xDC00 + (adjusted & 0x3FF)
      units.push(high)
      units.push(low)
    } else {
      units.push(cp)
    }
  }
  units
}

///|
/// ECMAScript ToIntegerOrInfinity for numeric String method positions.
fn string_to_integer_or_infinity(n : Double) -> Double {
  if n.is_nan() || n == 0.0 {
    0.0
  } else if n.is_inf() {
    n
  } else if n < 0.0 {
    n.ceil()
  } else {
    n.floor()
  }
}

///|
/// Get the UTF-16 length of a string (counting code units, not code points).
pub fn utf16_length(s : String) -> Int32 {
  let cps = s.to_array()
  let mut len = 0
  for ch in cps {
    let cp = ch.to_int()
    if cp > 0xFFFF {
      len += 2
    } else {
      len += 1
    }
  }
  len
}

///|
/// Search a UTF-16 string forward while charging each code-unit comparison.
/// The caller owns receiver/search/position coercion and result conversion;
/// this helper is shared by String.prototype.indexOf and includes only.
fn string_index_of_observed(
  interp : Interpreter,
  str : String,
  search : String,
  start : Int32,
) -> Int32 raise Error {
  let s_units = string_to_utf16(str)
  let search_units = string_to_utf16(search)
  let slen = s_units.length()
  let search_len = search_units.length()
  if search_len == 0 {
    return if start > slen { slen } else { start }
  }
  if start > slen - search_len {
    return -1
  }
  for i = start; i <= slen - search_len; i = i + 1 {
    let mut found = true
    for j = 0; j < search_len; j = j + 1 {
      interp.observe_execution_step()
      if s_units[i + j] != search_units[j] {
        found = false
        break
      }
    }
    if found {
      return i
    }
  }
  -1
}

///|
/// Search a UTF-16 string backward while charging each code-unit comparison.
/// The caller owns receiver/search/position coercion and result conversion;
/// this helper is specific to String.prototype.lastIndexOf.
fn string_last_index_of_observed(
  interp : Interpreter,
  str : String,
  search : String,
  from : Int32,
) -> Int32 raise Error {
  let s_units = string_to_utf16(str)
  let search_units = string_to_utf16(search)
  let slen = s_units.length()
  let search_len = search_units.length()
  if search_len == 0 {
    return if from > slen { slen } else { from }
  }
  let max_start = slen - search_len
  if max_start < 0 {
    return -1
  }
  let start = if from > max_start { max_start } else { from }
  for i = start; i >= 0; i = i - 1 {
    let mut found = true
    for j = 0; j < search_len; j = j + 1 {
      interp.observe_execution_step()
      if s_units[i + j] != search_units[j] {
        found = false
        break
      }
    }
    if found {
      return i
    }
  }
  -1
}

///|
/// GetMethod for the well-known symbol hooks used by String methods.
/// The canonical computed-property dispatcher preserves Proxy [[Get]],
/// accessor, revocation, and abrupt-completion semantics.
fn string_symbol_method(
  interp : Interpreter,
  value : Value,
  symbol : Value,
) -> Value? raise Error {
  guard @runtime.is_object_value(value) else { return None }
  match interp.get_computed_property(value, symbol, @token.Loc::default()) {
    Null | Undefined => None
    method_value => Some(method_value)
  }
}

///|
pub fn get_string_method(
  s : String,
  prop : String,
  realm_state : @runtime.RealmState,
  annex_b~ : Bool = false,
) -> Value {
  let well_known_symbols = realm_state.well_known_symbols
  match prop {
    "charAt" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="charAt",
        length=1,
        fn(interp, _this_val, args) raise {
          let str = s
          let idx = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          if idx >= 0 && idx < str.length() {
            let unit = string_unit_at_observed(interp, str, idx)
            let buf = StringBuilder()
            string_write_unit_observed(interp, buf, unit)
            Value::String_(buf.to_string())
          } else {
            Value::String_("")
          }
        },
      )
    "charCodeAt" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="charCodeAt",
        length=1,
        fn(interp, _this_val, args) raise {
          let str = s
          let idx = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          // charCodeAt returns UTF-16 code units, not Unicode code points.
          if idx >= 0 && idx < str.length() {
            let unit = string_unit_at_observed(interp, str, idx)
            Value::Number(unit.to_double())
          } else {
            Value::Number(0.0 / 0.0)
          }
        },
      )
    "at" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="at",
        length=1,
        fn(interp, _this_val, args) raise {
          // String.prototype.at() - access character at index (supports negative)
          let str = s
          let idx = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          let len = str.length()
          let actual_idx = if idx < 0 { len + idx } else { idx }
          if actual_idx >= 0 && actual_idx < len {
            let unit = string_unit_at_observed(interp, str, actual_idx)
            let buf = StringBuilder()
            string_write_unit_observed(interp, buf, unit)
            Value::String_(buf.to_string())
          } else {
            Undefined
          }
        },
      )
    "codePointAt" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="codePointAt",
        length=1,
        fn(interp, _this_val, args) raise {
          // String.prototype.codePointAt() - get code point at index
          let str = s
          let idx = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          if idx >= 0 && idx < str.length() {
            let (code_point, _) = string_code_point_at_observed(
              interp, str, idx,
            )
            Value::Number(code_point.to_double())
          } else {
            Undefined
          }
        },
      )
    "concat" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="concat",
        length=1,
        fn(interp, _this_val, args) raise {
          if args.length() == 0 {
            return Value::String_(str)
          }
          let first = interp.to_js_string(args[0])
          let buf = StringBuilder()
          string_append_observed(interp, buf, str)
          string_append_observed(interp, buf, first)
          for i = 1; i < args.length(); i = i + 1 {
            let next = interp.to_js_string(args[i])
            string_append_observed(interp, buf, next)
          }
          Value::String_(buf.to_string())
        },
      )
    }
    "indexOf" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="indexOf",
        length=1,
        fn(interp, _this_val, args) raise {
          let search = if args.length() > 0 {
            @runtime.to_js_string(args[0], interp=Some(interp))
          } else {
            "undefined"
          }
          let from_idx = if args.length() > 1 {
            interp.to_number(args[1]).to_int()
          } else {
            0
          }
          let start = if from_idx < 0 { 0 } else { from_idx }
          let result = string_index_of_observed(interp, str, search, start)
          Value::Number(result.to_double())
        },
      )
    }
    "lastIndexOf" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="lastIndexOf",
        length=1,
        fn(interp, _this_val, args) raise {
          let search = if args.length() > 0 {
            @runtime.to_js_string(args[0], interp=Some(interp))
          } else {
            "undefined"
          }
          let slen = utf16_length(str)
          let search_len = utf16_length(search)
          let from_idx = if args.length() > 1 {
            interp.to_number(args[1]).to_int()
          } else {
            slen
          }
          let from = if from_idx < 0 {
            0
          } else if from_idx > slen {
            slen
          } else {
            from_idx
          }
          if search_len == 0 {
            return Value::Number(from.to_double())
          }
          let max_start = slen - search_len
          if max_start < 0 {
            return Value::Number(-1.0)
          }
          let result = string_last_index_of_observed(interp, str, search, from)
          Value::Number(result.to_double())
        },
      )
    }
    "includes" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="includes",
        length=1,
        fn(interp, _this_val, args) raise {
          // Per spec: throw TypeError if IsRegExp(searchString) is true.
          if args.length() > 0 && regexp_is_regexp(interp, args[0]) {
            raise @errors.TypeError(
              message="First argument to String.prototype.includes must not be a regular expression",
            )
          }
          let search = if args.length() > 0 {
            interp.to_js_string(args[0])
          } else {
            "undefined"
          }
          let from_idx = if args.length() > 1 {
            interp.to_number(args[1]).to_int()
          } else {
            0
          }
          let start = if from_idx < 0 { 0 } else { from_idx }
          let result = string_index_of_observed(interp, str, search, start)
          Value::Bool(result >= 0)
        },
      )
    }
    "slice" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="slice",
        length=2,
        fn(interp, _this_val, args) raise {
          let slen = str.length()
          let mut start = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          let mut end = if args.length() > 1 {
            match args[1] {
              Undefined => slen
              _ => interp.to_number(args[1]).to_int()
            }
          } else {
            slen
          }
          if start < 0 {
            start = slen + start
            if start < 0 {
              start = 0
            }
          }
          if end < 0 {
            end = slen + end
            if end < 0 {
              end = 0
            }
          }
          if end > slen {
            end = slen
          }
          if start >= end {
            return Value::String_("")
          }
          Value::String_(string_copy_range_observed(interp, str, start, end))
        },
      )
    }
    "substring" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="substring",
        length=2,
        fn(interp, _this_val, args) raise {
          let slen = str.length()
          let mut start = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          let mut end = if args.length() > 1 {
            match args[1] {
              Undefined => slen
              _ => interp.to_number(args[1]).to_int()
            }
          } else {
            slen
          }
          if start < 0 {
            start = 0
          }
          if end < 0 {
            end = 0
          }
          if start > slen {
            start = slen
          }
          if end > slen {
            end = slen
          }
          if start > end {
            let tmp = start
            start = end
            end = tmp
          }
          Value::String_(string_copy_range_observed(interp, str, start, end))
        },
      )
    }
    "substr" => {
      // Annex B: String.prototype.substr(start, length)
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="substr",
        length=2,
        fn(interp, _this_val, args) raise {
          let slen = str.length()
          let mut start = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          let length = if args.length() > 1 {
            match args[1] {
              Undefined => slen
              _ => {
                let n = interp.to_number(args[1])
                if n.is_inf() && n > 0.0 {
                  slen
                } else if n.is_nan() {
                  0
                } else {
                  n.to_int()
                }
              }
            }
          } else {
            slen
          }
          // Handle negative start
          if start < 0 {
            start = slen + start
            if start < 0 {
              start = 0
            }
          }
          if start >= slen || length <= 0 {
            return Value::String_("")
          }
          let mut end = start + length
          if end > slen {
            end = slen
          }
          Value::String_(string_copy_range_observed(interp, str, start, end))
        },
      )
    }
    "toLowerCase" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toLowerCase",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_case_convert_observed(interp, str, false))
        },
      )
    }
    "toUpperCase" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toUpperCase",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_case_convert_observed(interp, str, true))
        },
      )
    }
    "toLocaleLowerCase" => {
      // Locale-specific lowercase (currently uses same Unicode mapping)
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toLocaleLowerCase",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_case_convert_observed(interp, str, false))
        },
      )
    }
    "toLocaleUpperCase" => {
      // Locale-specific uppercase (currently uses same Unicode mapping)
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toLocaleUpperCase",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_case_convert_observed(interp, str, true))
        },
      )
    }
    "trim" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="trim",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_trim_observed(interp, str))
        },
      )
    }
    "trimStart" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="trimStart",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_trim_start_observed(interp, str))
        },
      )
    }
    "trimEnd" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="trimEnd",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_trim_end_observed(interp, str))
        },
      )
    }
    "trimLeft" => {
      let str = s
      // Per spec, trimLeft.name === "trimStart"
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="trimStart",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_trim_start_observed(interp, str))
        },
      )
    }
    "trimRight" => {
      let str = s
      // Per spec, trimRight.name === "trimEnd"
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="trimEnd",
        length=0,
        fn(interp, _this_val, _args) raise {
          Value::String_(string_trim_end_observed(interp, str))
        },
      )
    }
    "toLocaleString" => {
      let str = s
      @runtime.make_native_func(
        realm_state=Some(realm_state),
        name="toLocaleString",
        fn(_args) { Value::String_(str) },
      )
    }
    "split" => {
      let str = s
      @runtime.make_interp_static_func(name="split", length=2, fn(
        interp,
        args,
      ) raise {
        // §22.1.3.23: GetMethod(separator, @@split) before coercing separator.
        if args.length() > 0 {
          let separator = args[0]
          let split_sym = Value::Symbol(well_known_symbols.split)
          match string_symbol_method(interp, separator, split_sym) {
            Some(splitter) => {
              let limit = if args.length() > 1 { args[1] } else { Undefined }
              return @runtime.call_callable_direct(
                splitter,
                separator,
                [Value::String_(str), limit],
                interp=Some(interp),
              )
            }
            None => ()
          }
        }
        // Get limit parameter (default: 2^32 - 1 per ES spec)
        let limit : Int64 = if args.length() > 1 {
          match args[1] {
            Undefined => 4294967295L // 2^32 - 1
            _ => {
              let lim = interp.to_number(args[1]).to_int64()
              if lim < 0L {
                0L
              } else {
                lim
              }
            }
          }
        } else {
          4294967295L
        }
        // If limit is 0, return empty array
        if limit == 0L {
          return @runtime.make_array([])
        }
        // Handle undefined separator - return array with whole string
        if args.length() == 0 {
          return @runtime.make_array([Value::String_(str)])
        }
        match args[0] {
          Undefined => return @runtime.make_array([Value::String_(str)])
          _ => ()
        }
        let sep = @runtime.to_js_string(args[0], interp=Some(interp))
        // Empty separator splits into individual characters
        if sep.length() == 0 {
          let result : Array[Value] = []
          let string_length = str.length()
          let count = if string_length.to_int64() < limit {
            string_length
          } else {
            limit.to_int()
          }
          for i = 0; i < count; i = i + 1 {
            let unit = string_unit_at_observed(interp, str, i)
            let buf = StringBuilder()
            string_write_unit_observed(interp, buf, unit)
            result.push(Value::String_(buf.to_string()))
          }
          return @runtime.make_array(result)
        }
        let result : Array[Value] = []
        let slen = str.length()
        let sep_len = sep.length()
        let mut last = 0
        let mut i = 0
        while i <= slen - sep_len {
          let matched = string_match_at_observed(
            interp, str, i, sep, 0, sep_len,
          )
          if matched {
            result.push(
              Value::String_(string_copy_range_observed(interp, str, last, i)),
            )
            // Per spec: if we've reached the limit, return immediately
            if result.length().to_int64() >= limit {
              return @runtime.make_array(result)
            }
            last = i + sep_len
            i = i + sep_len
          } else {
            i = i + 1
          }
        }
        // Add remaining part if we haven't hit the limit
        if result.length().to_int64() < limit {
          result.push(
            Value::String_(string_copy_range_observed(interp, str, last, slen)),
          )
        }
        @runtime.make_array(result)
      })
    }
    "replace" => {
      let str = s
      @runtime.make_interp_static_func(name="replace", length=2, fn(
        interp,
        args,
      ) raise {
        if args.length() == 0 {
          return Value::String_(str)
        }
        let search_value = args[0]
        // §22.1.3.19: GetMethod(searchValue, @@replace) before fallback
        // ToString(searchValue).
        let replace_sym = Value::Symbol(well_known_symbols.replace)
        match string_symbol_method(interp, search_value, replace_sym) {
          Some(replacer) => {
            let rep = if args.length() > 1 { args[1] } else { Undefined }
            return @runtime.call_callable_direct(
              replacer,
              search_value,
              [Value::String_(str), rep],
              interp=Some(interp),
            )
          }
          None => ()
        }
        match search_value {
          Object(data) =>
            if data.class_name == "RegExp" {
              let pattern = match data.bag.properties.get("source") {
                Some(Value::String_(s)) => s
                _ => ""
              }
              let flags = match data.bag.properties.get("flags") {
                Some(Value::String_(s)) => s
                _ => ""
              }
              let replacement = if args.length() > 1 {
                interp.to_js_string(args[1])
              } else {
                "undefined"
              }
              return string_replace_regex(str, pattern, flags, replacement)
            }
          _ => ()
        }
        let search = interp.to_js_string(search_value)
        let replace_val = if args.length() > 1 { args[1] } else { Undefined }
        let is_func = @runtime.is_callable(replace_val)
        let replacement = if is_func {
          ""
        } else {
          interp.to_js_string(replace_val)
        }
        let slen = str.length()
        let search_len = search.length()
        if search_len == 0 {
          let rep = if is_func {
            interp.observe_execution_step()
            let result = @runtime.call_callable_direct(
              replace_val,
              Undefined,
              [Value::String_(""), Value::Number(0.0), Value::String_(str)],
              interp=Some(interp),
            )
            interp.to_js_string(result)
          } else {
            get_substitution(interp, replacement, "", str, 0)
          }
          let buf = StringBuilder()
          string_append_observed(interp, buf, rep)
          string_append_range_observed(interp, buf, str, 0, slen)
          return Value::String_(buf.to_string())
        }
        // Find first occurrence
        for i = 0; i <= slen - search_len; i = i + 1 {
          let matched = string_match_at_observed(
            interp, str, i, search, 0, search_len,
          )
          if matched {
            let buf = StringBuilder()
            string_append_range_observed(interp, buf, str, 0, i)
            let rep = if is_func {
              interp.observe_execution_step()
              let result = @runtime.call_callable_direct(
                replace_val,
                Undefined,
                [
                  Value::String_(search),
                  Value::Number(i.to_double()),
                  Value::String_(str),
                ],
                interp=Some(interp),
              )
              interp.to_js_string(result)
            } else {
              get_substitution(interp, replacement, search, str, i)
            }
            string_append_observed(interp, buf, rep)
            string_append_range_observed(interp, buf, str, i + search_len, slen)
            return Value::String_(buf.to_string())
          }
        }
        Value::String_(str)
      })
    }
    "match" => {
      let str = s
      @runtime.make_interp_static_func(name="match", length=1, fn(
        interp,
        args,
      ) raise {
        let regexp = if args.length() > 0 { args[0] } else { Undefined }
        // §22.1.3.13: GetMethod(regexp, @@match) before RegExpCreate.
        let match_sym = Value::Symbol(well_known_symbols.match_sym)
        match string_symbol_method(interp, regexp, match_sym) {
          Some(matcher) =>
            return @runtime.call_callable_direct(
              matcher,
              regexp,
              [Value::String_(str)],
              interp=Some(interp),
            )
          None => ()
        }
        let loc = @token.Loc::default()
        let rx = make_regexp_object_with_realm_state(
          regexp_constructor_string(interp, regexp),
          "",
          realm_state,
        )
        let matcher = interp.get_computed_property(rx, match_sym, loc)
        interp.call_value(matcher, rx, [Value::String_(str)], loc)
      })
    }
    "matchAll" => {
      let str = s
      @runtime.make_interp_static_func(name="matchAll", length=1, fn(
        interp,
        args,
      ) raise {
        let loc = @token.Loc::default()
        let arg = if args.length() > 0 { args[0] } else { Undefined }
        let matchall_sym = well_known_symbols.match_all
        // Step 2: If regexp is not null/undefined, check for @@matchAll
        if !(arg is Undefined || arg is Null) {
          match arg {
            Object(data) => {
              if regexp_is_regexp(interp, arg) {
                let flags = interp.get_property(arg, "flags", loc)
                match flags {
                  Undefined | Null =>
                    raise @errors.TypeError(
                      message="String.prototype.matchAll called with nullish RegExp flags",
                    )
                  _ =>
                    if !interp.to_js_string(flags).contains("g") {
                      raise @errors.TypeError(
                        message="String.prototype.matchAll called with a non-global RegExp argument",
                      )
                    }
                }
              }
              // Check for Symbol.matchAll on the object
              let matchall_fn = @runtime.lookup_symbol_property_chain(
                arg,
                data,
                matchall_sym.id,
                interp=Some(interp),
              )
              match matchall_fn {
                Some(Null) | Some(Undefined) | None => ()
                Some(matchall_method) => {
                  let result = @runtime.call_callable_direct(
                    matchall_method,
                    arg,
                    [Value::String_(str)],
                    interp=Some(interp),
                  )
                  return result
                }
              }
            }
            _ => ()
          }
        }
        // Step 3-5: Create a RegExp from arg with "g" flag, then call [Symbol.matchAll]
        let regexp_ctor = regexp_default_constructor(realm_state)
        let regexp = interp.construct_value(
          regexp_ctor,
          [arg, Value::String_("g")],
          loc,
        )
        // Call [Symbol.matchAll] on the new RegExp
        match regexp {
          Object(data) => {
            let matchall_fn = @runtime.lookup_symbol_property_chain(
              regexp,
              data,
              matchall_sym.id,
              interp=Some(interp),
            )
            match matchall_fn {
              Some(matchall_method) =>
                @runtime.call_callable_direct(
                  matchall_method,
                  regexp,
                  [Value::String_(str)],
                  interp=Some(interp),
                )
              _ =>
                raise @errors.TypeError(
                  message="RegExp.prototype[Symbol.matchAll] is not a function",
                )
            }
          }
          _ =>
            raise @errors.TypeError(
              message="RegExp.prototype[Symbol.matchAll] is not a function",
            )
        }
      })
    }
    "search" => {
      let str = s
      @runtime.make_interp_static_func(name="search", length=1, fn(
        interp,
        args,
      ) raise {
        let regexp = if args.length() > 0 { args[0] } else { Undefined }
        // §22.1.3.21: GetMethod(regexp, @@search) before RegExpCreate.
        let search_sym = Value::Symbol(well_known_symbols.search)
        match string_symbol_method(interp, regexp, search_sym) {
          Some(searcher) =>
            return @runtime.call_callable_direct(
              searcher,
              regexp,
              [Value::String_(str)],
              interp=Some(interp),
            )
          None => ()
        }
        let loc = @token.Loc::default()
        let rx = make_regexp_object_with_realm_state(
          regexp_constructor_string(interp, regexp),
          "",
          realm_state,
        )
        let searcher = interp.get_computed_property(rx, search_sym, loc)
        interp.call_value(searcher, rx, [Value::String_(str)], loc)
      })
    }
    "startsWith" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="startsWith",
        length=1,
        fn(interp, _this_val, args) raise {
          // Per spec: throw TypeError if IsRegExp(searchString) is true.
          if args.length() > 0 && regexp_is_regexp(interp, args[0]) {
            raise @errors.TypeError(
              message="First argument to String.prototype.startsWith must not be a regular expression",
            )
          }
          let search = if args.length() > 0 {
            interp.to_js_string(args[0])
          } else {
            "undefined"
          }
          let raw_pos = if args.length() > 1 {
            interp.to_number(args[1]).to_int()
          } else {
            0
          }
          let slen = str.length()
          let pos = if raw_pos < 0 {
            0
          } else if raw_pos > slen {
            slen
          } else {
            raw_pos
          }
          let search_chars = search.to_array()
          let s_chars = str.to_array()
          if pos + search_chars.length() > s_chars.length() {
            return Value::Bool(false)
          }
          for i = 0; i < search_chars.length(); i = i + 1 {
            interp.observe_execution_step()
            if s_chars[pos + i] != search_chars[i] {
              return Value::Bool(false)
            }
          }
          Value::Bool(true)
        },
      )
    }
    "endsWith" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="endsWith",
        length=1,
        fn(interp, _this_val, args) raise {
          // Per spec: throw TypeError if IsRegExp(searchString) is true.
          if args.length() > 0 && regexp_is_regexp(interp, args[0]) {
            raise @errors.TypeError(
              message="First argument to String.prototype.endsWith must not be a regular expression",
            )
          }
          let search = if args.length() > 0 {
            interp.to_js_string(args[0])
          } else {
            "undefined"
          }
          let slen = utf16_length(str)
          let raw_end : Double = if args.length() > 1 && !(args[1] is Undefined) {
            string_to_integer_or_infinity(interp.to_number(args[1]))
          } else {
            slen.to_double()
          }
          let end_pos = if raw_end <= 0.0 {
            0
          } else if raw_end >= slen.to_double() {
            slen
          } else {
            raw_end.to_int()
          }
          let search_units = string_to_utf16(search)
          let search_len = search_units.length()
          let start = end_pos - search_len
          if start < 0 {
            return Value::Bool(false)
          }
          let s_units = string_to_utf16(str)
          for i = 0; i < search_len; i = i + 1 {
            interp.observe_execution_step()
            if s_units[start + i] != search_units[i] {
              return Value::Bool(false)
            }
          }
          Value::Bool(true)
        },
      )
    }
    "repeat" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="repeat",
        length=1,
        fn(interp, _this_val, args) raise {
          let count_num = if args.length() > 0 {
            interp.to_number(args[0])
          } else {
            0.0
          }
          // Check for negative or infinite count
          if count_num < 0.0 || count_num.is_inf() {
            raise @errors.RangeError(message="Invalid repeat count")
          }
          let count = count_num.to_int()
          if count == 0 {
            return Value::String_("")
          }
          if str.length() == 0 {
            return Value::String_("")
          }
          // §21.1.3.13 step 6: if T's length >= 2^53-1, throw RangeError
          // Int64 multiply check is safe here: count (from JS Double, <= 2^53) and
          // str_len are small enough that product fits in Int64 for all realistic
          // inputs. Pathological overflow (both near 2^53 ~9e15) would OOM anyway.
          if count.to_int64() * str.length().to_int64() >= 9007199254740991L {
            raise @errors.RangeError(message="Invalid repeat count")
          }
          let buf = StringBuilder()
          for _i = 0; _i < count; _i = _i + 1 {
            interp.observe_execution_step()
            buf.write_string(str)
          }
          Value::String_(buf.to_string())
        },
      )
    }
    "padStart" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="padStart",
        length=1,
        fn(interp, _this_val, args) raise {
          let target_len = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          let slen = str.length()
          if slen >= target_len {
            return Value::String_(str)
          }
          let pad_str = if args.length() > 1 {
            match args[1] {
              Undefined => " "
              _ => interp.to_js_string(args[1])
            }
          } else {
            " "
          }
          if pad_str.length() == 0 {
            return Value::String_(str)
          }
          let buf = StringBuilder()
          let mut filled = 0
          let needed = target_len - slen
          let pad_length = pad_str.length()
          while filled < needed {
            let unit = string_unit_at_observed(
              interp,
              pad_str,
              filled % pad_length,
            )
            string_write_unit_observed(interp, buf, unit)
            filled = filled + 1
          }
          string_append_observed(interp, buf, str)
          Value::String_(buf.to_string())
        },
      )
    }
    "padEnd" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="padEnd",
        length=1,
        fn(interp, _this_val, args) raise {
          let target_len = if args.length() > 0 {
            interp.to_number(args[0]).to_int()
          } else {
            0
          }
          let slen = str.length()
          if slen >= target_len {
            return Value::String_(str)
          }
          let pad_str = if args.length() > 1 {
            match args[1] {
              Undefined => " "
              _ => interp.to_js_string(args[1])
            }
          } else {
            " "
          }
          if pad_str.length() == 0 {
            return Value::String_(str)
          }
          let buf = StringBuilder()
          let pad_length = pad_str.length()
          string_append_observed(interp, buf, str)
          let mut filled = 0
          let needed = target_len - slen
          while filled < needed {
            let unit = string_unit_at_observed(
              interp,
              pad_str,
              filled % pad_length,
            )
            string_write_unit_observed(interp, buf, unit)
            filled = filled + 1
          }
          Value::String_(buf.to_string())
        },
      )
    }
    "toString" | "valueOf" => {
      let str = s
      @runtime.make_native_func(realm_state=Some(realm_state), name=prop, fn(
        _args,
      ) {
        Value::String_(str)
      })
    }
    "replaceAll" =>
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="replaceAll",
        length=2,
        fn(interp, this_val, args) raise {
          match this_val {
            Null | Undefined =>
              raise @errors.TypeError(
                message="String.prototype.replaceAll called on null or undefined",
              )
            _ => ()
          }
          let search_value = if args.length() > 0 { args[0] } else { Undefined }
          // Per spec §22.1.3.19 step 3b: if IsRegExp(searchValue), require global flag FIRST.
          // Use Get(searchValue, "flags") — flags is an accessor on RegExp.prototype.
          if !(search_value is Undefined || search_value is Null) &&
            regexp_is_regexp(interp, search_value) {
            let loc = @token.Loc::default()
            let flags_val = interp.get_property(search_value, "flags", loc)
            match flags_val {
              Undefined | Null =>
                raise @errors.TypeError(
                  message="replaceAll: flags is null or undefined",
                )
              _ =>
                if !interp.to_js_string(flags_val).contains("g") {
                  raise @errors.TypeError(
                    message="replaceAll must be called with a global RegExp",
                  )
                }
            }
          }
          // Per spec §22.1.3.19 step 3c: GetMethod(searchValue, @@replace).
          // Track when Symbol.replace is explicitly null/undefined so we don't
          // route those cases through the regexp fallback below.
          let mut symbol_replace_explicitly_absent = false
          match search_value {
            Object(data) => {
              let replace_sym = well_known_symbols.replace
              let replace_fn = @runtime.lookup_symbol_property_chain(
                search_value,
                data,
                replace_sym.id,
                interp=Some(interp),
              )
              match replace_fn {
                Some(Null) | Some(Undefined) =>
                  // Symbol.replace exists but is null/undefined → string path (spec step 3d)
                  symbol_replace_explicitly_absent = true
                Some(fn_val) => {
                  let rep = if args.length() > 1 { args[1] } else { Undefined }
                  let result = @runtime.call_callable_direct(
                    fn_val,
                    search_value,
                    [this_val, rep],
                    interp=Some(interp),
                  )
                  return result
                }
                _ => ()
              }
            }
            _ => ()
          }
          // Fallback: RegExp without Symbol.replace in the prototype chain at all.
          // Skip when Symbol.replace was explicitly null/undefined — spec §22.1.3.19
          // step 3d says only call Symbol.replace when it is callable; null/undefined
          // means no replacer, so fall through to the string path below.
          let str = interp.to_js_string(this_val)
          if !symbol_replace_explicitly_absent {
            match search_value {
              Object(data) =>
                if data.class_name == "RegExp" {
                  let loc = @token.Loc::default()
                  let flags = interp.to_js_string(
                    interp.get_property(search_value, "flags", loc),
                  )
                  let pattern = interp.to_js_string(
                    interp.get_property(search_value, "source", loc),
                  )
                  let replacement = if args.length() > 1 {
                    interp.to_js_string(args[1])
                  } else {
                    "undefined"
                  }
                  return string_replace_regex(str, pattern, flags, replacement)
                }
              _ => ()
            }
          }
          let search = interp.to_js_string(search_value)
          let replace_val = if args.length() > 1 { args[1] } else { Undefined }
          let is_func = @runtime.is_callable(replace_val)
          let replacement = if is_func {
            ""
          } else {
            interp.to_js_string(replace_val)
          }
          let slen = str.length()
          let search_len = search.length()
          if search_len == 0 {
            // Empty string: insert replacement before each char and at end
            let buf = StringBuilder()
            for i = 0; i < slen; i = i + 1 {
              let rep = if is_func {
                interp.observe_execution_step()
                let result = @runtime.call_callable_direct(
                  replace_val,
                  Undefined,
                  [
                    Value::String_(""),
                    Value::Number(i.to_double()),
                    Value::String_(str),
                  ],
                  interp=Some(interp),
                )
                interp.to_js_string(result)
              } else {
                get_substitution(interp, replacement, "", str, i)
              }
              string_append_observed(interp, buf, rep)
              let unit = string_unit_at_observed(interp, str, i)
              string_write_unit_observed(interp, buf, unit)
            }
            let rep_end = if is_func {
              interp.observe_execution_step()
              let result = @runtime.call_callable_direct(
                replace_val,
                Undefined,
                [
                  Value::String_(""),
                  Value::Number(slen.to_double()),
                  Value::String_(str),
                ],
                interp=Some(interp),
              )
              interp.to_js_string(result)
            } else {
              get_substitution(interp, replacement, "", str, slen)
            }
            string_append_observed(interp, buf, rep_end)
            return Value::String_(buf.to_string())
          }
          let buf = StringBuilder()
          let mut i = 0
          while i < slen {
            if i <= slen - search_len &&
              string_match_at_observed(interp, str, i, search, 0, search_len) {
              let rep = if is_func {
                interp.observe_execution_step()
                let result = @runtime.call_callable_direct(
                  replace_val,
                  Undefined,
                  [
                    Value::String_(search),
                    Value::Number(i.to_double()),
                    Value::String_(str),
                  ],
                  interp=Some(interp),
                )
                interp.to_js_string(result)
              } else {
                get_substitution(interp, replacement, search, str, i)
              }
              string_append_observed(interp, buf, rep)
              i = i + search_len
              continue
            }
            let unit = string_unit_at_observed(interp, str, i)
            string_write_unit_observed(interp, buf, unit)
            i = i + 1
          }
          Value::String_(buf.to_string())
        },
      )
    "localeCompare" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="localeCompare",
        length=1,
        fn(interp, _this_val, args) raise {
          // Basic lexicographic comparison (no locale support)
          let other = if args.length() > 0 {
            interp.to_js_string(args[0])
          } else {
            "undefined"
          }
          interp.reject_unobserved_native_progress()
          if str < other {
            Value::Number(-1.0)
          } else if str > other {
            Value::Number(1.0)
          } else {
            Value::Number(0.0)
          }
        },
      )
    }
    "normalize" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="normalize",
        length=0,
        fn(interp, _this_val, args) raise {
          let form = if args.length() == 0 || args[0] is Undefined {
            @normalization.NormalizationForm::NFC
          } else {
            match interp.to_js_string(args[0]) {
              "NFC" => @normalization.NormalizationForm::NFC
              "NFD" => @normalization.NormalizationForm::NFD
              "NFKC" => @normalization.NormalizationForm::NFKC
              "NFKD" => @normalization.NormalizationForm::NFKD
              _ =>
                raise @errors.RangeError(
                  message="The normalization form is not valid",
                )
            }
          }
          interp.reject_unobserved_native_progress()
          Value::String_(@normalization.normalize(str, form))
        },
      )
    }
    "isWellFormed" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="isWellFormed",
        length=0,
        fn(interp, _this_val, _args) raise {
          // Check if string is well-formed UTF-16 (no lone surrogates)
          let mut i = 0
          let length = str.length()
          while i < length {
            let code = string_unit_at_observed(interp, str, i)
            if code >= 0xD800 && code <= 0xDBFF {
              // High surrogate - must be followed by low surrogate
              if i + 1 >= length {
                return Value::Bool(false)
              }
              let next = string_unit_at_observed(interp, str, i + 1)
              if next < 0xDC00 || next > 0xDFFF {
                return Value::Bool(false)
              }
              // Valid surrogate pair - skip the low surrogate
              i = i + 2
              continue
            } else if code >= 0xDC00 && code <= 0xDFFF {
              // Lone low surrogate
              return Value::Bool(false)
            }
            i = i + 1
          }
          Value::Bool(true)
        },
      )
    }
    "toWellFormed" => {
      let str = s
      @runtime.make_interp_method_func(
        realm_state=Some(realm_state),
        name="toWellFormed",
        length=0,
        fn(interp, _this_val, _args) raise {
          // Replace lone surrogates with U+FFFD
          let buf = StringBuilder()
          let mut i = 0
          let length = str.length()
          while i < length {
            let code = string_unit_at_observed(interp, str, i)
            if code >= 0xD800 && code <= 0xDBFF {
              if i + 1 < length {
                let next = string_unit_at_observed(interp, str, i + 1)
                if next >= 0xDC00 && next <= 0xDFFF {
                  // Valid surrogate pair - write both and skip ahead
                  string_write_unit_observed(interp, buf, code)
                  string_write_unit_observed(interp, buf, next)
                  i = i + 2
                  continue
                } else {
                  string_write_unit_observed(interp, buf, 0xFFFD)
                }
              } else {
                string_write_unit_observed(interp, buf, 0xFFFD)
              }
            } else if code >= 0xDC00 && code <= 0xDFFF {
              string_write_unit_observed(interp, buf, 0xFFFD)
            } else {
              string_write_unit_observed(interp, buf, code)
            }
            i = i + 1
          }
          Value::String_(buf.to_string())
        },
      )
    }
    // Annex B HTML string methods (B.2.2.2 - B.2.2.14) — only when --annex-b
    "anchor"
    | "big"
    | "blink"
    | "bold"
    | "fixed"
    | "fontcolor"
    | "fontsize"
    | "italics"
    | "link"
    | "small"
    | "strike"
    | "sub"
    | "sup" =>
      if !annex_b {
        Undefined
      } else {
        match prop {
          "anchor" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="anchor",
              length=1,
              fn(interp, _this_val, args) raise {
                let name = if args.length() > 0 {
                  interp.to_js_string(args[0])
                } else {
                  "undefined"
                }
                let buf = StringBuilder()
                string_append_observed(interp, buf, "<a name=\"")
                string_append_html_attr_observed(interp, buf, name)
                string_append_observed(interp, buf, "\">")
                string_append_observed(interp, buf, s)
                string_append_observed(interp, buf, "</a>")
                Value::String_(buf.to_string())
              },
            )
          "big" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="big",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<big>", s, "</big>"),
                )
              },
            )
          "blink" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="blink",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<blink>", s, "</blink>"),
                )
              },
            )
          "bold" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="bold",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<b>", s, "</b>"),
                )
              },
            )
          "fixed" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="fixed",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<tt>", s, "</tt>"),
                )
              },
            )
          "fontcolor" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="fontcolor",
              length=1,
              fn(interp, _this_val, args) raise {
                let color = if args.length() > 0 {
                  interp.to_js_string(args[0])
                } else {
                  "undefined"
                }
                let buf = StringBuilder()
                string_append_observed(interp, buf, "<font color=\"")
                string_append_html_attr_observed(interp, buf, color)
                string_append_observed(interp, buf, "\">")
                string_append_observed(interp, buf, s)
                string_append_observed(interp, buf, "</font>")
                Value::String_(buf.to_string())
              },
            )
          "fontsize" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="fontsize",
              length=1,
              fn(interp, _this_val, args) raise {
                let size = if args.length() > 0 {
                  interp.to_js_string(args[0])
                } else {
                  "undefined"
                }
                let buf = StringBuilder()
                string_append_observed(interp, buf, "<font size=\"")
                string_append_html_attr_observed(interp, buf, size)
                string_append_observed(interp, buf, "\">")
                string_append_observed(interp, buf, s)
                string_append_observed(interp, buf, "</font>")
                Value::String_(buf.to_string())
              },
            )
          "italics" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="italics",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<i>", s, "</i>"),
                )
              },
            )
          "link" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="link",
              length=1,
              fn(interp, _this_val, args) raise {
                let url = if args.length() > 0 {
                  interp.to_js_string(args[0])
                } else {
                  "undefined"
                }
                let buf = StringBuilder()
                string_append_observed(interp, buf, "<a href=\"")
                string_append_html_attr_observed(interp, buf, url)
                string_append_observed(interp, buf, "\">")
                string_append_observed(interp, buf, s)
                string_append_observed(interp, buf, "</a>")
                Value::String_(buf.to_string())
              },
            )
          "small" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="small",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<small>", s, "</small>"),
                )
              },
            )
          "strike" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="strike",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<strike>", s, "</strike>"),
                )
              },
            )
          "sub" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="sub",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<sub>", s, "</sub>"),
                )
              },
            )
          "sup" =>
            @runtime.make_interp_method_func(
              realm_state=Some(realm_state),
              name="sup",
              length=0,
              fn(interp, _this_val, _args) raise {
                Value::String_(
                  string_html_wrap_observed(interp, "<sup>", s, "</sup>"),
                )
              },
            )
          _ => Undefined
        }
      }
    _ => Undefined
  }
}

///|
fn string_append_html_attr_observed(
  interp : Interpreter,
  buf : StringBuilder,
  value : String,
) -> Unit raise Error {
  for i = 0; i < value.length(); i = i + 1 {
    let unit = string_unit_at_observed(interp, value, i)
    if unit == 0x22 {
      string_append_observed(interp, buf, "&quot;")
    } else {
      string_write_unit_observed(interp, buf, unit)
    }
  }
}

///|
fn string_html_wrap_observed(
  interp : Interpreter,
  prefix : String,
  value : String,
  suffix : String,
) -> String raise Error {
  let buf = StringBuilder()
  string_append_observed(interp, buf, prefix)
  string_append_observed(interp, buf, value)
  string_append_observed(interp, buf, suffix)
  buf.to_string()
}

///|
/// Unicode-aware character to lowercase conversion
fn unicode_to_lower(code : Int32) -> Int32 {
  // ASCII uppercase (A-Z)
  if code >= 65 && code <= 90 {
    return code + 32
  }
  // Latin-1 Supplement (U+00C0-U+00DE, excluding U+00D7 multiplication sign)
  if code >= 0xC0 && code <= 0xDE && code != 0xD7 {
    return code + 32
  }
  // Latin Extended-A (U+0100-U+017F) - even codes are uppercase
  if code >= 0x100 && code <= 0x12E {
    if (code & 1) == 0 {
      return code + 1
    }
  }
  if code >= 0x132 && code <= 0x136 {
    if (code & 1) == 0 {
      return code + 1
    }
  }
  if code >= 0x139 && code <= 0x147 {
    if (code & 1) == 1 {
      return code + 1
    }
  }
  if code >= 0x14A && code <= 0x176 {
    if (code & 1) == 0 {
      return code + 1
    }
  }
  // Greek uppercase (U+0391-U+03A9, U+03AA-U+03AB)
  if code >= 0x391 && code <= 0x3A9 {
    return code + 32
  }
  if code >= 0x3AA && code <= 0x3AB {
    return code + 32
  }
  // Cyrillic uppercase (U+0410-U+042F)
  if code >= 0x410 && code <= 0x42F {
    return code + 32
  }
  // Special cases
  match code {
    0x178 => 0xFF // Ÿ -> ÿ
    0x179 => 0x17A // Ź -> ź
    0x17B => 0x17C // Ż -> ż
    0x17D => 0x17E // Ž -> ž
    0x181 => 0x253 // Ɓ -> ɓ
    0x186 => 0x254 // Ɔ -> ɔ
    0x189 => 0x256 // Ɖ -> ɖ
    0x18A => 0x257 // Ɗ -> ɗ
    0x18E => 0x1DD // Ǝ -> ǝ
    0x18F => 0x259 // Ə -> ə
    0x190 => 0x25B // Ɛ -> ɛ
    0x193 => 0x260 // Ɠ -> ɠ
    0x194 => 0x263 // Ɣ -> ɣ
    0x197 => 0x268 // Ɨ -> ɨ
    0x196 => 0x269 // Ɩ -> ɩ
    0x19C => 0x26F // Ɯ -> ɯ
    0x19D => 0x272 // Ɲ -> ɲ
    0x19F => 0x275 // Ɵ -> ɵ
    _ => code
  }
}

///|
/// Unicode-aware character to uppercase conversion
fn unicode_to_upper(code : Int32) -> Int32 {
  // ASCII lowercase (a-z)
  if code >= 97 && code <= 122 {
    return code - 32
  }
  // Latin-1 Supplement lowercase (U+00E0-U+00FE, excluding U+00F7 division sign)
  if code >= 0xE0 && code <= 0xFE && code != 0xF7 {
    return code - 32
  }
  // Latin Extended-A (U+0100-U+017F) - odd codes are lowercase
  if code >= 0x101 && code <= 0x12F {
    if (code & 1) == 1 {
      return code - 1
    }
  }
  if code >= 0x133 && code <= 0x137 {
    if (code & 1) == 1 {
      return code - 1
    }
  }
  if code >= 0x13A && code <= 0x148 {
    if (code & 1) == 0 {
      return code - 1
    }
  }
  if code >= 0x14B && code <= 0x177 {
    if (code & 1) == 1 {
      return code - 1
    }
  }
  // Greek lowercase (U+03B1-U+03C9, U+03CA-U+03CB)
  if code >= 0x3B1 && code <= 0x3C9 {
    return code - 32
  }
  if code >= 0x3CA && code <= 0x3CB {
    return code - 32
  }
  // Cyrillic lowercase (U+0430-U+044F)
  if code >= 0x430 && code <= 0x44F {
    return code - 32
  }
  // Special cases
  match code {
    0xFF => 0x178 // ÿ -> Ÿ
    0x17A => 0x179 // ź -> Ź
    0x17C => 0x17B // ż -> Ż
    0x17E => 0x17D // ž -> Ž
    0x253 => 0x181 // ɓ -> Ɓ
    0x254 => 0x186 // ɔ -> Ɔ
    0x256 => 0x189 // ɖ -> Ɖ
    0x257 => 0x18A // ɗ -> Ɗ
    0x1DD => 0x18E // ǝ -> Ǝ
    0x259 => 0x18F // ə -> Ə
    0x25B => 0x190 // ɛ -> Ɛ
    0x260 => 0x193 // ɠ -> Ɠ
    0x263 => 0x194 // ɣ -> Ɣ
    0x268 => 0x197 // ɨ -> Ɨ
    0x269 => 0x196 // ɩ -> Ɩ
    0x26F => 0x19C // ɯ -> Ɯ
    0x272 => 0x19D // ɲ -> Ɲ
    0x275 => 0x19F // ɵ -> Ɵ
    _ => code
  }
}

///|
fn is_es_whitespace(c : Char) -> Bool {
  @runtime.is_es_whitespace_cp(c.to_int())
}

///|
/// Extract string from a this value (for String.prototype methods called via .call())
fn this_to_string_impl(
  this_val : Value,
  interp~ : Interpreter? = None,
) -> String raise Error {
  match this_val {
    Value::String_(s) => s
    Value::Number(n) => n.to_string()
    Value::Bool(b) => if b { "true" } else { "false" }
    Null =>
      raise @errors.TypeError(message="String.prototype method called on null")
    Undefined =>
      raise @errors.TypeError(
        message="String.prototype method called on undefined",
      )
    Symbol(_) =>
      raise @errors.TypeError(
        message="Cannot convert a Symbol value to a string",
      )
    Object(data) =>
      // Check if it's a boxed String wrapper object
      if data.class_name == "String" {
        match data.bag.internal_slots.get(@runtime.StringData) {
          Some(Value::String_(s)) => s
          _ => @runtime.to_js_string(this_val, interp~)
        }
      } else {
        @runtime.to_js_string(this_val, interp~)
      }
    _ => @runtime.to_js_string(this_val, interp~)
  }
}

///|
/// Extract string from a this value (for String.prototype methods called via .call())
pub fn this_to_string(this_val : Value) -> String raise Error {
  this_to_string_impl(this_val)
}

///|
/// Populate String.prototype with all string methods
pub fn setup_string_prototype(
  string_proto : Value,
  realm_state : @runtime.RealmState,
  annex_b~ : Bool = false,
) -> Unit {
  match string_proto {
    Object(data) => {
      let methods : Array[String] = [
        "charAt", "charCodeAt", "at", "codePointAt", "indexOf", "lastIndexOf", "includes",
        "startsWith", "endsWith", "slice", "substring", "toUpperCase", "toLowerCase",
        "toLocaleLowerCase", "toLocaleUpperCase", "trim", "trimStart", "trimEnd",
        "trimLeft", "trimRight", "padStart", "padEnd", "repeat", "replace", "replaceAll",
        "split", "search", "match", "matchAll", "concat", "normalize", "isWellFormed",
        "toWellFormed", "localeCompare", "toLocaleString", "toString", "valueOf",
      ]
      // Annex B HTML string methods — only when --annex-b is enabled
      if annex_b {
        let annex_b_methods = [
          "anchor", "big", "blink", "bold", "fixed", "fontcolor", "fontsize", "italics",
          "link", "small", "strike", "sub", "sup", "substr",
        ]
        for m in annex_b_methods {
          methods.push(m)
        }
      }
      for method_name in methods {
        let mname = method_name
        // Per spec, trimLeft.name === "trimStart", trimRight.name === "trimEnd"
        let display_name = if mname == "trimLeft" {
          "trimStart"
        } else if mname == "trimRight" {
          "trimEnd"
        } else {
          mname
        }
        // Look up the length from the underlying native method
        let meth_length = match
          get_string_method("", mname, realm_state, annex_b~) {
          Object(fdata) =>
            match fdata.bag.properties.get("length") {
              Some(Value::Number(n)) => n.to_int()
              _ => 0
            }
          _ => 0
        }
        @runtime.install_builtin_method(
          data,
          mname,
          @runtime.make_interp_method_func(
            realm_state=Some(realm_state),
            name=display_name,
            length=meth_length,
            fn(interp, this_val, args) raise {
              let s = if mname == "replaceAll" {
                ""
              } else {
                this_to_string_impl(this_val, interp=Some(interp))
              }
              let meth_val = get_string_method(s, mname, realm_state, annex_b~)
              match meth_val {
                Object(fdata) =>
                  match fdata.kind {
                    Callable(NativeCallable(_, f)) => f(args)
                    Callable(NativeCallableWithContext(_, f)) => f(Call, args)
                    Callable(NonConstructableCallable(_, f)) => f(args)
                    Callable(NonConstructableInterpreterCallable(_, f)) =>
                      f(interp, args)
                    Callable(InterpreterCallable(_, f)) =>
                      f(interp, this_val, args)
                    Callable(InterpreterCallableWithContext(_, f)) =>
                      f(interp, Call, this_val, args)
                    _ => Undefined
                  }
                _ => Undefined
              }
            },
          ),
        )
      }
      // Per spec, trimLeft === trimStart and trimRight === trimEnd (same object)
      data.bag.properties["trimLeft"] = data.bag.properties["trimStart"]
      data.bag.properties["trimRight"] = data.bag.properties["trimEnd"]
      // Add constructor back-reference placeholder
      data.bag.properties["constructor"] = Undefined
    }
    _ => ()
  }
}
