///|
test "weighted optima support negative costs deterministic ties and overflow" {
  let f = Family::from_sets(4, [[0, 2], [1], [3]])
  let weights = [4L, 2L, -5L, 2L]
  let low = f.minimum_weight(weights).unwrap()
  assert_eq(low.elements, [0, 2])
  assert_eq(low.weight, -1L)
  assert_eq(f.maximum_weight(weights).unwrap().elements, [3])
  assert_true(Family::empty(4).minimum_weight(weights) is None)
  assert_eq(Family::unit(0).minimum_weight([]).unwrap().weight, 0L)
  let huge = Family::singleton(2, [0, 1])
  assert_true(
    try {
      ignore(huge.minimum_weight([9223372036854775807L, 1L]))
      false
    } catch {
      WeightOverflow => true
      _ => false
    },
  )
}

///|
test "exact suffix cancellation is independent of the order of the same fees" {
  let family = Family::singleton(3, [0, 1, 2])
  let top = 9223372036854775807L
  let bottom = -9223372036854775808L
  for
    w in [[-1L, top, 1L], [1L, top, -1L], [1L, bottom, -1L], [-1L, bottom, 1L]] {
    for result in [family.minimum_weight(w), family.maximum_weight(w)] {
      let best = result.unwrap()
      assert_eq(best.weight, w[1])
      assert_eq(best.elements, [0, 1, 2])
    }
  }
}

///|
test "an out-of-range complete member is rejected even on a nonwinning branch" {
  let family = Family::from_sets(2, [[0], [0, 1]])
  for w in [[9223372036854775807L, 1L], [-9223372036854775808L, -1L]] {
    for maximize in [true, false] {
      let overflow = try {
        if maximize {
          ignore(family.maximum_weight(w))
        } else {
          ignore(family.minimum_weight(w))
        }
        false
      } catch {
        WeightOverflow => true
        _ => false
      }
      assert_true(overflow)
    }
  }
}

///|
test "safe weight thresholds at full width and exact accumulation beyond 64 bits" {
  let all = Family::choose(256, 256)
  assert_eq(
    all.minimum_weight(Array::make(256, -36028797018963968L)).unwrap().weight,
    -9223372036854775808L,
  )
  assert_eq(
    all.maximum_weight(Array::make(256, 36028797018963967L)).unwrap().weight,
    9223372036854775552L,
  )
  let fees = Array::make(256, 9223372036854775807L)
  for i in 0..<128 {
    fees[i] = -9223372036854775808L
  }
  assert_eq(all.minimum_weight(fees).unwrap().weight, -128L)
  assert_eq(all.maximum_weight(fees.rev()).unwrap().weight, -128L)
  let alternatives = Family::from_sets(3, [[0, 2], [1, 2]])
  let tied = [9223372036854775807L, 9223372036854775807L, -9223372036854775808L]
  assert_eq(alternatives.minimum_weight(tied).unwrap().elements, [1, 2])
  assert_eq(alternatives.maximum_weight(tied).unwrap().weight, -1L)
}
