///|
/// Read a `tdsl build` IR JSON from stdin and print a fixture v2 to stdout.
/// Arguments after the script are `key=value` pairs recorded in `meta`.
/// Used by `just fixtures` (scripts/build-corpus.sh); runs on Node.js only.
extern "js" fn read_stdin() -> String =
  #|() => process.getBuiltinModule("node:fs").readFileSync(0, "utf8")

///|
extern "js" fn arguments() -> FixedArray[String] =
  #|() => process.argv.slice(2)

///|
extern "js" fn write_stdout(text : String) -> Unit =
  #|(text) => process.stdout.write(text)

///|
extern "js" fn fail(message : String) -> Unit =
  #|(message) => { process.stderr.write(message + "\n"); process.exitCode = 1; }

///|
fn main {
  let meta = Array::from_fixed_array(arguments()).map(argument => {
    match argument.find("=") {
      Some(index) =>
        (argument[:index].to_owned(), argument[index + 1:].to_owned())
      None => (argument, "")
    }
  })
  let intervals = @adapter.ir_to_intervals(read_stdin()) catch {
    IrError(message) => {
      fail(message)
      return
    }
  }
  write_stdout(@adapter.fixture_json(intervals, meta))
}
