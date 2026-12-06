///|
/// Treat `preferred_level` as a constrained wish (#8).
///
/// Inside each lane, intervals with a non-negative `preferred_level` are
/// placed first, in input order, on that sub-row when nothing placed there collides with them.
/// Then the rest — intervals without a preference (a negative level counts as
/// none) and those whose wish collided — go, in input order, to the lowest
/// sub-row with no collision. `end` is clamped to `end.max(start)`.
///
/// The input must be sorted by `(lane, start, end, order)`. Without any
/// preference this is exactly `baseline_549` (touching intervals share a
/// sub-row; a zero-length interval strictly inside another does not). No two
/// intervals in the same lane and sub-row ever collide.
pub fn preferred_first(intervals : Array[Interval]) -> Array[Placement] {
  let levels : Array[Int32] = Array::make(intervals.length(), -1)
  let lanes = Lanes::new()
  for index, interval in intervals {
    guard interval.preferred_level is Some(wish) && wish >= 0 else { continue }
    let rows = lanes.rows(interval.lane)
    if rows.free(wish, interval) {
      rows.place(wish, interval)
      levels[index] = wish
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
