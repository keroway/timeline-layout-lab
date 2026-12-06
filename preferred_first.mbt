///|
/// `end` clamped to `end.max(start)`, as `baseline_549` does.
fn clamped_end(interval : Interval) -> Double {
  if interval.end < interval.start {
    interval.start
  } else {
    interval.end
  }
}

///|
fn collides(left : Interval, right : Interval) -> Bool {
  left.start < clamped_end(right) && right.start < clamped_end(left)
}

///|
/// Sub-rows of one lane, keyed by level. Only levels in use are stored, so a
/// far-away wish (e.g. level 2147483647) costs one entry, not that many rows.
priv struct Rows {
  by_level : Map[Int32, Array[Interval]]
}

///|
fn Rows::free(self : Rows, level : Int32, interval : Interval) -> Bool {
  match self.by_level.get(level) {
    Some(row) => !row.iter().any(placed => collides(placed, interval))
    None => true
  }
}

///|
/// The lowest sub-row where `interval` collides with nothing. At most
/// `by_level.length()` rows can be occupied below it, so the loop ends.
fn Rows::lowest_free(self : Rows, interval : Interval) -> Int32 {
  let mut level = 0
  while !self.free(level, interval) {
    level += 1
  }
  level
}

///|
fn Rows::place(self : Rows, level : Int32, interval : Interval) -> Unit {
  match self.by_level.get(level) {
    Some(row) => row.push(interval)
    None => self.by_level.set(level, [interval])
  }
}

///|
/// Treat `preferred_level` as a constrained wish (#8).
///
/// Inside each lane, intervals with a non-negative `preferred_level` are
/// placed first, in
/// input order, on that sub-row when nothing placed there collides with them.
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
  let lanes : Map[String, Rows] = Map([])
  let rows_of = (lane : String) => {
    match lanes.get(lane) {
      Some(rows) => rows
      None => {
        let rows = { by_level: Map([]), }
        lanes.set(lane, rows)
        rows
      }
    }
  }
  for index, interval in intervals {
    guard interval.preferred_level is Some(wish) && wish >= 0 else { continue }
    let rows = rows_of(interval.lane)
    if rows.free(wish, interval) {
      rows.place(wish, interval)
      levels[index] = wish
    }
  }
  for index, interval in intervals {
    if levels[index] >= 0 {
      continue
    }
    let rows = rows_of(interval.lane)
    let level = rows.lowest_free(interval)
    rows.place(level, interval)
    levels[index] = level
  }
  intervals.mapi((index, interval) => Placement::{
    id: interval.id,
    level: levels[index],
  })
}
