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
  for strategy in @lab.strategies() {
    placement_lines(out, strategy.name, intervals, (strategy.layout)(intervals))
  }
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

///|
/// Perturbations per kind used by `markdown_report` for edit stability.
pub let report_perturbations_per_kind : Int32 = 5

///|
/// `value` rounded to two decimals, without relying on backend formatting.
fn two_decimals(value : Double) -> String {
  let hundredths = (value * 100.0).round().to_int()
  let fraction = hundredths % 100
  "\{hundredths / 100}.\{if fraction < 10 { "0" } else { "" }}\{fraction}"
}

///|
/// Fixture × strategy table of `@lab.evaluate`, in Markdown. Definitions of
/// the columns are in `docs/metrics.md`.
pub fn markdown_report() -> String {
  let out = StringBuilder()
  out.write_string(
    "| fixture | strategy | intervals | rows | Δrows vs baseline | lower bound | zero-length | overlaps | moved mean | moved max | edit Δrows max | preference misses | inversions |\n",
  )
  out.write_string("|---|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|\n")
  for entry in fixtures() {
    let (name, text) = entry
    let intervals = @lab.parse_fixture(text) catch {
      @lab.FixtureError(message) => {
        out.write_string("| \{name} | error: \{message} ||||||||||||\n")
        continue
      }
    }
    let perturbations = @lab.perturbations(
      intervals, 1, report_perturbations_per_kind,
    )
    let mut baseline_rows = 0
    for strategy in @lab.strategies() {
      let strategy_name = strategy.name
      let m = @lab.evaluate(intervals, strategy, perturbations)
      if strategy_name == "baseline_549" {
        baseline_rows = m.rows
      }
      let delta = m.rows - baseline_rows
      let mean = if m.perturbations == 0 {
        "-"
      } else {
        two_decimals(m.moved_total.to_double() / m.perturbations.to_double())
      }
      let misses = if m.with_preference == 0 {
        "-"
      } else {
        "\{m.preference_misses}/\{m.with_preference}"
      }
      out.write_string(
        "| \{name} | \{strategy_name} | \{m.intervals} | \{m.rows} | \{if delta > 0 { "+" } else { "" }}\{delta} | \{m.lower_bound} | \{m.zero_length} | \{m.overlaps} | \{mean} | \{m.moved_max} | \{m.edit_extra_rows_max} | \{misses} | \{m.inversions} |\n",
      )
    }
  }
  out.to_string()
}
