# PR #9 で残した5点の整理 Implementation Plan

created: 2026-12-28 23:20 (JST)
author: Claude (Claude Code)
基準: main `de0a88b`

**Goal:** 廃止済みの手順を案内する文書、記録と合わない保管文書のハッシュ、動かない開発用モード、失敗したままの古いRテストを解消する。統計結果は変えない。

**承認:** 2026-12-28 23:12 JST、ユーザーが、テストに通ったらPRを作りmainへマージするところまで承認した。Rとテスト用パッケージの作業用クラウドへの導入は 23:13 JST に承認。

## 原因と対応

| # | 対象 | 原因 | 対応 |
| :---: | :--- | :--- | :--- |
| 1 | `vcd-categorical-reporting` の文書 | スキルがv3の比較報告へ変わった後も、2次元分析の旧2段階手順の説明が残っていた | `workflow.md` と `interface.md` をv3の実装に合わせて書き直す。旧レポート用の判断基準はレガシーと明記する |
| 2 | `two-way-evidence-analysis` 仕様の1シナリオ | 廃止した `--render` を条件にしていた | 現行の `--config` 実行を条件にする。求める動作は変えない |
| 3 | 保管文書5件のハッシュ | 3件は空行の整形（`e399368`）、1件は移動時のリンク調整で内容が変わったが、記録を更新していなかった。1件は原因不明 | 本文は変えない。元のハッシュを残し、分かったことと分からないことを記録する。全バッチを照合する検査を足す |
| 4 | 2次元分析の development モード | `ae180dc` で `validate_input_table()` から `run_dir` 引数を外したとき、呼び出し側が1か所残った | 余分な引数を外す |
| 5 | 未登録で失敗していたRテスト21本 | 下表 | 8本を直して登録する。13本は旧仕様と明記して残す |

## 古いRテスト21本の仕分け

**直して正規スイートに登録（8本）**

- 出力先の規則に合わせる: `conditional_rank_reproducibility`、`vcd_categorical_pass0_boundary`
- 現行の設定ファイル・JSON・画面に合わせる: `vcd_bayesian_cramers_v`、`vcd_bayesian_topk`、`vcd_bayesian_help`、`vcd_bayesian_dashboard_require_pass2`、`vcd_dashboard_layout_foundation`
- 検査は正しく、文書側の一時フォルダの具体的なパスを伏せる: `path_sanitization`

**旧仕様のため登録しない（13本）**

4軸診断と標準ダッシュボードへの移行（`e1d1343`）などで、対象の機能がなくなったもの。ファイルの先頭と `tests/test_inventory_manifest.csv` に理由と現行の確認先を書く。まだ有効だった確認（実行の失敗、`--vars`・`--freq`、大標本モード）は `tests/test_vcd_bayesian_cli_contracts.R` に移す。削除するかはユーザーが決める。

## 確認

- 変更前のmainと、全テスト（未登録を含む）とPythonの文書検査を比べる。
- `conditional_rank_reproducibility` のバイト一致検査は、ゴールデンが主事前 α=1.0・小数4桁の旧成果物のため成り立たない。条件付き割合以外はゴールデンの保存桁で一致すること、条件付き割合は旧・新とも対応する厳密な Beta 事後と合うことに置き換える。

## 対象外（報告のみ）

- **3次元分析で、選ばなかった列が入力CSVに残っていると、同じセルの行が合算されない。** `examples/titanic.csv` を `Class × Sex × Survived` で分析すると、16セルではなく32行のまま計算し、期待度数・残差・逸脱度・残差自由度が変わる。ΔBICと最良モデルは変わらない。直すと結果が変わるため、ユーザーの判断を待つ。
