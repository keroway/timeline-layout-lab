///|
fn placement_lines(
  out : StringBuilder,
  strategy : String,
  intervals : Array[@lab.Interval],
  placements : Array[@lab.Placement],
) -> Unit {
  for index, placement in placements {
    out.write_string(
      "\{strategy} \{intervals[index].lane} \{placement.id} \{placement.level}\n",
    )
  }
}

///|
fn strategy_lines(
  out : StringBuilder,
  intervals : Array[@lab.Interval],
) -> Unit {
  placement_lines(out, "baseline_549", intervals, @lab.baseline_549(intervals))
  placement_lines(out, "preferred", intervals, @lab.preferred(intervals))
}

///|
/// Normalized text of every fixture × every strategy, plus the deterministic
/// perturbations used for edit stability. One line per placement
/// (`strategy lane id level`), in fixture path order and then input order.
///
/// Native and js must print byte-identical text; `just compare` diffs them.
/// Coordinates of perturbed intervals are printed too, so a backend that
/// generated a different perturbation (or formats doubles differently) shows
/// up in the diff.
pub fn report(perturbations_per_kind~ : Int32 = 2) -> String {
  let out = StringBuilder()
  for entry in fixtures() {
    let (name, text) = entry
    out.write_string("# \{name}\n")
    let intervals = @lab.parse_fixture(text) catch {
      @lab.FixtureError(message) => {
        out.write_string("error \{message}\n")
        continue
      }
    }
    strategy_lines(out, intervals)
    for perturbation in @lab.perturbations(intervals, 1, perturbations_per_kind) {
      out.write_string(
        "## perturb \{perturbation.kind} \{perturbation.target}\n",
      )
      for interval in perturbation.intervals {
        out.write_string(
          "interval \{interval.lane} \{interval.id} \{interval.start} \{interval.end} \{interval.order}\n",
        )
      }
      strategy_lines(out, perturbation.intervals)
    }
  }
  out.to_string()
}
