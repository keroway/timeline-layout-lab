# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 位置づけ

[MoonBit](https://docs.moonbitlang.com) で年表の区間を決定的にレーン配置する小さな実験プロジェクト。
`timeline-dsl`（Rust 製の DSL 本体、隣接リポジトリ）のレイアウト検討用で、DSL のパーサー・SVG レンダラー・
既存製品のソースはここでは扱わない。
実験の目的・順序・状態は [`plans/README.md`](plans/README.md) が正本（各段階の仕様は Issue 本文）。
本体のサブ行配置（keroway/timeline-dsl#549）を基準線として再現し、別の配置戦略と比べる。
2026-12-07 に計画の全段階を終え、「本体へは提案しない」と結論した（[`docs/findings.md`](docs/findings.md)）。
2026-12-08 の第 2 期でコーパスを 42 件に増やし、事前に決めた基準で同じ結論を確定した。
**lab は凍結している。** 再検討の条件（`docs/findings.md`）に当たらない限り、新しい作業を始めない。

## コマンド

```sh
moon check                                                          # 型検査
moon test --target js                                               # 全テスト（既定ターゲット）
moon test --target native --package username/timeline-layout-lab    # native はライブラリパッケージ限定（adapter も同様に指定）
moon test --target js -p username/timeline-layout-lab -f timeline-layout-lab_test.mbt -i 0   # 単一テスト（ファイル内の 0 始まり index）
moon test --update                                                  # スナップショット更新
moon build --target js                                              # デモ用の JS 出力
python3 -m http.server 8080 --bind 127.0.0.1                                         # リポジトリルートで起動し /demo/ を開く
moon info && moon fmt                                               # 作業の最後に必ず実行
```

- native テストに `--package` が要るのは、`cmd/main` と `cmd/ir2fixture` が `extern "js"` を持つ JS 専用パッケージだから。
  ライブラリパッケージ（ルートと `adapter/`）を足したら `justfile` と `ci.yml` の native テストにも足す。
- `just report` は全 fixture × 全戦略の評価指標（行数・編集安定性・意図の尊重・見た目）を Markdown の表で出す。
  列の定義は [`docs/metrics.md`](docs/metrics.md)。
- `just compare` は全 fixture × 全戦略（＋摂動版）の配置を native と js で出力し、バイト一致を確認する
  （`just check` と CI にも入っている）。出力は `_build/compare/` に残る。
- `harness/moon.pkg` と `harness/fixture_list.mbt` は `scripts/sync-harness.sh` が `fixtures/**/*.json` から
  生成する。fixture を足したら `scripts/sync-harness.sh`（`just fixtures` も最後に実行する）を回してコミットする。
- `just fixtures` は隣接の `../timeline-dsl/examples/*.tdsl` を `tdsl build --offline` で変換し
  `fixtures/corpus/` を作り直す（`tdsl` と `node` が要る）。手で編集しない。
- `just wikidata-fixtures` は `corpus-src/themes.tsv` の題材と、オフラインで解決できない本体の例を
  Wikidata から取得して `fixtures/corpus/wikidata/` を作り直す（要ネットワーク）。`corpus-src/wikidata/*.tdsl` は
  あれば再利用する。題材は第 2 期の判定用に固定してあるので、結果を見て足し引きしない（`corpus-src/README.md`）。
- `moon info` は `pkg.generated.mbti`（公開インターフェース）を再生成する。手で編集しない。
  差分が出なければ外部から見える変更は無い。差分が出たら意図どおりか確認する。
- `moon ide`（`peek-def` / `outline` / `find-references`）でコードを辿れる。
- 完了前の検証は `just check`（`.github/workflows/ci.yml` と同じ手順 + shellcheck + typos）。
  `just --list` で他のタスクも見られる。`moon` は公式インストーラで `~/.moon/bin` に入る。
- CI のツールチェーン版は `ci.yml` の `MOONBIT_INSTALL_VERSION` で固定している（Renovate 非対応、手動更新）。
- Stop hook（`.claude/hooks/post-stop-check.sh`）は `.mbt` / `moon.*` / `fixtures/` の変更時に
  check / fmt --check / test を回す。一時停止は `TIMELINE_LAYOUT_LAB_SKIP_STOP_HOOK=1`。
- lefthook は pre-commit（gitleaks / fmt / typos / shellcheck / actionlint）と pre-push（`just check`）。
  クローン後に `lefthook install` が要る。
- osv-scan は置いていない。外部依存が無く、osv-scanner は MoonBit(mooncakes) に未対応のため。
  `moon add` で依存を足すときに再検討する。
- `.github/agent-automation.yml` は `enabled: false`（横断セルフ改善ループの対象外）。

## アーキテクチャ

データは次の順に流れる。境界が 3 つあり、それぞれ契約が違う。

0. **`adapter/`（読み取り専用の IR アダプター）** — `tdsl build` の IR JSON を fixture v2 に変換する。
   `span` / `event_range` だけを取り込み（`event` は捨てるが `order` は `items[]` 上の index のまま）、
   小数年は本体の `start_frac_with_second` / `end_frac_with_second`（`end_frac` は年・月・日の末尾まで含む）を
   演算順まで同じに移植し、`end.max(start)` に丸め、`(lane, start, end, order)` で並べる。
   `cmd/ir2fixture`（Node 専用）と `scripts/build-corpus.sh` が `fixtures/corpus/` を生成する。
   各 fixture の `meta` に元ファイル・`tdsl --version`・timeline-dsl の commit を記録し、
   Wikidata が要る例と棒の無い例は `fixtures/corpus/SKIPPED.md` に理由を残す。
   本体の換算が変わると黙ってずれるので、`tdsl` を上げたら `just fixtures` の差分を確認する。

1. **`fixtures/intervals.json`** — `TimelineIr` 全体ではなく、表示検討に必要な区間だけを正規化した
   アダプター境界（`adapter: "timeline-ir-subset-v2"`）。各区間は `id`・`lane`（DSL の意味的なレーン）・
   `order`（IR 上の出現順）・`start` / `end`（小数年）・任意の `preferredLevel`（レーン内の希望サブ行、
   省略か `null` で希望なし）を持つ。
2. **`demo/index.html`** — fixture も並べ替えも持たない表示専用ページ。`globalThis.layoutLab(fixture, perturbation)`
   が返す JSON（fixture 一覧・摂動版一覧・戦略ごとの配置と指標・編集で動いた区間）を描画し、fixture と摂動版を
   選ぶたびに呼び直す。
3. **`cmd/main/main.mbt`** — `@harness.demo_json` を `extern "js"` で `globalThis.layoutLab` に公開するだけの
   実行可能パッケージ。ロジックは持たない。`demo_json`（`harness/demo.mbt`）は `harness/` に埋め込んだ全 fixture
   （並べ替え契約を満たした状態でコミットされている）を使う。
4. **`timeline-layout-lab.mbt`（ルートパッケージ）** — 配置アルゴリズム本体（本体 #549 を再現した基準線 `baseline_549`、希望の行を制約付きで尊重する
   `preferred_first`、編集安定性を狙う `longest_first` / `incremental`。後の 3 つは `rows.mbt` の
   疎な行管理を共有する）、
   fixture の読み取り `parse_fixture`、JSON 境界 `layouts_json`。戻り値は
   `strategies()` の戦略名ごとの `[{id, level}...]`（入力順。例 `{"baseline_549": [...], "preferred_first": [...]}`）か、
   不正入力なら `{"error": "..."}`（JS 側で並べ替えた fixture を渡す境界。現在のデモは `demo_json` を使う）。
   `level` はレーン内のサブ行（本体の `assign_bar_stack_levels` が割り当てるもの）。

守るべき契約:

- **並べ替えはアダプター側の責務。** `baseline_549` は入力が `(lane, start, end, order)` 昇順である前提で、自分では
  並べ替えない。全バックエンドで同じ入力から同じ出力を得るための決定で、MoonBit 側にソートを足さない。
  `parse_fixture` も並びを変えず、ファイル順のまま返す。
- **重なり回避はレーンごと。** `baseline_549` は `lane` ごとに独立してサブ行を割り当てる。
- **端点が接するだけの区間は同じサブ行を再利用する**（本体と同じ `start >= level_end` 判定）。`end < start` は本体と同じく `end.max(start)` に丸める。
- **不正な fixture は既定値に落とさずエラーにする。** `parse_fixture` は型違い・欠けたフィールド・
  負や非整数の `order` / `preferredLevel`・`end < start`・重複 `id`・別の `adapter` で `FixtureError` を投げる。
- **fixture はビルド時に埋め込む。** ルートの `moon.pkg` の `pre-build`（`:embed`）が
  `fixtures/intervals.json` から `fixture_embed.mbt`（gitignore 済み）を生成し、`sample_fixture_json()` で
  返す。ファイルシステムを使わずに native / js の両方でテストから読むため。
  テスト専用の fixture（`fixtures/baseline-549/` の本体テスト移植）は出力名を `*_embed_test.mbt` にして
  ブラックボックステストにだけ埋め込む（ライブラリの公開 API に出さない）。
- **摂動版はコミットせず実行時に生成する**（`perturb.mbt`、#6）。乱数は `UInt` の xorshift32 だけを使い
  （乗算のオーバーフロー挙動に依存しない）、座標は fixture の時間幅の 1/16 刻みで動かして浮動小数の誤差を
  出さない。`lane` の比較は `String::lexical_compare`（UTF-16 コード単位、JS の `<` と一致）で、
  `String` の `compare`（長さ優先）を並べ替えに使わない。同じ期待値を native / js の両方で通す
  スナップショットテストがバックエンド間の一致を保証する。
- **デモは debug ビルドの固定パスを import する**（`_build/js/debug/build/cmd/main/main.js`）。
  `--release` でビルドしたりパッケージ構成を変えたりしたら `demo/index.html` も合わせる。
  `../_build/` を相対パスで import するので、HTTP サーバーはリポジトリルートで起動する。
  fixture はビルドに埋め込まれるので、fixture を変えたら `moon build --target js` し直す（`just serve` が行う）。
- **全戦略は native / js で同じ出力を返す。** `harness/` が全 fixture をビルド時に埋め込み、`cmd/compare`
  （バックエンド非依存の実行可能パッケージ）が `strategy lane id level` を 1 行ずつ出す。
- **戦略は `strategies()`（`metrics.mbt`）に `Strategy` として登録する。** 前回の配置を使わない戦略は
  `Strategy::stateless(name, fn)`、前回の配置を使う戦略（`incremental`）は `relayout` も与える。
  `just compare`・`just report`・デモ（`layouts_json`）はこの一覧を回すので、新しい戦略はここに足すだけで対象になる。先頭は基準線 `baseline_549` のままにする（Δrows の基準）。
- `sample_intervals()` と `fixtures/intervals.json` は `main` レーンの区間は同じだが `preferredLevel` が違い
  （fixture は gamma=2, delta=0）、fixture には小数年の `side` レーンもある。

## MoonBit の規約

- コードは `///|` で区切るブロック単位。ブロックの順序は意味を持たないので、ブロックごとに独立して扱える。
- パッケージはディレクトリ単位で、各ディレクトリの `moon.pkg` が依存を宣言する。
  ブラックボックステストは `_test.mbt`、ホワイトボックステストは `_wbtest.mbt`。
- 非推奨にしたブロックは各ディレクトリの `deprecated.mbt` に寄せる。
- 安定した結果には `assert_eq` か `assert_true(pattern is Pattern(...))` を使う。
  構造をまるごと記録するスナップショットテストでは `Show` ではなく `Debug` を derive して
  `debug_inspect` を使う。
- 未カバー箇所は `moon coverage analyze > uncovered.log` で確認できる。

## 注意点

- モジュール名は `moon new` の雛形のまま `username/timeline-layout-lab`。`moon.mod`、`cmd/main/moon.pkg` の
  import、`--package` 引数、`pkg.generated.mbti` に現れるので、改名するときは全部そろえる。
- `README.md` は `README.mbt.md` への symlink。編集は `README.mbt.md` 側で行う。
- `AGENTS.md` はこのファイルへの symlink（ワークスペース共通ルール）。
