///|
test "maximal families and subset exclusions handle empty membership" {
  let f = Family::from_sets(4, [[], [0], [0, 1], [2]])
  assert_true(f.maximal().equivalent(Family::from_sets(4, [[0, 1], [2]])))
  assert_true(
    f
    .without_subsets_of(Family::singleton(4, [0, 1]))
    .equivalent(Family::singleton(4, [2])),
  )
  assert_true(
    Family::powerset(4).maximal().equivalent(Family::singleton(4, [0, 1, 2, 3])),
  )
  assert_true(Family::unit(0).maximal().contains([]))
}

///|
test "full and overlapping layers at maximum width stay within default limits" {
  let middle = Family::choose(256, 128)
  assert_true(middle.minimal().equivalent(middle))
  assert_true(middle.maximal().equivalent(middle))
  assert_true(middle.without_subsets_of(middle).is_empty())
  assert_true(middle.without_supersets_of(middle).is_empty())
  let lower = Family::choose(256, 127)
  let upper = Family::choose(256, 129)
  let three = lower.union(middle).union(upper)
  assert_true(three.minimal().equivalent(lower))
  assert_true(three.maximal().equivalent(upper))
  assert_true(three.without_supersets_of(middle).equivalent(lower))
  assert_true(three.without_subsets_of(middle).equivalent(upper))
}
