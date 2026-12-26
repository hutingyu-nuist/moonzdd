///|
test "projection merges duplicates and rename restores canonical order" {
  let f = Family::from_sets(4, [[0, 1], [1], [2, 3]])
  assert_true(f.project([1, 3]).equivalent(Family::from_sets(4, [[1], [3]])))
  assert_true(f.project([]).equivalent(Family::unit(4)))
  assert_true(Family::empty(4).project([]).is_empty())
  let reversed = f.rename([3, 2, 1, 0])
  assert_true(reversed.equivalent(Family::from_sets(4, [[2, 3], [2], [0, 1]])))
  assert_true(reversed.rename([3, 2, 1, 0]).equivalent(f))
  assert_true(
    try {
      ignore(f.rename([0, 1, 1, 3]))
      false
    } catch {
      Invalid(_) => true
      _ => false
    },
  )
}

///|
test "rename keeps full symmetric layers compact in the default budget" {
  for n in [80, 160, 256] {
    let layer = Family::choose(n, n / 2)
    let reverse = Array::makei(n, i => n - 1 - i)
    let before = reverse.copy()
    let result = layer.rename(reverse)
    assert_eq(reverse, before)
    assert_eq(result.statistics().nonterminal_nodes, n / 2 * (n / 2 + 1))
    assert_true(result.equivalent(layer))
  }
  let large = Family::choose(256, 128)
  let shuffle = Array::makei(256, i => (i * 73 + 19) % 256)
  assert_true(large.rename(shuffle).equivalent(large))
}

///|
test "rename preserves skipped variables and order across symmetry boundaries" {
  // The same suffix reached both from variable 1 and by skipping it
  // prevents swapping 1 and 2, despite symmetric cofactors at node 1.
  let f = Family::from_sets(4, [[1], [2], [0, 2]])
  let reversed = f.rename([0, 2, 1, 3])
  assert_true(reversed.equivalent(Family::from_sets(4, [[1], [2], [0, 1]])))
  let even = Array::makei(128, i => i * 2)
  let odd = Array::makei(128, i => i * 2 + 1)
  let layer = Family::choose(256, 64)
  let sparse = layer.restrict([], odd)
  let expected = layer.restrict([], even)
  let permutation = Array::makei(256, i => 255 - i)
  let snapshot = sparse.to_json_checked()
  assert_true(
    try {
      ignore(
        sparse.rename(permutation, limits={ nodes: 5000, steps: 2000000, }),
      )
      false
    } catch {
      BudgetExceeded => true
      _ => false
    },
  )
  assert_eq(sparse.to_json_checked(), snapshot)
  assert_true(sparse.rename(permutation).equivalent(expected))
}

///|
test "rename matches the bit permutation of all three-item truth tables" {
  for table in 0..<256 {
    let f = oracle_family(table)
    for p in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]] {
      let mut expected = 0
      for mask in 0..<8 {
        if oracle_accepts(table, mask) {
          let mut moved = 0
          for i in 0..<3 {
            if (mask & (1 << i)) != 0 {
              moved = moved | (1 << p[i])
            }
          }
          expected = expected | (1 << moved)
        }
      }
      oracle_assert(f.rename(p), expected)
    }
  }
}

///|
test "rename can exchange items across a fixed or exceptional middle item" {
  let layer = Family::choose(256, 128)
  let p = Array::makei(256, i => (73 * i + 19) % 256)
  let required = layer.containing(128)
  let moved = required.rename(p)
  assert_true(moved.equivalent(layer.containing(p[128])))
  assert_false(moved.contains(Array::makei(128, i => i)))
  let exception = layer.union(Family::singleton(256, [128]))
  let renamed = exception.rename(p)
  assert_true(renamed.contains([p[128]]))
  assert_false(renamed.contains([128]))
  assert_true(renamed.equivalent(layer.union(Family::singleton(256, [147]))))
}
