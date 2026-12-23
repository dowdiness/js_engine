///| Lazily allocated auxiliary map accessors for `PropertyBag`.

///|
fn PropertyBag::ensure_aux(self : PropertyBag) -> PropertyBagAux {
  match self.aux {
    Some(aux) => aux
    None => {
      let aux : PropertyBagAux = {
        symbol_properties: None,
        symbol_descriptors: None,
        private_brands: None,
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
) -> PropertyBag {
  let sp = match symbol_properties {
    Some(m) if !m.is_empty() => Some(m)
    _ => None
  }
  let sd = match symbol_descriptors {
    Some(m) if !m.is_empty() => Some(m)
    _ => None
  }
  let aux : PropertyBagAux? = match (sp, sd) {
    (None, None) => None
    _ =>
      Some({
        symbol_properties: sp,
        symbol_descriptors: sd,
        private_brands: None,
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
pub fn PropertyBag::get_private_brand(
  self : PropertyBag,
  brand_id : Int32,
) -> Map[String, Value]? {
  match self.aux {
    Some({ private_brands: Some(brands), .. }) => brands.get(brand_id)
    _ => None
  }
}

///|
pub fn PropertyBag::has_private_brand(
  self : PropertyBag,
  brand_id : Int32,
) -> Bool {
  match self.aux {
    Some({ private_brands: Some(brands), .. }) => brands.contains(brand_id)
    _ => false
  }
}

///|
pub fn PropertyBag::ensure_private_brand(
  self : PropertyBag,
  brand_id : Int32,
) -> Map[String, Value] {
  let aux = self.ensure_aux()
  let brands = match aux.private_brands {
    Some(m) => m
    None => {
      let m : Map[Int32, Map[String, Value]] = Map([])
      aux.private_brands = Some(m)
      m
    }
  }
  match brands.get(brand_id) {
    Some(fields) => fields
    None => {
      let fields : Map[String, Value] = Map([])
      brands[brand_id] = fields
      fields
    }
  }
}

///|
pub fn PropertyBag::has_any_private_brands(self : PropertyBag) -> Bool {
  match self.aux {
    Some({ private_brands: Some(m), .. }) => !m.is_empty()
    _ => false
  }
}

///|
pub fn PropertyBag::private_brand_count(self : PropertyBag) -> Int32 {
  match self.aux {
    Some({ private_brands: Some(m), .. }) => m.length()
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
      (match aux.private_brands {
        Some(m) => m.is_empty()
        None => true
      }) &&
      (match aux.host_slots {
        Some(m) => m.is_empty()
        None => true
      })
  }
}
