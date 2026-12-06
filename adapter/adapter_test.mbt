///|
test "end_frac includes the whole last year, month or day" {
  assert_eq(
    @adapter.end_frac(1918, None, None),
    1918.0 + 11.0 / 12.0 + 30.0 / 365.25,
  )
  assert_eq(
    @adapter.end_frac(1945, Some(9), Some(2)),
    1945.0 + 8.0 / 12.0 + 1.0 / 365.25,
  )
  assert_eq(@adapter.start_frac(1939, Some(9), None), 1939.0 + 8.0 / 12.0)
}

///|
test "leap years follow the proleptic Gregorian calendar" {
  assert_eq(@adapter.days_in_month(2024, 2), 29)
  assert_eq(@adapter.days_in_month(1900, 2), 28)
  assert_eq(@adapter.days_in_month(2000, 2), 29)
  assert_eq(@adapter.days_in_month(-4, 2), 29)
  assert_eq(@adapter.days_in_month(2023, 2), 28)
  // Out-of-range days clamp to the month's last day, as in the body.
  assert_eq(
    @adapter.start_frac(2023, Some(2), Some(31)),
    @adapter.start_frac(2023, Some(2), Some(28)),
  )
}

///|
test "time of day is added to the start of the day" {
  let base = @adapter.start_frac(2024, Some(3), Some(4))
  assert_eq(
    @adapter.start_frac_with_second(
      2024,
      Some(3),
      Some(4),
      Some(13),
      Some(39),
      Some(15),
    ),
    base +
    13.0 / 24.0 / 365.25 +
    39.0 / 1440.0 / 365.25 +
    15.0 / 86400.0 / 365.25,
  )
  // With an hour the end is a point in time; without it, the end of the day.
  assert_eq(
    @adapter.end_frac_with_second(
      2024,
      Some(3),
      Some(4),
      Some(0),
      Some(0),
      None,
    ),
    base,
  )
  assert_eq(
    @adapter.end_frac_with_second(2024, Some(3), Some(4), None, None, None),
    base,
  )
  assert_eq(
    @adapter.end_frac_with_second(2024, Some(3), None, None, None, None),
    @adapter.start_frac(2024, Some(3), Some(31)),
  )
}

///|
/// timeline-dsl `touching_spans_share_base_row_without_expansion`: the first
/// span ends at 20-01-01 00:00 and the second starts there.
test "IR with time precision converts to touching intervals" {
  let ir =
    #|{"meta":{},"lanes":[],"items":[
    #|{"type":"span","id":"s1","lane":"x","start":10,"end":20,"label":"S1",
    #| "end_month":1,"end_day":1,"end_hour":0,"end_minute":0},
    #|{"type":"span","id":"s2","lane":"x","start":20,"end":30,"label":"S2",
    #| "start_month":1,"start_day":1,"start_hour":0,"start_minute":0}]}
  let intervals = @adapter.ir_to_intervals(ir)
  assert_eq(intervals.map(interval => interval.end), [
    20.0,
    30.0 + 11.0 / 12.0 + 30.0 / 365.25,
  ])
  assert_eq(intervals[1].start, 20.0)
  assert_eq(@lab.baseline_549(intervals).map(placement => placement.level), [
    0, 0,
  ])
}

///|
test "events are dropped but keep their IR position as order" {
  let ir =
    #|{"items":[
    #|{"type":"event","id":"e","lane":"b","time":1950},
    #|{"type":"event_range","id":"r","lane":"b","start":1939,"end":1945,
    #| "start_month":9,"start_day":1,"end_month":9,"end_day":2,"start_offset_minutes":540},
    #|{"type":"span","id":"late","lane":"a","start":1990,"end":1980},
    #|{"type":"span","id":"early","lane":"a","start":1900,"end":1910,"tags":["x"]}]}
  let intervals = @adapter.ir_to_intervals(ir)
  // Sorted by (lane, start, end, order).
  assert_eq(intervals.map(interval => interval.id), ["early", "late", "r"])
  assert_eq(intervals.map(interval => interval.order), [3, 2, 1])
  // end.max(start), as in the body's bar_interval.
  assert_eq(intervals[1].end, intervals[1].start)
  assert_eq(intervals[2].start, 1939.0 + 8.0 / 12.0)
  assert_eq(intervals[2].end, 1945.0 + 8.0 / 12.0 + 1.0 / 365.25)
}

///|
fn ir_error(text : String) -> String {
  try @adapter.ir_to_intervals(text) catch {
    IrError(message) => message
  } noraise {
    _ => "no error"
  }
}

///|
test "malformed IR raises instead of guessing" {
  assert_eq(ir_error("{}"), "IR must be an object with an items array")
  assert_eq(
    ir_error(
      "{\"items\":[{\"id\":\"s\",\"lane\":\"x\",\"start\":1,\"end\":2}]}",
    ),
    "items[0].type must be span, event_range or event",
  )
  assert_eq(
    ir_error(
      "{\"items\":[{\"type\":\"span\",\"id\":\"s\",\"lane\":\"x\",\"start\":1.5,\"end\":2}]}",
    ),
    "items[0].start must be an integer year",
  )
  assert_eq(
    ir_error(
      "{\"items\":[{\"type\":\"span\",\"id\":\"s\",\"lane\":\"x\",\"start\":1,\"end\":1e20}]}",
    ),
    "items[0].end must be an integer year",
  )
  assert_eq(
    ir_error(
      "{\"items\":[{\"type\":\"span\",\"id\":\"s\",\"lane\":\"x\",\"start\":1,\"end\":2,\"end_month\":300}]}",
    ),
    "items[0].end_month must be an integer in 0..=255",
  )
}

///|
test "fixture_json round-trips through parse_fixture" {
  let ir =
    #|{"items":[
    #|{"type":"span","id":"a","lane":"x","start":-206,"end":220},
    #|{"type":"event_range","id":"b","lane":"x","start":184,"end":204,
    #| "start_month":2,"start_day":29,"start_hour":12}]}
  let intervals = @adapter.ir_to_intervals(ir)
  let text = @adapter.fixture_json(intervals, [("source", "inline \"test\"")])
  assert_eq(@lab.parse_fixture(text), intervals)
  assert_true(text.contains("\"meta\": {\"source\":\"inline \\\"test\\\"\"}"))
  assert_eq(@lab.parse_fixture(@adapter.fixture_json([], [])), [])
}
