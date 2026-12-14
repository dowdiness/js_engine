///| Whitebox tests for lazy auxiliary-map allocation on PropertyBag.

///|
test "PropertyBag starts with aux unallocated and reads do not allocate" {
  let bag = PropertyBag()
  assert_true(bag.aux is None)
  assert_true(bag.has_no_aux_entries())
  assert_true(bag.get_symbol(1) is None)
  assert_false(bag.has_symbol(1))
  assert_true(bag.get_symbol_descriptor(1) is None)
  assert_true(bag.get_internal_slot(StringData) is None)
  assert_false(bag.has_any_symbols())
  assert_false(bag.has_any_internal_slots())
  assert_false(bag.has_any_host_slots())
  bag.delete_symbol(1)
  bag.delete_symbol_descriptor(1)
  bag.delete_internal_slot(StringData)
  assert_true(bag.aux is None)
}

///|
test "make_property_bag drops empty auxiliary maps" {
  let bag = make_property_bag(
    properties={ "a": Value::Number(1.0) },
    symbol_properties=Map([]),
    symbol_descriptors=Map([]),
    internal_slots=Map([]),
  )
  assert_true(bag.aux is None)
  assert_true(bag.has_no_aux_entries())
}

///|
test "PropertyBag allocates only the specific auxiliary map written" {
  let bag = PropertyBag()
  bag.set_symbol(7, Value::Number(42.0))
  guard bag.aux is Some(aux) else { fail("expected aux after set_symbol") }
  assert_true(aux.symbol_properties is Some(_))
  assert_true(aux.symbol_descriptors is None)
  assert_true(aux.internal_slots is None)
  assert_true(aux.host_slots is None)
  assert_false(bag.has_no_aux_entries())
  assert_eq(bag.symbol_count(), 1)
  bag.delete_symbol(7)
  assert_true(bag.has_no_aux_entries())
  assert_eq(bag.symbol_count(), 0)
}
