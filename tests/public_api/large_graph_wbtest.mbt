///|
// Shared leaves 2 and 3 must stay inexpensive to reference near the v1 limit.
fn graph_text() -> String {
  let s = StringBuilder()
  s.write_string(
    "{\"format\":1,\"universe\":256,\"root\":259073,\"nodes\":[[244,0,1],[245,0,1]",
  )
  let mut next = 4
  let suffix = [1]
  for i in 0..<10 {
    let width = suffix.length()
    for j in 0..<width {
      s.write_string(",[\{255-i},0,\{suffix[j]}]")
      suffix.push(next)
      next += 1
    }
  }
  let mut parents : Array[Int32] = []
  for c in [2, 3] {
    for tail in suffix {
      let mut link = tail
      for i in 0..<125 {
        s.write_string(",[\{243-i},\{link},\{c}]")
        link = next
        next += 1
      }
      parents.push(link)
    }
  }
  for i in 0..<11 {
    let layer = []
    for j in 0..<(parents.length() / 2) {
      s.write_string(",[\{10-i},\{parents[j*2]},\{parents[j*2+1]}]")
      layer.push(next)
      next += 1
    }
    parents = layer
  }
  s.write_string("]}")
  s.to_string()
}

///|
test "a wire graph below the limit stays readable after reindexing" {
  let limits : @zdd.Limits = { nodes: 300000, steps: 2000000, }
  let text = graph_text()
  assert_eq(text.length(), 3775499)
  let f = @zdd.Family::from_json(text, limits~)
  assert_eq(f.count(), 258048UL)
  let saved = f.to_json_checked()
  assert_eq(f.to_json(), saved)
  assert_true(saved.length() <= 4000000)
  let restored = @zdd.Family::from_json(saved, limits~)
  assert_eq(restored.count(), 258048UL)
  assert_true(restored.equivalent(f, limits~))
  assert_eq(restored.to_json(), saved)
  // A computed diagram need not have the compact numbering of a wire input.
  let expanded = f.union(@zdd.Family::empty(256), limits~)
  let rejected = try {
    ignore(expanded.to_json_checked())
    false
  } catch {
    @zdd.BudgetExceeded => true
    _ => false
  }
  assert_true(rejected)
  assert_eq(expanded.count(), 258048UL)
  assert_true(
    @zdd.Family::from_graph(expanded.to_graph(), limits~).equivalent(f, limits~),
  )
}

///|
test "input at the inclusive v1 character limit and one past it" {
  let text = @zdd.Family::unit(0).to_json_checked()
  let padded = text + String::make(4000000 - text.length(), ' ')
  assert_eq(@zdd.Family::from_json(padded).count(), 1UL)
  let over = try {
    ignore(@zdd.Family::from_json(padded + " "))
    false
  } catch {
    @zdd.BudgetExceeded => true
    _ => false
  }
  assert_true(over)
}
