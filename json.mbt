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
      exponent = (exponent * 10 + text[i].to_int() - 48).min(GraphTextLimit + 1)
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
  if text.length() > GraphTextLimit {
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
const GraphTextLimit = 4000000

///|
// IDs are nonnegative and at most six digits. In a near-limit document
// 100000 may have arrived as 1e5; expanding all such tokens can exceed v1.
fn wire_id(id : Int32, compact : Bool) -> String {
  if !compact || id == 0 || id % 1000 != 0 {
    return id.to_string()
  }
  let mut coefficient = id / 1000
  let mut exponent = 3
  while coefficient % 10 == 0 {
    coefficient /= 10
    exponent += 1
  }
  "\{coefficient}e\{exponent}"
}

///|
// Count without building strings for every edge during the preflight.
fn wire_width(id : Int32, compact : Bool) -> Int32 {
  let mut n = id
  let mut width = 1
  if compact && n > 0 && n % 1000 == 0 {
    // One exponent marker and one exponent digit (IDs are below 1,000,000).
    width += 2
    while n % 10 == 0 {
      n /= 10
    }
  }
  while n >= 10 {
    width += 1
    n /= 10
  }
  width
}

///|
fn Family::json_header(self : Family, compact : Bool) -> String {
  "{\"format\":1,\"universe\":\{self.universe},\"root\":\{wire_id(self.root, compact)},\"nodes\":["
}

///|
// Count exactly before allocating the output. The limit includes brackets,
// commas and the header, not just the node table.
fn Family::json_fits(self : Family, compact : Bool, limit : Int32) -> Bool {
  let n = self.nodes.length() - 2
  // Header and closing brackets <= 64, each row plus separator <= 20.
  if 64 + 20 * n <= limit {
    return true
  }
  let mut size = self.json_header(compact).length() + 2
  for id in 2..<self.nodes.length() {
    let node = self.nodes[id]
    if id != 2 {
      size += 1
    }
    size += 4 +
      wire_width(node.variable, false) +
      wire_width(node.low, compact) +
      wire_width(node.high, compact)
    if size > limit {
      return false
    }
  }
  size <= limit
}

///|
fn Family::write_json(self : Family, compact : Bool) -> String {
  let output = StringBuilder()
  output.write_string(self.json_header(compact))
  for id in 2..<self.nodes.length() {
    if id != 2 {
      output.write_string(",")
    }
    let node = self.nodes[id]
    output.write_string(
      "[\{node.variable},\{wire_id(node.low, compact)},\{wire_id(node.high, compact)}]",
    )
  }
  output.write_string("]}")
  output.to_string()
}

///|
/// Unbounded rendering for compatibility. Prefer to_json_checked for storage.
pub fn Family::to_json(self : Family) -> String {
  self.write_json(!self.json_fits(false, GraphTextLimit))
}

///|
/// Serialize for v1 exchange, or fail before producing an oversized document.
/// Reading the document also requires sufficient node and step budgets.
pub fn Family::to_json_checked(self : Family) -> String raise ZddError {
  let compact = !self.json_fits(false, GraphTextLimit)
  if compact && !self.json_fits(true, GraphTextLimit) {
    raise BudgetExceeded
  }
  self.write_json(compact)
}
