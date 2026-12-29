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
| `serious_col` | なし（`NULL`） | 重篤な事象かどうか。Safety だけで使う任意の列 |

`serious_col` の決まり:

- 値は TRUE/FALSE、1/0、Y/N（大文字と小文字は区別しない）。ほかの値は `INVALID_SERIOUS_FLAG` で停止する。
- 重篤性は事象（`theme`）ごとに1つで、群によって値が違えば `INCONSISTENT_SERIOUS_FLAG` で停止する。空欄は「不明」とし、事象名をレポートに示す。
- 列を指定しなければ「重篤性の情報がない」と表示する。`serious` のような名前の列があっても、自動では使わない（度数の列などの取り違えを防ぐため）。
- 別表の人数は、その行の `events` である。重篤だった人だけを数えたいときは、その人数を「肺炎（重篤）」のような別の事象の行として入れる。
- 発現が0人の群も、`events = 0` の行を入れる。行がないと差を計算できず、一覧に出ない（名前だけが示される）。

### 事前の記載（`prespec_path`、`class_review_path`）

Safety だけで使う任意のYAMLファイル。渡さなければ、数値も成果物の列もこれまでと同じで、「重視する事象」の表だけがデータから作られる。読むには `yaml` パッケージが要る。

| ファイル | 型 | 架空の例 |
| :--- | :--- | :--- |
| 事前の記載 | [ae_prespec_template.yaml](../templates/ae_prespec_template.yaml) | [examples/ae_prespec_example.yaml](../../../../examples/ae_prespec_example.yaml) |
| 類薬調査の記録 | [ae_class_review_template.yaml](../templates/ae_class_review_template.yaml) | [examples/ae_class_review_example.yaml](../../../../examples/ae_class_review_example.yaml) |

- `blank` は未定、`none` は検討したうえでの「なし」。未定だけを次の段で補う。
- 知らない項目名、範囲外の差、重複した事象、固定の後の変更は、run の出力先を予約する前に止まる。
- 固定すると、記載の隣に `<report_id>.lock.json`（SHA-256、JSTの日時、固定した人、申告）ができる。記載と一緒に保管する。
- 「最初の解析」は、`evidence_runs/vcd_categorical_reporting/` に残る、同じ `report_id` か同じ度数の解析のうち、いちばん古いもの。ほかのPCやほかのソフトで見た結果は分からないので、申告に頼る。
- 本人が固定の記録ごと作り直すと見抜けない。第三者に示すときは、非公開のGitにpushするなどして日時を外に残す。
- 事象ごとの差（`delta`）は、その事象の感度候補に足し、P(RD > δ) の表示だけに使う。一覧の主閾値と U-Grade には使わない。空欄なら、その解析の `primary_delta` を使う。
- 複数のPTをまとめた事象は、同じ人を重ねて数えないように集計した行を、入力に用意する。
- `seriousness_column` は `serious_col` の代わりになる。両方を渡して違えば止まる。

```r
df <- data.frame(
  theme = rep(c("悪心", "アナフィラキシー"), each = 2),
  arm = rep(c("実薬", "プラセボ"), 2),
  events = c(133, 95, 2, 0), total = 1000,
  serious = rep(c("N", "Y"), each = 2)
)
generate_comparative_report(df, reference_arm = "プラセボ", serious_col = "serious")
```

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
| `comparative_summary.csv` | Pass 1 | 比較ごとの要約指標と来歴。Safety では、比較ごとに RD の大きい順 |
| `comparative_report.md` | Pass 1 | 日本語の Markdown レポート |
| `dashboard_preview.html` | Pass 1 | 暫定表示。要約を含まない |
| `results_manifest.json` | Pass 1 | 計算結果の SHA-256 一覧 |
| `run_handover.json` | Pass 1 | Pass 2 と Pass 3 の実行案内（`next_actions`） |
| `run_meta.json` | Pass 1〜3 | スキルID、`run_state`、`pass_status`、実務閾値の方針、行の並び順（`row_order`）、重篤性の来歴（`seriousness`）、事前の記載の来歴（`prespecification`）、各成果物のハッシュ |
| `prespec_snapshot.yaml`、`class_review_snapshot.yaml` | Pass 1 | 使った事前の記載と類薬調査の記録の写し（渡したときだけ） |
| `session_info.txt` | Pass 1 | R の環境情報 |
| `executive_summary.md` | Pass 2 | 計算結果に基づくAI考察 |
| `dashboard.html` | Pass 3 | 要約の全文を含む完全オフラインの Dashboard |

`run_state` は Pass 1 の後も `active` のままで、Pass 3 の確定で `sealed` になる。

## 変更ルール

- 結果 JSON の形を変えるときは、`schema_version` と対応する schema、OpenSpec を合わせて更新する。
- 表示層は、正本 JSON の値を再計算したり、欠けた評価を補完したりしない。

## 旧インターフェース

`interface_version: "2.1"` の2段階手順（`vcd-categorical-analysis` が書いた `summary_*.json` と `residuals_*.csv` などを読む形）は廃止した。現在の `analysis.R` はこれらを出力しない。保存済みの旧レポートを読むときは [report-template.md](report-template.md) を参照する。
