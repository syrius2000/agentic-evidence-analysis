# 比較エビデンス報告 インターフェース契約（v3）

成果物の形式と受け渡しの一覧。規範は [SKILL.md](../SKILL.md)、`openspec/specs/comparative-evidence-reporting/spec.md`、`openspec/specs/evidence-run-layout/spec.md` に従う。

## 出力ディレクトリ

`./evidence_runs/vcd_categorical_reporting/run_<canonical_id>[_N]/` 配下。明示rootを使う場合も、このSkillのnamespace内に限る。旧形式 `./skill_out/vcd_categorical/` は履歴例であり、新規の保存先には使わない。

## 入力

`generate_comparative_report()` に渡す集計データフレーム。1行が「テーマ × 群」で、同じ組の重複は拒否する。

| 引数 | 既定の列名 | 内容 |
| :--- | :--- | :--- |
| `theme_col` | `theme` | テーマ（SOC、PT、傷病名など） |
| `group_col` | `arm` | 比較群 |
| `events_col` | `events` | イベントを発現した人数 |
| `total_col` | `total` | 群の対象人数 |

比較の組は `contrast_mode` で決める。

| 値 | 比較の組 |
| :--- | :--- |
| `reference_vs_all`（既定） | `reference_arm` と他の全群。省略時は名前順で最初の群を対照にする |
| `all_pairs` | 全群の総当たり |
| `explicit` | `target_arm` と `reference_arm` の1組 |

重み付きなど独立2群でない設計では、対応するデザインエンジンの結果を `evidence_overrides` で渡す。集計度数との不一致は、runを予約する前に拒否する。

## 出力

| ファイル | 生成 | 内容 |
| :--- | :--- | :--- |
| `comparative_evidence.json` | Pass 1 | **正本の結果**。top-level は `comparative-evidence-batch-v1`、`contrasts[*]` は `comparative-evidence-v1`（`schemas/comparative-evidence-v1.json`） |
| `comparative_summary.csv` | Pass 1 | 比較ごとの要約指標と来歴 |
| `comparative_report.md` | Pass 1 | 日本語の Markdown レポート |
| `dashboard_preview.html` | Pass 1 | 暫定表示。要約を含まない |
| `results_manifest.json` | Pass 1 | 計算結果の SHA-256 一覧 |
| `run_handover.json` | Pass 1 | Pass 2 と Pass 3 の実行案内（`next_actions`） |
| `run_meta.json` | Pass 1〜3 | スキルID、`run_state`、`pass_status`、実務閾値の方針、各成果物のハッシュ |
| `session_info.txt` | Pass 1 | R の環境情報 |
| `executive_summary.md` | Pass 2 | 計算結果に基づくAI考察 |
| `dashboard.html` | Pass 3 | 要約の全文を含む完全オフラインの Dashboard |

`run_state` は Pass 1 の後も `active` のままで、Pass 3 の確定で `sealed` になる。

## 変更ルール

- 結果 JSON の形を変えるときは、`schema_version` と対応する schema、OpenSpec を合わせて更新する。
- 表示層は、正本 JSON の値を再計算したり、欠けた評価を補完したりしない。

## 旧インターフェース

`interface_version: "2.1"` の2段階手順（`vcd-categorical-analysis` が書いた `summary_*.json` と `residuals_*.csv` などを読む形）は廃止した。現在の `analysis.R` はこれらを出力しない。保存済みの旧レポートを読むときは [report-template.md](report-template.md) を参照する。
