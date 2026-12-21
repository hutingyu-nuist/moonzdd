///|
/// Validate a token from an already syntax-checked JSON document in decimal,
/// without rounding through Double. Indices refer to UTF-16 code units.
fn graph_literal_integer(text : String) -> Int32 raise ZddError {
  let end = text.length()
  let negative = text[0] == '-'
  let mut i = if negative { 1 } else { 0 }
  let mut digits = 0
  let mut fractional_digits = 0
  let mut fractional = false
  let mut first_nonzero = -1
  let mut last_nonzero = -1
  let significant : Array[Int32] = []
  while i < end && text[i] != 'e' && text[i] != 'E' {
    if text[i] == '.' {
      fractional = true
    } else {
      let digit = text[i].to_int() - 48
      if digit != 0 {
        if first_nonzero == -1 {
          first_nonzero = digits
        }
        last_nonzero = digits
      }
      // At most ten significant digits can fit Int32. Track the positions
      // of all others, but do not allocate proportional to a numeric token.
      if first_nonzero >= 0 && significant.length() < 10 {
        significant.push(digit)
      }
      digits += 1
      if fractional {
        fractional_digits += 1
      }
    }
    i += 1
  }
  let mut exponent = 0
  let mut exponent_negative = false
  if i < end {
    i += 1
    if text[i] == '+' || text[i] == '-' {
      exponent_negative = text[i] == '-'
      i += 1
    }
    while i < end {
      // The whole input is at most 4,000,000 code units. Larger exponents
      // have the same range/integrality outcome; saturating prevents overflow.
      exponent = (exponent * 10 + text[i].to_int() - 48).min(4000001)
      i += 1
    }
  }
  if first_nonzero == -1 {
    return 0
  }
  if negative {
    raise Invalid("graph integer outside range")
  }
  let shift = if exponent_negative { -exponent } else { exponent }
  let decimal_position = digits - fractional_digits + shift
  if decimal_position <= last_nonzero {
    raise Invalid("graph integer must be integral")
  }
  let width = decimal_position - first_nonzero
  if width > 10 {
    raise Invalid("graph integer outside range")
  }
  let mut value = 0
  for j in 0..<width {
    let digit = if j < significant.length() { significant[j] } else { 0 }
    if value > (2147483647 - digit) / 10 {
      raise Invalid("graph integer outside range")
    }
    value = value * 10 + digit
  }
  value
}

///|
fn check_graph_depth(text : String) -> Unit raise ZddError {
  let mut depth = 0
  let mut quoted = false
  let mut offset = 0
  while offset < text.length() {
    let unit = text[offset]
    if quoted {
      if unit == '\\' {
        offset += 1
      } else if unit == '"' {
        quoted = false
      }
    } else if unit == '"' {
      quoted = true
    } else if unit == '[' || unit == '{' {
      depth += 1
      if depth > 8 {
        raise Invalid("graph JSON nesting exceeds eight levels")
      }
    } else if unit == ']' || unit == '}' {
      depth -= 1
      if depth < 0 {
        raise Invalid("unexpected closing delimiter")
      }
    }
    offset += 1
  }
}

///|
fn graph_integer(value : Json) -> Int32 raise ZddError {
  match value {
    Number(_, repr=Some(text)) => graph_literal_integer(text)
    _ => raise Invalid("graph integer expected")
  }
}

///|
fn required_field(
  fields : Map[String, Json],
  key : String,
) -> Json raise ZddError {
  match fields.get(key) {
    Some(value) => value
    None => raise Invalid("missing graph field: " + key)
  }
}

///|
/// Strict four-field JSON object, nodes are [variable,low,high] triples.
/// Duplicate/unknown keys, nonintegral IDs and excessive nesting are rejected.
pub fn Family::from_json(
  text : String,
  limits~ : Limits = Limits::default(),
) -> Family raise ZddError {
  // Validate budgets before parsing; input text is bounded independently of node count.
  ignore(engine(0, limits))
  if text.length() > 4000000 {
    raise BudgetExceeded
  }
  check_graph_depth(text)
  let document = @json.parse(
    text[:],
    preserve_number_repr=true,
    reject_duplicate_keys=true,
  ) catch {
    _ => raise Invalid("invalid graph JSON")
  }
  let fields = match document {
    Object(fields) => fields
    _ => raise Invalid("graph JSON must be an object")
  }
  if fields.length() != 4 {
    raise Invalid("exactly format, universe, root, nodes are required")
  }
  let format = graph_integer(required_field(fields, "format"))
  let universe = graph_integer(required_field(fields, "universe"))
  let root = graph_integer(required_field(fields, "root"))
  let rows = match required_field(fields, "nodes") {
    Array(rows) => rows
    _ => raise Invalid("nodes must be an array")
  }
  if rows.length() > limits.nodes - 2 {
    raise BudgetExceeded
  }
  let nodes : Array[NodeRecord] = []
  for row in rows {
    match row {
      Array(values) => {
        if values.length() != 3 {
          raise Invalid("node must be an integer triple")
        }
        let variable = graph_integer(values[0])
        let low = graph_integer(values[1])
        let high = graph_integer(values[2])
        nodes.push({ variable, low, high, })
      }
      _ => raise Invalid("node must be an array")
    }
  }
  Family::from_graph({ format, universe, root, nodes, }, limits~)
}

///|
/// Deterministic JSON, contains no external references or executable expressions.
pub fn Family::to_json(self : Family) -> String {
  let output = StringBuilder()
  output.write_string(
    "{\"format\":1,\"universe\":\{self.universe},\"root\":\{self.root},\"nodes\":[",
  )
  for id in 2..<self.nodes.length() {
    if id != 2 {
      output.write_string(",")
    }
    let node = self.nodes[id]
    output.write_string("[\{node.variable},\{node.low},\{node.high}]")
  }
  output.write_string("]}")
  output.to_string()
}
