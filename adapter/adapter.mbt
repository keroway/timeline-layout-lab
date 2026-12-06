///|
/// Raised when a `tdsl build` IR JSON cannot be converted.
#derive(Eq, Debug)
pub suberror IrError {
  IrError(String)
}

///|
/// Last day of `(year, month)` in the proleptic Gregorian calendar.
///
/// Port of `days_in_month` in `timeline-dsl/crates/tdsl-core/src/ir.rs`.
pub fn days_in_month(year : Int64, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 =>
      if (year % 4L == 0L && year % 100L != 0L) || year % 400L == 0L {
        29
      } else {
        28
      }
    _ => 31
  }
}

///|
fn clamp(value : Int32, low : Int32, high : Int32) -> Int32 {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
/// Port of `start_frac` in `timeline-dsl/crates/tdsl-core/src/ir.rs`: a missing
/// month or day means the first month or day.
pub fn start_frac(year : Int64, month : Int32?, day : Int32?) -> Double {
  let m = clamp(month.unwrap_or(1), 1, 12)
  let d = clamp(day.unwrap_or(1), 1, days_in_month(year, m))
  year.to_double() + (m - 1).to_double() / 12.0 + (d - 1).to_double() / 365.25
}

///|
/// Port of `end_frac` in `timeline-dsl/crates/tdsl-core/src/ir.rs`: a missing
/// month means December and a missing day means the month's last day, so a
/// bare year ends on its own 31 December (not at the next year's start).
pub fn end_frac(year : Int64, month : Int32?, day : Int32?) -> Double {
  let m = clamp(month.unwrap_or(12), 1, 12)
  let last_day = days_in_month(year, m)
  let d = clamp(day.unwrap_or(last_day), 1, last_day)
  year.to_double() + (m - 1).to_double() / 12.0 + (d - 1).to_double() / 365.25
}

///|
/// Port of `start_frac_with_second` in
/// `timeline-dsl/crates/tdsl-render/src/layout.rs`. The additions are in the
/// same order as the body so the result is bit-identical.
pub fn start_frac_with_second(
  year : Int64,
  month : Int32?,
  day : Int32?,
  hour : Int32?,
  minute : Int32?,
  second : Int32?,
) -> Double {
  start_frac(year, month, day) +
  hour.unwrap_or(0).min(23).to_double() / 24.0 / 365.25 +
  minute.unwrap_or(0).min(59).to_double() / 1440.0 / 365.25 +
  second.unwrap_or(0).min(59).to_double() / 86400.0 / 365.25
}

///|
/// Port of `end_frac_with_second` in
/// `timeline-dsl/crates/tdsl-render/src/layout.rs`: with an hour the end is a
/// point in time, otherwise it is the end of the given year, month or day.
pub fn end_frac_with_second(
  year : Int64,
  month : Int32?,
  day : Int32?,
  hour : Int32?,
  minute : Int32?,
  second : Int32?,
) -> Double {
  match hour {
    Some(_) => start_frac_with_second(year, month, day, hour, minute, second)
    None => end_frac(year, month, day)
  }
}

///|
fn integer(value : Double) -> Bool {
  !value.is_nan() && !value.is_inf() && value == value.floor()
}

///|
fn year_field(
  fields : Map[String, Json],
  path : String,
  name : String,
) -> Int64 raise IrError {
  // Stay within the exactly representable integers so `to_int64` never
  // saturates an out-of-range year into a wrong but valid-looking one.
  guard fields.get(name) is Some(Number(value, ..)) &&
    integer(value) &&
    value.abs() <= 9007199254740991.0 else {
    raise IrError("\{path}.\{name} must be an integer year")
  }
  value.to_int64()
}

///|
/// An optional `u8` field (`start_month`, `end_hour`, ...). `null` and a
/// missing key both mean "not given".
fn u8_field(
  fields : Map[String, Json],
  path : String,
  name : String,
) -> Int32? raise IrError {
  match fields.get(name) {
    None | Some(Null) => None
    Some(Number(value, ..)) if integer(value) && value >= 0 && value <= 255 =>
      Some(value.to_int())
    _ => raise IrError("\{path}.\{name} must be an integer in 0..=255")
  }
}

///|
fn string_field(
  fields : Map[String, Json],
  path : String,
  name : String,
) -> String raise IrError {
  guard fields.get(name) is Some(String(value)) else {
    raise IrError("\{path}.\{name} must be a string")
  }
  value
}

///|
/// Convert the IR JSON printed by `tdsl build` into fixture v2 intervals.
///
/// Only `span` and `event_range` items become intervals (the body stacks only
/// bars); `event` items are dropped but still count for `order`, which is the
/// index in `items[]`. Coordinates follow the body's `bar_interval`, including
/// `end.max(start)`. The result is sorted by the adapter contract
/// `(lane, start, end, order)`. The IR is only read, never written.
pub fn ir_to_intervals(text : StringView) -> Array[@lab.Interval] raise IrError {
  let json = @json.parse(text) catch {
    error => raise IrError("invalid JSON: \{error}")
  }
  guard json is Object(root) && root.get("items") is Some(Array(items)) else {
    raise IrError("IR must be an object with an items array")
  }
  let intervals : Array[@lab.Interval] = []
  for index, item in items {
    let path = "items[\{index}]"
    guard item is Object(fields) else {
      raise IrError("\{path} must be an object")
    }
    match fields.get("type") {
      Some(String("span" | "event_range")) => ()
      Some(String("event")) => continue
      _ => raise IrError("\{path}.type must be span, event_range or event")
    }
    let start = start_frac_with_second(
      year_field(fields, path, "start"),
      u8_field(fields, path, "start_month"),
      u8_field(fields, path, "start_day"),
      u8_field(fields, path, "start_hour"),
      u8_field(fields, path, "start_minute"),
      u8_field(fields, path, "start_second"),
    )
    let end = end_frac_with_second(
      year_field(fields, path, "end"),
      u8_field(fields, path, "end_month"),
      u8_field(fields, path, "end_day"),
      u8_field(fields, path, "end_hour"),
      u8_field(fields, path, "end_minute"),
      u8_field(fields, path, "end_second"),
    )
    intervals.push(@lab.Interval::{
      id: string_field(fields, path, "id"),
      lane: string_field(fields, path, "lane"),
      order: index,
      start,
      end: end.max(start),
      preferred_level: None,
    })
  }
  intervals.sort_by(@lab.compare_intervals)
  intervals
}

///|
/// Serialize intervals as a `timeline-ir-subset-v2` fixture, one interval per
/// line so corpus diffs stay readable. `meta` records where the data came from.
pub fn fixture_json(
  intervals : Array[@lab.Interval],
  meta : Array[(String, String)],
) -> String {
  let meta_json : Map[String, Json] = Map([])
  for entry in meta {
    meta_json.set(entry.0, Json::string(entry.1))
  }
  let rows = intervals.map(interval => {
    let row : Map[String, Json] = Map([])
    row.set("id", Json::string(interval.id))
    row.set("lane", Json::string(interval.lane))
    row.set("order", Json::number(interval.order.to_double()))
    row.set("start", Json::number(interval.start))
    row.set("end", Json::number(interval.end))
    if interval.preferred_level is Some(level) {
      row.set("preferredLevel", Json::number(level.to_double()))
    }
    "    " + Json::object(row).stringify()
  })
  let header = [
    "{",
    "  \"adapter\": \{Json::string(@lab.fixture_adapter).stringify()},",
    "  \"ordering\": [\"lane\", \"start\", \"end\", \"order\"],",
    "  \"meta\": \{Json::object(meta_json).stringify()},",
    "  \"intervals\": [",
  ]
  let body = if rows.is_empty() { [] } else { [rows.join(",\n")] }
  (header + body + ["  ]", "}", ""]).join("\n")
}
