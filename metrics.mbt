///|
/// A layout strategy: placements in input order, one per interval.
pub type Strategy = (Array[Interval]) -> Array[Placement]

///|
/// Every strategy under comparison, by name. The harness, `just compare` and
/// `just report` iterate this list, so a new strategy only needs to be added
/// here. `baseline_549` comes first: it is the reference for `rows` deltas.
pub fn strategies() -> Array[(String, Strategy)] {
  [("baseline_549", baseline_549), ("preferred_first", preferred_first)]
}

///|
/// Metrics of one strategy on one fixture. Definitions: `docs/metrics.md`.
#derive(Eq, Debug)
pub(all) struct Metrics {
  /// Number of intervals.
  intervals : Int32
  /// Sum over lanes of the sub-rows used (`max level + 1`).
  rows : Int32
  /// Sum over lanes of the maximum number of half-open intervals covering one
  /// point: no valid layout uses fewer rows than this when every interval has
  /// a positive length.
  lower_bound : Int32
  /// Intervals with `end <= start`; lanes holding one may need more rows than
  /// `lower_bound`.
  zero_length : Int32
  /// Pairs in the same lane and sub-row with `a.start < b.end && b.start <
  /// a.end`. A zero-length interval strictly inside another counts, since the
  /// bars collide when drawn. A valid layout has none.
  overlaps : Int32
  /// Number of perturbations evaluated for edit stability.
  perturbations : Int32
  /// Intervals other than the edited one whose sub-row changed, summed over
  /// all perturbations (divide by `perturbations` for the mean).
  moved_total : Int32
  /// The largest such count for a single perturbation.
  moved_max : Int32
  /// Intervals with a `preferred_level`.
  with_preference : Int32
  /// Intervals with a `preferred_level` that were placed elsewhere.
  preference_misses : Int32
  /// Pairs in the same lane where the longer interval is on a lower sub-row
  /// (larger level) than the shorter one.
  inversions : Int32
}

///|
fn lanes_in_order(intervals : Array[Interval]) -> Array[String] {
  let lanes : Array[String] = []
  for interval in intervals {
    if !lanes.contains(interval.lane) {
      lanes.push(interval.lane)
    }
  }
  lanes
}

///|
/// Rows used in each lane (`max level + 1`), lanes in first-appearance order.
pub fn rows_by_lane(
  intervals : Array[Interval],
  placements : Array[Placement],
) -> Array[(String, Int32)] {
  lanes_in_order(intervals).map(lane => {
    let mut rows = 0
    for index, interval in intervals {
      if interval.lane == lane {
        rows = rows.max(placements[index].level + 1)
      }
    }
    (lane, rows)
  })
}

///|
/// Maximum number of half-open intervals covering one point, per lane, in
/// first-appearance order. Zero-length intervals cover no point.
pub fn max_overlap_by_lane(
  intervals : Array[Interval],
) -> Array[(String, Int32)] {
  lanes_in_order(intervals).map(lane => {
    let in_lane = intervals.filter(interval => interval.lane == lane)
    let mut best = 0
    // The maximum is reached at some interval's start.
    for probe in in_lane {
      let mut covering = 0
      for other in in_lane {
        if other.start <= probe.start && probe.start < other.end {
          covering += 1
        }
      }
      best = best.max(covering)
    }
    (lane, best)
  })
}

///|
fn overlap(left : Interval, right : Interval) -> Bool {
  left.start < right.end && right.start < left.end
}

///|
fn length(interval : Interval) -> Double {
  interval.end - interval.start
}

///|
/// Sub-rows of the intervals other than `target` whose level differs between
/// two layouts, matched by id.
fn moved(
  before : Array[Interval],
  before_placements : Array[Placement],
  after_placements : Array[Placement],
  target : String,
) -> Int32 {
  let levels : Map[String, Int32] = Map([])
  for placement in after_placements {
    levels.set(placement.id, placement.level)
  }
  let mut count = 0
  for index, interval in before {
    if interval.id != target &&
      levels.get(interval.id) is Some(level) &&
      level != before_placements[index].level {
      count += 1
    }
  }
  count
}

///|
/// Evaluate `strategy` on `intervals`, and its edit stability over
/// `perturbations` of the same intervals.
pub fn evaluate(
  intervals : Array[Interval],
  strategy : Strategy,
  perturbations : Array[Perturbation],
) -> Metrics {
  let placements = strategy(intervals)
  let mut rows = 0
  for entry in rows_by_lane(intervals, placements) {
    rows += entry.1
  }
  let mut lower_bound = 0
  for entry in max_overlap_by_lane(intervals) {
    lower_bound += entry.1
  }
  let mut zero_length = 0
  let mut with_preference = 0
  let mut preference_misses = 0
  let mut overlaps = 0
  let mut inversions = 0
  for i, left in intervals {
    if left.end <= left.start {
      zero_length += 1
    }
    if left.preferred_level is Some(level) {
      with_preference += 1
      if placements[i].level != level {
        preference_misses += 1
      }
    }
    for j in (i + 1)..<intervals.length() {
      let right = intervals[j]
      if left.lane != right.lane {
        continue
      }
      let (left_level, right_level) = (placements[i].level, placements[j].level)
      if left_level == right_level && overlap(left, right) {
        overlaps += 1
      }
      if (length(left) > length(right) && left_level > right_level) ||
        (length(right) > length(left) && right_level > left_level) {
        inversions += 1
      }
    }
  }
  let mut moved_total = 0
  let mut moved_max = 0
  for perturbation in perturbations {
    let count = moved(
      intervals,
      placements,
      strategy(perturbation.intervals),
      perturbation.target,
    )
    moved_total += count
    moved_max = moved_max.max(count)
  }
  {
    intervals: intervals.length(),
    rows,
    lower_bound,
    zero_length,
    overlaps,
    perturbations: perturbations.length(),
    moved_total,
    moved_max,
    with_preference,
    preference_misses,
    inversions,
  }
}
