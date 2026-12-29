# リファレンス: vcd-categorical-reporting

本スキルの現行機能は、比較群間のエビデンス報告（v3）です。1つの2次元分割表の関連を調べる分析は [vcd-categorical-analysis](../vcd-categorical-analysis/SKILL.md) を使用してください。実行契約の正本は [SKILL.md](SKILL.md) で、手順は [workflow.md](references/workflow.md)、成果物の形式は [interface.md](references/interface.md) にあります。

## 1. 旧レポートの考察構成（参考）

v3より前の残差レポートでは、以下の優先順位で統計事実を言語化していました。v3の考察には使いません。

1. **実用的意義（効果量）**: Cramér's V が「実務的に意味のある大きさ」か。
2. **局所的特異性（残差）**: どのセグメント（セル）が期待値から乖離しているか。
3. **統計的確信度（ベイズ因子・P値）**: その偏りは偶然ではないと言えるか。

## 2. 共通指標へのポインタ

- [比較エビデンスの数理（v3）](../../../docs/implementation/comparative_evidence_math.md)
- [ピアソン残差の解釈基準](../../../docs/implementation/stats_categorical.md)
- [Cramér's V による効果量判定](../../../docs/implementation/stats_categorical.md)

## 3. レポート品質の評価

- **正確性**: 統計数値を誤解なく引用しているか。
- **有用性**: 単なる数値の羅列ではなく、次のアクション（施策変更、追加調査等）への示唆を含んでいるか。

## 参考文献

- 豊田 秀樹. (2006). 『調査データの計量分析』. 朝倉書店.
