///|
fn levels_of(fixture : String) -> Array[Int32] raise {
  @timeline-layout-lab.baseline_549(@timeline-layout-lab.parse_fixture(fixture)).map(placement => {
      placement.level
    },
  )
}

///|
/// timeline-dsl `overlapping_spans_stack_and_expand_lane_height`.
test "baseline matches body: overlapping spans stack" {
  assert_eq(levels_of(overlapping_spans_json), [0, 1])
}

///|
/// timeline-dsl `vertical_overlap_stacking_expands_lane_width`.
test "baseline matches body: overlapping event ranges stack" {
  assert_eq(levels_of(vertical_overlap_json), [0, 1])
}

///|
/// timeline-dsl `touching_spans_share_base_row_without_expansion`.
test "baseline matches body: touching spans share a sub-row" {
  assert_eq(levels_of(touching_spans_json), [0, 0])
}

///|
fn interval(
  id : String,
  lane : String,
  order : Int32,
  start : Double,
  end : Double,
) -> @timeline-layout-lab.Interval {
  @timeline-layout-lab.Interval::{
    id,
    lane,
    order,
    start,
    end,
    preferred_level: None,
  }
}

///|
/// Zero-length intervals fall outside "rows == max overlap": `[0,2)` and
/// `[1,1)` never overlap as half-open intervals, yet the body uses two rows.
test "baseline matches body on zero-length intervals" {
  let placements = @timeline-layout-lab.baseline_549([
    interval("a", "x", 0, 0, 2),
    interval("b", "x", 1, 1, 1),
  ])
  assert_eq(placements.map(placement => placement.level), [0, 1])
}

///|
/// The body clamps `end` to `end.max(start)`; the inverted interval behaves as
/// a zero-length one and does not block the next interval at its start.
test "baseline clamps an inverted end to the start" {
  let placements = @timeline-layout-lab.baseline_549([
    interval("a", "x", 0, 5, 1),
    interval("b", "x", 1, 5, 8),
  ])
  assert_eq(placements.map(placement => placement.level), [0, 0])
}

///|
/// Deterministic pseudo-random intervals with positive length, sorted the way
/// an adapter must sort them: `(lane, start, end, order)`.
fn random_intervals(
  seed : Int32,
  count : Int32,
) -> Array[@timeline-layout-lab.Interval] {
  let mut state = seed
  let next = bound => {
    state = (state * 1103515245 + 12345) & 0x7fffffff
    state % bound
  }
  let lanes = ["a", "b", "c"]
  let intervals = []
  for order in 0..<count {
    let lane = lanes[next(lanes.length())]
    let start = next(400).to_double() / 4.0
    let length = (next(80) + 1).to_double() / 4.0
    intervals.push(interval("i\{order}", lane, order, start, start + length))
  }
  intervals.sort_by((left, right) => {
    if left.lane != right.lane {
      return if left.lane < right.lane { -1 } else { 1 }
    }
    if left.start != right.start {
      return left.start.compare(right.start)
    }
    if left.end != right.end {
      return left.end.compare(right.end)
    }
    left.order.compare(right.order)
  })
  intervals
}

///|
/// Maximum number of half-open intervals covering one point.
fn max_overlap(intervals : Array[@timeline-layout-lab.Interval]) -> Int32 {
  let mut best = 0
  for probe in intervals {
    let mut covering = 0
    for other in intervals {
      if other.start <= probe.start && probe.start < other.end {
        covering += 1
      }
    }
    if covering > best {
      best = covering
    }
  }
  best
}

///|
test "baseline invariants hold on positive-length intervals" {
  for seed in 1..<=20 {
    let intervals = random_intervals(seed, 60)
    let placements = @timeline-layout-lab.baseline_549(intervals)
    for lane in ["a", "b", "c"] {
      let in_lane = []
      let levels = []
      for index, placed in intervals {
        if placed.lane == lane {
          in_lane.push(placed)
          levels.push(placements[index].level)
        }
      }
      // Same lane and same sub-row never overlap.
      for i in 0..<in_lane.length() {
        for j in (i + 1)..<in_lane.length() {
          if levels[i] == levels[j] {
            assert_false(
              in_lane[i].start < in_lane[j].end &&
              in_lane[j].start < in_lane[i].end,
              msg="seed \{seed}: \{in_lane[i].id} overlaps \{in_lane[j].id}",
            )
          }
        }
      }
      // Greedy by start order is optimal for interval graphs.
      let rows = levels.fold(init=0, (acc, level) => {
        if level + 1 > acc {
          level + 1
        } else {
          acc
        }
      })
      assert_eq(rows, max_overlap(in_lane), msg="seed \{seed} lane \{lane}")
    }
  }
}
