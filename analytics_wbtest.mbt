///|
test "occurrence counts respect shared suffixes and restrictions retain item IDs" {
  assert_eq(Family::powerset(5).occurrences(), [16UL, 16UL, 16UL, 16UL, 16UL])
  assert_eq(Family::choose(5, 2).occurrences(), [4UL, 4UL, 4UL, 4UL, 4UL])
  let f = Family::powerset(5).restrict([0, 3], [1])
  assert_eq(f.count(), 4UL)
  assert_eq(f.occurrences(), [4UL, 0UL, 2UL, 4UL, 2UL])
  assert_true(f.contains([0, 2, 3, 4]))
  assert_eq(Family::empty(2).occurrences(), [0UL, 0UL])
}

///|
test "a block of required items need not materialize every intermediate family" {
  for k in [64, 128] {
    let f = Family::choose(2 * k, k)
    let first = Array::makei(k, i => i)
    let last = Array::makei(k, i => i + k)
    let hits = f.restrict(last, [])
    assert_eq(hits.count(), 1UL)
    assert_true(hits.contains(last))
    assert_true(hits.equivalent(f.restrict([], first)))
    assert_true(f.restrict(first, last).contains(first))
  }
}

///|
test "a shared suffix reached with and without a mandatory item" {
  for rows in [[[0, 1, 3], [3]], [[0, 3], [1, 3]]] {
    let f = Family::from_sets(5, rows)
    let expected = rows.filter(row => row.contains(1))
    assert_true(f.restrict([1], []).equivalent(Family::from_sets(5, expected)))
    assert_true(f.restrict([2], []).is_empty())
    assert_true(f.restrict([4], []).is_empty())
    assert_true(f.restrict([1], [3]).is_empty())
  }
  assert_true(Family::unit(5).restrict([4], []).is_empty())
}

///|
test "restrictions check conflicts and output budgets without modifying inputs" {
  let f = Family::powerset(6)
  assert_true(
    try {
      ignore(f.restrict([1, 4], [2, 4]))
      false
    } catch {
      Invalid(_) => true
      e => raise e
    },
  )
  assert_true(
    try {
      ignore(f.restrict([1, 4], [], limits={ nodes: 2, steps: 100, }))
      false
    } catch {
      BudgetExceeded => true
      e => raise e
    },
  )
  assert_true(f.restrict([], []).equivalent(f))
  assert_eq(f.count(), 64UL)
}
