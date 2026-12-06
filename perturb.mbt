///|
/// The single edit a perturbed fixture applies to its source.
#derive(Eq, Debug)
pub(all) enum PerturbationKind {
  /// One new interval is appended to the IR (largest `order`).
  Add
  /// One interval is removed.
  Remove
  /// One interval's `end` moves later.
  Extend
  /// One interval's `end` moves earlier, keeping a positive length.
  Shorten
}

///|
pub impl Show for PerturbationKind with fn output(self, logger) {
  logger.write_string(
    match self {
      Add => "Add"
      Remove => "Remove"
      Extend => "Extend"
      Shorten => "Shorten"
    },
  )
}

///|
/// A perturbed copy of a fixture. `target` is the id of the interval that was
/// added, removed or moved; every other interval is unchanged.
#derive(Eq, Debug)
pub(all) struct Perturbation {
  kind : PerturbationKind
  target : String
  intervals : Array[Interval]
}

///|
/// The adapter's ordering contract `(lane, start, end, order)`.
///
/// `lane` is compared by UTF-16 code units, the same as JavaScript's `<` on
/// strings, so this order matches the JavaScript adapter.
pub fn compare_intervals(left : Interval, right : Interval) -> Int32 {
  let by_lane = left.lane.lexical_compare(right.lane)
  if by_lane != 0 {
    return by_lane
  }
  let by_start = left.start.compare(right.start)
  if by_start != 0 {
    return by_start
  }
  let by_end = left.end.compare(right.end)
  if by_end != 0 {
    return by_end
  }
  left.order.compare(right.order)
}

///|
/// xorshift32: only shifts and xor on `UInt`, so every backend produces the
/// same sequence for the same seed.
priv struct Rng {
  mut state : UInt32
}

///|
fn Rng::new(seed : UInt32) -> Rng {
  // xorshift has a fixed point at zero. Discard a few outputs so that
  // neighbouring seeds (`seed`, `seed + 1`, ...) diverge before first use.
  let rng = { state: if seed == 0 { 0x9e3779b9 } else { seed }, }
  for _ in 0..<8 {
    let _ = rng.next()
  }
  rng
}

///|
fn Rng::next(self : Rng) -> UInt32 {
  let mut x = self.state
  x = x ^ (x << 13)
  x = x ^ (x >> 17)
  x = x ^ (x << 5)
  self.state = x
  x
}

///|
/// A value in `0..<bound`. `bound` must be positive.
fn Rng::below(self : Rng, bound : Int32) -> Int32 {
  (self.next() % bound.reinterpret_as_uint()).reinterpret_as_int()
}

///|
/// Insert `interval` where the ordering contract puts it.
fn insert_sorted(intervals : Array[Interval], interval : Interval) -> Unit {
  let mut index = 0
  while index < intervals.length() &&
        compare_intervals(intervals[index], interval) <= 0 {
    index += 1
  }
  intervals.insert(index, interval)
}

///|
/// Apply one edit of `kind` to `intervals`, chosen deterministically by `seed`.
///
/// The input must satisfy the ordering contract `(lane, start, end, order)`;
/// the result does too. Coordinates move in steps of 1/16 of the fixture's
/// time range, so they stay exact in binary floating point on every backend.
/// Returns `None` when the edit is impossible (removing or moving from an
/// empty fixture, or shortening when no interval has a positive length).
pub fn perturb(
  intervals : Array[Interval],
  kind : PerturbationKind,
  seed : UInt32,
) -> Perturbation? {
  let rng = Rng::new(seed)
  match kind {
    Add => {
      guard intervals.length() > 0 else { return None }
      let lanes : Array[String] = []
      let mut earliest = intervals[0].start
      let mut latest = intervals[0].end
      let mut next_order = 0
      for interval in intervals {
        if !lanes.contains(interval.lane) {
          lanes.push(interval.lane)
        }
        earliest = earliest.min(interval.start)
        latest = latest.max(interval.end)
        next_order = next_order.max(interval.order + 1)
      }
      let step = (latest - earliest) / 16.0
      let step = if step > 0 { step } else { 1.0 }
      let start = earliest + step * rng.below(16).to_double()
      let added = Interval::{
        id: "perturb-add-\{seed}",
        lane: lanes[rng.below(lanes.length())],
        order: next_order,
        start,
        end: start + step * (rng.below(4) + 1).to_double(),
        preferred_level: None,
      }
      let result = intervals.copy()
      insert_sorted(result, added)
      Some({ kind, target: added.id, intervals: result, })
    }
    Remove => {
      guard intervals.length() > 0 else { return None }
      let result = intervals.copy()
      let removed = result.remove(rng.below(result.length()))
      Some({ kind, target: removed.id, intervals: result, })
    }
    Extend | Shorten => {
      let candidates : Array[Int32] = []
      for index, interval in intervals {
        if kind is Extend || interval.end > interval.start {
          candidates.push(index)
        }
      }
      guard candidates.length() > 0 else { return None }
      let index = candidates[rng.below(candidates.length())]
      let moved = intervals[index]
      let end = if kind is Extend {
        let mut earliest = moved.start
        let mut latest = moved.end
        for interval in intervals {
          earliest = earliest.min(interval.start)
          latest = latest.max(interval.end)
        }
        let step = (latest - earliest) / 16.0
        let step = if step > 0 { step } else { 1.0 }
        moved.end + step * (rng.below(4) + 1).to_double()
      } else {
        // 1/4, 2/4 or 3/4 of the current length.
        moved.start +
        (moved.end - moved.start) * (rng.below(3) + 1).to_double() / 4.0
      }
      let result = intervals.copy()
      let _ = result.remove(index)
      insert_sorted(result, { ..moved, end, })
      Some({ kind, target: moved.id, intervals: result, })
    }
  }
}

///|
/// `count` perturbations of every kind, in the order Add, Remove, Extend,
/// Shorten, using seeds `seed`, `seed + 1`, ... for each kind. Impossible edits
/// are skipped.
pub fn perturbations(
  intervals : Array[Interval],
  seed : UInt32,
  count : Int32,
) -> Array[Perturbation] {
  let result = []
  for kind in [Add, Remove, Extend, Shorten] {
    for offset in 0..<count {
      if perturb(intervals, kind, seed + offset.reinterpret_as_uint())
        is Some(perturbation) {
        result.push(perturbation)
      }
    }
  }
  result
}
