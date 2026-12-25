///|
test "union preserves empty set and does not use ROBDD reduction" {
  let f = Family::from_sets(3, [[], [0], [0, 2], [0]])
  assert_true(f.contains([]))
  assert_true(f.contains([0]))
  assert_true(f.contains([0, 2]))
  assert_false(f.contains([2]))
  let p = Family::unit(1).union(Family::singleton(1, [0]))
  assert_eq(p.nodes.length(), 3)
  assert_eq(p.nodes[p.root].low, p.nodes[p.root].high)
  assert_true(p.contains([]))
  assert_true(p.contains([0]))
  assert_true(
    try {
      ignore(f.union(Family::empty(4)))
      false
    } catch {
      Invalid(_) => true
      _ => false
    },
  )
}

///|
test "batch construction is independent of member order at the universe limit" {
  let pairs = []
  for i in 0..<256 {
    for j in (i + 1)..<256 {
      pairs.push([i, j])
    }
  }
  let expected = Family::choose(256, 2)
  for order in [pairs, pairs.rev()] {
    let f = Family::from_sets(256, order)
    assert_true(f.equivalent(expected))
    assert_eq(f.statistics().nonterminal_nodes, 510)
    assert_eq(f.count(), 32640UL)
  }
  assert_eq(pairs[0], [0, 1])
  assert_eq(pairs[pairs.length() - 1], [254, 255])
}

///|
test "duplicate prefixes, terminals and budget errors preserve caller input" {
  let rows = [[2], [], [0, 1], [0], [0, 1], [], [0, 1, 2], [0]]
  let before = rows.copy()
  let f = Family::from_sets(3, rows)
  assert_eq(f.enumerate(10).sets, [[], [2], [0], [0, 1], [0, 1, 2]])
  assert_eq(rows, before)
  let failed = try {
    ignore(Family::from_sets(3, rows, limits={ nodes: 3, steps: 1000, }))
    false
  } catch {
    BudgetExceeded => true
    _ => false
  }
  assert_true(failed)
  assert_eq(rows, before)
  assert_eq(Family::from_sets(0, [[], []]).count(), 1UL)
  assert_true(Family::from_sets(0, []).is_empty())
}
