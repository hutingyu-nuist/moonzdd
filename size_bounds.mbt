///|
pub(all) struct SizeBounds {
  minimum : Int32
  maximum : Int32
}

///|
// Nodes are appended child-first. Extend this operation's table only as far
// as needed, including any intermediate survivors of a previous exclusion.
// The empty family has no bounds: callers never query 0 or read a zero low.
fn bounds_at(
  nodes : Array[Node],
  sizes : Array[SizeBounds],
  id : Int32,
) -> SizeBounds {
  if sizes.is_empty() {
    let zero = { minimum: 0, maximum: 0, }
    sizes.push(zero)
    sizes.push(zero)
  }
  while sizes.length() <= id {
    let node = nodes[sizes.length()]
    let high = sizes[node.high]
    let minimum = high.minimum + 1
    let maximum = high.maximum + 1
    if node.low == 0 {
      sizes.push({ minimum, maximum, })
    } else {
      let low = sizes[node.low]
      sizes.push({
        minimum: minimum.min(low.minimum),
        maximum: maximum.max(low.maximum),
      })
    }
  }
  sizes[id]
}

///|
/// Cardinality extrema in O(nodes), with no member count or enumeration required.
/// None denotes the empty family; {empty} has bounds [0,0].
pub fn Family::size_bounds(self : Family) -> SizeBounds? {
  if self.root == 0 {
    None
  } else {
    Some(bounds_at(self.nodes, [], self.root))
  }
}

///|
// Sufficient proof only: check the second branch before building potentially
// exponential survivors for the first. Pick one witness branch per candidate
// suffix, without forming unions or constructing any nodes. A negative result
// is inconclusive and must fall back to both ordinary exclusions.
fn Engine::covers_all(
  self : Engine,
  left : Int32,
  right : Int32,
  subsets : Bool,
  sizes : Array[SizeBounds],
  proof : Map[(Int32, Int32), Bool],
) -> Bool raise ZddError {
  self.tick()
  if left == 0 || left == right {
    return true
  }
  if right == 0 {
    return false
  }
  let a = bounds_at(self.nodes, sizes, left)
  let b = bounds_at(self.nodes, sizes, right)
  let v = self.nodes[left].variable.min(self.nodes[right].variable)
  if subsets {
    if left == 1 || b.maximum == self.universe - v {
      return true
    }
    if a.maximum > b.maximum {
      return false
    }
  } else {
    if b.minimum == 0 {
      return true
    }
    if a.minimum < b.minimum {
      return false
    }
  }
  let key = (left, right)
  if proof.get(key) is Some(found) {
    return found
  }
  let (ll, lh) = self.split(left, v)
  let (rl, rh) = self.split(right, v)
  // One candidate branch requires its matching blocker bit. For the other
  // branch, either blocker bit suffices if it covers the whole suffix.
  let (fixed, either, matching, other) = if subsets {
    (lh, ll, rh, rl)
  } else {
    (ll, lh, rl, rh)
  }
  let result = self.covers_all(fixed, matching, subsets, sizes, proof) &&
    (
      fixed == either ||
      self.covers_all(either, other, subsets, sizes, proof) ||
      (
        matching != other &&
        self.covers_all(either, matching, subsets, sizes, proof)
      )
    )
  proof[key] = result
  result
}
