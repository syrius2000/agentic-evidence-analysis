# 文書検査の復旧と2次元分析の表示依存の分離 Implementation Plan

created: 2026-12-28 22:10 (JST)
author: Claude (Claude Code)

**Goal:** 失敗しているPythonの文書検査3本を今の文書構成に合わせ、`vcd-categorical-analysis` の統計計算を表示用パッケージなしで完了させる。

**承認:** 2026-12-28 22:03 JST、ユーザーが下記の方式を承認し、Rのテスト合格を条件にmainへのマージまで依頼した。Rとテスト用パッケージの作業用クラウドへの導入は22:06 JSTに承認。

## 原因

- commit `e79c17d` で `AGENTS.md` を簡素化し、slug対応表・Pass 0適用表などを外した。`scripts/test_doc_consistency.py` と `tests/test_skill_ownership_contract.py` は古い `AGENTS.md` を前提にしたままだった。
- `test_categorical_resume_identity_is_documented` は、実装にない `run_state` 名（`allocated` 等）を求めていた。
- commit `399859c` で保管文書3件のMacの絶対パスを伏せたが、`archive_manifest.json` のハッシュを更新していなかった。
- `analysis.R` は開始時に `vcd`・`gt`・`DT`・`htmlwidgets`・`ggplot2` を要求し、不足すると計算前に止まる。現行仕様 `deterministic-r-dependencies` の「表示用の外部依存の不足で Pass 1 を妨げない」に反する。
- 同スキルの文書に、廃止済みの `--profile` / `--render` の2段階手順が残っている。

## 方式

1. `AGENTS.md` は変更しない。検査は、内容が今ある場所（README、`evidence-run-layout` 仕様、責務解説、`interface.md`）を見る。`AGENTS.md` には規則と参照先があることだけを確かめる。
2. 保管文書の本文は戻さない。`sha256` を現在の値にし、`original_sha256` と変更理由を残す。
3. `analysis.R` が開始時に要求するのは `jsonlite` と `digest` だけにする。`gt` の表と `DT` の表は、必要なもの（`DT` の表はPandocを含む）がなければその表だけを省き、`run_meta.json` の `omitted_artifacts` に記録する。
4. 統計計算、乱数シード、解析署名、`categorical_results.json` は変更しない。
5. 2次元分析の文書とREADMEの一文を、`--config` の1回実行と新しい依存の扱いに合わせる。

## 確認

- 修正前のmainと、修正後（表示用あり・`gt`なし・計算用のみ）で、統計成果物が一致すること。
- `tests/test_dependency_isolation_pass1.R` に2次元経路の隔離テストを追加する。
- Pythonの文書検査4本と、Rの全テストを修正前のmainと比べる。結果はPRに記録する。

## 対象外（報告のみ）

- `openspec/specs/two-way-evidence-analysis/spec.md` の `--render` を含むシナリオ1件。
- `vcd-categorical-reporting` の `references/`（`workflow.md`、`interface.md`）に残る旧2段階手順。
- 検査対象に入っていない保管文書のハッシュ不一致。
