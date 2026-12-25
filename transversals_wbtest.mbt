///|
test "hypergraph transversals return complete minimal coverage bundles" {
  let edges = Family::from_sets(4, [[0, 1], [1, 2], [2, 3]])
  let expected = Family::from_sets(4, [[0, 2], [1, 2], [1, 3]])
  let hits = edges.transversals()
  assert_true(hits.equivalent(expected))
  assert_true(hits.transversals().equivalent(edges.minimal()))
  assert_true(Family::empty(4).transversals().equivalent(Family::unit(4)))
  assert_true(edges.union(Family::unit(4)).transversals().is_empty())
  assert_true(
    Family::items(100).transversals().contains(Array::makei(100, i => i)),
  )
}

///|
test "an empty requirement or mandatory items settle separated choices" {
  let pairs = Array::makei(16, i => [i, i + 16])
  let first = Array::makei(16, i => i)
  let last = Array::makei(16, i => i + 16)
  let impossible = Family::from_sets(32, pairs + [[]])
  assert_true(impossible.transversals().is_empty())
  for forced in [first, last] {
    let edges = Family::from_sets(32, pairs + forced.map(i => [i]))
    let hits = edges.transversals()
    assert_eq(hits.count(), 1UL)
    assert_true(hits.contains(forced))
    assert_true(hits.transversals().equivalent(edges.minimal()))
  }
}

///|
test "separated independent choices keep every essential test" {
  let pairs = Array::makei(13, i => [i, i + 13])
  let suites = Family::from_sets(26, pairs).transversals()
  assert_eq(suites.count(), 8192UL)
  assert_true(suites.contains([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24]))
}

///|
test "redundant supersets cannot hide the two small alternatives" {
  let pairs = Array::makei(20, i => [i, i + 20, 40, 41])
  let edges = Family::from_sets(42, pairs + [[40, 41]])
  assert_true(
    edges.transversals().equivalent(Family::from_sets(42, [[40], [41]])),
  )
}

///|
test "dualizing a full layer does not expand the intervening layers" {
  // A hitting set for all k-subsets omits at most k-1 items.
  let edges = Family::choose(256, 128)
  assert_true(edges.transversals().equivalent(Family::choose(256, 129)))
}

///|
test "shortcuts validate limits; exhaustion is not infeasibility" {
  let impossible = Family::powerset(64)
  assert_true(
    impossible.transversals(limits={ nodes: 2, steps: 65, }).is_empty(),
  )
  assert_true(
    try {
      ignore(impossible.transversals(limits={ nodes: 1, steps: 65, }))
      false
    } catch {
      Invalid(_) => true
      e => raise e
    },
  )
  let f = Family::from_sets(4, [[0, 1], [1, 2]])
  assert_true(
    try {
      ignore(f.transversals(limits={ nodes: 2, steps: 100, }))
      false
    } catch {
      BudgetExceeded => true
      e => raise e
    },
  )
  assert_true(f.transversals().equivalent(Family::from_sets(4, [[1], [0, 2]])))
}
