///|
fn fixture() -> Array[@timeline-layout-lab.Interval] raise {
  @timeline-layout-lab.parse_fixture(@timeline-layout-lab.sample_fixture_json())
}

///|
fn is_sorted(intervals : Array[@timeline-layout-lab.Interval]) -> Bool {
  for index in 1..<intervals.length() {
    if @timeline-layout-lab.compare_intervals(
        intervals[index - 1],
        intervals[index],
      ) >
      0 {
      return false
    }
  }
  true
}

///|
fn summary(perturbation : @timeline-layout-lab.Perturbation) -> String {
  let rows = perturbation.intervals.map(interval => {
    "\{interval.id}@\{interval.lane}[\{interval.start},\{interval.end})#\{interval.order}"
  })
  "\{perturbation.kind} \{perturbation.target}: \{rows.join(" ")}"
}

///|
test "lane order compares code units, not length first" {
  let base = @timeline-layout-lab.sample_intervals()[0]
  assert_true(
    @timeline-layout-lab.compare_intervals({ ..base, lane: "b", }, {
      ..base,
      lane: "aa",
    }) >
    0,
  )
}

///|
test "perturbations are deterministic and keep the ordering contract" {
  let intervals = fixture()
  assert_true(is_sorted(intervals))
  let first = @timeline-layout-lab.perturbations(intervals, 7, 5)
  assert_eq(first, @timeline-layout-lab.perturbations(intervals, 7, 5))
  assert_eq(first.length(), 20)
  for perturbation in first {
    assert_true(is_sorted(perturbation.intervals), msg=summary(perturbation))
  }
  // The source fixture is not mutated.
  assert_eq(intervals, fixture())
}

///|
test "each kind changes exactly one interval" {
  let intervals = fixture()
  for seed in 1U..<=30U {
    for
      kind in [
        @timeline-layout-lab.PerturbationKind::Add,
        Remove,
        Extend,
        Shorten,
      ] {
      guard @timeline-layout-lab.perturb(intervals, kind, seed) is Some(p) else {
        fail("no perturbation for \{kind}")
      }
      let others = p.intervals.filter(interval => interval.id != p.target)
      let before = intervals.filter(interval => interval.id != p.target)
      assert_eq(others, before, msg=summary(p))
      let original = intervals.search_by(interval => interval.id == p.target)
      let changed = p.intervals.search_by(interval => interval.id == p.target)
      match (kind, original, changed) {
        (Add, None, Some(index)) => {
          let added = p.intervals[index]
          assert_true(added.end > added.start)
          assert_true(intervals.all(interval => interval.order < added.order))
        }
        (Remove, Some(_), None) => ()
        (Extend, Some(i), Some(j)) =>
          assert_true(p.intervals[j].end > intervals[i].end)
        (Shorten, Some(i), Some(j)) => {
          assert_true(p.intervals[j].end < intervals[i].end)
          assert_true(p.intervals[j].end > p.intervals[j].start)
        }
        _ => fail(summary(p))
      }
    }
  }
}

///|
test "impossible edits are skipped" {
  assert_eq(@timeline-layout-lab.perturbations([], 1, 3), [])
}

///|
/// Pinning exact values on every backend is what makes the sequence portable:
/// the same expectation must hold on native and js.
test "perturbations are identical across backends" {
  let intervals = fixture()
  inspect(
    @timeline-layout-lab.perturbations(intervals, 42, 2).map(summary).join("\n"),
    content=(
      #|Add perturb-add-42: alpha@main[0,5)#0 beta@main[2,7)#1 gamma@main[5,9)#2 delta@main[8,11)#3 epsilon@side[1.5,6.25)#4 perturb-add-42@side[2.0625,4.125)#6 zeta@side[3.75,9.5)#5
      #|Add perturb-add-43: alpha@main[0,5)#0 beta@main[2,7)#1 gamma@main[5,9)#2 delta@main[8,11)#3 epsilon@side[1.5,6.25)#4 zeta@side[3.75,9.5)#5 perturb-add-43@side[4.125,5.5)#6
      #|Remove beta: alpha@main[0,5)#0 gamma@main[5,9)#2 delta@main[8,11)#3 epsilon@side[1.5,6.25)#4 zeta@side[3.75,9.5)#5
      #|Remove epsilon: alpha@main[0,5)#0 beta@main[2,7)#1 gamma@main[5,9)#2 delta@main[8,11)#3 zeta@side[3.75,9.5)#5
      #|Extend beta: alpha@main[0,5)#0 beta@main[2,9.75)#1 gamma@main[5,9)#2 delta@main[8,11)#3 epsilon@side[1.5,6.25)#4 zeta@side[3.75,9.5)#5
      #|Extend epsilon: alpha@main[0,5)#0 beta@main[2,7)#1 gamma@main[5,9)#2 delta@main[8,11)#3 epsilon@side[1.5,9)#4 zeta@side[3.75,9.5)#5
      #|Shorten beta: alpha@main[0,5)#0 beta@main[2,5.75)#1 gamma@main[5,9)#2 delta@main[8,11)#3 epsilon@side[1.5,6.25)#4 zeta@side[3.75,9.5)#5
      #|Shorten epsilon: alpha@main[0,5)#0 beta@main[2,7)#1 gamma@main[5,9)#2 delta@main[8,11)#3 epsilon@side[1.5,5.0625)#4 zeta@side[3.75,9.5)#5
    ),
  )
}
