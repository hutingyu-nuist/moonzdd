///|
pub(all) struct WeightedSet {
  elements : Array[Int32]
  weight : Int64
}

///|
// Only called on a nonempty family. Each high edge has a member by the
// suppression rule. Score 0 is a placeholder for an absent low edge, never
// a candidate in a comparison. Equal scores retain the low (earlier) path.
fn[T : Compare + Add] weighted_path(
  family : Family,
  weights : Array[T],
  zero : T,
  maximize : Bool,
) -> (T, Array[Int32]) {
  let scores : Array[T] = [zero, zero]
  let branches = [false, false]
  for id in 2..<family.nodes.length() {
    let node = family.nodes[id]
    let low = scores[node.low]
    let high = scores[node.high] + weights[node.variable]
    let choose_high = node.low == 0 ||
      (if maximize { high > low } else { high < low })
    branches.push(choose_high)
    scores.push(if choose_high { high } else { low })
  }
  let elements = []
  let mut id = family.root
  while id > 1 {
    let node = family.nodes[id]
    if branches[id] {
      elements.push(node.variable)
      id = node.high
    } else {
      id = node.low
    }
  }
  (scores[family.root], elements)
}

///|
fn Family::optimize(
  self : Family,
  weights : Array[Int64],
  maximize : Bool,
) -> WeightedSet? raise ZddError {
  if weights.length() != self.universe {
    raise Invalid("one signed weight per item is required")
  }
  if self.root == 0 {
    return None
  }
  // At most 256 distinct items: these bounds prove every partial sum fits.
  if weights.all(w => w >= -36028797018963968L && w <= 36028797018963967L) {
    let (weight, elements) = weighted_path(self, weights, 0L, maximize)
    return Some({ weight, elements, })
  }
  // A suffix may overflow before the prefix cancels it. Test both exact
  // extrema at the root, so even overflow on a losing member is detected.
  let exact = weights.map(w => @bigint.BigInt::from_int64(w))
  let zero = @bigint.BigInt::from_int64(0L)
  let (lo, first) = weighted_path(self, exact, zero, false)
  let (hi, last) = weighted_path(self, exact, zero, true)
  if lo.compare_int64(-9223372036854775808L) < 0 ||
    hi.compare_int64(9223372036854775807L) > 0 {
    raise WeightOverflow
  }
  if maximize {
    Some({ elements: last, weight: hi.to_int64(), })
  } else {
    Some({ elements: first, weight: lo.to_int64(), })
  }
}

///|
/// Both optimizers reject any complete member total outside the Int64 range.
/// Additive signed Int64 costs; tie breaks in traversal order (low first).
pub fn Family::minimum_weight(
  self : Family,
  weights : Array[Int64],
) -> WeightedSet? raise ZddError {
  self.optimize(weights, false)
}

///|
/// Same full-member range check and low-first tie break as minimum_weight.
pub fn Family::maximum_weight(
  self : Family,
  weights : Array[Int64],
) -> WeightedSet? raise ZddError {
  self.optimize(weights, true)
}
