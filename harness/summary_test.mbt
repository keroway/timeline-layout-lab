///|
fn decide(
  deep_lanes : Int32,
  baseline : Double,
  candidate : Double,
  extra : Int32,
) -> @harness.Verdict {
  @harness.verdict(
    deep_lanes~,
    baseline_mean=baseline,
    candidate_mean=candidate,
    candidate_edit_extra_rows_max=extra,
  )
}

///|
test "verdict applies the decision table top row first" {
  debug_inspect(decide(19, 1.0, 0.0, 0), content="TooSmall")
  debug_inspect(decide(20, 10.0 / 60.0, 7.0 / 60.0, 1), content="Propose")
  debug_inspect(decide(20, 1.0, 0.701, 0), content="Reject")
  debug_inspect(decide(20, 1.0, 0.1, 2), content="Reject")
  debug_inspect(decide(20, 0.0, 0.0, 0), content="Reject")
}

///|
test "corpus summary has the decision and one totals row per strategy and group" {
  let text = @harness.corpus_summary()
  assert_true(text.contains("| 判定表の該当行 |"))
  let rows = text
    .split("\n")
    .filter(line => line.has_prefix("| baseline_549 |"))
    .to_array()
  assert_eq(rows.length(), 3)
}
