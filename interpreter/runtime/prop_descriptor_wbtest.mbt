///|
fn partial_accessor(
  getter~ : AccessorUpdate = Absent,
  setter~ : AccessorUpdate = Absent,
  enumerable? : Bool,
  configurable? : Bool,
) -> PartialDescriptor {
  Accessor(getter~, setter~, enumerable~, configurable~)
}

///|
test "descriptor merge and completion transitions" {
  let getter_fn = make_method_func(name="get p", fn(_this, _args) { Undefined })
  let setter_fn = make_method_func(name="set p", fn(_this, _args) { Undefined })

  // Data -> Accessor preserves enumerable/configurable
  let to_accessor = merge_partial_into(
    Data(writable=true, enumerable=true, configurable=true),
    partial_accessor(getter=Func(getter_fn), setter=Func(setter_fn)),
  )
  assert_true(
    to_accessor
    is Accessor(
      getter=Some(_),
      setter=Some(_),
      enumerable=true,
      configurable=true,
    ),
  )

  // Clear removes getter while Absent preserves setter; Generic preserves variant
  let cleared = merge_partial_into(
    to_accessor,
    partial_accessor(getter=Clear, enumerable=false),
  )
  assert_true(
    cleared
    is Accessor(
      getter=None,
      setter=Some(_),
      enumerable=false,
      configurable=true,
    ),
  )

  // Accessor -> Data with value only defaults writable=false
  let back_to_data = merge_partial_into(
    cleared,
    PartialDescriptor::data(value=Number(42.0)),
  )
  assert_true(
    back_to_data is Data(writable=false, enumerable=false, configurable=true),
  )

  // New-property completion defaults omitted booleans to false
  assert_true(
    complete_partial_for_new(partial_accessor(setter=Func(setter_fn)))
    is Accessor(
      getter=None,
      setter=Some(_),
      enumerable=false,
      configurable=false,
    ),
  )
  assert_true(
    complete_partial_for_new(PartialDescriptor::generic())
    is Data(writable=false, enumerable=false, configurable=false),
  )
}

///|
test "non-configurable descriptor compatibility" {
  let getter_fn = make_method_func(name="get x", fn(_this, _args) { Undefined })
  let other_fn = make_method_func(name="get y", fn(_this, _args) { Undefined })

  // Non-writable data: writable false->true rejected; SameValue governs NaN and ±0
  let ro_data = PropDescriptor::Data(
    writable=false,
    enumerable=true,
    configurable=false,
  )
  assert_false(
    is_compatible_with_non_configurable(
      ro_data,
      PartialDescriptor::data(writable=true),
      Number(1.0),
    ),
  )
  assert_true(
    is_compatible_with_non_configurable(
      ro_data,
      PartialDescriptor::data(value=Number(0.0 / 0.0)),
      Number(0.0 / 0.0),
    ),
  )
  assert_false(
    is_compatible_with_non_configurable(
      ro_data,
      PartialDescriptor::data(value=Number(-0.0)),
      Number(0.0),
    ),
  )
  assert_false(
    is_compatible_with_non_configurable(
      ro_data,
      partial_accessor(getter=Func(getter_fn)),
      Number(1.0),
    ),
  )

  // Non-configurable accessor: Absent/same-Func allowed; Clear/different-Func/Data rejected
  let acc = PropDescriptor::Accessor(
    getter=Some(getter_fn),
    setter=None,
    enumerable=true,
    configurable=false,
  )
  assert_true(
    is_compatible_with_non_configurable(
      acc,
      partial_accessor(getter=Func(getter_fn), setter=Clear),
      Undefined,
    ),
  )
  assert_false(
    is_compatible_with_non_configurable(
      acc,
      partial_accessor(getter=Clear),
      Undefined,
    ),
  )
  assert_false(
    is_compatible_with_non_configurable(
      acc,
      partial_accessor(getter=Func(other_fn)),
      Undefined,
    ),
  )
  assert_false(
    is_compatible_with_non_configurable(
      acc,
      PartialDescriptor::data(value=Number(1.0)),
      Undefined,
    ),
  )
}
