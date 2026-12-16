///|
test "PropDescriptor ADT enforces Data vs Accessor variants and shared flags" {
  let data_rw = PropDescriptor::Data(
    writable=true,
    enumerable=true,
    configurable=false,
  )
  assert_true(data_rw is Data(writable=true, ..))
  assert_true(data_rw.is_enumerable())
  assert_false(data_rw.is_configurable())

  let data_ro = PropDescriptor::Data(
    writable=false,
    enumerable=false,
    configurable=true,
  )
  assert_true(data_ro is Data(writable=false, ..))
  assert_false(data_ro.is_enumerable())
  assert_true(data_ro.is_configurable())

  let getter_fn = make_method_func(name="get x", fn(_this, _args) { Undefined })
  let accessor = PropDescriptor::Accessor(
    getter=Some(getter_fn),
    setter=None,
    enumerable=false,
    configurable=true,
  )
  assert_true(accessor is Accessor(getter=Some(_), setter=None, ..))
  assert_false(accessor.is_enumerable())
  assert_true(accessor.is_configurable())
}

///|
test "merge_partial_into transitions cleanly between Data and Accessor" {
  let getter_fn = make_method_func(name="get p", fn(_this, _args) { Undefined })
  let setter_fn = make_method_func(name="set p", fn(_this, _args) { Undefined })

  // Start with a configurable writable data property
  let data_desc = PropDescriptor::Data(
    writable=true,
    enumerable=true,
    configurable=true,
  )

  // Data -> Accessor: preserves enumerable/configurable, switches to Accessor
  let to_accessor = merge_partial_into(
    data_desc,
    Accessor(
      getter=Some(Some(getter_fn)),
      setter=None,
      enumerable=None,
      configurable=None,
    ),
  )
  guard to_accessor
    is Accessor(getter=Some(_), setter=None, enumerable=true, configurable=true) else {
    fail("expected Accessor with preserved enumerable/configurable")
  }

  // Generic partial on Accessor preserves Accessor variant and getter
  let updated_accessor = merge_partial_into(
    to_accessor,
    Generic(enumerable=Some(false), configurable=None),
  )
  guard updated_accessor
    is Accessor(
      getter=Some(_),
      setter=None,
      enumerable=false,
      configurable=true,
    ) else {
    fail("expected Accessor after generic enumerable update")
  }

  // Accessor -> Data with value only: switches to Data with writable=false
  let back_to_data = merge_partial_into(
    updated_accessor,
    PartialDescriptor::value_only(Number(42.0)),
  )
  guard back_to_data
    is Data(writable=false, enumerable=false, configurable=true) else {
    fail("expected Data with writable=false after Accessor -> Data transition")
  }

  // complete_partial_for_new defaults
  let new_acc = complete_partial_for_new(
    Accessor(
      getter=None,
      setter=Some(Some(setter_fn)),
      enumerable=None,
      configurable=None,
    ),
  )
  guard new_acc
    is Accessor(
      getter=None,
      setter=Some(_),
      enumerable=false,
      configurable=false,
    ) else {
    fail("expected Accessor with false defaults")
  }

  let new_data = complete_partial_for_new(PartialDescriptor::empty())
  guard new_data is Data(writable=false, enumerable=false, configurable=false) else {
    fail("expected Data with all-false defaults")
  }
}
