///| Lazily allocated auxiliary map accessors for `PropertyBag`.

///|
fn PropertyBag::ensure_aux(self : PropertyBag) -> PropertyBagAux {
  match self.aux {
    Some(aux) => aux
    None => {
      let aux : PropertyBagAux = {
        symbol_properties: None,
        symbol_descriptors: None,
        internal_slots: None,
        host_slots: None,
      }
      self.aux = Some(aux)
      aux
    }
  }
}

///|
/// Construct a `PropertyBag`, keeping auxiliary storage unallocated unless
/// non-empty auxiliary maps are supplied.
pub fn make_property_bag(
  properties~ : Map[String, Value] = Map([]),
  descriptors~ : Map[String, PropDescriptor] = Map([]),
  symbol_properties? : Map[Int32, Value],
  symbol_descriptors? : Map[Int32, PropDescriptor],
  internal_slots? : Map[InternalSlotKey, Value],
) -> PropertyBag {
  let sp = match symbol_properties {
    Some(m) if !m.is_empty() => Some(m)
    _ => None
  }
  let sd = match symbol_descriptors {
    Some(m) if !m.is_empty() => Some(m)
    _ => None
  }
  let is_ = match internal_slots {
    Some(m) if !m.is_empty() => Some(m)
    _ => None
  }
  let aux : PropertyBagAux? = match (sp, sd, is_) {
    (None, None, None) => None
    _ =>
      Some({
        symbol_properties: sp,
        symbol_descriptors: sd,
        internal_slots: is_,
        host_slots: None,
      })
  }
  { properties, descriptors, aux, }
}

///|
pub fn PropertyBag::get_symbol(self : PropertyBag, id : Int32) -> Value? {
  match self.aux {
    Some({ symbol_properties: Some(m), .. }) => m.get(id)
    _ => None
  }
}

///|
pub fn PropertyBag::has_symbol(self : PropertyBag, id : Int32) -> Bool {
  match self.aux {
    Some({ symbol_properties: Some(m), .. }) => m.contains(id)
    _ => false
  }
}

///|
pub fn PropertyBag::set_symbol(
  self : PropertyBag,
  id : Int32,
  value : Value,
) -> Unit {
  self.symbol_properties_mut()[id] = value
}

///|
pub fn PropertyBag::delete_symbol(self : PropertyBag, id : Int32) -> Unit {
  if self.aux is Some({ symbol_properties: Some(m), .. }) {
    m.remove(id)
  }
}

///|
pub fn PropertyBag::symbol_properties_opt(
  self : PropertyBag,
) -> Map[Int32, Value]? {
  match self.aux {
    Some({ symbol_properties, .. }) => symbol_properties
    None => None
  }
}

///|
pub fn PropertyBag::symbol_properties_mut(
  self : PropertyBag,
) -> Map[Int32, Value] {
  let aux = self.ensure_aux()
  match aux.symbol_properties {
    Some(m) => m
    None => {
      let m : Map[Int32, Value] = Map([])
      aux.symbol_properties = Some(m)
      m
    }
  }
}

///|
pub fn PropertyBag::has_any_symbols(self : PropertyBag) -> Bool {
  match self.aux {
    Some({ symbol_properties: Some(m), .. }) => !m.is_empty()
    _ => false
  }
}

///|
pub fn PropertyBag::symbol_count(self : PropertyBag) -> Int32 {
  match self.aux {
    Some({ symbol_properties: Some(m), .. }) => m.length()
    _ => 0
  }
}

///|
pub fn PropertyBag::get_symbol_descriptor(
  self : PropertyBag,
  id : Int32,
) -> PropDescriptor? {
  match self.aux {
    Some({ symbol_descriptors: Some(m), .. }) => m.get(id)
    _ => None
  }
}

///|
pub fn PropertyBag::has_symbol_descriptor(
  self : PropertyBag,
  id : Int32,
) -> Bool {
  match self.aux {
    Some({ symbol_descriptors: Some(m), .. }) => m.contains(id)
    _ => false
  }
}

///|
pub fn PropertyBag::set_symbol_descriptor(
  self : PropertyBag,
  id : Int32,
  desc : PropDescriptor,
) -> Unit {
  self.symbol_descriptors_mut()[id] = desc
}

///|
pub fn PropertyBag::delete_symbol_descriptor(
  self : PropertyBag,
  id : Int32,
) -> Unit {
  if self.aux is Some({ symbol_descriptors: Some(m), .. }) {
    m.remove(id)
  }
}

///|
pub fn PropertyBag::symbol_descriptors_opt(
  self : PropertyBag,
) -> Map[Int32, PropDescriptor]? {
  match self.aux {
    Some({ symbol_descriptors, .. }) => symbol_descriptors
    None => None
  }
}

///|
pub fn PropertyBag::symbol_descriptors_mut(
  self : PropertyBag,
) -> Map[Int32, PropDescriptor] {
  let aux = self.ensure_aux()
  match aux.symbol_descriptors {
    Some(m) => m
    None => {
      let m : Map[Int32, PropDescriptor] = Map([])
      aux.symbol_descriptors = Some(m)
      m
    }
  }
}

///|
pub fn PropertyBag::has_any_symbol_descriptors(self : PropertyBag) -> Bool {
  match self.aux {
    Some({ symbol_descriptors: Some(m), .. }) => !m.is_empty()
    _ => false
  }
}

///|
pub fn PropertyBag::symbol_descriptor_count(self : PropertyBag) -> Int32 {
  match self.aux {
    Some({ symbol_descriptors: Some(m), .. }) => m.length()
    _ => 0
  }
}

///|
pub fn PropertyBag::get_internal_slot(
  self : PropertyBag,
  key : InternalSlotKey,
) -> Value? {
  match self.aux {
    Some({ internal_slots: Some(m), .. }) => m.get(key)
    _ => None
  }
}

///|
pub fn PropertyBag::has_internal_slot(
  self : PropertyBag,
  key : InternalSlotKey,
) -> Bool {
  match self.aux {
    Some({ internal_slots: Some(m), .. }) => m.contains(key)
    _ => false
  }
}

///|
pub fn PropertyBag::set_internal_slot(
  self : PropertyBag,
  key : InternalSlotKey,
  value : Value,
) -> Unit {
  let aux = self.ensure_aux()
  let m = match aux.internal_slots {
    Some(m) => m
    None => {
      let m : Map[InternalSlotKey, Value] = Map([])
      aux.internal_slots = Some(m)
      m
    }
  }
  m[key] = value
}

///|
pub fn PropertyBag::delete_internal_slot(
  self : PropertyBag,
  key : InternalSlotKey,
) -> Unit {
  if self.aux is Some({ internal_slots: Some(m), .. }) {
    m.remove(key)
  }
}

///|
pub fn PropertyBag::has_any_internal_slots(self : PropertyBag) -> Bool {
  match self.aux {
    Some({ internal_slots: Some(m), .. }) => !m.is_empty()
    _ => false
  }
}

///|
pub fn PropertyBag::internal_slot_count(self : PropertyBag) -> Int32 {
  match self.aux {
    Some({ internal_slots: Some(m), .. }) => m.length()
    _ => 0
  }
}

///|
pub fn PropertyBag::has_any_host_slots(self : PropertyBag) -> Bool {
  match self.aux {
    Some({ host_slots: Some(m), .. }) => !m.is_empty()
    _ => false
  }
}

///|
pub fn PropertyBag::host_slot_count(self : PropertyBag) -> Int32 {
  match self.aux {
    Some({ host_slots: Some(m), .. }) => m.length()
    _ => 0
  }
}

///|
pub fn PropertyBag::has_no_aux_entries(self : PropertyBag) -> Bool {
  match self.aux {
    None => true
    Some(aux) =>
      (match aux.symbol_properties {
        Some(m) => m.is_empty()
        None => true
      }) &&
      (match aux.symbol_descriptors {
        Some(m) => m.is_empty()
        None => true
      }) &&
      (match aux.internal_slots {
        Some(m) => m.is_empty()
        None => true
      }) &&
      (match aux.host_slots {
        Some(m) => m.is_empty()
        None => true
      })
  }
}
