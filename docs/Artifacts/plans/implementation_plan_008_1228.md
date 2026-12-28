# 3次元分析で同じセルの行を合算する Implementation Plan

created: 2026-12-28 23:50 (JST)
author: Claude (Claude Code)

**Goal:** 分析に使わない列が残る集計表などで同じ水準の組合せが複数行にあるとき、`vcd-bayesian-evidence-analysis` が度数を合算し、1セル1行で計算するようにする。

**承認:** 2026-12-28 23:44 JST、ユーザーが修正とmainへのマージを承認した。

## 原因

度数列のないCSVは行を数えて集計していたが、度数列のあるCSVは行をそのままセルとして使っていた。`examples/titanic.csv`（32行、4変数）を Class × Sex × Survived で分析すると、16セルが Age で分かれた32セルとして扱われる。`three-way-model-assessment` 仕様の「集計単位と前提の確定」に反する。

## 方式

1. `pass1_compute.R` に `aggregate_duplicate_cells()` を追加し、`analysis.R` で総度数を求める前に呼ぶ。
   - 初出の行順、度数ゼロのセル、欠測の水準を保つ。総度数は変わらない。
   - 水準名を連結した文字列では照合しない。水準名に区切り文字が含まれても別のセルを混同しないため。
   - 重複がない表は変更しない。
2. 入力行数、セル数、総度数を `run_meta.json` の `input_aggregation` に分けて記録する。`evidence_results.json` の項目は変えない。
3. `conditional_rank_reproducibility` を有効にしたときの重複行の拒否は、その仕様どおり変えない。

## 検証

- [x] 新しいテスト `tests/test_three_way_row_aggregation.R`（余分な列、重複行、行順、ゼロセル、欠測の水準、総度数、逸脱度の独立計算との一致）。
- [x] 修正前のコードで新しいテストが失敗すること。
- [x] 合算済みの表（UCB）で、修正前後の `evidence_results.json` が同じになること。
- [x] 全テストをmainと比較すること（新たな失敗なし。`katex` が要る1本は修正前後とも実行不可）。
