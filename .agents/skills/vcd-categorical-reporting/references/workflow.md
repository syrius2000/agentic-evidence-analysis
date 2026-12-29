# ワークフロー（Pass 0 と 3 つの Pass）

比較エビデンス報告（v3）の実行順序。規範は [SKILL.md](../SKILL.md)、出力の形式は [interface.md](interface.md) を参照する。

本スキルは入力の集計度数から自分で推論を行う。`vcd-categorical-analysis` の成果物を読み込む経路はない。

```mermaid
sequenceDiagram
    participant AI as AI Agent
    participant R as comparative_reporting.R
    participant F as finalize_run_stage.R
    participant D as render_dashboard.R
    participant Out as evidence_runs/vcd_categorical_reporting/run_<canonical_id>[_N]/

    Note over AI: Pass 0 入力検分・ルーティング・実務閾値の確定
    AI->>R: Pass 1 generate_comparative_report()
    R->>Out: comparative_evidence.json, comparative_summary.csv, comparative_report.md
    R->>Out: dashboard_preview.html（暫定）, results_manifest.json, run_meta.json, run_handover.json
    Note over Out: run_state は active

    AI->>Out: Pass 2 staging/executive_summary.md を作成
    AI->>F: pass2_ai.finalize.argv
    F->>Out: executive_summary.md を確定

    AI->>D: Pass 3 pass3.argv
    D->>Out: dashboard.html（要約全文とスキルIDを含む）
    Note over Out: run_state は sealed
```

## Pass 0：入力検分と設定

`vcd-pass0-consultation` で入力を検分し、`routing_decision.json` を受け取る。実務閾値は、データを見る前に確定する。Safety の既定方針、単位変換、評価を省略できる条件は [SKILL.md](../SKILL.md) の「実務領域評価の必須確認」に従う。Safety では、重く見る事象の記載も同じ時点で確かめて固定する（同「事前の記載」）。

## Pass 1：推論と暫定表示

リポジトリルートで `comparative_reporting.R` を読み込み、`generate_comparative_report()` を呼ぶ。コマンドライン引数で動く入口はない。

```r
source(".agents/skills/vcd-categorical-reporting/comparative_reporting.R")

result <- generate_comparative_report(
  df,                          # theme, arm, events, total の4列
  reference_arm = "Placebo",
  contrast_mode = "reference_vs_all",
  primary_delta = 0.001,       # 割合尺度
  domain = "safety",
  serious_col = "serious",     # 重篤性の列があるときだけ
  prespec_path = NULL,         # 固定した事前の記載があるときだけ
  class_review_path = NULL     # 類薬調査の記録があるときだけ
)
result$run_output_dir
```

`comparative_evidence.json` の全 `contrasts` で、実務評価の状態と設定値が一致することを確かめてから先へ進む。

## Pass 2：AI要約の確定

1. `comparative_evidence.json` と `comparative_summary.csv` を読み、日本語の考察を run 内の `staging/executive_summary.md` に書く（`staging/` がなければ作る）。Safety では、上位の事象、重視する事象、重篤な事象の書き方を [SKILL.md](../SKILL.md) の「Safety の並び順・印・重篤な事象の別表」に合わせる。
2. `run_handover.json` の `next_actions.pass2_ai.finalize.argv` をそのまま実行する。結果マニフェストのハッシュが合わなければ停止する。

## Pass 3：Dashboard の確定

`run_handover.json` の `next_actions.pass3.argv` を実行する。中身は次のコマンドである。

```bash
Rscript .agents/skills/vcd-categorical-reporting/render_dashboard.R \
  --run-dir evidence_runs/vcd_categorical_reporting/run_<canonical_id>
```

要約の欠落・空・改変、結果や暫定表示のハッシュ不一致があれば停止する。`run_state` が `sealed` になるまで、完成した報告として提示しない。
