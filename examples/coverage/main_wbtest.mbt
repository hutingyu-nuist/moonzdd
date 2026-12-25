///|
test "report a computed minimum, no solution, and the valid empty plan distinctly" {
  let edges = [[0, 1], [1, 2], [2, 3]]
  let costs = [5L, 2L, 4L, 1L]
  assert_eq(
    summarize(edges, costs),
    "coverage: minimal-suites=3 cheapest=[1,3] cost=3",
  )
  assert_eq(
    summarize([[], [1, 2], [2, 3]], costs),
    "coverage: minimal-suites=0 cheapest=none",
  )
  assert_eq(
    summarize([], costs),
    "coverage: minimal-suites=1 cheapest=[] cost=0",
  )
  assert_eq(
    summarize([[0, 1]], [1L, 4L]),
    "coverage: minimal-suites=2 cheapest=[0] cost=1",
  )
  let suites = @zdd.Family::from_sets(costs.length(), edges).transversals()
  for suite in suites.enumerate(100).sets {
    for requirement in edges {
      assert_true(requirement.any(item => suite.contains(item)))
    }
  }
}

///|
test "an unrepresentable count does not conceal a valid optimum" {
  for k in [64, 65, 128] {
    let pairs = Array::makei(k, i => [2 * i, 2 * i + 1])
    let prices = Array::makei(2 * k, i => if i % 2 == 0 { 1L } else { 2L })
    let even = Array::makei(k, i => (2 * i).to_string()).join(",")
    assert_eq(
      summarize(pairs, prices),
      "coverage: minimal-suites=overflow cheapest=[\{even}] cost=\{k}",
    )
    assert_true(
      try {
        ignore(summarize(pairs, Array::make(2 * k, 9223372036854775807L)))
        false
      } catch {
        @zdd.WeightOverflow => true
        e => raise e
      },
    )
  }
}
