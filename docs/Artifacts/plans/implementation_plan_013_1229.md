# コーエンの参考ラベルの注意書きを「小」以下だけに付ける Implementation Plan

created: 2026-12-29 10:00 (JST)
author: Claude (Claude Code)

**Goal:** PR #22 の `report.Rmd` で、「対象が大きい集団では、この差でも意味がありうる」という注意書きを、「小に満たない」と「小」のときだけ付ける。

**承認:** 2026-12-29 09:56 JST、ユーザーが PR #22 の文言の修正とマージを承認した。

## 方式

1. `cohen_reference_note()` で、「中」「大」のときはラベルだけを返す。
2. `docs/reference/effect_size_labels_reading.md` の4節に、注意書きが付く条件を書く。

## 検証

- [x] `tests/test_questionnaire_effect_label.R` に、4つのラベル、NA、未知のラベルを追加する。
- [x] `report.Rmd` を2×2の表で描画し、4つのラベルすべてで文がつながることを確かめる（`gt` は代替の関数で表示）。
- [x] 全テストをmainと比較する（新たな失敗なし。`katex` が要る1本は実行不可）。
