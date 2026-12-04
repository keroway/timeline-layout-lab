///|
test "greedy layout reuses a lane when intervals only touch" {
  let placements = @timeline-layout-lab.greedy(
    @timeline-layout-lab.sample_intervals(),
  )
  assert_eq(placements.map(placement => placement.lane), [0, 1, 0, 1])
}

///|
test "preferred layout preserves adapter supplied lanes" {
  let placements = @timeline-layout-lab.preferred(
    @timeline-layout-lab.sample_intervals(),
  )
  assert_eq(placements.map(placement => placement.lane), [0, 1, 0, 1])
}

///|
test "browser adapter returns both layout strategies" {
  assert_eq(
    @timeline-layout-lab.layouts_csv("alpha,0,5,0;beta,2,7,1;gamma,5,9,2"),
    "alpha,0;beta,1;gamma,0|alpha,0;beta,1;gamma,2",
  )
}
