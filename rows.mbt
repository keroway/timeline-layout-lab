///|
// Collision checks and sparse sub-row bookkeeping shared by the strategies
// that place intervals one at a time into the lowest free sub-row.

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
/// `Rows` of every lane, created on first use.
priv struct Lanes {
  by_lane : Map[String, Rows]
}

///|
fn Lanes::new() -> Lanes {
  { by_lane: Map([]), }
}

///|
fn Lanes::rows(self : Lanes, lane : String) -> Rows {
  match self.by_lane.get(lane) {
    Some(rows) => rows
    None => {
      let rows = { by_level: Map([]), }
      self.by_lane.set(lane, rows)
      rows
    }
  }
}
