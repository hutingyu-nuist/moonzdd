///|
/// Inclusion-minimal hitting sets of this family, interpreted as hyperedges.
/// Empty edge family -> {empty}; a family containing the empty edge -> empty.
/// Runs directly on compressed nodes and never enumerates the edge family.
pub fn Family::transversals(
  self : Family,
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  let e = engine(self.universe, limits)
  // Even a graph too large to import is infeasible if its all-low path ends at 1.
  let mut cursor = self.root
  while cursor > 1 {
    e.tick()
    cursor = self.nodes[cursor].low
  }
  if cursor == 1 {
    return e.finish(0)
  }
  let root = e.load(self)
  let cache : Map[Int32, Int32] = Map([(0, 1), (1, 0)])
  let misses : Map[(Int32, Int32), Int32] = Map([])
  let merged : Map[(Int32, Int32), Int32] = Map([])
  let empty_edges : Map[Int32, Bool] = Map([(0, false), (1, true)])
  fn has_empty(id : Int32) -> Bool raise ZddError {
    e.tick()
    if empty_edges.get(id) is Some(found) {
      return found
    }
    let result = has_empty(e.nodes[id].low)
    empty_edges[id] = result
    result
  }
  // Combine residual requirements, not ordinary set families. An empty
  // residual subsumes every other edge, and identical branches make the
  // high branch redundant. Both reductions preserve all hitting sets.
  fn merge(left : Int32, right : Int32) -> Int32 raise ZddError {
    e.tick()
    if left == 1 || right == 1 {
      return 1
    }
    if left == 0 || left == right {
      return right
    }
    if right == 0 {
      return left
    }
    let key = if left < right { (left, right) } else { (right, left) }
    if merged.get(key) is Some(found) {
      return found
    }
    let v = e.nodes[left].variable.min(e.nodes[right].variable)
    let (ll, lh) = e.split(left, v)
    let (rl, rh) = e.split(right, v)
    let low = merge(ll, rl)
    let out = if low == 1 {
      1
    } else {
      let high = merge(lh, rh)
      if low == high {
        low
      } else {
        e.make(v, low, high)
      }
    }
    merged[key] = out
    out
  }
  // Keep candidates disjoint from at least one edge. An omitted variable
  // allows either type of edge; a selected one rules out every high edge.
  fn missing(candidates : Int32, edges : Int32) -> Int32 raise ZddError {
    e.tick()
    if candidates == 0 || edges == 0 {
      return 0
    }
    if candidates == 1 || edges == 1 {
      return candidates
    }
    let key = (candidates, edges)
    if misses.get(key) is Some(found) {
      return found
    }
    let v = e.nodes[candidates].variable.min(e.nodes[edges].variable)
    let (cl, ch) = e.split(candidates, v)
    let (el, eh) = e.split(edges, v)
    let low = if cl == 0 { 0 } else { missing(cl, merge(el, eh)) }
    let out = if ch == 0 { low } else { e.make(v, low, missing(ch, el)) }
    misses[key] = out
    out
  }
  fn visit(id : Int32) -> Int32 raise ZddError {
    e.tick()
    if cache.get(id) is Some(found) {
      return found
    }
    let node = e.nodes[id]
    let base = visit(node.low)
    let out = if has_empty(node.high) {
      // A singleton requirement forces this item.
      e.make(node.variable, 0, base)
    } else {
      // Adding v is minimal precisely when removing v misses a high edge.
      let essential = missing(base, node.high)
      if essential == 0 {
        // Every minimal solution of low already satisfies all requirements.
        base
      } else {
        let low = visit(merge(node.low, node.high))
        e.make(node.variable, low, essential)
      }
    }
    cache[id] = out
    out
  }
  e.finish(visit(root))
}
