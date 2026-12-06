///|
fn collides(left : Interval, right : Interval) -> Bool {
  left.start < right.end && right.start < left.end
}

///|
/// The lowest sub-row in `rows` where `interval` collides with nothing, or
/// `rows.length()` when every existing sub-row is taken.
fn lowest_free_row(rows : Array[Array[Interval]], interval : Interval) -> Int32 {
  for level, row in rows {
    if !row.iter().any(placed => collides(placed, interval)) {
      return level
    }
  }
  rows.length()
}

///|
fn place(
  rows : Array[Array[Interval]],
  level : Int32,
  interval : Interval,
) -> Unit {
  while rows.length() <= level {
    rows.push([])
  }
  rows[level].push(interval)
}

///|
/// Treat `preferred_level` as a constrained wish (#8).
///
/// Inside each lane, intervals with a `preferred_level` are placed first, in
/// input order, on that sub-row when nothing placed there collides with them.
/// Then the rest — intervals without a preference and those whose wish
/// collided — go, in input order, to the lowest sub-row with no collision.
///
/// The input must be sorted by `(lane, start, end, order)`. Without any
/// preference this is exactly `baseline_549` (touching intervals share a
/// sub-row; a zero-length interval strictly inside another does not). No two
/// intervals in the same lane and sub-row ever collide.
pub fn preferred_first(intervals : Array[Interval]) -> Array[Placement] {
  let levels : Array[Int32] = Array::make(intervals.length(), -1)
  let lanes : Map[String, Array[Array[Interval]]] = Map([])
  let rows_of = (lane : String) => {
    match lanes.get(lane) {
      Some(rows) => rows
      None => {
        let rows = []
        lanes.set(lane, rows)
        rows
      }
    }
  }
  for index, interval in intervals {
    guard interval.preferred_level is Some(wish) else { continue }
    let rows = rows_of(interval.lane)
    let taken = wish < rows.length() &&
      rows[wish].iter().any(placed => collides(placed, interval))
    if !taken {
      place(rows, wish, interval)
      levels[index] = wish
    }
  }
  for index, interval in intervals {
    if levels[index] >= 0 {
      continue
    }
    let rows = rows_of(interval.lane)
    let level = lowest_free_row(rows, interval)
    place(rows, level, interval)
    levels[index] = level
  }
  intervals.mapi((index, interval) => Placement::{
    id: interval.id,
    level: levels[index],
  })
}
