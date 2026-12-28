# 3次元分析で無効な度数をエラーにして止める Implementation Plan

created: 2026-12-29 00:20 (JST)
author: Claude (Claude Code)

**Goal:** 度数に欠測や負の値などがあるCSVを `vcd-bayesian-evidence-analysis` に渡したとき、該当行を黙って除かず、理由と行番号を示して出力前に止める。

**承認:** 2026-12-29 00:16 JST、ユーザーが修正とmainへのマージを承認した。

## 原因

`analysis.R` は度数を数値に変換したあと、欠測と負の値の行を除いて計算を続けていた。`three-way-model-assessment` 仕様の「入力または設定が無効である」に反する。小数と総度数0も止めずに結果を出し、無限大は途中のRのエラーで止まって作りかけの出力を残していた。

## 方式

1. `config_validation.R` に `find_invalid_counts()` を追加する。欠測、数値として読めない値、無限大、負の値、小数、総度数0を、理由ごとにCSVの行番号と値を付けて返す。
2. `analysis.R` は出力フォルダを作る前にこれを呼び、1つでもあれば止める。`--validate-only` でも同じ確認をする。
3. CLIで `--vars` か `--freq` に指定した列がなければ止める。`--freq` を省いた個票のCSVは、これまでどおり行を数える。
4. 小数の度数に依存する登録済みの機能、テスト、例はないため、仕様どおり止める。

## 検証

- [x] 新しいテスト `tests/test_three_way_invalid_counts.R`。
- [x] 修正前のコードで新しいテストが失敗すること。
- [x] 有効なCSVで、修正前後の `evidence_results.json` が同じになること。
- [x] 全テストをmainと比較し、リポジトリの例のCSVが止まらないこと（新たな失敗なし。`katex` が要る1本は修正前後とも実行不可）。
