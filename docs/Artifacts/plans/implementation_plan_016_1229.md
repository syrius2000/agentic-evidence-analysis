# アンケートのダッシュボードの表示修正 Implementation Plan

created: 2026-12-29 15:03 (JST)
author: Claude (Claude Code)

**Goal:** アンケートのダッシュボードで、p値、Cramér's V、最大残差、残差プロットが正しく出るようにする。

**承認:** 2026-12-29 14:59 JST、ユーザーが不具合だけを直すと決めた（レポートの作り替えは含まない）。PR とマージは、同日 11:36 JST に任されている。

## 原因

- `dashboard.Rmd` は `p_value`、`cramers_v`、`max_abs_pearson_res` を JSON の最上位から読む。`batch_runner.R` の `questionnaire_results.json` は `statistic$p_value`、`residuals$max_abs` に書き、Cramér's V は `summary.csv` にだけ書く。
- 残差プロットを `figures/residual_plot.png` という相対パスで参照していた。実物は `<run>/<設問>/figures/` にある。
- テストのデータが実際の出力と違う形だったため、見逃していた。

## 変えるもの

| 対象 | 変更 |
| :--- | :--- |
| `questionnaire-batch-analysis/templates/dashboard.Rmd` | 数字は `summary.csv` の該当する設問の行から読む。p値と最大残差は、なければ JSON から読む。画像は HTML に埋め込む |
| `tests/test_questionnaire_dashboard_real_output.R`（新規） | 実際の出力から描画し、数字と画像を照合する。正規テストに登録する |
| `tests/test_dashboard_theme_contract.R` | テスト用の JSON を実際の形に合わせる |

## 変えないもの

- `batch_runner.R`、JSON と `summary.csv` の形。過去の run もそのまま表示できる。
- 設問別の `report.html`、カードの並び順と種類、統計の計算。
- 設問が複数ある run で、更新時刻が最も新しい1問だけを表示する動き。

## 手順と確認

- [x] 公開データ（UCBAdmissions）で不具合を再現する。
- [x] 直し、新しいテストが修正前は失敗、修正後は合格することを確かめる。
- [x] 正規テストと文書検査を通す。

## 結果

- 新しいテストの28項目は、修正前のテンプレートで15項目が失敗し、修正後はすべて合格した。
- 正規テストは78本中77本が合格した。残る1本（`test_three_way_dashboard_html.R`）は `katex` がなく実行できない。正規テスト外の `test_dashboard_theme_contract.R` と `test_ggplot2_jp_font.R` も合格した。
- 描画した HTML は LibreOffice で目視した。ブラウザでの表示は未確認。
