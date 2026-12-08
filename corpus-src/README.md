# Wikidata コーパスの題材

`themes.tsv` は第 2 期の判定（`plans/README.md`）に使う題材の一覧。列はタブ区切りで
`fixture 名`・`種類`・`年表の題名`・`日本語版 Wikipedia の記事名（カンマ区切り）`。

- 題材は配置結果を見る前に決めて、データの取得より先にコミットした。結果を見て足し引きしない。
- `scaffold`: `tdsl scaffold wikidata --lane-mode single` で、題材の全項目を 1 レーンに置く。
- `officeholders`: 人物ごとのレーンに、役職（P39）を `expand claim(P39)` で 1 件ずつ区間にする
  （本体の `examples/officeholder_wikidata.tdsl` と同じ形）。
- Wikidata に期間が無くて区間にならない項目は、そのまま欠ける。代わりの項目は足さない。
- 記事名の解決先が誤っている（別の対象になる）場合だけ記事名を直し、理由を下に残す。

## 記事名の修正

取得時に `tdsl resolve` が解決できなかった 3 件だけ、同じ対象を指す記事名に直した（配置結果を見る前）。

- `蜀` → `蜀漢`
- `李世民` → `太宗 (唐)`
- `リンドン・B・ジョンソン` → `リンドン・ジョンソン`
