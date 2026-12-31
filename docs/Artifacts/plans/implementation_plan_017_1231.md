# 旧仕様のテスト13本の削除 Implementation Plan

created: 2026-12-31 12:05 (JST)
author: Claude (Claude Code)

**Goal:** 廃止した機能だけを確かめる、使われていないRテスト13本をリポジトリから除く。

**承認:** 2026-12-31 11:56 JST、ユーザーが「削除する」と返答した（PR の作成と、正規テストで新しい失敗がなければ main へ入れるところまで）。

## 理由

- 13本は、台帳（`tests/test_inventory_manifest.csv`）で `superseded`（廃止済み）に分類され、正規テストでは実行していない。
- 残すと、いまの仕様を確かめるテストと区別しにくい。

## 消すもの

消した理由と、現在その役割を担うテストを、台帳からここへ写して残す。

| 消したテスト | 理由 | いまの確認先 |
| :--- | :--- | :--- |
| `test_vcd_bayesian_arm_warning_cli_fail.R` | ARMと practical_significance_low は4軸診断への移行（e1d1343）で廃止。CLI失敗の確認は現行テストへ移した | `test_vcd_bayesian_cli_contracts.R` |
| `test_vcd_bayesian_arm_weighted.R` | ARM（連関規則）は4軸診断への移行（e1d1343）で廃止 | なし（機能を廃止） |
| `test_vcd_bayesian_dashboard_multiselect_filters.R` | 旧ダッシュボードの独自フィルタは標準化（e1d1343）で廃止 | `test_three_way_dashboard_html.R` |
| `test_vcd_bayesian_dashboard_v2.R` | 旧Evidence Score中心の画面構成は標準化（e1d1343）で廃止 | `test_three_way_dashboard_html.R` |
| `test_vcd_bayesian_ebic_schema.R` | EBICと旧JSON構造は明示式BIC（e1d1343）へ置換 | `test_three_way_computation_engine.R` |
| `test_vcd_bayesian_insight.R` | structural_anomalies は現行の結果にない項目。層別比較は conditional_rate_view が担う | `test_three_way_computation_engine.R` |
| `test_vcd_bayesian_layout_glossary_sync.R` | Rmd内の旧用語解説は共有用語集へ置換 | `test_dashboard_theme_contract.R` |
| `test_vcd_bayesian_levels.R` | 旧Evidence Scoreの多段階閾値は4軸診断（e1d1343）へ置換 | `test_three_way_computation_engine.R` |
| `test_vcd_bayesian_threshold_large_viz.R` | 多段階閾値と viz_thresholds は廃止（e1d1343）。大標本モードの確認は現行テストへ移した | `test_vcd_bayesian_cli_contracts.R` |
| `test_vcd_bayesian_vars_freq_fei.R` | Fei（1次元）は廃止（e1d1343）。--vars と --freq の確認は現行テストへ移した | `test_vcd_bayesian_cli_contracts.R` |
| `test_vcd_cat_pass1.R` | 設定なしの1回実行と旧JSON構造は廃止。現在は --config が必須 | `test_vcd_categorical_smoke.R` |
| `test_vcd_dashboard_display_formats.R` | BF10と旧閾値の表示は標準化（e1d1343）で廃止 | `test_three_way_dashboard_html.R` |
| `test_vcd_dashboard_layout_core.R` | exec-topk-layout は標準化（e1d1343）で廃止 | `test_vcd_dashboard_layout_integration.R` |

台帳の該当する13行も消す。元のファイルは、この変更の直前のコミット `e86c89f` から取り出せる。

## 変えないもの

- 分析のコード、仕様書、正規テストの一覧（78本）。
- `docs/Archives/` と `openspec/changes/archive/` にある、旧テストの名前を含む過去の記録。
- `tests/fixtures/vcd_bayesian_dashboard/`。消したテストのうち2本が使っていたデータで、いま読むテストはない。承認の範囲外なので残す。

## 手順と確認

- [x] 確認先のテスト6本が実在することを確かめる。
- [x] 13本と台帳の13行を消し、台帳の改行コード（CRLF）を保つ。
- [x] 正規テストと文書検査を通す。

## 結果

- 正規テストは78本中77本が合格した。残る1本（`test_three_way_dashboard_html.R`）は `katex` がなく実行できない。変更前と同じ結果である。
- 確認先のうち `test_dashboard_theme_contract.R` は正規テスト外なので、別に実行した。
- macOS では確認していない。
