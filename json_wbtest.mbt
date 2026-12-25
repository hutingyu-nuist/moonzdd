///|
test "JSON round trips and rejects unknown fields duplicate keys and fractional IDs" {
  let f = Family::choose(8, 4)
  let text = f.to_json()
  assert_true(Family::from_json(text).equivalent(f))
  assert_eq(Family::from_json(text).to_json(), text)
  for
    text in [
      "null", "{\"format\":1,\"format\":1,\"universe\":0,\"root\":1,\"nodes\":[]}",
      "{\"format\":1,\"universe\":0,\"root\":1.5,\"nodes\":[]}", "{\"format\":1,\"universe\":0,\"root\":1,\"nodes\":[],\"extra\":0}",
      "{\"format\":1,\"universe\":1,\"root\":2,\"nodes\":[[0,0,0]]}", "{\"format\":1,\"universe\":0,\"root\":1e99,\"nodes\":[]}",
    ] {
    assert_true(
      try {
        ignore(Family::from_json(text))
        false
      } catch {
        Invalid(_) => true
        _ => false
      },
    )
  }
}

///|
test "long decimal coefficients and exponents stay exact and bounded" {
  let zeros = StringBuilder()
  for _ in 0..<20000 {
    zeros.write_string("0")
  }
  let padding = zeros.to_string()
  let one = "1" + padding + "e-20000"
  let graph = "{\"format\":" + one + ",\"universe\":0,\"root\":1,\"nodes\":[]}"
  assert_eq(Family::from_json(graph).count(), 1UL)
  for
    token in [
      "1." + padding + "1",
      "0." + padding + "1",
      "-0." + padding + "1",
      "1e" + padding + "99999999999999999999999",
    ] {
    let invalid = "{\"format\":" +
      token +
      ",\"universe\":0,\"root\":1,\"nodes\":[]}"
    assert_true(
      try {
        ignore(Family::from_json(invalid))
        false
      } catch {
        Invalid(_) => true
        _ => false
      },
    )
  }
}

///|
test "JSON depth counts only containers, not brackets in strings" {
  check_graph_depth("[[[[[[[[0]]]]]]]]")
  check_graph_depth("{\"k\":\"\\\"[[[[[[[[[[[[\"}")
  assert_true(
    try {
      check_graph_depth("[[[[[[[[[0]]]]]]]]]")
      false
    } catch {
      Invalid(_) => true
      _ => false
    },
  )
  for
    text in [
      "{\"format\":1,\"universe\":1,\"root\":1,\"nodes\":[[[[[[[[0]]]]]]]]}", "{\"format\":1,\"universe\":1,\"root\":1,\"nodes\":[]]",
      "{\"format\":1,\"universe\":1,\"root\":1,\"nodes\":\"\\", "{\"format\":1,\"universe\":1,\"root\":1,\"r\\u006fot\":0,\"nodes\":[]}",
    ] {
    assert_true(
      try {
        ignore(Family::from_json(text))
        false
      } catch {
        Invalid(_) => true
        _ => false
      },
    )
  }
}

///|
test "bounded JSON counts every delimiter and shortest integral ID" {
  for f in [Family::empty(0), Family::unit(256), Family::choose(100, 50)] {
    for compact in [false, true] {
      let text = f.write_json(compact)
      assert_true(f.json_fits(compact, text.length()))
      assert_false(f.json_fits(compact, text.length() - 1))
      assert_true(Family::from_json(text).equivalent(f))
    }
    assert_eq(f.to_json_checked(), f.to_json())
  }
  for id in [0, 1, 999, 1000, 101000, 100000, 999999] {
    assert_eq(graph_literal_integer(wire_id(id, true)), id)
    for compact in [true, false] {
      assert_eq(wire_width(id, compact), wire_id(id, compact).length())
    }
  }
  assert_eq(wire_id(100000, true), "1e5")
}
