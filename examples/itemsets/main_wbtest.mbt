///|
test "projection collapses duplicates; selection and second page may be empty" {
  let rows = [[], [0, 2], [1, 2], [0, 1, 2], [2, 4]]
  let suffix = " occurrences=[2,2,4,0,0] selected=[0,2] containing_2_page=[[1,2],[0,2]]"
  assert_eq(summarize(rows), "itemsets: projected=5" + suffix)
  rows[0] = [2]
  assert_eq(summarize(rows), "itemsets: projected=4" + suffix)
  assert_eq(
    summarize([]),
    "itemsets: projected=0 occurrences=[0,0,0,0,0] selected=none containing_2_page=[]",
  )
  assert_eq(
    summarize([[1], [3]]),
    "itemsets: projected=2 occurrences=[0,1,0,0,0] selected=none containing_2_page=[]",
  )
  assert_eq(
    summarize([[2]]),
    "itemsets: projected=1 occurrences=[0,0,1,0,0] selected=none containing_2_page=[]",
  )
  let f = @zdd.Family::from_sets(5, rows).project([0, 1, 2])
  let g = @zdd.Family::from_json(f.to_json_checked())
  assert_true(g.equivalent(f))
  assert_false(g.containing(2).page(1UL, 2).complete)
}

///|
test "a page of baskets containing 2 is not a page of the stricter selection" {
  assert_eq(
    summarize([[2], [0, 1, 2]]),
    "itemsets: projected=2 occurrences=[1,1,2,0,0] selected=none containing_2_page=[[0,1,2]]",
  )
}
