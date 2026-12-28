# アーカイブサマリー 018：要約のDashboard統合、決定監査の改訂、入力検証の強化

created: 2026-12-29 08:54 (JST)  
update: 2026-12-29 08:54 (JST)  
author: Claude Code (Claude Sonnet 5.6)  
対象期間: 2026-11-09 〜 2026-12-29  
起点コミット: `main` @ `9d4403d`

---

## 1. 対象と結論

完了した実装計画書11件（`implementation_plan_002_1109.md`〜`implementation_plan_012_1229.md`）を退避した。いずれも実装が `main` に入っていることを確認した。計画001と、その `tasks_001`・`findings_001` は未完了のため `docs/Artifacts/plans/` に残した。

---

## 2. 確定した決定と理由

| 計画 | 決定と結果 | 反映 |
|---|---|---|
| 002 | 比較DashboardにAI要約とスキルIDを統合し、Pass 1 → 要約 → Pass 3 の順にした。要約が必須である定義が欠けていたため | `531e3c2` |
| 003 | 要約を、免責事項の後の開いた折りたたみ領域にHTMLで表示した（002の表示方式と位置を更新） | `b2abe49`、`f090fea` |
| 004 | 文書検査を今の文書構成に合わせ、2次元分析の統計計算を表示用パッケージから切り離した | PR #9 |
| 005 | 決定監査の食い違い8点（D1〜D8）を修正した。距離は範囲 2.0.0、特徴量スキーマは 1.1.0。旧版の順位は再現できる | PR #10、#11 |
| 006 | 廃止手順の文書、保管ハッシュ、開発用モード、古いRテストを整理した | PR #13 |
| 007 | 要約の表の列揃えを直し、UTF-8以外のロケールでも生成できるようにした | PR #14 |
| 008 | 3次元分析で同じセルの行を合算する | PR #15 |
| 009 | 3次元分析で無効な度数をエラーにして止める | PR #16 |
| 010 | 3次元分析で分析変数の欠測をエラーにして止める | PR #17 |
| 011 | 2次元分析で分析変数の欠測をエラーにして止める | PR #18 |
| 012 | 2次元分析の時刻を日本時間にし、エラーコードの文書を実装に合わせた | PR #19 |

数式の表示修正（PR #12）は、独立した計画書を持たない。

---

## 3. 主要成果と検証の限界

- 完了の根拠は、計画002・003は OpenSpec change `embed-executive-summary-in-dashboard` のタスク完了と上記コミット、004〜012は対応するPRのマージである。
- 計画008〜012には「`katex` が要るテスト1本は実行不可」と残っている。2026-12-29 に `9d4403d` の `tests/test_three_way_dashboard_html.R` を `katex` 1.5.0 で実行し、終了コード0を確認した。
- 計画007の目視確認は、列揃え修正前の画面に対するものである。修正後の右寄せは機械確認のみ。
- このアーカイブ作業では、全回帰テストを再実行していない。

---

## 4. 未解決事項と引継ぎ

- 計画001: Phase 4（HTMLと数式）と Phase 5 が未完了。`tasks_001` の T3.4〜T3.9 は未チェックのままだが、相当する作業は OpenSpec change `unify-run-metadata` で実施されている。
- 計画006: 旧仕様のRテスト13本を削除するかは、未決定。
- 計画005: 旧版で保存した先例がある場合は、`evidence-decision-review` の `SKILL.md` の手順で移行する。
- OpenSpec change `embed-executive-summary-in-dashboard` は、タスクは完了しているが `openspec archive` を実行していない。
- 次の実装計画の番号は、退避済みの番号と重ならないよう `013` 以降を推奨する。

---

## 5. 元文書と復元情報

本文は変更せずに移動した。`git show 9d4403d:<退避前パス>` で退避前の内容を確認できる。

| 元文書パス（退避前） | 退避先パス（アーカイブ内） | 作成日 | 復元用コミット |
|---|---|---|---|
| `docs/Artifacts/plans/implementation_plan_002_1109.md` | [20261229_085438_018/plans/implementation_plan_002_1109.md](20261229_085438_018/plans/implementation_plan_002_1109.md) | 2026-11-09 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_003_1109.md` | [20261229_085438_018/plans/implementation_plan_003_1109.md](20261229_085438_018/plans/implementation_plan_003_1109.md) | 2026-11-09 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_004_1228.md` | [20261229_085438_018/plans/implementation_plan_004_1228.md](20261229_085438_018/plans/implementation_plan_004_1228.md) | 2026-12-28 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_005_1228.md` | [20261229_085438_018/plans/implementation_plan_005_1228.md](20261229_085438_018/plans/implementation_plan_005_1228.md) | 2026-12-28 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_006_1228.md` | [20261229_085438_018/plans/implementation_plan_006_1228.md](20261229_085438_018/plans/implementation_plan_006_1228.md) | 2026-12-28 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_007_1228.md` | [20261229_085438_018/plans/implementation_plan_007_1228.md](20261229_085438_018/plans/implementation_plan_007_1228.md) | 2026-12-28 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_008_1228.md` | [20261229_085438_018/plans/implementation_plan_008_1228.md](20261229_085438_018/plans/implementation_plan_008_1228.md) | 2026-12-28 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_009_1229.md` | [20261229_085438_018/plans/implementation_plan_009_1229.md](20261229_085438_018/plans/implementation_plan_009_1229.md) | 2026-12-29 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_010_1229.md` | [20261229_085438_018/plans/implementation_plan_010_1229.md](20261229_085438_018/plans/implementation_plan_010_1229.md) | 2026-12-29 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_011_1229.md` | [20261229_085438_018/plans/implementation_plan_011_1229.md](20261229_085438_018/plans/implementation_plan_011_1229.md) | 2026-12-29 | `9d4403d` |
| `docs/Artifacts/plans/implementation_plan_012_1229.md` | [20261229_085438_018/plans/implementation_plan_012_1229.md](20261229_085438_018/plans/implementation_plan_012_1229.md) | 2026-12-29 | `9d4403d` |
