///|
/// Place the longest intervals first (#9).
///
/// Inside each lane, intervals are taken by length, longest first (ties by
/// `order`), and each goes to the lowest sub-row with no collision. Long bars
/// claim the top rows, so short edits to short bars rarely move them. The row
/// count may exceed the minimum that `baseline_549` reaches; `just report`
/// shows the difference. `end` is clamped to `end.max(start)`.
pub fn longest_first(intervals : Array[Interval]) -> Array[Placement] {
  let indices = Array::makei(intervals.length(), index => index)
  indices.sort_by((left, right) => {
    let a = intervals[left]
    let b = intervals[right]
    let by_length = (clamped_end(b) - b.start).compare(clamped_end(a) - a.start)
    if by_length != 0 {
      by_length
    } else {
      a.order.compare(b.order)
    }
  })
  let lanes = Lanes::new()
  let levels = Array::make(intervals.length(), 0)
  for index in indices {
    let interval = intervals[index]
    let rows = lanes.rows(interval.lane)
    let level = rows.lowest_free(interval)
    rows.place(level, interval)
    levels[index] = level
  }
  intervals.mapi((index, interval) => Placement::{
    id: interval.id,
    level: levels[index],
  })
}

///|
/// Re-layout after an edit, keeping the previous sub-rows (#9).
///
/// Intervals whose id appears in `previous` are placed first, in input order,
/// on their previous sub-row when nothing placed there collides with them
/// (an edit such as an extension can make two kept intervals collide; the
/// later one in input order then moves). Every other interval — new ones and
/// the displaced — goes, in input order, to the lowest free sub-row.
///
/// With no previous placements this is `baseline_549` (the input must be
/// sorted by `(lane, start, end, order)`). `end` is clamped to
/// `end.max(start)`.
pub fn incremental(
  intervals : Array[Interval],
  previous : Array[Placement],
) -> Array[Placement] {
  let previous_levels : Map[String, Int32] = Map([])
  for placement in previous {
    previous_levels.set(placement.id, placement.level)
  }
  let lanes = Lanes::new()
  let levels = Array::make(intervals.length(), -1)
  for index, interval in intervals {
    guard previous_levels.get(interval.id) is Some(level) && level >= 0 else {
      continue
    }
    let rows = lanes.rows(interval.lane)
    if rows.free(level, interval) {
      rows.place(level, interval)
      levels[index] = level
    }
  }
  for index, interval in intervals {
    if levels[index] >= 0 {
      continue
    }
    let rows = lanes.rows(interval.lane)
    let level = rows.lowest_free(interval)
    rows.place(level, interval)
    levels[index] = level
  }
  intervals.mapi((index, interval) => Placement::{
    id: interval.id,
    level: levels[index],
  })
}
