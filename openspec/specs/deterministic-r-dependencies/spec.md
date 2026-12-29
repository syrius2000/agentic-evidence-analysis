# deterministic-r-dependencies Specification

## Purpose

R スクリプトおよび解析実行パイプラインにおいて、実行時の無秩序な外部ネットワークアクセスや自動パッケージインストールを排除し、必要な依存関係を実行経路ごとに事前検証して不足時に安全かつ決定論的に Fail-Fast 停止する能力を提供する。

## Requirements

### Requirement: Prohibition of Runtime Automatic Package Installation

R 解析スクリプト、共有ヘルパー（`run_scope.R` 等）、レポート生成、およびテストコードは、実行時に `pacman::p_load()` や `utils::install.packages()` によるパッケージの暗黙的・動的な自動インストールを行ってはならない（SHALL NOT）。

#### Scenario: Missing package triggers fail-fast without network access

- **WHEN** 必要な R パッケージがインストールされていない状態で R エントリポイントが実行されたとき
- **THEN** システムは外部ネットワーク接続やパッケージダウンロードを試行せず、即座に非ゼロの終了コードで停止する

#### Scenario: Test suite runs in isolated environment without network

- **WHEN** テストスイート（`tests/` 配下）がオフライン環境またはサンドボックス内で実行されたとき
- **THEN** テストコードは外部リポジトリからのパッケージ取得を試みず、既存の環境のみで合否を判定する

### Requirement: Explicit Pre-flight Dependency Verification and Guidance

システムは実行開始時に必要な依存パッケージの存在を検証し、不足している場合は実行コンテキスト（計算系、レポート系等）、不足パッケージ一覧、および事前導入に必要なコマンドを明示した日本語エラーメッセージを出力しなければならない（SHALL）。

#### Scenario: Missing calculation dependency reports actionable message

- **WHEN** Pass 0 または Pass 1 の統計計算に必要なパッケージ（`jsonlite`, `digest` 等）が未導入の環境で実行されたとき
- **THEN** システムは不足パッケージ名と手動インストール用コマンド（`install.packages(...)`）を日本語で提示して処理を中断する

### Requirement: Separation of Execution-Path Dependencies

システムは、依存関係を実行経路（Pass 0/1 の統計計算系、Pass 2 のナラティブ系、Pass 3 のダッシュボード/レポート系）ごとに分離して定義しなければならない（SHALL）。レポート・ダッシュボード表示用の外部依存（`rmarkdown`, `DT`, `htmlwidgets`, `ggplot2` 等）が不足している場合でも、統計計算処理（Pass 1）の実行可能性を妨げてはならない（SHALL NOT）。

#### Scenario: Statistical computation succeeds without report dependencies

- **WHEN** 計算に必要なパッケージのみが存在し、HTML レポート描画用パッケージが未導入の環境で Pass 1（`analysis.R`）を実行したとき
- **THEN** Pass 1 の統計計算および `evidence_results.json` の出力は正常に完了する

### Requirement: Deterministic Environment Documentation and Reproducibility Baseline

The canonical repository SHALL document the R version, required packages, and system dependencies necessary for reproducible execution, and SHALL reference the canonical regression suite dynamically through `tests/run_regression_suite.R` rather than asserting a fixed, static test count.

#### Scenario: Offline execution verification

- **WHEN** the regression test suite or analysis scripts are executed in an isolated or offline environment with pre-installed libraries
- **THEN** all official test scripts registered in `tests/run_regression_suite.R` and primary analysis engines MUST complete deterministically without triggering external network package installation requests.

### Requirement: 事前の記載の読み込みにだけ必要な依存

システムは、`yaml` パッケージを、有害事象の事前の記載または類薬調査の記録を読むときにだけ要求しなければならない（SHALL）。

#### Scenario: yaml が未導入

- **WHEN** `yaml` がない環境で、記載を渡さずにSafetyの解析を実行する
- **THEN** 解析は正常に完了する
- **AND WHEN** 記載を渡して実行する
- **THEN** 自動で導入せず、run出力を予約する前に、不足と手動での導入方法を示して停止する
