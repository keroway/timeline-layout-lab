///|
/// Publish `@harness.demo_json` to the page as `globalThis.layoutLab`.
extern "js" fn expose(demo : (String, Int32) -> String) -> Unit =
  #|(demo) => { globalThis.layoutLab = demo; }

///|
fn main {
  expose(@harness.demo_json)
}
