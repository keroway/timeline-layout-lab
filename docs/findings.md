# 実験結果: 本体のサブ行配置を変えるべきか

2026-12-07 時点のまとめ。計画は [`plans/README.md`](../plans/README.md)、指標の定義は [`metrics.md`](metrics.md)。
数値は `just report`（timeline-dsl@2a74e86 / tdsl 3.0.1 から生成したコーパス、摂動は種類ごとに 5 件で計 20 件）による。

## 結論

**本体 `timeline-dsl` のサブ行配置（#549、`baseline_549`）は現状のまま維持し、今回は本体へ提案しない。**

理由は 3 つある。

1. **差が出る入力がコーパスにほとんど無い。** コーパスは 12 件・棒 42 本で、2 行以上に積まれるレーンは数えるほどしかない。
   戦略間で初期配置が違ったのは `japanese_history`（3 区間）と `time_range_chart_pagination`（2 区間）だけだった。
   この規模の結果で、全利用者のレンダリング結果を変える根拠にはならない。
2. **最も安定する `incremental` は本体の設計と合わない。** 本体の描画（CLI・WASM の `render_svg_from_source` 等）は
   状態を持たず、同じソースから同じ SVG を返す。`incremental` は前回の配置を入力に取るため、編集履歴によって
   同じソースの描画が変わる。入れるなら API と決定性の契約の両方を変えることになる。
3. **`longest_first` の改善は小さく、行数の最小性を失う。** 見た目の逆転は 0 になるが、編集安定性の改善は
   平均 0.137 → 0.104 にとどまる。さらに摂動後の配置で `baseline_549` より 1 行多くなる例があり（`japanese_history`）、
   「行数は常に最小」という #549 の性質を保証できない。

## コーパスでの比較

コーパス 12 件の集計（各列の定義は `metrics.md`）。

| strategy | moved mean の平均 | moved max の最大 | edit Δrows max の最大 | Δrows（初期配置）の合計 | inversions 合計 |
|---|--:|--:|--:|--:|--:|
| baseline_549 | 0.137 | 4 | 0 | 0 | 5 |
| preferred_first | 0.137 | 4 | 0 | 0 | 5 |
| longest_first | 0.104 | 3 | 1 | 0 | 0 |
| incremental | 0.008 | 1 | 1 | 0 | 5 |

- 全戦略・全 fixture の初期配置で重なりは 0 だった（表の overlaps）。編集後の配置（`relayout`）の重なりは、
  疑似乱数の入力に対する不変条件テストで全戦略について 0 であることを確認している。
- 正の長さの区間だけからなるレーンでは、`baseline_549` の行数は常に最大同時重なり数（下限）に一致した。
  コーパスに長さゼロの区間は無かった。
- `preferred_first` がコーパスで `baseline_549` と同じなのは、本体の DSL に行の指定が無く、コーパスに希望の行が無いため。
  希望の行を持つ手書き fixture（`intervals.json`）では、行が 1 増える代わりに希望が全て通り、moved mean が 0.65 → 0.05 になった。
- `incremental` は追加・削除・短縮の編集で既存区間の行を一切変えない（不変条件テストで検査済み）。
  代わりに、編集後の行数が `baseline_549` より 1 多くなる例がコーパス 12 件中 4 件あった。

## デモでの観察

`just serve` で全戦略を並べ、摂動版を切り替えて確認した（[スクリーンショット](images/demo-compare.png)）。

- `japanese_history` に早い時期の区間を 1 件足すと、`baseline_549` では後続の 4 区間（鎌倉〜江戸）の行が入れ替わる。
  #9 の背景にある「編集で後続が連鎖的に動く」揺れは実際に起きる。
- 同じ編集で `longest_first` は 1 区間、`incremental` は 0 区間しか動かない。`incremental` は新しい区間を下の行に置くので、
  編集を重ねると行が増えたまま戻らない。
- `longest_first` では長い時代区分が常に上の行に来るので、時代と事件が同じレーンにある年表では読みやすい。

## 本体に入れる場合の影響

提案はしないが、再検討するときのために影響を記録する。

- **レンダリング結果の変化**: `longest_first` を既定にすると、コーパスでは `japanese_history` と
  `time_range_chart_pagination` の 5 区間の行が変わる。手書き fixture を含めると 7 区間。
- **スナップショットの更新範囲**: 本体の SVG スナップショット（`crates/tdsl-render/src/snapshots/`）のうち、
  例題に対応する `china_dynasties` と `world_wars` は、lab では全戦略が `baseline_549` と同じ配置になる。
  `colliding_event_labels` と `show_table` はテスト内で組み立てた IR なので、lab では確認していない。
  IR のゴールデン（`tdsl-core` の `*_ir.snap`）は配置を含まないので変わらない。
- **`zigzag` との関係**: `LayoutStyle::Zigzag`（#565）は #549 の積み上げと排他で、zigzag のときはレーンの高さも
  交差軸のずれも積み上げの level を使わない。配置戦略を差し替えても zigzag の出力は変わらない。
  戦略を利用者が選べるようにするなら、`LayoutStyle` と同じく排他な選択肢になる。
- **`incremental` を入れる場合**: 前回の配置を呼び出し側が明示的に渡す API（例: WASM に前回の `item_levels` を
  受け取る関数を足す）にして、CLI の出力は決定的なまま保つ必要がある。

## 再検討する条件

次のいずれかが起きたら、`just fixtures` でコーパスを更新して `just report` を取り直し、この結論を見直す。

- **コーパスが育つ。** Wikidata が要る 5 例（`fixtures/corpus/SKIPPED.md`）を含めたり、実際の利用者の年表を加えたりして、
  3 行以上に積まれるレーンが十分に増える。そこでも `longest_first` の Δrows が 0 のまま安定性の改善が大きければ、
  opt-in の選択肢として提案する価値がある。
- **WebUI のライブプレビューで揺れが問題になる。** そのときは `incremental` を、前回の配置を明示的に渡す
  プレビュー専用の API として提案する。
- **DSL にサブ行を指定する構文の要望が出る。** `preferred_first` は希望を尊重しつつ重なりを出さない実装の参考になる。

## 付録: 全 fixture × 全戦略

`just report` の出力（2026-12-07）。

| fixture | strategy | intervals | rows | Δrows vs baseline | lower bound | zero-length | overlaps | moved mean | moved max | edit Δrows max | preference misses | inversions |
|---|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| baseline-549/overlapping-spans.json | baseline_549 | 2 | 2 | 0 | 2 | 0 | 0 | 0.30 | 2 | 0 | - | 0 |
| baseline-549/overlapping-spans.json | preferred_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.30 | 2 | 0 | - | 0 |
| baseline-549/overlapping-spans.json | longest_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.35 | 1 | 0 | - | 0 |
| baseline-549/overlapping-spans.json | incremental | 2 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 1 | - | 0 |
| baseline-549/touching-spans.json | baseline_549 | 2 | 1 | 0 | 1 | 0 | 0 | 0.15 | 1 | 0 | - | 0 |
| baseline-549/touching-spans.json | preferred_first | 2 | 1 | 0 | 1 | 0 | 0 | 0.15 | 1 | 0 | - | 0 |
| baseline-549/touching-spans.json | longest_first | 2 | 1 | 0 | 1 | 0 | 0 | 0.10 | 1 | 0 | - | 0 |
| baseline-549/touching-spans.json | incremental | 2 | 1 | 0 | 1 | 0 | 0 | 0.10 | 1 | 0 | - | 0 |
| baseline-549/vertical-overlap.json | baseline_549 | 2 | 2 | 0 | 2 | 0 | 0 | 0.30 | 2 | 0 | - | 0 |
| baseline-549/vertical-overlap.json | preferred_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.30 | 2 | 0 | - | 0 |
| baseline-549/vertical-overlap.json | longest_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.35 | 1 | 0 | - | 0 |
| baseline-549/vertical-overlap.json | incremental | 2 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 1 | - | 0 |
| corpus/apollo_11.json | baseline_549 | 1 | 1 | 0 | 1 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/apollo_11.json | preferred_first | 1 | 1 | 0 | 1 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/apollo_11.json | longest_first | 1 | 1 | 0 | 1 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/apollo_11.json | incremental | 1 | 1 | 0 | 1 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/apollo_11_hourly.json | baseline_549 | 1 | 1 | 0 | 1 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/apollo_11_hourly.json | preferred_first | 1 | 1 | 0 | 1 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/apollo_11_hourly.json | longest_first | 1 | 1 | 0 | 1 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/apollo_11_hourly.json | incremental | 1 | 1 | 0 | 1 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/china_dynasties.json | baseline_549 | 5 | 5 | 0 | 5 | 0 | 0 | 0.25 | 2 | 0 | - | 0 |
| corpus/china_dynasties.json | preferred_first | 5 | 5 | 0 | 5 | 0 | 0 | 0.25 | 2 | 0 | - | 0 |
| corpus/china_dynasties.json | longest_first | 5 | 5 | 0 | 5 | 0 | 0 | 0.30 | 2 | 0 | - | 0 |
| corpus/china_dynasties.json | incremental | 5 | 5 | 0 | 5 | 0 | 0 | 0.00 | 0 | 1 | - | 0 |
| corpus/feature_showcase.json | baseline_549 | 2 | 2 | 0 | 2 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/feature_showcase.json | preferred_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/feature_showcase.json | longest_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/feature_showcase.json | incremental | 2 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/fictional_empire.json | baseline_549 | 2 | 2 | 0 | 2 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/fictional_empire.json | preferred_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/fictional_empire.json | longest_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/fictional_empire.json | incremental | 2 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/global_conference_timezones.json | baseline_549 | 3 | 3 | 0 | 3 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/global_conference_timezones.json | preferred_first | 3 | 3 | 0 | 3 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/global_conference_timezones.json | longest_first | 3 | 3 | 0 | 3 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/global_conference_timezones.json | incremental | 3 | 3 | 0 | 3 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/grouped_dynasties.json | baseline_549 | 7 | 6 | 0 | 6 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/grouped_dynasties.json | preferred_first | 7 | 6 | 0 | 6 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/grouped_dynasties.json | longest_first | 7 | 6 | 0 | 6 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/grouped_dynasties.json | incremental | 7 | 6 | 0 | 6 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/internet_history.json | baseline_549 | 1 | 1 | 0 | 1 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/internet_history.json | preferred_first | 1 | 1 | 0 | 1 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/internet_history.json | longest_first | 1 | 1 | 0 | 1 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/internet_history.json | incremental | 1 | 1 | 0 | 1 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/iss_docking_second_precision.json | baseline_549 | 2 | 2 | 0 | 2 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/iss_docking_second_precision.json | preferred_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.05 | 1 | 0 | - | 0 |
| corpus/iss_docking_second_precision.json | longest_first | 2 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/iss_docking_second_precision.json | incremental | 2 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 0 | - | 0 |
| corpus/japanese_history.json | baseline_549 | 11 | 3 | 0 | 3 | 0 | 0 | 0.65 | 4 | 0 | - | 4 |
| corpus/japanese_history.json | preferred_first | 11 | 3 | 0 | 3 | 0 | 0 | 0.65 | 4 | 0 | - | 4 |
| corpus/japanese_history.json | longest_first | 11 | 3 | 0 | 3 | 0 | 0 | 0.60 | 3 | 1 | - | 0 |
| corpus/japanese_history.json | incremental | 11 | 3 | 0 | 3 | 0 | 0 | 0.10 | 1 | 1 | - | 4 |
| corpus/time_range_chart_pagination.json | baseline_549 | 4 | 4 | 0 | 4 | 0 | 0 | 0.15 | 1 | 0 | - | 1 |
| corpus/time_range_chart_pagination.json | preferred_first | 4 | 4 | 0 | 4 | 0 | 0 | 0.15 | 1 | 0 | - | 1 |
| corpus/time_range_chart_pagination.json | longest_first | 4 | 4 | 0 | 4 | 0 | 0 | 0.15 | 1 | 0 | - | 0 |
| corpus/time_range_chart_pagination.json | incremental | 4 | 4 | 0 | 4 | 0 | 0 | 0.00 | 0 | 1 | - | 1 |
| corpus/world_wars.json | baseline_549 | 3 | 2 | 0 | 2 | 0 | 0 | 0.25 | 2 | 0 | - | 0 |
| corpus/world_wars.json | preferred_first | 3 | 2 | 0 | 2 | 0 | 0 | 0.25 | 2 | 0 | - | 0 |
| corpus/world_wars.json | longest_first | 3 | 2 | 0 | 2 | 0 | 0 | 0.20 | 1 | 0 | - | 0 |
| corpus/world_wars.json | incremental | 3 | 2 | 0 | 2 | 0 | 0 | 0.00 | 0 | 1 | - | 0 |
| intervals.json | baseline_549 | 6 | 4 | 0 | 4 | 0 | 0 | 0.65 | 3 | 0 | 2/4 | 2 |
| intervals.json | preferred_first | 6 | 5 | +1 | 4 | 0 | 0 | 0.05 | 1 | 1 | 0/4 | 3 |
| intervals.json | longest_first | 6 | 4 | 0 | 4 | 0 | 0 | 0.90 | 3 | 0 | 2/4 | 1 |
| intervals.json | incremental | 6 | 4 | 0 | 4 | 0 | 0 | 0.15 | 1 | 0 | 2/4 | 2 |

