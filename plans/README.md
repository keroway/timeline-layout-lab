# 実験計画: 本体より良いサブ行配置戦略を探す

**状態: 凍結（2026-12-08）。** 結論は末尾の「第 2 期の結論」。

2026-12-05 策定（第 2 期は 2026-12-08、末尾の節）。各段階の仕様は Issue 本文が正本で、このファイルは目的・判断・順序・状態だけを持つ。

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
| 3 | [#4](https://github.com/keroway/timeline-layout-lab/issues/4) | tdsl IR → fixture アダプターと実データコーパス | #2 | DONE |
| 4 | [#5](https://github.com/keroway/timeline-layout-lab/issues/5) | native / js 比較ハーネス（CI） | #3（#4） | DONE |
| 5 | [#6](https://github.com/keroway/timeline-layout-lab/issues/6) | 決定的な摂動版の生成 | #2 | DONE |
| 6 | [#7](https://github.com/keroway/timeline-layout-lab/issues/7) | 評価指標と比較表 `just report` | #3, #6 | DONE |
| 7 | [#8](https://github.com/keroway/timeline-layout-lab/issues/8) | 戦略 `preferred_first` | #3, #7 | DONE |
| 8 | [#9](https://github.com/keroway/timeline-layout-lab/issues/9) | 戦略 `longest_first` / `incremental` | #3, #6, #7 | DONE |
| 9 | [#10](https://github.com/keroway/timeline-layout-lab/issues/10) | デモで戦略と指標を比較表示 | #7, #8, #9 | DONE |
| 10 | [#11](https://github.com/keroway/timeline-layout-lab/issues/11) | 結果のまとめと本体への提案可否 | #7, #8, #9 | DONE |

状態は TODO / IN PROGRESS / DONE / BLOCKED（理由を一行）/ REJECTED（理由を一行）。

#2 の後は #3・#4・#6 を並行できる。#7 までで基準線の評価が揃い、#8・#9 が比較対象を増やす。

## 結論（2026-12-07）

**本体 `timeline-dsl` へは提案しない。** 根拠と再検討の条件は [`docs/findings.md`](../docs/findings.md)。

- コーパス（12 件・棒 42 本）では戦略間の差が出る入力がほとんど無く、全利用者の描画を変える根拠にならない。
- 最も安定する `incremental` は前回の配置を入力に取るため、状態を持たず決定的な本体の描画 API と合わない。
- `longest_first` は見た目の逆転を 0 にするが、編集安定性の改善は小さく（moved mean 0.137 → 0.104）、
  編集後に行数の最小性を失う例がある。

コーパスが育つ・WebUI のライブプレビューで揺れが問題になる・DSL にサブ行指定の要望が出る、のいずれかで見直す。

## 既知のリスク

- 本体の IR JSON は小数年座標を持たないため、#4 で本体の換算（`start_frac_with_second` /
  `end_frac_with_second`）を移植する。本体側で換算が変わると黙ってずれる。一致しない場合は本体に
  換算結果を出力する機能を提案する（#4 の STOP 条件）。
- 本体の DSL にはサブ行を指定する構文が無い。`preferred_first`（#8）の評価は、構文を追加する価値が
  あるかを判断する材料にとどまる。

## 第 2 期: 結論を確定させる（2026-12-08 策定）

第 1 期の「提案しない」は、最大の根拠がコーパスの小ささ（12 件・棒 42 本）で、差が無い証拠ではなく証拠不足だった。
第 2 期はこれを確定させて lab を閉じる。

### ゴール

**`longest_first` を opt-in の選択肢として本体へ提案するか否かを、事前に決めた基準と十分なコーパスで確定させ、
そこで lab を閉じる。**

- 判定対象は `longest_first` だけ。コーパスで決着がつくのがこれだけだから。
- `incremental`（ライブプレビューでの揺れが前提）と `preferred_first`（サブ行指定の要望が前提）はコーパスを増やしても
  判定できない。`docs/findings.md` の再検討条件のまま残す。
- lab の目的は本体の検討だけ。MoonBit 側の作り込みやライブラリ化は目的にしない。

### 判定基準

コーパスを見る前に固定する（#25）。集計の対象は `fixtures/corpus/`、基準線は `baseline_549`。
変える場合は理由をここに残す。

| 判定 | 条件 | 閉じ方 |
|---|---|---|
| 規模に届かない | `baseline_549` で 3 行以上に積まれるレーンが 20 未満 | 「実データでは積み上げ自体が稀」を結論として凍結 |
| 提案する | 「moved mean の平均」が基準線比で 30% 以上改善し、かつ「edit Δrows max の最大」が 1 以下 | 本体に opt-in の提案 Issue を起票 |
| 提案しない | 改善が 30% 未満、または edit Δrows max が 2 以上の fixture がある | 結論を記録して凍結 |

上から順に当てはめる。改善率は `(基準線 − longest_first) / 基準線` を丸め前の値で計算し、表示用の 3 桁の値は使わない。
基準線の「moved mean の平均」が 0 なら改善の余地が無いので「提案しない」とする。
第 1 期のコーパスでは改善は約 24%（0.137 → 0.104）で、3 行以上に積まれるレーンは 20 に届かない。

### 順序と状態

| 段階 | Issue | 内容 | 依存 | 状態 |
|---|---|---|---|---|
| 1 | [#25](https://github.com/keroway/timeline-layout-lab/issues/25) | 判定基準を事前に固定する | なし | DONE |
| 2 | [#26](https://github.com/keroway/timeline-layout-lab/issues/26) | Wikidata 由来の実データでコーパスを拡充する | #25 | DONE |
| 3 | [#27](https://github.com/keroway/timeline-layout-lab/issues/27) | 判定に使うコーパス集計と規模別・対比較の表を `just report` に足す | #25 | DONE |
| 4 | [#28](https://github.com/keroway/timeline-layout-lab/issues/28) | 再評価し、判定して lab を閉じる | #26, #27 | DONE |

#26 と #27 は並行できる。

### 第 2 期のリスク

- **題材の選び方で結果が変わる。** 題材は配置結果を見る前に決め、結果を見て fixture を足し引きしない。
  乱数で作る合成データは判定に使わない。
- **Wikidata の内容は変わる。** fixture をコミットし、`meta` に QID・取得日・`tdsl --version` を残して、
  評価をネットワーク無しで再現できるようにする。

## 第 2 期の結論（2026-12-08）

判定表の **「提案しない」** に該当した（3 行以上のレーン 40、`longest_first` の改善率 -37.3%、
edit Δrows max の最大 2）。本体への提案 Issue は起票せず、lab を凍結する。
根拠と再検討の条件は [`docs/findings.md`](../docs/findings.md)。
