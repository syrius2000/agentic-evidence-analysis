# レポートテンプレート（analysis スキル向け）

> このファイルは `vcd-categorical-analysis` の出力成果物に関するテンプレート参照です。
> AI による判断ファーストレポートの構成テンプレートは `vcd-categorical-reporting/references/report-template.md` を参照してください。

## analysis.R 出力ファイル一覧

`analysis.R --config` の実行後に `./evidence_runs/vcd_categorical/run_<canonical_id>[_N]/` に生成されるファイルは、[interface.md](interface.md) の「主要出力成果物」を正本とします。`categorical_results.json` のフィールドも同じ文書の「categorical_results.json (Interface 3.0) 構造仕様」を参照してください。

## レガシー `report.Rmd` について

`templates/report.Rmd` は v1.x の一気通貫テンプレートです。現行canonicalの主表示・必須成果物ではなく、モザイク図・3次元分岐を含むレガシー互換資産です。新規分析には使用せず、`analysis.R` と `dashboard.Rmd` の現行経路を使用してください。3次元解析は `vcd-bayesian-evidence-analysis` が正本です。
