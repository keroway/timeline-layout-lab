///|
test "baseline layout reuses a sub-row when intervals only touch" {
  let placements = @timeline-layout-lab.baseline_549(
    @timeline-layout-lab.sample_intervals(),
  )
  assert_eq(placements.map(placement => placement.level), [0, 1, 0, 1])
}

///|
test "baseline layout stacks each lane independently" {
  let intervals = @timeline-layout-lab.sample_intervals()
  intervals.push(@timeline-layout-lab.Interval::{
    id: "other",
    lane: "other",
    order: 4,
    start: 0.5,
    end: 4.25,
    preferred_level: None,
  })
  let placements = @timeline-layout-lab.baseline_549(intervals)
  assert_eq(placements.map(placement => placement.level), [0, 1, 0, 1, 0])
}

///|
test "preferred_first keeps wishes that do not collide" {
  let placements = @timeline-layout-lab.preferred_first(
    @timeline-layout-lab.sample_intervals(),
  )
  assert_eq(placements.map(placement => placement.level), [0, 1, 0, 1])
}

///|
test "fixture v2 is readable on every backend" {
  let intervals = @timeline-layout-lab.parse_fixture(
    @timeline-layout-lab.sample_fixture_json(),
  )
  assert_eq(intervals.map(interval => interval.id), [
    "alpha", "beta", "gamma", "delta", "epsilon", "zeta",
  ])
  assert_eq(intervals[4].lane, "side")
  assert_eq(intervals[4].start, 1.5)
  assert_eq(intervals[4].end, 6.25)
  assert_eq(intervals[4].preferred_level, None)
  assert_eq(intervals[5].preferred_level, None)
  assert_eq(intervals[2].preferred_level, Some(2))
  let levels = @timeline-layout-lab.baseline_549(intervals).map(placement => {
    placement.level
  })
  assert_eq(levels, [0, 1, 0, 1, 0, 1])
}

///|
test "browser boundary returns both layouts as JSON" {
  let input =
    #|{"adapter":"timeline-ir-subset-v2","intervals":[
    #|{"id":"a","lane":"l","order":0,"start":0,"end":5,"preferredLevel":0},
    #|{"id":"b","lane":"l","order":1,"start":2,"end":7,"preferredLevel":3}]}
  assert_eq(
    @timeline-layout-lab.layouts_json(input),
    "{\"baseline_549\":[{\"id\":\"a\",\"level\":0},{\"id\":\"b\",\"level\":1}],\"preferred_first\":[{\"id\":\"a\",\"level\":0},{\"id\":\"b\",\"level\":3}],\"longest_first\":[{\"id\":\"a\",\"level\":0},{\"id\":\"b\",\"level\":1}],\"incremental\":[{\"id\":\"a\",\"level\":0},{\"id\":\"b\",\"level\":1}]}",
  )
}

///|
fn fixture_with(interval : String) -> String {
  "{\"adapter\":\"timeline-ir-subset-v2\",\"intervals\":[\{interval}]}"
}

///|
fn parse_error(text : String) -> String {
  try @timeline-layout-lab.parse_fixture(text) catch {
    FixtureError(message) => message
  } noraise {
    _ => "no error"
  }
}

///|
test "invalid fixtures raise instead of defaulting to zero" {
  assert_eq(
    parse_error(
      fixture_with(
        "{\"id\":\"a\",\"lane\":\"l\",\"order\":0,\"start\":\"x\",\"end\":5}",
      ),
    ),
    "intervals[0].start must be a finite number",
  )
  assert_eq(
    parse_error(
      fixture_with("{\"id\":\"a\",\"order\":0,\"start\":0,\"end\":5}"),
    ),
    "intervals[0].lane must be a string",
  )
  assert_eq(
    parse_error(
      fixture_with(
        "{\"id\":\"a\",\"lane\":\"l\",\"order\":1.5,\"start\":0,\"end\":5}",
      ),
    ),
    "intervals[0].order must be a non-negative integer",
  )
  assert_eq(
    parse_error(
      fixture_with(
        "{\"id\":\"a\",\"lane\":\"l\",\"order\":0,\"start\":5,\"end\":1}",
      ),
    ),
    "intervals[0].end must not be before start",
  )
  assert_eq(
    parse_error(
      fixture_with(
        "{\"id\":\"a\",\"lane\":\"l\",\"order\":0,\"start\":0,\"end\":5,\"preferredLevel\":-1}",
      ),
    ),
    "intervals[0].preferredLevel must be a non-negative integer",
  )
  assert_eq(
    parse_error(
      fixture_with(
        "{\"id\":\"a\",\"lane\":\"l\",\"order\":0,\"start\":0,\"end\":5},{\"id\":\"a\",\"lane\":\"l\",\"order\":1,\"start\":0,\"end\":5}",
      ),
    ),
    "intervals[1].id \"a\" is duplicated",
  )
  assert_eq(
    parse_error("{\"adapter\":\"timeline-ir-subset-v1\",\"intervals\":[]}"),
    "adapter must be \"timeline-ir-subset-v2\"",
  )
  assert_eq(parse_error("not json").has_prefix("invalid JSON"), true)
  assert_true(@timeline-layout-lab.layouts_json("{}").has_prefix("{\"error\":"))
}
