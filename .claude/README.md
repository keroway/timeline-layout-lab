# timeline-layout-lab — Claude Code Setup

このディレクトリは Claude Code の共有設定です。リポジトリルートの
`CLAUDE.md`（`AGENTS.md` はその symlink）と一緒に読んでください。
Codex / pi では、各ハーネス固有の設定・hook は対応する公式ドキュメントに読み替えます。

## 構成

```
.claude/
├── hooks/
│   └── post-stop-check.sh     # Stop: 変更範囲に応じた決定的検証
├── settings.json              # 共有設定（コミット対象）
├── settings.local.json        # 個人設定（.gitignore で除外）
└── README.md                  # この設定の説明書
```

PostToolUse の整形 hook（`format-on-write.sh`）は置いていない。`moon fmt` は
ファイル単位ではなくパッケージ単位で整形するため、作業の最後に `just fmt` を回す運用にしている。

## 依存ツール

| ツール | 用途 | 必須？ |
|---|---|---|
| `moon`（MoonBit） | check / fmt / test | 必須（Stop hook は無ければ exit 2）。`~/.moon/bin` を自動で PATH に足す |
| `shellcheck` | hook 自身の静的解析 | hook を変更したときのみ必須 |
| `jq` | hook payload の JSON 抽出 | 任意（フォールバックあり） |

## Hooks の挙動 `[Claude Code]`

### Stop: `post-stop-check.sh`

- 発火条件: Claude Code の応答完了時（変更がなければ即終了）
- 動作: uncommitted / untracked / unpushed の変更を分類し、`*.mbt` / `*.mbti` /
  `moon.mod` / `moon.pkg` / `fixtures/` に変更があれば CI と同じ
  `moon check --deny-warn` / `moon fmt --check` / `moon test`（js・native）を実行する。
  hook 自身を変更したら `shellcheck` を実行する
- 失敗時: exit 2。ツール不在など「検証できない」場合も silent-pass しない
- 一時的に止めたい場合: `TIMELINE_LAYOUT_LAB_SKIP_STOP_HOOK=1`

## 他環境への移植

- hook は `#!/usr/bin/env bash` を使う
- 絶対パスは `$CLAUDE_PROJECT_DIR` または `git rev-parse --show-toplevel` で解決する
- `settings.local.json`、作業メモ、worktree は `.gitignore` で除外する

新しい開発者がクローン後に必要な追加手順: MoonBit ツールチェーンの導入
（`curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash`）と `lefthook install`。
