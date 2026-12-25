///|
test "all graph numeric positions reject rounded fractions and underflow" {
  for
    text in [
      "{\"format\":1.00000000000000001,\"universe\":1,\"root\":2,\"nodes\":[[0,0,1]]}",
      "{\"format\":1,\"universe\":1.00000000000000001,\"root\":2,\"nodes\":[[0,0,1]]}",
      "{\"format\":1,\"universe\":1,\"root\":2.00000000000000001,\"nodes\":[[0,0,1]]}",
      "{\"format\":1,\"universe\":1,\"root\":2,\"nodes\":[[1e-400,0,1]]}", "{\"format\":1,\"universe\":1,\"root\":2,\"nodes\":[[0,1e-400,1]]}",
      "{\"format\":1,\"universe\":1,\"root\":2,\"nodes\":[[0,0,1.00000000000000001]]}",
    ] {
    assert_true(
      try {
        ignore(@zdd.Family::from_json(text))
        false
      } catch {
        @zdd.Invalid(_) => true
        _ => false
      },
    )
  }
}

///|
test "public input and output arrays cannot change an existing family" {
  let members = [[0], [1, 2]]
  let family = @zdd.Family::from_sets(3, members)
  let before = family.to_json()
  members[0].clear()
  members.clear()
  let one = [0]
  let singleton = @zdd.Family::singleton(3, one)
  one.clear()
  assert_true(singleton.contains([0]))
  let graph = family.to_graph()
  let imported = @zdd.Family::from_graph(graph)
  graph.nodes[0] = { variable: 2, low: 0, high: 0, }
  graph.nodes.clear()
  assert_eq(imported.to_json(), before)
  let enumeration = family.enumerate(10)
  enumeration.sets[0].clear()
  enumeration.sets.clear()
  let page = family.page(0UL, 10)
  page.sets[0].clear()
  page.sets.clear()
  family.first().unwrap().clear()
  family.last().unwrap().clear()
  family.unrank(0UL).clear()
  family.minimum_weight([1L, 2L, 3L]).unwrap().elements.clear()
  family.maximum_weight([1L, 2L, 3L]).unwrap().elements.clear()
  family.occurrences().clear()
  family.cardinality_spectrum().clear()
  let stats = family.statistics()
  stats.support.clear()
  stats.nodes_per_variable.clear()
  let derived = family.union(@zdd.Family::unit(3))
  derived.to_graph().nodes.clear()
  assert_eq(family.to_json(), before)
  assert_true(family.contains([0]))
  assert_true(family.contains([1, 2]))
  assert_eq(family.count(), 2UL)
  assert_eq(family.enumerate(10).sets.length(), 2)
  assert_eq(family.statistics().support, [0, 1, 2])
}

///|
test "exact equivalent decimal forms preserve the public graph" {
  for
    one in [
      "1", "1.0", "10e-1", "1000.000e-3", "0.00000000000000000001e20", "1e+0000000000",
    ] {
    let text = "{\"format\":" +
      one +
      ",\"universe\":" +
      one +
      ",\"root\":2,\"nodes\":[[-0.000e-99999999999999999999999,0," +
      one +
      "]]}"
    let family = @zdd.Family::from_json(text)
    assert_eq(family.count(), 1UL)
    assert_true(family.contains([0]))
  }
  // Digits and escaped quotes in strings are not numeric tokens. The core
  // parser still handles escaped keys and rejects grammar/shape violations.
  assert_eq(
    @zdd.Family::from_json(
      "{\"f\\u006frmat\":1,\"universe\":0,\"root\":1,\"nodes\":[]}",
    ).count(),
    1UL,
  )
  for
    text in [
      "{\"format\":\"1.00000000000000001\",\"universe\":0,\"root\":1,\"nodes\":[]}",
      "{\"format\":01,\"universe\":0,\"root\":1,\"nodes\":[]}", "{\"format\":1.,\"universe\":0,\"root\":1,\"nodes\":[]}",
      "{\"format\":1e,\"universe\":0,\"root\":1,\"nodes\":[]}", "{\"format\":1,\"universe\":0,\"root\":1,\"nodes\":[],\"a\\\"1e-400\":0}",
    ] {
    assert_true(
      try {
        ignore(@zdd.Family::from_json(text))
        false
      } catch {
        @zdd.Invalid(_) => true
        _ => false
      },
    )
  }
}

///|
test "imported coverage graph yields exactly the intended test plans" {
  let prefix = "{\"format\":1,\"universe\":4,\"root\":7,\"nodes\":[[3,0,1],[2,0,2],[2,0,1],[1,3,4],[1,0,1],["
  let suffix = ",5,6]]}"
  let edges = @zdd.Family::from_json(prefix + "-0.00e99" + suffix)
  let exported = edges.to_graph()
  exported.nodes.clear()
  let suites = edges.transversals()
  assert_eq(suites.count(), 3UL)
  for plan in [[0, 2], [1, 2], [1, 3]] {
    assert_true(suites.contains(plan))
  }
  let best = suites.minimum_weight([5L, 2L, 4L, 1L]).unwrap()
  assert_eq(best.elements, [1, 3])
  assert_eq(best.weight, 3L)
  for token in ["1e-400", "-1e-400", "0.00000000000000000000001"] {
    assert_true(
      try {
        ignore(@zdd.Family::from_json(prefix + token + suffix))
        false
      } catch {
        @zdd.Invalid(_) => true
        _ => false
      },
    )
  }
}

///|
test "long decimal cancellation preserves the actual selected test and fee" {
  for n in [99998, 99999, 100000, 100001] {
    let token = "0." + "0".repeat(n) + "1e\{n+2}"
    let text = "{\"format\":1,\"universe\":11,\"root\":2,\"nodes\":[[" +
      token +
      ",0,1]]}"
    let graph = @zdd.Family::from_json(text)
    assert_true(graph.contains([10]))
    let suites = graph.transversals()
    assert_eq(suites.count(), 1UL)
    let best = suites
      .minimum_weight([1L, 2L, 3L, 4L, 5L, 6L, 7L, 8L, 9L, 10L, 11L])
      .unwrap()
    assert_eq(best.elements, [10])
    assert_eq(best.weight, 11L)
  }
}
