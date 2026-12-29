# 構想・設計（なぜそう決めたか）

created: 2026-12-29 11:55 (JST)
update: 2026-12-29 14:10 (JST)
author: Claude Code (Claude Sonnet 5.6)

決めた理由や、まだ決めていない構想は、コードからは読み取れません。このディレクトリに残します。どう作ったかは [`docs/implementation/`](../implementation/README.md) にあります。

## 書き方

- 文書の冒頭に、日付と状態（採用・保留・却下）を書きます。状態を変えたら、日付と理由も書き直します。
- **採用**: 方針や扱いとして使っている。**保留**: まだ決めていない。**却下**: 採らないと決めた（理由を残すため、消しません）。
- 文書を足したら、次の表にも載せます。

## 一覧

| 文書 | 内容 | 状態 | 日付 |
| :--- | :--- | :---: | :--- |
| [効果量の「小・中・大」をどう読むか](effect_size_labels_reading.md) | コーエンのラベルを主役から参考に下げる理由 | 採用 | 2026-12-29 |
| [FDA White Paper の参照記録](fda_safety_data_mining_white_paper.md) | 安全性の閾値を文脈で決める背景。数値の根拠にはしない | 採用 | 2026-10-02 |
| [「どれだけの差なら意味があるか」の決め方](meaningful_difference_and_judgment_analysis.md) | MCID と判断分析。閾値は決めていない | 保留 | 2026-12-29 |
| [有害事象レポートの事前テンプレート](adverse_event_report_template_concept.md) | 重く見る事象を群別の結果を見る前に書いて固定し、由来をレポートに示す | 採用 | 2026-12-29 |
| [過去の判断と結果の蓄積](../../HANDOFF.md) | 引き継ぎメモ。Owner の指示があるまで始めない | 保留 | 2026-12-29 |

## 理由が残っているほかの場所

次の記録は移していません。

- 仕様変更ごとの理由: [`openspec/changes/`](../../openspec/changes/)（各 change の `proposal.md`、`design.md`）
- 有害事象の並び順と別表を決めた理由: [計画014 の「決めたことと理由」](../Artifacts/plans/implementation_plan_014_1229.md)
- 完了した作業の経緯: [`docs/Archives/`](../Archives/)
