## Summary

この PR で行った最小のまとまった変更。

## Why

関連 Issue と、`CLAUDE.md`（アーキテクチャの契約）にどう沿うか。

## Validation

- [ ] `just check`（moon check --deny-warn / fmt --check / mbti 差分なし / js・native テスト / typos）
- [ ] デモに影響する変更なら `just serve` で `/demo/` を目視確認

## Scope check

- [ ] 無関係なリファクタリングを含めていない
- [ ] 並べ替えをアダプター側の責務のまま保っている（MoonBit 側にソートを足していない）
- [ ] 振る舞い・契約が変わる場合は `CLAUDE.md` / `README.mbt.md` を更新した
