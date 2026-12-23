///| Embedder-owned host slots (#518). Separate from engine `internal_slots`.

///|
let host_slot_id_counter : Ref[Int32] = { val: 0, }

///|
/// Embedder-owned slot identity. Construct only via `HostSlotKey::reserve`.
#derive(Eq, Hash, Debug)
pub(all) struct HostSlotKey {
  priv id : Int32
}

///|
pub extend HostSlotKey with Eq::{equal, not_equal}

///|
pub extend HostSlotKey with Hash::{hash, hash_combine}

///|
pub extend HostSlotKey with @debug.Debug::{to_repr}

///|
/// Allocate a unique key within this loaded runtime package instance.
/// Aborts if the allocator is exhausted — never wraps.
pub fn HostSlotKey::reserve() -> HostSlotKey {
  let id = host_slot_id_counter.val
  // Last valid id is 0x7FFFFFFE; refuse to wrap into negatives / reuse.
  guard id < 0x7FFFFFFF else { abort("HostSlotKey::reserve: exhausted") }
  host_slot_id_counter.val = id + 1
  { id, }
}

///|
pub fn PropertyBag::get_host_slot(
  self : PropertyBag,
  key : HostSlotKey,
) -> Value? {
  match self.aux {
    Some({ host_slots: Some(m), .. }) => m.get(key.id)
    _ => None
  }
}

///|
pub fn PropertyBag::set_host_slot(
  self : PropertyBag,
  key : HostSlotKey,
  value : Value,
) -> Unit {
  let aux = self.ensure_aux()
  let m = match aux.host_slots {
    Some(m) => m
    None => {
      let m : Map[Int32, Value] = Map([])
      aux.host_slots = Some(m)
      m
    }
  }
  m[key.id] = value
}

///|
pub fn PropertyBag::delete_host_slot(
  self : PropertyBag,
  key : HostSlotKey,
) -> Unit {
  if self.aux is Some({ host_slots: Some(m), .. }) {
    m.remove(key.id)
  }
}

///|
pub fn PropertyBag::has_host_slot(
  self : PropertyBag,
  key : HostSlotKey,
) -> Bool {
  match self.aux {
    Some({ host_slots: Some(m), .. }) => m.contains(key.id)
    _ => false
  }
}

///|
pub fn get_host_slot(data : ObjectData, key : HostSlotKey) -> Value? {
  data.bag.get_host_slot(key)
}

///|
pub fn set_host_slot(
  data : ObjectData,
  key : HostSlotKey,
  value : Value,
) -> Unit {
  data.bag.set_host_slot(key, value)
}

///|
pub fn delete_host_slot(data : ObjectData, key : HostSlotKey) -> Unit {
  data.bag.delete_host_slot(key)
}

///|
pub fn has_host_slot(data : ObjectData, key : HostSlotKey) -> Bool {
  data.bag.has_host_slot(key)
}
