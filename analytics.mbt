///|
fn checked_count_multiply(a : UInt64, b : UInt64) -> UInt64 raise ZddError {
  if a != 0UL && b > 18446744073709551615UL / a {
    raise CountOverflow
  }
  a * b
}

///|
/// Number of family members containing each item, without enumeration.
/// Forward path multiplicities account for shared suffix nodes exactly once per prefix.
pub fn Family::occurrences(self : Family) -> Array[UInt64] raise ZddError {
  let suffix = self.counts()
  let prefixes : Array[UInt64] = Array::make(self.nodes.length(), 0)
  prefixes[self.root] = 1UL
  let output : Array[UInt64] = Array::make(self.universe, 0)
  for id = self.nodes.length() - 1; id >= 2; id = id - 1 {
    let node = self.nodes[id]
    let ways = prefixes[id]
    let present = checked_count_multiply(ways, suffix[node.high])
    output[node.variable] = checked_count_add(output[node.variable], present)
    // No members terminate at 0, so no prefix count for it is needed.
    if node.low != 0 {
      prefixes[node.low] = checked_count_add(prefixes[node.low], ways)
    }
    prefixes[node.high] = checked_count_add(prefixes[node.high], ways)
  }
  output
}

///|
/// Retain every required item and exclude every forbidden item.
/// Required/forbidden lists must be sorted, unique and non-overlapping.
pub fn Family::restrict(
  self : Family,
  required : Array[Int32],
  forbidden : Array[Int32],
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  check_set(self.universe, required)
  check_set(self.universe, forbidden)
  let must = Array::make(self.universe, false)
  let banned = Array::make(self.universe, false)
  for item in required {
    must[item] = true
  }
  for item in forbidden {
    if must[item] {
      raise Invalid("contradictory item restrictions")
    }
    banned[item] = true
  }
  let prefix = Array::make(self.universe + 1, 0)
  for i in 0..<self.universe {
    prefix[i + 1] = prefix[i] + (if must[i] { 1 } else { 0 })
  }
  let e = engine(self.universe, limits)
  let memo : Map[Int32, Int32] = Map([])
  fn visit(id : Int32, start : Int32) -> Int32 raise ZddError {
    e.tick()
    if id == 0 {
      return 0
    }
    let node = self.nodes[id]
    let v = node.variable
    // Check the incoming gap *before* sharing a suffix. Skipped items are
    // absent, including all trailing items on the way to the unit terminal.
    if prefix[start] != prefix[v] {
      return 0
    }
    if id == 1 {
      return 1
    }
    if memo.get(id) is Some(found) {
      return found
    }
    let low = if must[v] { 0 } else { visit(node.low, v + 1) }
    let result = if banned[v] {
      low
    } else {
      e.make(v, low, visit(node.high, v + 1))
    }
    memo[id] = result
    result
  }
  e.finish(visit(self.root, 0))
}
