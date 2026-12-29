# 有害事象レポートの事前テンプレート Implementation Plan

created: 2026-12-29 14:05 (JST)
author: Claude (Claude Code)

**Goal:** 重く見る事象を、群別の結果を見る前に書いて固定し、Safety の比較レポートで「どの段で決まったか」を1件ずつ示す。

**承認:** 2026-12-29、ユーザーが決める順番（12:14 JST）、「事前指定」と呼ぶ条件（13:05 JST）、残り5つの論点と PR までの実装（13:57 JST）を承認した。マージは承認に含まない。

決めたことと理由は [設計文書](../../design/adverse_event_report_template_concept.md) にまとめる。

## 変えるもの

| 対象 | 変更 |
| :--- | :--- |
| `.agents/skills/vcd-categorical-reporting/prespecification.R`（新規） | 記載の読み込み、検証、固定、照合、「重視する事象」の行づくり |
| 同 `templates/`（新規） | 空の型（`ae_prespec_template.yaml`、`ae_class_review_template.yaml`） |
| `examples/ae_prespec_example.yaml`、`examples/ae_class_review_example.yaml`（新規） | 架空の記入例 |
| 同 `comparative_reporting.R` | 引数 `prespec_path`、`class_review_path`、新しい表、`run_meta.json` の `prespecification` |
| `.agents/shared/run_scope.R` | マニフェストの役割 `prespecification`（このスキルだけ） |
| `SKILL.md`、`references/`、`README.md`、`docs/design/`、`openspec/changes/add-ae-prespecification/` | 手順、入力の契約、依存、決めたこと、仕様の差分 |
| `tests/test_ae_prespecification.R`（新規） | 受け入れ確認。正規テストに登録する |

## 変えないもの

- 一覧の12列、要約CSVの列（変更前の実数は44列）、`comparative_evidence.json` のスキーマ、推論エンジン。
- 推定値、区間、U-Grade、並び順、重篤な事象の全件表示。
- 重篤性は入力の列だけで決める。

## 手順と確認

- [x] 変更前の全テストの結果を取る。
- [x] 実装し、`tests/test_ae_prespecification.R` を通す。
- [x] テンプレートを渡さない解析で、変更前後の `summary_df`、CSV、`contrasts` が一致する。
- [x] 架空データで Pass 1 から Pass 3 まで通し、出来上がった Dashboard を目で確かめる。
- [x] 全テストを変更前と比べる。

## 結果

- 記載を渡さない解析は、架空データ（9事象、比較2つ）と `examples/Drug-Safty-example.csv`（250事象）で、`summary_df`、CSV、`contrasts` が変更前と完全に一致した。
- 変更前からある全111本の結果を比べ、新しい失敗はない（変更前から失敗する14本は同じ）。追加した1本は合格した。
- `test_comparative_dashboard_qa.R` は「HTMLの最初の表」を一覧とみなしていたため、一覧の表を名指しして調べるように直した。
- Dashboard は LibreOffice で描画して確かめた。ブラウザでの表示と、`openspec validate` は未確認。
