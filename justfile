# keroway 標準 justfile（MoonBit リポジトリ向け: moon コマンドへの薄い委譲のみ）
# AI エージェントは最初に `just --list` を叩く。

default:
    @just --list

# 型検査
build:
    moon check

# 全テスト（js 全体 + native はルートパッケージ限定。cmd/main が extern "js" を持つため）
test:
    moon test --target js
    moon test --target native --package username/timeline-layout-lab
    moon test --target native --package username/timeline-layout-lab/adapter
    moon test --target native --package username/timeline-layout-lab/harness

# 整形と公開インターフェース（pkg.generated.mbti）の再生成。作業の最後に実行する
fmt:
    moon info
    moon fmt

# デモ用の JS 出力（demo/index.html は debug ビルドの固定パスを import する）
demo-build:
    moon build --target js

# timeline-dsl/examples を tdsl build --offline で fixture v2 に変換し fixtures/corpus/ に書く
fixtures timeline_dsl="../timeline-dsl": demo-build
    scripts/build-corpus.sh {{quote(timeline_dsl)}}
    scripts/sync-harness.sh

# Wikidata から fixtures/corpus/wikidata/ を作り直す（要ネットワーク。題材は corpus-src/themes.tsv）
wikidata-fixtures timeline_dsl="../timeline-dsl": demo-build
    scripts/build-wikidata-corpus.sh {{quote(timeline_dsl)}}
    scripts/sync-harness.sh

# 全 fixture × 全戦略の評価指標を Markdown の表で出す（定義は docs/metrics.md）
report:
    moon run --target native cmd/report

# 全 fixture × 全戦略（＋摂動版）の配置を native と js で出力し、一致を確認する
compare:
    scripts/sync-harness.sh
    git diff --exit-code -- harness/
    scripts/compare.sh

# リポジトリルートで HTTP サーバーを起動し /demo/ を開く
serve: demo-build
    python3 -m http.server 8080 --bind 127.0.0.1

# .github/workflows/ci.yml と同じ手順。Stop hook と lefthook の pre-push もこれを呼ぶ。
# typos は CI では workflow-lint.yml（共有 reusable workflow）側で実行される。
check:
    moon check --deny-warn
    moon fmt --check
    moon info
    git diff --exit-code -- '*.mbti'
    moon test --target js
    moon test --target native --package username/timeline-layout-lab
    moon test --target native --package username/timeline-layout-lab/adapter
    moon test --target native --package username/timeline-layout-lab/harness
    scripts/sync-harness.sh
    git diff --exit-code -- harness/
    scripts/compare.sh
    shellcheck .claude/hooks/post-stop-check.sh scripts/*.sh
    typos
