///|
/// Print the normalized layout report. `just compare` runs this on native and
/// js and requires identical output.
fn main {
  println(@harness.report())
}
