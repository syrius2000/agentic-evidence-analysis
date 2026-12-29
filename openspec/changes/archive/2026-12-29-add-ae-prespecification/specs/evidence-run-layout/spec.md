# Spec Delta

## ADDED Requirements

### Requirement: 事前の記載の写しの保存

`vcd-categorical-reporting` は、事前の記載または類薬調査の記録を使った解析で、その写しをRunディレクトリに保存し、役割 `prespecification` で `results_manifest.json` に登録しなければならない（MUST）。写しの内容を整形したり書き換えたりしてはならない（MUST NOT）。

#### Scenario: 記載を使った解析

- **WHEN** 事前の記載を渡して Pass 1 が完了する
- **THEN** `prespec_snapshot.yaml` のSHA-256が、`results_manifest.json`、`run_meta.json` の `prespecification`、固定の記録と一致する
