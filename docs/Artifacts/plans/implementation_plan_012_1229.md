# 2次元分析の時刻の記録とエラーコードの文書を直す Implementation Plan

created: 2026-12-29 08:20 (JST)
author: Claude (Claude Code)

**Goal:** `vcd-categorical-analysis` の `timestamp_jst` を、実行環境の時間帯によらず日本時間にする。`workflow.md` のエラーコードを実装に合わせる。

**承認:** 2026-12-29 08:11 JST、ユーザーが2点の修正とmainへのマージを承認した。

## 原因

- `format(Sys.time(), ...)` に `tz` の指定がなく、実行環境の時刻に `+09:00` を付けていた。
- `workflow.md` の `INVALID_FREQUENCY_VALUES` は、実装に存在しない。

## 方式

1. `R/serializer_v3.R` と `templates/analysis.R` の2か所に `tz = "Asia/Tokyo"` を付ける。書式は変えない。
2. `workflow.md` に、実際の `NON_FINITE_COUNTS`、`NEGATIVE_COUNT_DETECTED`、`NON_INTEGER_COUNTS`、`ZERO_TOTAL_COUNT` を書く。
3. PR #18 のテストにあった実行の準備を `tests/helpers/helpers_two_way_canonical_run.R` に移し、新しいテストと共用する。

## 検証

- [x] 新しいテスト `tests/test_two_way_timestamp_jst.R`（UTC、America/New_York、Asia/Tokyo での成功と失敗、文書のコードの照合）。
- [x] 修正前のコードで新しいテストが失敗すること。
- [x] 全テストをmainと比較すること（新たな失敗なし。`katex` が要る1本は修正前後とも実行不可）。
