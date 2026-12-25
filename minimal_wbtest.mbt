///|
test "minimal members retain incomparable sizes and empty set dominates" {
  let f = Family::from_sets(4, [[0], [0, 1], [1, 2, 3], [0, 2, 3]])
  let expected = Family::from_sets(4, [[0], [1, 2, 3]])
  assert_true(f.minimal().equivalent(expected))
  assert_true(f.union(Family::unit(4)).minimal().equivalent(Family::unit(4)))
  assert_true(
    f
    .without_supersets_of(Family::singleton(4, [0]))
    .equivalent(Family::singleton(4, [1, 2, 3])),
  )
  assert_true(f.without_supersets_of(Family::unit(4)).is_empty())
}

///|
test "incomparable separated alternatives do not expand all suffix unions" {
  // Every candidate contains 0 and one of each pair. Every blocker has
  // a private item >= 41 absent from every candidate, and omits 0.
  let mut candidates = Family::singleton(61, [0])
  for i in 0..<20 {
    candidates = candidates.join(
      Family::from_sets(61, [[2 * i + 1], [2 * i + 2]]),
    )
  }
  let blockers = Family::from_sets(
    61,
    Array::makei(20, i => [2 * i + 1, i + 41]),
  )
  let mixed = candidates.union(blockers)
  let survivors = candidates.without_supersets_of(blockers)
  assert_eq(survivors.count(), 1048576UL)
  assert_true(survivors.equivalent(candidates))
  let minima = mixed.minimal()
  assert_eq(minima.count(), 1048596UL)
  assert_true(minima.equivalent(mixed))
  let dual = candidates.complement_members()
  let other = blockers.complement_members()
  assert_true(dual.without_subsets_of(other).equivalent(dual))
  let maxima = mixed.complement_members().maximal()
  assert_eq(maxima.count(), 1048596UL)
  assert_true(maxima.complement_members().equivalent(mixed))
}

///|
test "a decisive branch excludes all candidates before a large residual" {
  let candidates = Family::powerset(42).restrict([0, 1], [])
  let pairs = Array::makei(20, i => [i + 2, i + 22])
  let blockers = Family::from_sets(42, pairs + [[0, 1]])
  assert_true(candidates.without_supersets_of(blockers).is_empty())
  assert_true(
    candidates
    .complement_members()
    .without_subsets_of(blockers.complement_members())
    .is_empty(),
  )
}

///|
test "a decisive blocker on the other branch prevents an exponential intermediate" {
  // All candidates contain 0, 1 and 2. The pairs with 0 would leave one
  // independent choice per separated pair; the branch without 0 rejects
  // every candidate, even when padded with many redundant supersets.
  let all = Family::powerset(43)
  let candidates = all.restrict([0, 1, 2], [])
  let pairs = Family::from_sets(43, Array::makei(20, i => [0, i + 3, i + 23]))
  for decisive in [Family::singleton(43, [1, 2]), all.restrict([1, 2], [0])] {
    let blockers = pairs.union(decisive)
    assert_true(candidates.without_supersets_of(blockers).is_empty())
    assert_true(
      candidates
      .complement_members()
      .without_subsets_of(blockers.complement_members())
      .is_empty(),
    )
  }
}

///|
test "a partial blocker cannot discard survivors of both branches" {
  let candidates = Family::from_sets(5, [[0, 1], [0, 2], [0, 3], [0, 4]])
  let blockers = Family::from_sets(5, [[1], [0, 2], [3]])
  let expected = Family::singleton(5, [0, 4])
  assert_true(candidates.without_supersets_of(blockers).equivalent(expected))
  assert_true(
    candidates
    .complement_members()
    .without_subsets_of(blockers.complement_members())
    .equivalent(expected.complement_members()),
  )
}
