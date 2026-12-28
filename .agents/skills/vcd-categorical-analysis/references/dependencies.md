# 依存パッケージ (vcd-categorical-analysis)

本スキルを実行するためには以下の R パッケージが必要です。
実行時の自動インストール（`pacman::p_load` 等）は行われません。計算用パッケージの不足時は `check_r_dependencies()` によりエラー案内とともに即座に停止します。表示用だけが不足しているときは、計算を最後まで行い、作れない表だけを省きます。

## 依存パッケージ一覧

### 1. 統計計算（`analysis.R --config`）— 必須

統計計算は、表示用パッケージ（gt、DT 等）が未導入の環境でも完結して動作します。

| パッケージ | 用途 |
| :--- | :--- |
| `jsonlite` | JSON 入出力（`categorical_results.json` 等） |
| `digest` | 解析署名、Run 隔離・ハッシュ計算 |

### 2. 補助の表（`analysis.R --config` の中で生成）— なければ省略

| 表 | 必要なもの |
| :--- | :--- |
| `gt_residuals_<label>.html` | `gt` |
| `dt_residuals_<label>.html` | `DT`, `htmlwidgets`, Pandoc |

不足している表だけを省き、`[SKIP]` メッセージを出して正常終了します。省いた表と不足しているものは `run_meta.json` の `omitted_artifacts` に残ります。すべて生成できたときは空の配列です。統計結果（`categorical_results.json`、CSV）はどちらでも同じです。

```json
"omitted_artifacts": [
  {
    "path": "gt_residuals_datasetA.html",
    "reason": "missing_display_dependency",
    "missing": ["gt"]
  }
]
```

### 3. ダッシュボード生成（`dashboard.Rmd`）

| パッケージ | 用途 |
| :--- | :--- |
| `jsonlite` | `categorical_results.json` の読み込み |
| `DT` | ソート可能インタラクティブ残差テーブル（`DT::datatable`） |
| `ggplot2` | 残差ヒートマップ等の作図 |
| `rmarkdown` | ダッシュボードおよびレポートのレンダリング（Pandoc 必須） |
| `knitr` | コードチャンク実行 |
| `htmltools` | HTML タグ生成 |

### 4. レガシー `report.Rmd` を使う場合のみ

`vcd`、`gt`、`ggplot2`、`knitr`、`jsonlite` を使います。`kableExtra` は `residual_table_pkg: "kableExtra"` 指定時だけ必要です。

## インストール方法

R コンソールで以下を実行して事前導入してください：

```r
# 本スキル向け一括インストール
install.packages(c(
  "jsonlite", "digest", "vcd", "gt", "DT", "htmlwidgets",
  "ggplot2", "rmarkdown", "knitr", "htmltools"
), repos = "https://cloud.r-project.org")
```

全体の一括導入についてはリポジトリルートの [README.md](../../../../README.md) を参照してください。
