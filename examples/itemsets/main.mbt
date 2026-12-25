// Distinct baskets projected into the analysis domain {0,1,2}.

///|
fn format_row(row : Array[Int32]) -> String {
  "[" + row.map(i => i.to_string()).join(",") + "]"
}

///|
fn summarize(rows : Array[Array[Int32]]) -> String raise @zdd.ZddError {
  let baskets = @zdd.Family::from_sets(5, rows)
  let projected = baskets.project([0, 1, 2])
  let imported = @zdd.Family::from_json(projected.to_json_checked())
  let frequencies = imported.occurrences().map(n => n.to_string()).join(",")
  // Requiring 2, excluding 1 and taking at least two items leaves at most {0,2}.
  let selected = imported.restrict([2], [1]).cardinality(2, 3)
  let first = match selected.first() {
    None => "none"
    Some(row) => format_row(row)
  }
  let matching = imported.containing(2)
  let offset = if matching.is_empty() { 0UL } else { 1UL }
  let page = matching.page(offset, 2)
  let sets = "[" + page.sets.map(format_row).join(",") + "]"
  "itemsets: projected=\{imported.count()} occurrences=[\{frequencies}] selected=\{first} containing_2_page=\{sets}"
}

///|
fn main {
  let rows = [[], [0, 2], [1, 2], [0, 1, 2], [2, 4]]
  println(summarize(rows)) catch {
    _ => abort("itemset integration failed")
  }
}
