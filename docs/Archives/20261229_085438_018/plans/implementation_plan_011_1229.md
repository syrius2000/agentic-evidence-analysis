# 2次元分析で分析変数の欠測をエラーにして止める Implementation Plan

created: 2026-12-29 07:55 (JST)
author: Claude (Claude Code)

**Goal:** 分析変数に欠測（空欄またはNA）がある行を含むCSVを `vcd-categorical-analysis` に渡したとき、3次元分析（PR #17）と同じく、列名と行番号を示して止める。

**承認:** 2026-12-29 07:46 JST、ユーザーが修正とmainへのマージを承認した。

## 原因

`validate_input_table()` は `aggregate(Freq ~ ., ...)` で集計する。この関数は既定で `NA` を含む行を黙って除くため、総度数が減ったまま結果が出ていた。文字の列の空欄は、名前のない水準として集計していた。

## 方式

1. `validate_input_table()` で、集計の前に分析変数の欠測を調べ、`MISSING_VARIABLE_VALUES` で止める。aggregated と individual の両方、canonical と development の両方が対象になる。
2. 失敗の記録は既存の契約に合わせる。計算結果は作らず、`run_<signature>/run_meta.json` に理由を残す。
3. 行番号と欠測の確認は `.agents/shared/csv_row_checks.R` に移し、2次元と3次元で同じものを使う。3次元の動作は変えない。
4. 既存の度数のエラーコードと、確認の順序は変えない。

## 検証

- [x] 新しいテスト `tests/test_two_way_missing_levels.R`。
- [x] 修正前のコードで新しいテストが失敗すること。
- [x] 有効なCSVで、2次元と3次元の結果が修正前後で同じになること。
- [x] 全テストをmainと比較すること（新たな失敗なし。`katex` が要る1本は修正前後とも実行不可）。
