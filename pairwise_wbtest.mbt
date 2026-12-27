///|
test "set-valued products differ from member-level algebra" {
  let a = Family::from_sets(4, [[0, 1], [1, 2]])
  let b = Family::from_sets(4, [[1, 3], [2]])
  assert_true(a.intersection(b).is_empty())
  let shared = a.meet(b)
  assert_true(shared.equivalent(Family::from_sets(4, [[], [1], [2]])))
  assert_true(shared.equivalent(b.meet(a)))
  assert_true(
    a
    .subtract_members(b)
    .equivalent(Family::from_sets(4, [[0], [0, 1], [2], [1]])),
  )
  assert_true(
    b.subtract_members(a).equivalent(Family::from_sets(4, [[], [2], [3]])),
  )
  assert_true(a.meet(Family::empty(4)).is_empty())
  assert_true(a.subtract_members(Family::unit(4)).equivalent(a))
  assert_true(Family::powerset(80).size_bounds().unwrap().maximum == 80)
  assert_eq(Family::choose(80, 40).size_bounds().unwrap().minimum, 40)
  assert_true(Family::empty(0).size_bounds() is None)
}

///|
test "meet of the middle layer fits the default budget" {
  let f = Family::choose(128, 64)
  let result = f.meet(f)
  // Any subset of size at most 64 can be extended to two 64-sets
  // with disjoint additions, so their intersection is exactly that subset.
  assert_true(result.equivalent(Family::powerset(128).cardinality(0, 64)))
}

///|
test "subtract_members keeps reversed suffix pairs distinct in one traversal" {
  // Splitting on 0 visits both {1} minus {2} and {2} minus {1}.
  let f = Family::from_sets(3, [[1], [0, 2]])
  let expected = Family::from_sets(3, [[], [1], [0, 2]])
  assert_true(f.subtract_members(f).equivalent(expected))
}
