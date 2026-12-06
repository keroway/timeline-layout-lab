# 配置戦略の評価指標

`just report` が全 fixture × 全戦略について出す表の列の定義。計算は `metrics.mbt` の `evaluate`、
表の組み立ては `harness/harness.mbt` の `markdown_report`。
戦略は `strategies()`（`metrics.mbt`）に登録した順に並び、先頭の `baseline_549`（本体 #549 の再現）が基準になる。

区間の重なりは半開区間 `[start, end)` で考える。レーン（DSL の `lane`）をまたぐ比較はしない。

## 列

| 列 | 定義 | 良い方向 |
|---|---|---|
| intervals | fixture の区間数 | — |
| rows | レーンごとの行数（`max level + 1`）の合計 | 小さい |
| Δrows vs baseline | `rows` − `baseline_549` の `rows` | 0 |
| lower bound | レーンごとの最大同時重なり数（1 点を覆う半開区間の最大数）の合計 | — |
| zero-length | `end <= start` の区間数 | — |
| overlaps | 同じレーン・同じ行で `a.start < b.end && b.start < a.end` を満たす組の数 | 0（0 でなければ配置として不正） |
| moved mean / max | 摂動版ごとに、編集対象以外で行が変わった区間の数の平均と最大 | 小さい |
| edit Δrows max | 摂動版ごとの「`relayout` の行数 − 同じ摂動版での `baseline_549` の行数」の最大。安定のために払った行数 | 0 |
| preference misses | `preferredLevel` を持つ区間のうち、その行に置かれなかった数 / 持つ区間の数（無ければ `-`） | 小さい |
| inversions | 同じレーンで、長い方の区間が短い方より下の行（大きい level）にある組の数 | 小さい |

## 補足

- **行数は改善対象にしない。** 開始順の貪欲法は区間グラフ彩色で最適なので、正の長さの区間だけからなるレーンでは
  `baseline_549` の行数が lower bound に一致する（`harness/harness_test.mbt` で全 fixture について検査している）。
  他の戦略の `rows` は、行数がどれだけ悪化したかを測るためだけに使う。
- **長さゼロの区間は lower bound に数えない。** `[s, s)` はどの点も覆わないが、本体は `start >= level_end` で行を
  選ぶため、`[0,2)` と `[1,1)` で 2 行を使う。zero-length が 0 でないレーンでは rows が lower bound を上回りうる。
  一方 overlaps では、長さゼロの区間が別の区間の内側にあれば重なりとして数える（描画すると棒が衝突するため）。
- **編集安定性**は #6 の摂動版（`perturbations(intervals, 1, 5)`、種類ごとに 5 件で計 20 件）に対して、元の配置と
  摂動後の配置を id で突き合わせて数える。追加・削除された区間自身と、端点を動かした区間自身は数えない。
  摂動後の配置は `Strategy.relayout(摂動版, 元の配置)` で作る。前回の配置を使わない戦略（`Strategy::stateless`）は
  一から配置し直し、`incremental` は前回の行を維持しようとする。表の rows / Δrows は編集前の配置の値なので、
  前回の行に固執して増えた行は edit Δrows max で読む。
- `strategies()` の全戦略は有効な配置（overlaps = 0）を返す。全 fixture で `harness/harness_test.mbt` が検査する。
  希望の行を検査なしで返すだけだった旧 `preferred` は #8 で削除し、`preferred_first` に置き換えた。
