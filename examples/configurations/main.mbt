// Alternative base and service bundles. Items 0 and 3 are incompatible.

///|
fn summarize(
  bases : Array[Array[Int32]],
  services : Array[Array[Int32]],
  costs : Array[Int64],
) -> String raise @zdd.ZddError {
  let left = @zdd.Family::from_sets(costs.length(), bases)
  let right = @zdd.Family::from_sets(costs.length(), services)
  let combined = left.join(right)
  let incompatible = combined.containing(0).containing(3)
  let allowed = combined.difference(incompatible)
  let prefix = "configurations: combined=\{combined.count()} allowed=\{allowed.count()}"
  match allowed.minimum_weight(costs) {
    None => prefix + " best=none"
    Some(best) => {
      let ids = best.elements.map(i => i.to_string()).join(",")
      "\{prefix} best=[\{ids}] cost=\{best.weight}"
    }
  }
}

///|
fn main {
  let bases = [[0, 2], [1, 3]]
  let services = [[2], [3, 4]]
  let costs = [3L, 1L, 2L, 3L, 5L]
  println(summarize(bases, services, costs)) catch {
    _ => abort("configuration integration failed")
  }
}
