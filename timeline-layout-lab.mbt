///|
/// One bar of a timeline, normalized from the Timeline DSL `TimelineIr`.
///
/// The fields mirror what `timeline-dsl` uses when it stacks bars inside a
/// lane: the semantic `lane` declared in the DSL, the item's position in the
/// IR (`order`, used to break ties), and fractional-year coordinates.
/// `preferred_level` is a sub-row requested by an authoring or grouping tool.
#derive(Eq, Debug)
pub(all) struct Interval {
  id : String
  lane : String
  order : Int32
  start : Double
  end : Double
  preferred_level : Int32?
}

///|
/// The sub-row (`level`) an interval occupies inside its own lane.
#derive(Eq, Debug, ToJson)
pub(all) struct Placement {
  id : String
  level : Int32
}

///|
/// Raised when a fixture does not match `timeline-ir-subset-v2`.
#derive(Eq, Debug)
pub suberror FixtureError {
  FixtureError(String)
}

///|
/// The adapter name a fixture must declare.
pub let fixture_adapter : String = "timeline-ir-subset-v2"

///|
/// Baseline reproducing `timeline-dsl` #549 (`assign_bar_stack_levels` in
/// `crates/tdsl-render/src/layout.rs`): inside each lane, put every interval on
/// the lowest sub-row whose last interval has ended by its start.
///
/// The input must already be sorted by `(lane, start, end, order)`, which
/// within a lane is the body's `(start, end, index)` order. Keeping ordering at
/// the adapter boundary makes equal inputs produce equal output on every
/// backend. Intervals that only touch reuse the same sub-row, and `end` is
/// clamped to `end.max(start)` like the body does.
pub fn baseline_549(intervals : Array[Interval]) -> Array[Placement] {
  let level_ends : Map[String, Array[Double]] = Map([])
  let placements : Array[Placement] = []
  for interval in intervals {
    let ends = match level_ends.get(interval.lane) {
      Some(ends) => ends
      None => {
        let ends = []
        level_ends.set(interval.lane, ends)
        ends
      }
    }
    let end = if interval.end < interval.start {
      interval.start
    } else {
      interval.end
    }
    let mut level = 0
    while level < ends.length() && !(interval.start >= ends[level]) {
      level += 1
    }
    if level == ends.length() {
      ends.push(end)
    } else {
      ends[level] = end
    }
    placements.push(Placement::{ id: interval.id, level, })
  }
  placements
}

///|
/// Keep sub-rows supplied by an authoring or grouping tool. Intervals without
/// a preference go to sub-row 0.
pub fn preferred(intervals : Array[Interval]) -> Array[Placement] {
  intervals.map(interval => Placement::{
    id: interval.id,
    level: interval.preferred_level.unwrap_or(0),
  })
}

///|
pub fn sample_intervals() -> Array[Interval] {
  [
    Interval::{
      id: "alpha",
      lane: "main",
      order: 0,
      start: 0,
      end: 5,
      preferred_level: Some(0),
    },
    Interval::{
      id: "beta",
      lane: "main",
      order: 1,
      start: 2,
      end: 7,
      preferred_level: Some(1),
    },
    Interval::{
      id: "gamma",
      lane: "main",
      order: 2,
      start: 5,
      end: 9,
      preferred_level: Some(0),
    },
    Interval::{
      id: "delta",
      lane: "main",
      order: 3,
      start: 8,
      end: 11,
      preferred_level: Some(1),
    },
  ]
}

///|
/// `fixtures/intervals.json`, embedded at build time by the `pre-build` step
/// in `moon.pkg` so that every backend can read it without file system access.
pub fn sample_fixture_json() -> String {
  fixture_intervals_json
}

///|
/// Read a `timeline-ir-subset-v2` fixture.
///
/// Intervals are returned in file order: sorting is the adapter's job. Any
/// malformed field raises `FixtureError` instead of falling back to a default.
pub fn parse_fixture(text : StringView) -> Array[Interval] raise FixtureError {
  let json = @json.parse(text) catch {
    error => raise FixtureError("invalid JSON: \{error}")
  }
  guard json is Object(root) else {
    raise FixtureError("fixture must be an object")
  }
  match root.get("adapter") {
    Some(String(adapter)) if adapter == fixture_adapter => ()
    _ => raise FixtureError("adapter must be \"\{fixture_adapter}\"")
  }
  guard root.get("intervals") is Some(Array(items)) else {
    raise FixtureError("intervals must be an array")
  }
  let seen : Map[String, Unit] = Map([])
  let intervals : Array[Interval] = []
  for index, item in items {
    let path = "intervals[\{index}]"
    guard item is Object(fields) else {
      raise FixtureError("\{path} must be an object")
    }
    let id = string_field(fields, path, "id")
    if seen.contains(id) {
      raise FixtureError("\{path}.id \"\{id}\" is duplicated")
    }
    seen.set(id, ())
    let start = number_field(fields, path, "start")
    let end = number_field(fields, path, "end")
    if end < start {
      raise FixtureError("\{path}.end must not be before start")
    }
    let preferred_level = match fields.get("preferredLevel") {
      None | Some(Null) => None
      Some(_) => Some(non_negative_int_field(fields, path, "preferredLevel"))
    }
    intervals.push(Interval::{
      id,
      lane: string_field(fields, path, "lane"),
      order: non_negative_int_field(fields, path, "order"),
      start,
      end,
      preferred_level,
    })
  }
  intervals
}

///|
fn string_field(
  fields : Map[String, Json],
  path : String,
  name : String,
) -> String raise FixtureError {
  guard fields.get(name) is Some(String(value)) else {
    raise FixtureError("\{path}.\{name} must be a string")
  }
  value
}

///|
fn number_field(
  fields : Map[String, Json],
  path : String,
  name : String,
) -> Double raise FixtureError {
  guard fields.get(name) is Some(Number(value, ..)) &&
    !value.is_nan() &&
    !value.is_inf() else {
    raise FixtureError("\{path}.\{name} must be a finite number")
  }
  value
}

///|
fn non_negative_int_field(
  fields : Map[String, Json],
  path : String,
  name : String,
) -> Int32 raise FixtureError {
  guard fields.get(name) is Some(Number(value, ..)) &&
    value >= 0 &&
    value <= 2147483647 &&
    value == value.floor() else {
    raise FixtureError("\{path}.\{name} must be a non-negative integer")
  }
  value.to_int()
}

///|
/// Browser boundary: read a fixture already sorted by the JavaScript adapter
/// and return both layouts as JSON.
///
/// The result is `{"baseline_549": [...], "preferred": [...]}` with `{id, level}`
/// entries in input order, or `{"error": "..."}` when the fixture is invalid.
pub fn layouts_json(text : String) -> String {
  let result : Json = try parse_fixture(text) catch {
    FixtureError(message) => { "error": @json.to_json(message) }
  } noraise {
    intervals =>
      {
        "baseline_549": @json.to_json(baseline_549(intervals)),
        "preferred": @json.to_json(preferred(intervals)),
      }
  }
  result.stringify()
}
