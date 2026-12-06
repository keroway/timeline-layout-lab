///|
fn json_string(value : String) -> Json {
  Json::string(value)
}

///|
fn json_int(value : Int32) -> Json {
  Json::number(value.to_double())
}

///|
fn interval_json(interval : @lab.Interval) -> Json {
  let row : Map[String, Json] = Map([])
  row.set("id", json_string(interval.id))
  row.set("lane", json_string(interval.lane))
  row.set("start", Json::number(interval.start))
  row.set("end", Json::number(interval.end))
  row.set(
    "preferredLevel",
    match interval.preferred_level {
      Some(level) => json_int(level)
      None => Json::null()
    },
  )
  Json::object(row)
}

///|
fn metrics_json(m : @lab.Metrics, baseline_rows : Int32) -> Json {
  let row : Map[String, Json] = Map([])
  row.set("rows", json_int(m.rows))
  row.set("deltaRows", json_int(m.rows - baseline_rows))
  row.set("lowerBound", json_int(m.lower_bound))
  row.set("overlaps", json_int(m.overlaps))
  row.set("perturbations", json_int(m.perturbations))
  row.set("movedTotal", json_int(m.moved_total))
  row.set("movedMax", json_int(m.moved_max))
  row.set("editExtraRowsMax", json_int(m.edit_extra_rows_max))
  row.set("withPreference", json_int(m.with_preference))
  row.set("preferenceMisses", json_int(m.preference_misses))
  row.set("inversions", json_int(m.inversions))
  Json::object(row)
}

///|
/// Everything `demo/index.html` draws for one fixture and one perturbation.
///
/// `fixture` is a path from `fixtures()` (the first fixture when unknown).
/// `perturbation` indexes the same perturbations `just report` uses, or is
/// negative for the unedited fixture. The result has:
///
/// - `fixtures`: every fixture path; `fixture`: the one shown
/// - `perturbations`: `{kind, target}` of each; `perturbation`: the one shown
/// - `intervals`: the intervals drawn (the perturbed ones when editing)
/// - `strategies`: per strategy `{name, placements, moved, metrics}`, where
///   `placements` are `{id, level}` of `intervals` (from `relayout` after an
///   edit), `moved` lists ids other than the edited one whose sub-row changed,
///   and `metrics` are `@lab.evaluate` on the unedited fixture
///
/// or `{"error": ...}` when the fixture does not parse.
pub fn demo_json(fixture : String, perturbation : Int32) -> String {
  let all = fixtures()
  let (name, text) = match all.search_by(entry => entry.0 == fixture) {
    Some(index) => all[index]
    None => all[0]
  }
  let result : Map[String, Json] = Map([])
  result.set("fixtures", Json::array(all.map(entry => json_string(entry.0))))
  result.set("fixture", json_string(name))
  let intervals = @lab.parse_fixture(text) catch {
    @lab.FixtureError(message) => {
      result.set("error", json_string(message))
      return Json::object(result).stringify()
    }
  }
  let perturbations = @lab.perturbations(
    intervals, 1, report_perturbations_per_kind,
  )
  result.set(
    "perturbations",
    Json::array(
      perturbations.map(p => {
        let row : Map[String, Json] = Map([])
        row.set("kind", json_string("\{p.kind}"))
        row.set("target", json_string(p.target))
        Json::object(row)
      }),
    ),
  )
  let edit = if perturbation >= 0 && perturbation < perturbations.length() {
    Some(perturbations[perturbation])
  } else {
    None
  }
  result.set(
    "perturbation",
    json_int(if edit is Some(_) { perturbation } else { -1 }),
  )
  let shown = match edit {
    Some(p) => p.intervals
    None => intervals
  }
  result.set("intervals", Json::array(shown.map(interval_json)))
  let mut baseline_rows = 0
  let strategies = @lab.strategies().map(strategy => {
    let before = (strategy.layout)(intervals)
    let m = @lab.evaluate(intervals, strategy, perturbations)
    if strategy.name == "baseline_549" {
      baseline_rows = m.rows
    }
    let (placements, moved) = match edit {
      None => (before, [])
      Some(p) => {
        let after = (strategy.relayout)(p.intervals, before)
        let levels : Map[String, Int32] = Map([])
        for placement in before {
          levels.set(placement.id, placement.level)
        }
        let moved = after
          .filter(placement => {
            placement.id != p.target &&
            levels.get(placement.id) is Some(level) &&
            level != placement.level
          })
          .map(placement => json_string(placement.id))
        (after, moved)
      }
    }
    let row : Map[String, Json] = Map([])
    row.set("name", json_string(strategy.name))
    row.set("placements", @json.to_json(placements))
    row.set("moved", Json::array(moved))
    row.set("metrics", metrics_json(m, baseline_rows))
    Json::object(row)
  })
  result.set("strategies", Json::array(strategies))
  Json::object(result).stringify()
}
