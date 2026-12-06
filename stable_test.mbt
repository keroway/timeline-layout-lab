///|
fn random_bars(
  seed : Int32,
  count : Int32,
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
    intervals.push(@timeline-layout-lab.Interval::{
      id: "i\{order}",
      lane: lanes[next(2)],
      order,
      start,
      end,
      preferred_level: None,
    })
  }
  intervals.sort_by(@timeline-layout-lab.compare_intervals)
  intervals
}

///|
fn assert_no_overlap(
  intervals : Array[@timeline-layout-lab.Interval],
  placements : Array[@timeline-layout-lab.Placement],
  label : String,
) -> Unit raise {
  for i in 0..<intervals.length() {
    for j in (i + 1)..<intervals.length() {
      let (a, b) = (intervals[i], intervals[j])
      assert_false(
        a.lane == b.lane &&
        placements[i].level == placements[j].level &&
        a.start < b.end &&
        b.start < a.end,
        msg="\{label}: \{a.id} overlaps \{b.id}",
      )
    }
  }
}

///|
test "longest_first never overlaps and puts each lane's longest on top" {
  for seed in 1..<=40 {
    let intervals = random_bars(seed, 40)
    let placements = @timeline-layout-lab.longest_first(intervals)
    assert_no_overlap(intervals, placements, "seed \{seed}")
    for lane in ["a", "b"] {
      let mut longest = -1
      for index, interval in intervals {
        if interval.lane != lane {
          continue
        }
        if longest < 0 {
          longest = index
          continue
        }
        let best = intervals[longest]
        let (length, best_length) = (
          interval.end - interval.start,
          best.end - best.start,
        )
        // Ties go to the smaller order, as in the strategy.
        if length > best_length ||
          (length == best_length && interval.order < best.order) {
          longest = index
        }
      }
      if longest >= 0 {
        assert_eq(placements[longest].level, 0, msg="seed \{seed} lane \{lane}")
      }
    }
  }
}

///|
test "incremental from scratch is the baseline" {
  for seed in 1..<=40 {
    let intervals = random_bars(seed, 40)
    assert_eq(
      @timeline-layout-lab.incremental(intervals, []),
      @timeline-layout-lab.baseline_549(intervals),
      msg="seed \{seed}",
    )
  }
}

///|
test "incremental never overlaps and keeps rows unless an edit collides" {
  for seed in 1..<=20 {
    let intervals = random_bars(seed, 30)
    let before = @timeline-layout-lab.baseline_549(intervals)
    let levels : Map[String, Int32] = Map([])
    for placement in before {
      levels.set(placement.id, placement.level)
    }
    for
      p in @timeline-layout-lab.perturbations(
        intervals,
        seed.reinterpret_as_uint(),
        3,
      ) {
      let after = @timeline-layout-lab.incremental(p.intervals, before)
      assert_no_overlap(p.intervals, after, "seed \{seed} \{p.kind}")
      // Adding, removing or shortening frees or fills space without making
      // two kept intervals collide, so every kept interval stays put.
      if !(p.kind is Extend) {
        for index, interval in p.intervals {
          if levels.get(interval.id) is Some(level) {
            assert_eq(
              after[index].level,
              level,
              msg="seed \{seed} \{p.kind} \{interval.id}",
            )
          }
        }
      }
    }
  }
}
