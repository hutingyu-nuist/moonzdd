///|
fn Engine::split(self : Engine, id : Int32, variable : Int32) -> (Int32, Int32) {
  let node = self.nodes[id]
  if id > 1 && node.variable == variable {
    (node.low, node.high)
  } else {
    // A skipped item is absent, rather than a Boolean don't-care.
    (id, 0)
  }
}

///|
fn Engine::union_nodes(
  self : Engine,
  left : Int32,
  right : Int32,
  cache : Map[(Int32, Int32), Int32],
) -> Int32 raise ZddError {
  self.tick()
  if left == 0 {
    return right
  }
  if right == 0 || left == right {
    return left
  }
  let key = if left < right { (left, right) } else { (right, left) }
  if cache.get(key) is Some(found) {
    return found
  }
  let variable = self.nodes[left].variable.min(self.nodes[right].variable)
  let (ll, lh) = self.split(left, variable)
  let (rl, rh) = self.split(right, variable)
  let low = self.union_nodes(ll, rl, cache)
  let high = self.union_nodes(lh, rh, cache)
  let out = self.make(variable, low, high)
  cache[key] = out
  out
}

///|
pub fn Family::union(
  self : Family,
  other : Family,
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  let e = engine(self.universe, limits)
  let left = e.load(self)
  let right = e.load(other)
  e.finish(e.union_nodes(left, right, Map([])))
}

///|
/// Duplicate members collapse; each input member must already be sorted and unique.
pub fn Family::from_sets(
  universe : Int32,
  members : Array[Array[Int32]],
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  let e = engine(universe, limits)
  // Validate before allocating scratch space. Sort references, never caller data.
  for subset in members {
    e.tick()
    check_set(universe, subset)
    for _ in subset {
      e.tick()
    }
  }
  let rows = members.copy()
  // Array comparison is length-first; only lexical order groups prefixes.
  rows.sort_by((a, b) => a.lexical_compare(b))
  // Each range shares a prefix of `depth` items. A terminal prefix contributes
  // the empty suffix once. Build sibling groups backwards to attach low edges
  // directly, avoiding the dead intermediate nodes of incremental unions.
  fn build(start : Int32, end : Int32, depth : Int32) -> Int32 raise ZddError {
    let mut first = start
    while first < end && rows[first].length() == depth {
      first += 1
    }
    let mut low = if first > start { 1 } else { 0 }
    let mut stop = end
    while stop > first {
      let variable = rows[stop - 1][depth]
      let mut begin = stop - 1
      while begin > first && rows[begin - 1][depth] == variable {
        begin -= 1
      }
      let high = build(begin, stop, depth + 1)
      low = e.make(variable, low, high)
      stop = begin
    }
    low
  }
  e.finish(build(0, rows.length(), 0))
}
