# Proposal

## Why

有害事象の一覧は差の大きい順に並ぶため、害のない薬でも上位に必ず事象が並ぶ。どの事象を重く見るかを群別の結果を見る前に決めた場合と、結果を見てから選んだ場合を、今のレポートは区別しない。

## What Changes

- 重く見る事象を書いたYAMLを、解析の前に固定（SHA-256と日時の記録）できるようにする。
- Safetyレポートに「重視する事象」の表を足し、事象ごとに由来（事前指定、一般情報から、データから など）を示す。
- 最初の解析より前に固定した記載だけを「事前指定」と呼び、後の追加、変更、削除を区別する。
- 使った記載の写しをrunに残し、マニフェストに載せる。

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `comparative-evidence-reporting`: 事前の記載の読み込みと固定、重視する事象の由来の表示、一部だけの記載の補い方。
- `evidence-run-layout`: 記載の写しの保存。
- `deterministic-r-dependencies`: `yaml` は記載を渡したときだけ必要。

## Impact

- `.agents/skills/vcd-categorical-reporting/`（`prespecification.R`、`comparative_reporting.R`、`templates/`、手順と入力の契約）、`.agents/shared/run_scope.R` のマニフェストの役割。
- 一覧の12列、要約CSVの列、`comparative_evidence.json` のスキーマ、推定値、U-Grade、並び順は変えない。
