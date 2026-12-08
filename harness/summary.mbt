///|
/// Corpus-wide numbers behind the decision table in `plans/README.md`.
/// Definitions are in `docs/metrics.md`.

///|
/// Which row of the decision table applies.
#derive(Eq, Debug)
pub(all) enum Verdict {
  TooSmall
  Propose
  Reject
}

///|
/// Apply the decision table to unrounded values, top row first.
pub fn verdict(
  deep_lanes~ : Int32,
  baseline_mean~ : Double,
  candidate_mean~ : Double,
  candidate_edit_extra_rows_max~ : Int32,
) -> Verdict {
  if deep_lanes < 20 {
    return TooSmall
  }
  if baseline_mean == 0.0 {
    return Reject
  }
  // The tolerance only absorbs floating-point error, so that an improvement of
  // exactly 30% (10/60 → 7/60) is not read as 29.999999999999996%.
  let improvement = (baseline_mean - candidate_mean) / baseline_mean
  if improvement >= 0.3 - 1.0e-9 && candidate_edit_extra_rows_max <= 1 {
    Propose
  } else {
    Reject
  }
}

///|
/// `value` rounded to three decimals, without relying on backend formatting.
fn three_decimals(value : Double) -> String {
  let thousandths = (value.abs() * 1000.0).round().to_int()
  let fraction = (1000 + thousandths % 1000).to_string()[1:].to_owned()
  let sign = if value < 0.0 && thousandths != 0 { "-" } else { "" }
  "\{sign}\{thousandths / 1000}.\{fraction}"
}

///|
priv struct CorpusEntry {
  /// Most sub-rows `baseline_549` uses in one lane.
  max_rows : Int32
  /// Lanes where `baseline_549` uses 3 or more sub-rows.
  deep_lanes : Int32
  /// One per strategy, in `strategies()` order.
  metrics : Array[@lab.Metrics]
}

///|
fn corpus_entries() -> Array[CorpusEntry] {
  let entries : Array[CorpusEntry] = []
  for entry in fixtures() {
    let (name, text) = entry
    if !name.has_prefix("corpus/") {
      continue
    }
    // Invalid fixtures already fail the tests and show up in the detail table.
    let intervals = @lab.parse_fixture(text) catch {
      @lab.FixtureError(_) => continue
    }
    let mut max_rows = 0
    let mut deep_lanes = 0
    for row in @lab.rows_by_lane(intervals, @lab.baseline_549(intervals)) {
      max_rows = max_rows.max(row.1)
      if row.1 >= 3 {
        deep_lanes += 1
      }
    }
    let perturbations = @lab.perturbations(
      intervals, 1, report_perturbations_per_kind,
    )
    let metrics = @lab.strategies().map(strategy => {
      @lab.evaluate(intervals, strategy, perturbations)
    })
    entries.push({ max_rows, deep_lanes, metrics, })
  }
  entries
}

///|
priv struct Total {
  /// Mean over fixtures of each fixture's moved mean.
  moved_mean : Double
  moved_max : Int32
  edit_extra_rows_max : Int32
  extra_rows : Int32
  inversions : Int32
  wins : Int32
  losses : Int32
  ties : Int32
}

///|
fn moved_mean(m : @lab.Metrics) -> Double {
  if m.perturbations == 0 {
    0.0
  } else {
    m.moved_total.to_double() / m.perturbations.to_double()
  }
}

///|
/// Totals of the strategy at `index` over `entries`. Wins, losses and ties
/// compare moved mean with `baseline_549` (index 0) fixture by fixture.
fn total(entries : Array[CorpusEntry], index : Int32) -> Total {
  let mut sum = 0.0
  let mut moved_max = 0
  let mut edit_extra_rows_max = 0
  let mut extra_rows = 0
  let mut inversions = 0
  let mut wins = 0
  let mut losses = 0
  let mut ties = 0
  for entry in entries {
    let m = entry.metrics[index]
    let baseline = entry.metrics[0]
    sum += moved_mean(m)
    moved_max = moved_max.max(m.moved_max)
    edit_extra_rows_max = edit_extra_rows_max.max(m.edit_extra_rows_max)
    extra_rows += m.rows - baseline.rows
    inversions += m.inversions
    // Both strategies saw the same perturbations, so totals compare exactly.
    if m.moved_total < baseline.moved_total {
      wins += 1
    } else if m.moved_total > baseline.moved_total {
      losses += 1
    } else {
      ties += 1
    }
  }
  let moved_mean = if entries.is_empty() {
    0.0
  } else {
    sum / entries.length().to_double()
  }
  {
    moved_mean,
    moved_max,
    edit_extra_rows_max,
    extra_rows,
    inversions,
    wins,
    losses,
    ties,
  }
}

///|
fn totals_table(out : StringBuilder, entries : Array[CorpusEntry]) -> Unit {
  out.write_string(
    "| strategy | moved mean の平均 | moved max の最大 | edit Δrows max の最大 | Δrows 合計 | inversions 合計 | 勝ち | 負け | 同じ |\n",
  )
  out.write_string("|---|--:|--:|--:|--:|--:|--:|--:|--:|\n")
  for index, strategy in @lab.strategies() {
    let t = total(entries, index)
    out.write_string(
      "| \{strategy.name} | \{three_decimals(t.moved_mean)} | \{t.moved_max} | \{t.edit_extra_rows_max} | \{t.extra_rows} | \{t.inversions} | \{t.wins} | \{t.losses} | \{t.ties} |\n",
    )
  }
}

///|
/// Markdown summary of `fixtures/corpus/`: the decision for `longest_first`,
/// totals per strategy, and the same totals split by stacking depth.
pub fn corpus_summary() -> String {
  let entries = corpus_entries()
  let names = @lab.strategies().map(strategy => strategy.name)
  guard names.search("longest_first") is Some(candidate) else {
    return "longest_first is not registered in strategies()\n"
  }
  let mut deep_lanes = 0
  for entry in entries {
    deep_lanes += entry.deep_lanes
  }
  let baseline = total(entries, 0)
  let longest = total(entries, candidate)
  let improvement = if baseline.moved_mean == 0.0 {
    "-"
  } else {
    three_decimals(
      (baseline.moved_mean - longest.moved_mean) / baseline.moved_mean * 100.0,
    ) +
    "%"
  }
  let decision = match
    verdict(
      deep_lanes~,
      baseline_mean=baseline.moved_mean,
      candidate_mean=longest.moved_mean,
      candidate_edit_extra_rows_max=longest.edit_extra_rows_max,
    ) {
    TooSmall => "規模に届かない"
    Propose => "提案する"
    Reject => "提案しない"
  }
  let out = StringBuilder()
  out.write_string("## 判定\n\n")
  out.write_string("| 項目 | 値 |\n|---|--:|\n")
  out.write_string("| corpus の fixture 数 | \{entries.length()} |\n")
  out.write_string("| 3 行以上に積まれるレーン | \{deep_lanes} |\n")
  out.write_string("| longest_first の改善率 | \{improvement} |\n")
  out.write_string(
    "| longest_first の edit Δrows max の最大 | \{longest.edit_extra_rows_max} |\n",
  )
  out.write_string("| 判定表の該当行 | \{decision} |\n")
  out.write_string("\n## コーパス全体\n\n")
  totals_table(out, entries)
  for group in [("1〜2 行", false), ("3 行以上", true)] {
    let (label, deep) = group
    let subset = entries.filter(entry => (entry.max_rows >= 3) == deep)
    out.write_string(
      "\n## 最大の積み上げが \{label}の fixture（\{subset.length()} 件）\n\n",
    )
    totals_table(out, subset)
  }
  out.to_string()
}
