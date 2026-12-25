// Each requirement lists the tests capable of covering it.

///|
fn summarize(
  edges : Array[Array[Int32]],
  costs : Array[Int64],
) -> String raise @zdd.ZddError {
  let requirements = @zdd.Family::from_sets(costs.length(), edges)
  let suites = requirements.transversals()
  let prefix = "coverage: minimal-suites=\{suites.count()}"
  match suites.minimum_weight(costs) {
    None => prefix + " cheapest=none"
    Some(best) => {
      let ids = best.elements.map(i => i.to_string()).join(",")
      "\{prefix} cheapest=[\{ids}] cost=\{best.weight}"
    }
  }
}

///|
fn main {
  let edges = [[0, 1], [1, 2], [2, 3]]
  let costs = [5L, 2L, 4L, 1L]
  println(summarize(edges, costs)) catch {
    _ => abort("coverage integration failed")
  }
}
