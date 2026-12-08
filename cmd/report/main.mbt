///|
/// Print the corpus summary and the fixture × strategy table (`just report`).
fn main {
  println(@harness.corpus_summary())
  println("## fixture ごとの明細\n")
  println(@harness.markdown_report())
}
