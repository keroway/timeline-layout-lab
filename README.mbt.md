# Timeline layout laboratory

MoonBit で年表の区間を決定的にレーン配置する、小さな実験プロジェクトです。

`fixtures/intervals.json` は Timeline DSL の `TimelineIr` 全体を取り込まず、表示検討に必要な区間だけを正規化するアダプター境界です。入力は `start`、`end`、`id` で昇順にする契約です。

```sh
moon test --target native --package username/timeline-layout-lab
moon test --target js
moon build --target js
python3 -m http.server 8080 --bind 127.0.0.1
```

`demo/index.html` は fixture を読み込み、正規化行に変換して MoonBit の JS 出力へ渡し、返った greedy と preferred の配置を表示します。年は負値も扱える座標計算です。

最初の実験では Timeline DSL のパーサー、SVG レンダラー、既存製品のソースは扱いません。次段階では、`tdsl build --pretty` の JSON をこの fixture 形式に変換する読み取り専用アダプターを追加し、同じ fixture に対する native と JS のテスト結果を比較します。
