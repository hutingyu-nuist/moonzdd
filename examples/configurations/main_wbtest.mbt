///|
test "compute actual combined and feasible counts, including all forbidden" {
  let costs = [3L, 1L, 2L, 3L, 5L]
  assert_eq(
    summarize([[0, 2], [1, 3]], [[2], [3, 4]], costs),
    "configurations: combined=4 allowed=3 best=[0,2] cost=5",
  )
  assert_eq(
    summarize([[0]], [[3]], costs),
    "configurations: combined=1 allowed=0 best=none",
  )
  assert_eq(
    summarize([], [[2]], costs),
    "configurations: combined=0 allowed=0 best=none",
  )
  assert_eq(
    summarize([[1]], [[1]], costs),
    "configurations: combined=1 allowed=1 best=[1] cost=1",
  )
}
