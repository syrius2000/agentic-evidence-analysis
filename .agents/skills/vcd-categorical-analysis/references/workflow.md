# ワークフロー（エージェント3ステップ・Rは1回実行）

## 入力受入境界と事前検証（Pass 0/入力ゲート）

1. **次元数（Arity）**: 厳密に2（ $I \ge 2, J \ge 2$）。3次元以上の入力は即時フェイルファスト停止（`INVALID_INPUT_ARITY`）し、3次元正本スキル `vcd-bayesian-evidence-analysis` へ委譲案内を出力する。
2. **度数契約**: 総度数 $N = \sum n_{ij} > 0$、有限非負整数（整数の度数データのみ許容）。欠測と無限大は`NON_FINITE_COUNTS`、負値は`NEGATIVE_COUNT_DETECTED`、非整数重み度数は`NON_INTEGER_COUNTS`、総度数0は`ZERO_TOTAL_COUNT`で即時停止する。
3. **分析変数の欠測**: 分析変数に空欄またはNAの行があれば、黙って除いたり名前のない水準にしたりせず、列名とCSVの行番号を示して即時停止する（`MISSING_VARIABLE_VALUES`）。欠測を1つの水準として分析するときは、入力側で「不明」などの水準名を付ける。分析に使わない列の欠測は問わない。
4. **構造的ゼロ（発生不能セル）の入力禁止**: 本エンジンは完全2次元名義分割表専用である。構造的ゼロ（不完全分割表・準独立モデル）が指定された場合は即時フェイルファスト停止（`STRUCTURAL_ZERO_NOT_SUPPORTED`）し、専用解析を案内する。観測度数0はすべてサンプリングゼロとして一貫して扱い、Quarantine（`ZERO_OBSERVED`）に分類する。
5. **その他入力検証例外**: 形式に合致しない予期せぬ入力検証エラーは `INPUT_VALIDATION_FAILED` として `run_meta.json` にフェイルファスト記録する。

---

## 全体フロー

```mermaid
flowchart TB
  CFG[Pass 0: 承認済み analysis_config.json]
  subgraph step1 [Step1 Canonical R 1回実行]
    P[Pass 0 来歴・設定の照合]
    V[validate_input_table: 入力受入境界検証]
    C[残差診断・効果量・Dirichlet事後推論]
    O[Interface 3.0 成果物の書き出し]
    P --> V --> C --> O
  end
  subgraph step2 [Step2 AI Review]
    ES[executive_summary.md 7ステップ考察]
  end
  subgraph step3 [Step3 Report]
    DB[dashboard.Rmd → 残差・estimand・不確実性中心の完全オフライン dashboard.html]
  end
  CFG --> step1 --> step2 --> step3
```

## Step 1 詳細（1回実行）

`analysis.R` は `--config` で渡した確定設定から、検証・計算・書き出しまでを1回で行う。途中で止めて設定を足す段階はない。

```bash
Rscript .agents/skills/vcd-categorical-analysis/templates/analysis.R \
  --config path/to/analysis_config.json \
  --out ./evidence_runs/vcd_categorical/ \
  --label datasetA
```

```mermaid
sequenceDiagram
    participant AI as AI Agent
    participant R as analysis.R
    participant Out as evidence_runs/vcd_categorical/run_<canonical_id>[_N]/

    Note over AI: Pass 0 で analysis_config.json を確定
    AI->>R: --config analysis_config.json
    Note over R: 来歴照合 → validate_input_table → GLM・Dirichlet事後推論
    R->>Out: categorical_results.json, evidence_profile.json
    R->>Out: residuals_table.csv, quarantine_cells.csv
    opt 表示用パッケージがあるとき
        R->>Out: gt_residuals_<label>.html, dt_residuals_<label>.html
    end
    R->>Out: results_manifest.json, session_info.txt, run_meta.json

    Note over AI: Step 2 AI Narrative 生成
    AI->>Out: executive_summary.md

    Note over AI,R: Step 3 完全オフライン レンダリング
    AI->>R: rmarkdown::render(dashboard.Rmd)
    R->>Out: dashboard.html
```

表示用パッケージが不足しているときの扱いは [dependencies.md](dependencies.md) を参照。

## 非推奨・禁止事項

- 3次元データのサイレント集約や強引な2次元化処理。
- 構造的ゼロを観測ゼロと混同して準独立モデルを独立モデルとして誤推定すること。
- `vcd-categorical-reporting` を別スキルとして必須後続にしない（考察は本スキル Step 2 で完結）。
