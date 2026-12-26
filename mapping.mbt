///|
/// Keep selected item IDs in every member; IDs are not renumbered.
pub fn Family::project(
  self : Family,
  keep : Array[Int32],
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  check_set(self.universe, keep)
  let selected = Array::make(self.universe, false)
  for item in keep {
    selected[item] = true
  }
  let e = engine(self.universe, limits)
  let root = e.load(self)
  let cache : Map[Int32, Int32] = Map([])
  let unions = Map([])
  fn visit(id : Int32) -> Int32 raise ZddError {
    e.tick()
    if id <= 1 {
      return id
    }
    if cache.get(id) is Some(found) {
      return found
    }
    let node = e.nodes[id]
    let low = visit(node.low)
    let high = visit(node.high)
    let out = if selected[node.variable] {
      e.make(node.variable, low, high)
    } else {
      e.union_nodes(low, high, unions)
    }
    cache[id] = out
    out
  }
  e.finish(visit(root))
}

///|
// Reorder targets only within blocks of proven interchangeable source items.
// This avoids building a succession of large, differently ordered suffixes.
fn Engine::ordered_targets(
  self : Engine,
  permutation : Array[Int32],
) -> Array[Int32] raise ZddError {
  let n = self.universe
  let levels : Array[Array[Int32]] = Array::makei(n, _ => [])
  let earliest_parent = Array::make(self.nodes.length(), n)
  for id in 2..<self.nodes.length() {
    self.tick()
    let node = self.nodes[id]
    levels[node.variable].push(id)
    earliest_parent[node.low] = earliest_parent[node.low].min(node.variable)
    earliest_parent[node.high] = earliest_parent[node.high].min(node.variable)
  }
  // Symmetry is optional. Keep the search linear in the input graph and
  // reserve at least half the remaining steps for the actual permutation.
  let stop = self.steps +
    (self.nodes.length() * 8).min((self.limits.steps - self.steps) / 2)
  fn interchangeable(x : Int32, y : Int32) -> Bool raise ZddError {
    let memo : Map[(Int32, Int32), Bool] = Map([])
    // At every prefix compare the suffixes for (x,y) = 01 and 10.
    // Walk intervening items in lockstep; beyond y canonical IDs suffice.
    fn equal(a : Int32, b : Int32) -> Bool raise ZddError {
      if self.steps >= stop {
        return false
      }
      self.tick()
      let v = self.nodes[a].variable.min(self.nodes[b].variable)
      if v >= y {
        let (_, only_y) = self.split(a, y)
        let (only_x, _) = self.split(b, y)
        return only_y == only_x
      }
      let key = (a, b)
      if memo.contains(key) {
        return true
      }
      let (al, ah) = self.split(a, v)
      let (bl, bh) = self.split(b, v)
      if !equal(al, bl) || !equal(ah, bh) {
        return false
      }
      memo[key] = true
      true
    }
    for id in levels[x] {
      let node = self.nodes[id]
      if !equal(node.low, node.high) {
        return false
      }
    }
    // A path may skip x entirely, even when its suffix is also reached
    // from x. On every such incoming edge x is absent, not a don't-care.
    for v in (x + 1)..<(y + 1) {
      for id in levels[v] {
        if self.steps >= stop {
          return false
        }
        self.tick()
        if earliest_parent[id] < x && !equal(id, 0) {
          return false
        }
      }
    }
    true
  }
  // Transpositions sharing an endpoint generate all permutations of a block.
  let groups : Array[Array[Int32]] = []
  for y in 0..<n {
    if levels[y].is_empty() {
      continue
    }
    let mut found = false
    for i = groups.length() - 1; i >= 0 && self.steps < stop; i = i - 1 {
      let group = groups[i]
      if interchangeable(group[group.length() - 1], y) {
        group.push(y)
        // Try the most recently extended group first next time.
        groups[i] = groups[groups.length() - 1]
        groups[groups.length() - 1] = group
        found = true
        break
      }
    }
    if !found {
      groups.push([y])
    }
  }
  let targets = permutation.copy()
  for group in groups {
    if group.length() > 1 {
      let block = group.map(i => permutation[i])
      block.sort()
      for i, x in group {
        targets[x] = block[i]
      }
    }
  }
  targets
}

///|
/// Apply an arbitrary permutation. Rebuilds variable order rather than relabeling nodes.
pub fn Family::rename(
  self : Family,
  permutation : Array[Int32],
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  if permutation.length() != self.universe {
    raise Invalid("permutation length must equal universe")
  }
  let seen = Array::make(self.universe, false)
  for target in permutation {
    check_item(self.universe, target)
    if seen[target] {
      raise Invalid("permutation must be bijective")
    }
    seen[target] = true
  }
  let e = engine(self.universe, limits)
  let root = e.load(self)
  if permutation.is_sorted() {
    return e.finish(root)
  }
  let targets = e.ordered_targets(permutation)
  if targets.is_sorted() {
    return e.finish(root)
  }
  let cache : Map[(Int32, Int32, Int32), Int32] = Map([])
  // Insert v into the high family and merge with low in a single pass.
  // Bijection ensures v occurs in neither renamed child.
  fn insert(v : Int32, low : Int32, high : Int32) -> Int32 raise ZddError {
    e.tick()
    if high == 0 {
      return low
    }
    let first = e.nodes[low].variable.min(e.nodes[high].variable)
    if first > v {
      return e.make(v, low, high)
    }
    let key = (v, low, high)
    if cache.get(key) is Some(found) {
      return found
    }
    let (ll, lh) = e.split(low, first)
    let (hl, hh) = e.split(high, first)
    let left = insert(v, ll, hl)
    let right = insert(v, lh, hh)
    let out = e.make(first, left, right)
    cache[key] = out
    out
  }
  // The imported nodes are in child-first order. Never revisit new nodes.
  let moved = [0, 1]
  let size = e.nodes.length()
  for id in 2..<size {
    let node = e.nodes[id]
    moved.push(
      insert(targets[node.variable], moved[node.low], moved[node.high]),
    )
  }
  e.finish(moved[root])
}
