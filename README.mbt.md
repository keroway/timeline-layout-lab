# Timeline layout laboratory

> **凍結（2026-12-08）:** 実験は終了しました。本体へは提案しないと結論しています（[`docs/findings.md`](docs/findings.md)）。

MoonBit で年表の区間を決定的にレーン配置する、小さな実験プロジェクトです。

`fixtures/intervals.json`（`timeline-ir-subset-v2`）は Timeline DSL の `TimelineIr` 全体を取り込まず、表示検討に必要な区間だけを正規化するアダプター境界です。各区間はレーン（`lane`）、IR 上の出現順（`order`）、小数年の `start` / `end`、任意の希望サブ行（`preferredLevel`）を持ちます。入力は `(lane, start, end, order)` で昇順にする契約で、重なり回避はレーンごとのサブ行として行います。

```sh
moon test --target native --package username/timeline-layout-lab
moon test --target js
moon build --target js
python3 -m http.server 8080 --bind 127.0.0.1
just compare   # 全 fixture × 全戦略の配置が native と js で一致するか
```

`fixtures/corpus/` は `just fixtures` が本体 `timeline-dsl/examples` の IR から生成した実データの fixture で（`fixtures/corpus/wikidata/` は `just wikidata-fixtures` が Wikidata から生成）、`adapter/` パッケージが IR を fixture v2 に変換します（本体の小数年換算を移植した読み取り専用アダプター）。

`demo/index.html` は fixture（コーパスを含む）を選んで全戦略の配置を横に並べ、`just report` の指標と一緒に表示します。摂動版（1 件の追加・削除・延長・短縮）を選ぶと、編集後の配置で行が変わった区間を強調します。MoonBit 側は `@json` で fixture を読み、不正な入力は既定値に落とさずエラーにします。年は負値や小数も扱える座標計算です。

![全戦略の比較表示](docs/images/demo-compare.png)

最初の実験では Timeline DSL のパーサー、SVG レンダラー、既存製品のソースは扱いません。本体のサブ行配置を基準線に別の配置戦略を比べた計画は [`plans/README.md`](plans/README.md)、結果と結論（本体へは提案しない）は [`docs/findings.md`](docs/findings.md) にあります。
