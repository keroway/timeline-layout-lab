///|
extern "js" fn layout_input() -> String =
  #|() => globalThis.layoutInput()

///|
extern "js" fn render_layout(result : String) -> Unit =
  #|(result) => globalThis.renderLayout(result)

///|
fn main {
  render_layout(@layout.layouts_csv(layout_input()))
}
