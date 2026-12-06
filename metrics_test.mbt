///|
fn bar(
  id : String,
  lane : String,
  order : Int32,
  start : Double,
  end : Double,
  preferred_level : Int32?,
) -> @timeline-layout-lab.Interval {
  { id, lane, order, start, end, preferred_level, }
}

///|
test "metrics count rows, bounds, overlaps, misses and inversions" {
  // Sorted by (lane, start, end, order). In lane a, the long interval comes
  // second and goes to sub-row 1 under the baseline, below both the short one
  // and the zero-length one on sub-row 0: two inversions.
  let intervals = [
    bar("short", "a", 0, 0, 2, Some(1)),
    bar("long", "a", 1, 1, 10, Some(0)),
    bar("point", "a", 2, 5, 5, None),
    bar("solo", "b", 3, 0, 1, None),
  ]
  let baseline = @timeline-layout-lab.evaluate(
    intervals,
    @timeline-layout-lab.Strategy::stateless(
      "baseline_549", @timeline-layout-lab.baseline_549,
    ),
    [],
  )
  assert_eq(baseline.intervals, 4)
  // a: short 0, long 1, point 0 (short ended at 2) -> 2 rows; b: 1 row.
  assert_eq(baseline.rows, 3)
  assert_eq(baseline.lower_bound, 3)
  assert_eq(baseline.zero_length, 1)
  assert_eq(baseline.overlaps, 0)
  assert_eq(baseline.with_preference, 2)
  assert_eq(baseline.preference_misses, 2)
  assert_eq(baseline.inversions, 2)
  // preferred_first: short -> 1 and long -> 0 as wished; point [5,5) lies
  // strictly inside long, so it goes to row 1 next to short.
  let preferred = @timeline-layout-lab.evaluate(
    intervals,
    @timeline-layout-lab.Strategy::stateless(
      "preferred_first", @timeline-layout-lab.preferred_first,
    ),
    [],
  )
  assert_eq(preferred.rows, 3)
  assert_eq(preferred.preference_misses, 0)
  assert_eq(preferred.overlaps, 0)
  assert_eq(preferred.inversions, 0)
}

///|
test "edit stability counts other intervals whose sub-row changed" {
  let intervals = [bar("x", "a", 0, 2, 6, None), bar("y", "a", 1, 4, 8, None)]
  // Adding w = [0, 3) before x: the baseline puts w at 0, x at 1 (2 < 3) and
  // y at 0 (4 >= 3), so both x and y move.
  let added : @timeline-layout-lab.Perturbation = {
    kind: Add,
    target: "w",
    intervals: [bar("w", "a", 2, 0, 3, None), intervals[0], intervals[1]],
  }
  let removed : @timeline-layout-lab.Perturbation = {
    kind: Remove,
    target: "x",
    intervals: [intervals[1]],
  }
  let m = @timeline-layout-lab.evaluate(
    intervals,
    @timeline-layout-lab.Strategy::stateless(
      "baseline_549", @timeline-layout-lab.baseline_549,
    ),
    [added, removed],
  )
  assert_eq(m.perturbations, 2)
  // added: x 0 -> 1, y 1 -> 0 (2 moved); removed: y 1 -> 0 (1 moved).
  assert_eq(m.moved_total, 3)
  assert_eq(m.moved_max, 2)
}

///|
test "strategies list starts with the baseline" {
  let names = @timeline-layout-lab.strategies().map(strategy => strategy.name)
  assert_eq(names, [
    "baseline_549", "preferred_first", "longest_first", "incremental",
  ])
}
