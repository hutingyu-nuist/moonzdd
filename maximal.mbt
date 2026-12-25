///|
fn Engine::nonsubsets(
  self : Engine,
  left : Int32,
  right : Int32,
  cache : Map[(Int32, Int32), Int32],
  sizes : Array[SizeBounds],
  proof : Map[(Int32, Int32), Bool],
) -> Int32 raise ZddError {
  self.tick()
  if left == 0 || right == 0 {
    return left
  }
  if left == 1 || left == right {
    return 0
  }
  let a = bounds_at(self.nodes, sizes, left)
  let b = bounds_at(self.nodes, sizes, right)
  let variable = self.nodes[left].variable.min(self.nodes[right].variable)
  // The full remaining universe dominates every possible candidate.
  if b.maximum == self.universe - variable {
    return 0
  }
  if a.minimum > b.maximum {
    return left
  }
  let key = (left, right)
  if cache.get(key) is Some(found) {
    return found
  }
  let (ll, lh) = self.split(left, variable)
  let (rl, rh) = self.split(right, variable)
  let high = self.nonsubsets(lh, rh, cache, sizes, proof)
  // A member omitting v can be covered by either branch. Keep only
  // survivors between the two exclusions, not the union of all suffixes.
  let low = if ll == 0 || ll == rl || ll == rh || (ll == lh && high == 0) {
    0
  } else if rh == 0 || rl == rh {
    self.nonsubsets(ll, rl, cache, sizes, proof)
  } else if rl == 0 {
    self.nonsubsets(ll, rh, cache, sizes, proof)
  } else if bounds_at(self.nodes, sizes, rl).maximum ==
    self.universe - variable - 1 ||
    self.covers_all(ll, rh, true, sizes, proof) {
    0
  } else {
    let kept = self.nonsubsets(ll, rl, cache, sizes, proof)
    if kept == 0 {
      0
    } else {
      self.nonsubsets(kept, rh, cache, sizes, proof)
    }
  }
  let out = self.make(variable, low, high)
  cache[key] = out
  out
}

///|
pub fn Family::without_subsets_of(
  self : Family,
  other : Family,
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  let e = engine(self.universe, limits)
  let left = e.load(self)
  let right = e.load(other)
  e.finish(e.nonsubsets(left, right, Map([]), [], Map([])))
}

///|
pub fn Family::maximal(
  self : Family,
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  let e = engine(self.universe, limits)
  let root = e.load(self)
  let cache : Map[Int32, Int32] = Map([])
  let exclusions = Map([])
  let sizes = []
  let proof = Map([])
  fn visit(id : Int32) -> Int32 raise ZddError {
    e.tick()
    if id <= 1 {
      return id
    }
    if cache.get(id) is Some(found) {
      return found
    }
    let node = e.nodes[id]
    let high = visit(node.high)
    let low = visit(node.low)
    let reduced = e.nonsubsets(low, high, exclusions, sizes, proof)
    let out = e.make(node.variable, reduced, high)
    cache[id] = out
    out
  }
  e.finish(visit(root))
}
