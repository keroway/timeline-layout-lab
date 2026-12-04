///|
/// A deliberately small boundary for experimenting with timeline layout.
///
/// `Interval` is the adapter's normalized form. A later importer can read a
/// Timeline DSL `TimelineIr` JSON file and select the fields needed here,
/// without making this prototype own parsing or rendering for Timeline DSL.
pub struct Interval {
  id : String
  start : Int32
  end : Int32
  preferred_lane : Int32
}

///|
pub struct Placement {
  id : String
  lane : Int32
}

///|
/// Allocate the first lane that has finished by an interval's start.
///
/// The input must already be sorted by `(start, end, id)`. Keeping ordering at
/// the adapter boundary makes equal inputs produce equal output on every
/// backend.
pub fn greedy(intervals : Array[Interval]) -> Array[Placement] {
  let lane_ends : Array[Int32] = []
  let placements : Array[Placement] = []
  for interval in intervals {
    let mut lane = 0
    while lane < lane_ends.length() && lane_ends[lane] > interval.start {
      lane += 1
    }
    if lane == lane_ends.length() {
      lane_ends.push(interval.end)
    } else {
      lane_ends[lane] = interval.end
    }
    placements.push(Placement::{ id: interval.id, lane, })
  }
  placements
}

///|
/// Keep lanes supplied by an authoring or grouping tool.
pub fn preferred(intervals : Array[Interval]) -> Array[Placement] {
  intervals.map(interval => Placement::{
    id: interval.id,
    lane: interval.preferred_lane,
  })
}

///|
pub fn sample_intervals() -> Array[Interval] {
  [
    Interval::{ id: "alpha", start: 0, end: 5, preferred_lane: 0, },
    Interval::{ id: "beta", start: 2, end: 7, preferred_lane: 1, },
    Interval::{ id: "gamma", start: 5, end: 9, preferred_lane: 0, },
    Interval::{ id: "delta", start: 8, end: 11, preferred_lane: 1, },
  ]
}

///|
/// Browser adapter for normalized JSON converted to compact rows by JavaScript.
/// Each row is `id,start,end,preferredLane`, and rows are separated by `;`.
pub fn greedy_csv(rows : String) -> String {
  greedy(parse_rows(rows))
  .map(placement => "\{placement.id},\{placement.lane}")
  .join(";")
}

///|
pub fn layouts_csv(rows : String) -> String {
  let intervals = parse_rows(rows)
  let greedy_rows = greedy(intervals)
    .map(placement => "\{placement.id},\{placement.lane}")
    .join(";")
  let preferred_rows = preferred(intervals)
    .map(placement => "\{placement.id},\{placement.lane}")
    .join(";")
  "\{greedy_rows}|\{preferred_rows}"
}

///|
fn parse_rows(rows : String) -> Array[Interval] {
  let intervals = rows
    .split(";")
    .to_array()
    .map(row => {
      let fields = row.split(",").to_array()
      Interval::{
        id: fields[0].to_owned(),
        start: @string.parse_int(fields[1]) catch {
          _ => 0
        },
        end: @string.parse_int(fields[2]) catch {
          _ => 0
        },
        preferred_lane: @string.parse_int(fields[3]) catch {
          _ => 0
        },
      }
    })
  intervals
}
