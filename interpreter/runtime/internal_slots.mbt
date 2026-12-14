///|
pub fn get_source_text(data : ObjectData) -> Value? {
  data.bag.get_internal_slot(SourceText)
}

///|
pub fn get_keyed_collection_iterator_target(
  data : ObjectData,
  sym_id : Int32,
) -> Value? {
  data.bag.get_symbol(sym_id)
}

///|
pub fn get_keyed_collection_iterator_next_index(
  data : ObjectData,
  sym_id : Int32,
) -> Value? {
  data.bag.get_symbol(sym_id)
}

///|
pub fn get_keyed_collection_iterator_kind(
  data : ObjectData,
  sym_id : Int32,
) -> Value? {
  data.bag.get_symbol(sym_id)
}

///|
pub fn set_keyed_collection_iterator_next_index(
  data : ObjectData,
  sym_id : Int32,
  value : Value,
) -> Unit {
  data.bag.set_symbol(sym_id, value)
}

///|
pub fn detach_keyed_collection_iterator_target(
  data : ObjectData,
  sym_id : Int32,
) -> Unit {
  data.bag.set_symbol(sym_id, Undefined)
}
