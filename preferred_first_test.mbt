///|
fn wish(
  id : String,
  order : Int32,
  start : Double,
  end : Double,
  preferred_level : Int32?,
) -> @timeline-layout-lab.Interval {
  { id, lane: "x", order, start, end, preferred_level, }
}

///|
fn levels(intervals : Array[@timeline-layout-lab.Interval]) -> Array[Int32] {
  @timeline-layout-lab.preferred_first(intervals).map(placement => {
    placement.level
  })
}

///|
test "a colliding wish falls back to the lowest free sub-row" {
  // b wants row 0 but a is there; it falls back to row 1. c wants row 0 and
  // starts when a ends, so it gets it.
  assert_eq(
    levels([
      wish("a", 0, 0, 5, Some(0)),
      wish("b", 1, 2, 7, Some(0)),
      wish("c", 2, 5, 9, Some(0)),
    ]),
    [0, 1, 0],
  )
}

///|
test "wishes are placed before intervals without one" {
  // Without wishes a would take row 0; b's wish for row 0 wins and a moves.
  assert_eq(levels([wish("a", 0, 0, 5, None), wish("b", 1, 2, 7, Some(0))]), [
    1, 0,
  ])
  // A wish may leave lower rows empty.
  assert_eq(levels([wish("a", 0, 0, 5, Some(2))]), [2])
}

///|
fn random_case(
  seed : Int32,
  count : Int32,
  wish_rate : Int32,
) -> Array[@timeline-layout-lab.Interval] {
  let mut state = seed
  let next = (bound : Int32) => {
    state = (state * 1103515245 + 12345) & 0x7fffffff
    state % bound
  }
  let lanes = ["a", "b"]
  let intervals = []
  for order in 0..<count {
    let start = next(200).to_double() / 4.0
    // Some zero-length intervals too.
    let end = start + next(60).to_double() / 4.0
    let preferred_level = if next(100) < wish_rate {
      Some(next(4))
    } else {
      None
    }
    intervals.push(@timeline-layout-lab.Interval::{
      id: "i\{order}",
      lane: lanes[next(2)],
      order,
      start,
      end,
      preferred_level,
    })
  }
  intervals.sort_by(@timeline-layout-lab.compare_intervals)
  intervals
}

///|
fn collide(
  left : @timeline-layout-lab.Interval,
  right : @timeline-layout-lab.Interval,
) -> Bool {
  left.lane == right.lane && left.start < right.end && right.start < left.end
}

///|
test "preferred_first never overlaps and honors every non-colliding wish" {
  for seed in 1..<=40 {
    let intervals = random_case(seed, 40, 50)
    let placed = levels(intervals)
    for i in 0..<intervals.length() {
      for j in (i + 1)..<intervals.length() {
        assert_false(
          placed[i] == placed[j] && collide(intervals[i], intervals[j]),
          msg="seed \{seed}: \{intervals[i].id} overlaps \{intervals[j].id}",
        )
      }
    }
    // A wish is honored unless an interval wishing for the same row comes
    // earlier in input order and collides with it.
    for i, interval in intervals {
      guard interval.preferred_level is Some(row) else { continue }
      let mut blocked = false
      for j in 0..<i {
        if intervals[j].preferred_level is Some(other) &&
          other == row &&
          placed[j] == row &&
          collide(intervals[j], interval) {
          blocked = true
        }
      }
      if !blocked {
        assert_eq(placed[i], row, msg="seed \{seed}: \{interval.id}")
      }
    }
  }
}

///|
test "preferred_first equals the baseline without wishes" {
  for seed in 1..<=40 {
    let intervals = random_case(seed, 40, 0)
    assert_eq(
      levels(intervals),
      @timeline-layout-lab.baseline_549(intervals).map(placement => {
        placement.level
      }),
      msg="seed \{seed}",
    )
  }
}

///|
test "inverted ends are clamped like the baseline" {
  let intervals = [wish("a", 0, 2, 5, None), wish("b", 1, 3, 1, None)]
  assert_eq(levels(intervals), [0, 1])
  assert_eq(
    levels(intervals),
    @timeline-layout-lab.baseline_549(intervals).map(placement => {
      placement.level
    }),
  )
}

///|
test "a far-away wish does not allocate the rows below it" {
  assert_eq(levels([wish("a", 0, 0, 5, Some(2147483647))]), [2147483647])
}

///|
test "a negative wish counts as no wish" {
  assert_eq(
    levels([wish("a", 0, 0, 5, Some(-1)), wish("b", 1, 2, 7, Some(0))]),
    [1, 0],
  )
}
