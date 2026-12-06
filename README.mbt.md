# Timeline layout laboratory

MoonBit で年表の区間を決定的にレーン配置する、小さな実験プロジェクトです。

`fixtures/intervals.json`（`timeline-ir-subset-v2`）は Timeline DSL の `TimelineIr` 全体を取り込まず、表示検討に必要な区間だけを正規化するアダプター境界です。各区間はレーン（`lane`）、IR 上の出現順（`order`）、小数年の `start` / `end`、任意の希望サブ行（`preferredLevel`）を持ちます。入力は `(lane, start, end, order)` で昇順にする契約で、重なり回避はレーンごとのサブ行として行います。

```sh
moon test --target native --package username/timeline-layout-lab
moon test --target js
moon build --target js
python3 -m http.server 8080 --bind 127.0.0.1
just compare   # 全 fixture × 全戦略の配置が native と js で一致するか
```

`fixtures/corpus/` は `just fixtures` が本体 `timeline-dsl/examples` の IR から生成した実データの fixture で、`adapter/` パッケージが IR を fixture v2 に変換します（本体の小数年換算を移植した読み取り専用アダプター）。

`demo/index.html` は fixture を読み込んで並べ替え、JSON のまま MoonBit の JS 出力へ渡し、返った全戦略（本体 #549 と同等の baseline_549、希望の行を制約付きで尊重する preferred_first）の配置をレーンごとに表示します。MoonBit 側は `@json` で fixture を読み、不正な入力は既定値に落とさずエラーにします。年は負値や小数も扱える座標計算です。

最初の実験では Timeline DSL のパーサー、SVG レンダラー、既存製品のソースは扱いません。次の段階の計画（本体のサブ行配置を基準線に、別の配置戦略を比べる）は [`plans/README.md`](plans/README.md) にあります。
