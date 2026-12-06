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

///|
test "demo_json shows every strategy and highlights what an edit moved" {
  guard @json.parse(@harness.demo_json("corpus/japanese_history.json", 0))
    is Object(result) else {
    fail("not an object")
  }
  assert_true(
    result.get("fixture") is Some(String("corpus/japanese_history.json")),
  )
  assert_true(result.get("perturbation") is Some(Number(0, ..)))
  guard result.get("strategies") is Some(Array(strategies)) else {
    fail("no strategies")
  }
  assert_eq(strategies.length(), @lab.strategies().length())
  guard strategies[0] is Object(baseline) &&
    baseline.get("moved") is Some(Array(moved)) else {
    fail("no moved list")
  }
  // perturb-add-1 pushes later spans of the jidai lane down under the
  // baseline; the edited interval itself is not listed.
  assert_true(moved.length() > 0)
  assert_false(moved.iter().any(id => id is String("perturb-add-1")))
}

///|
test "demo_json falls back to the first fixture and no edit" {
  guard @json.parse(@harness.demo_json("missing.json", 99)) is Object(result) else {
    fail("not an object")
  }
  assert_true(
    result.get("fixture") is Some(String("baseline-549/overlapping-spans.json")),
  )
  assert_true(result.get("perturbation") is Some(Number(-1, ..)))
}
