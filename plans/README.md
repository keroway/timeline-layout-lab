# 実験計画: 本体より良いサブ行配置戦略を探す

2026-12-05 策定。各段階の仕様は Issue 本文が正本で、このファイルは目的・判断・順序・状態だけを持つ。

## 目的

本体 `timeline-dsl` のサブ行配置（keroway/timeline-dsl#549、`crates/tdsl-render/src/layout.rs` の
`assign_bar_stack_levels`）を基準線として lab 上で再現し、別の配置戦略と指標で比べる。
良い戦略が見つかれば本体へ提案し、見つからなければその結論を記録して閉じる。

## 前提となる判断

- **比べる単位は本体の「レーン内のサブ行」。** 本体の `lane` は DSL で宣言する意味的なグループで、
  重なり回避はレーンごとに行われる。lab の「レーン」はこのサブ行に相当するので、入力モデルを
  本体に揃える（レーン・出現順・小数年座標）。
- **行数は改善対象にしない。** 開始順の貪欲法は区間グラフ彩色で最適で、正の長さの区間だけなら行数は
  最大同時重なり数に一致する。長さゼロの区間（本体は `end.max(start)` で作りうる）はこの等式から外れる
  （例: `[0,2)` と `[1,1)` で 2 行を使うが、半開区間の最大同時重なり数は 1）ため、別に評価する。
  比べるのは「編集安定性」「意図した行の尊重」「見た目」で、行数は他戦略の悪化分を測るためだけに使う。
- **決定性の保証は維持する。** 並べ替えはアダプター側の責務という既存契約を守り、全戦略で
  native / js の出力一致を CI で検査する。

## 順序と状態

| 段階 | Issue | 内容 | 依存 | 状態 |
|---|---|---|---|---|
| 1 | [#2](https://github.com/keroway/timeline-layout-lab/issues/2) | 入力モデルを本体に揃え fixture v2 と JSON 境界へ移行 | なし | DONE |
| 2 | [#3](https://github.com/keroway/timeline-layout-lab/issues/3) | 基準線 `baseline_549`（本体 #549 と同等） | #2 | DONE |
| 3 | [#4](https://github.com/keroway/timeline-layout-lab/issues/4) | tdsl IR → fixture アダプターと実データコーパス | #2 | TODO |
| 4 | [#5](https://github.com/keroway/timeline-layout-lab/issues/5) | native / js 比較ハーネス（CI） | #3（#4） | TODO |
| 5 | [#6](https://github.com/keroway/timeline-layout-lab/issues/6) | 決定的な摂動版の生成 | #2 | TODO |
| 6 | [#7](https://github.com/keroway/timeline-layout-lab/issues/7) | 評価指標と比較表 `just report` | #3, #6 | TODO |
| 7 | [#8](https://github.com/keroway/timeline-layout-lab/issues/8) | 戦略 `preferred_first` | #3, #7 | TODO |
| 8 | [#9](https://github.com/keroway/timeline-layout-lab/issues/9) | 戦略 `longest_first` / `incremental` | #3, #6, #7 | TODO |
| 9 | [#10](https://github.com/keroway/timeline-layout-lab/issues/10) | デモで戦略と指標を比較表示 | #7, #8, #9 | TODO |
| 10 | [#11](https://github.com/keroway/timeline-layout-lab/issues/11) | 結果のまとめと本体への提案可否 | #7, #8, #9 | TODO |

状態は TODO / IN PROGRESS / DONE / BLOCKED（理由を一行）/ REJECTED（理由を一行）。

#2 の後は #3・#4・#6 を並行できる。#7 までで基準線の評価が揃い、#8・#9 が比較対象を増やす。

## 既知のリスク

- 本体の IR JSON は小数年座標を持たないため、#4 で本体の換算（`start_frac_with_second` /
  `end_frac_with_second`）を移植する。本体側で換算が変わると黙ってずれる。一致しない場合は本体に
  換算結果を出力する機能を提案する（#4 の STOP 条件）。
- 本体の DSL にはサブ行を指定する構文が無い。`preferred_first`（#8）の評価は、構文を追加する価値が
  あるかを判断する材料にとどまる。
