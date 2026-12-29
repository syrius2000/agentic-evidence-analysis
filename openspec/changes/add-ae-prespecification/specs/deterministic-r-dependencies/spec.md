# Spec Delta

## ADDED Requirements

### Requirement: 事前の記載の読み込みにだけ必要な依存

システムは、`yaml` パッケージを、有害事象の事前の記載または類薬調査の記録を読むときにだけ要求しなければならない（SHALL）。

#### Scenario: yaml が未導入

- **WHEN** `yaml` がない環境で、記載を渡さずにSafetyの解析を実行する
- **THEN** 解析は正常に完了する
- **AND WHEN** 記載を渡して実行する
- **THEN** 自動で導入せず、run出力を予約する前に、不足と手動での導入方法を示して停止する
