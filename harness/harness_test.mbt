///|
/// Acceptance for #7: on every fixture (hand-written, ported and corpus), a
/// lane made only of positive-length intervals gets exactly as many rows from
/// `baseline_549` as its maximum overlap, the minimum any valid layout needs.
test "baseline rows equal the maximum overlap on positive-length lanes" {
  let mut checked = 0
  for entry in @harness.fixtures() {
    let (name, text) = entry
    let intervals = @lab.parse_fixture(text)
    let rows = @lab.rows_by_lane(intervals, @lab.baseline_549(intervals))
    let bounds = @lab.max_overlap_by_lane(intervals)
    for index, row in rows {
      let (lane, used) = row
      let positive = intervals.all(interval => {
        interval.lane != lane || interval.end > interval.start
      })
      if positive {
        assert_eq(bounds[index].0, lane)
        assert_eq(used, bounds[index].1, msg="\{name} lane \{lane}")
        checked += 1
      }
    }
  }
  assert_true(checked >= 20, msg="only \{checked} lanes checked")
}

///|
test "report has one row per fixture and strategy" {
  let lines = @harness.markdown_report().split("\n").to_array()
  let expected = @harness.fixtures().length() * @lab.strategies().length()
  // Header, separator, rows and the trailing empty string.
  assert_eq(lines.length(), expected + 3)
  assert_true(
    lines
    .iter()
    .any(line => {
      line.has_prefix("| corpus/japanese_history.json | baseline_549 |")
    }),
  )
}

///|
test "no strategy overlaps on any fixture" {
  for entry in @harness.fixtures() {
    let (name, text) = entry
    let intervals = @lab.parse_fixture(text)
    for strategy in @lab.strategies() {
      let m = @lab.evaluate(
        intervals,
        strategy,
        @lab.perturbations(intervals, 1, 3),
      )
      assert_eq(m.overlaps, 0, msg="\{name} \{strategy.name}")
    }
  }
}
