// Each requirement lists the tests capable of covering it.

///|
fn summarize(
  edges : Array[Array[Int32]],
  costs : Array[Int64],
) -> String raise @zdd.ZddError {
  let requirements = @zdd.Family::from_sets(costs.length(), edges)
  let suites = requirements.transversals()
  let n = suites.count().to_string() catch {
      @zdd.CountOverflow => "overflow"
      e => raise e
    }
  let prefix = "coverage: minimal-suites=\{n}"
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
    @zdd.BudgetExceeded => abort("coverage computation exceeded its budget")
    @zdd.WeightOverflow => abort("a plan cost is outside Int64")
    @zdd.Invalid(reason) => abort(reason)
    _ => abort("coverage integration failed")
  }
}
