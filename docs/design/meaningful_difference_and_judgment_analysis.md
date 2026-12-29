# 「どれだけの差なら意味があるか」の決め方：MCID と判断分析

created: 2026-12-29 09:18 (JST)
update: 2026-12-29 11:55 (JST)
author: Claude (Claude Code)
関連スキル: `vcd-categorical-reporting`、`evidence-decision-review`

**状態:** 保留（2026-12-29）。意味のある差の閾値は、この文書では決めていない。過去の判断を蓄積する仕組みの検討も保留中である（[HANDOFF.md](../../HANDOFF.md)）。

本文書は、差の大きさに実務上の意味があるかを**誰が、何を根拠に決めるか**を、あとで振り返るための補助資料である。読むと、次の3つが分かる。

- MCID（臨床的に意味のある最小の差）の決め方と、その限界
- 人の判断を分析する方法（ポリシー・キャプチャリング、レンズモデル、判断のブートストラッピング）で分かることと、分からないこと
- それぞれが、このリポジトリのどこに関係するか

2026-12-29 の Owner と AI の会話から生まれた。きっかけは「大規模なアンケートでは p 値が小さくなりやすく、それだけでは役に立たない。しかし、有害事象や有効性にどれだけの差があれば問題や成果とみなすかを、決められる人が少ない」という Owner の問題意識である。会話に出た説明は元の文献で確かめ、違っていた点は §7 にまとめた。

> [!IMPORTANT]
> 本文書は背景の解説であり、閾値の推奨も、仕様の変更もしない。規範的な挙動は `openspec/specs/` を正本とする。

---

## 1. 出発点：p 値は「意味のある差」を教えない

p 値は、差がないという仮定とデータがどれだけ合わないかを表し、効果の大きさや重要性は表さない（ASA 声明 2016。[リファレンス・ポータル](../implementation/README.md) §5 の文献 10）。人数が増えると、小さな差でも p 値は 0 に近づく。大標本の論文で、小さい p 値と係数の符号だけを根拠にする例が多いことも指摘されている（Lin ほか 2013）。

次の表は、2 群を同じ人数に分けたときに、両側 5% で「有意」になり始める差である（併合分散の正規近似による本文書の計算。検定の繰り返しは考えない）。

| 全体の人数 | 基準の割合 50% | 基準の割合 10% | 基準の割合 1% |
| ---: | ---: | ---: | ---: |
| 1,000 人 | 6.2 ポイント | 4.0 ポイント | 1.7 ポイント |
| 5,000 人 | 2.8 ポイント | 1.7 ポイント | 0.6 ポイント |
| 100,000 人 | 0.6 ポイント | 0.4 ポイント | 0.1 ポイント |

境目は人数で動く。つまり「有意かどうか」は、差に意味があるかとは別の問いに答えている。意味のある差は、データを見る前に、別の根拠で決める必要がある。

---

## 2. MCID：臨床的に意味のある最小の差

MCID（minimal clinically important difference）は、患者や医療者にとって意味があるといえる最小の差をいう。MID（minimal important difference）とも呼ぶ。早い例の一つは Jaeschke ほか（1989）で、質問票の点数の変化を、患者自身の「どれくらい変わったか」の評価と比べた。7 段階の尺度では、1 項目あたり約 0.5 点が MCID に相当すると報告した。

### 2.1 主な決め方

臨床試験で目標とする差を決めるための指針 DELTA2（Cook ほか 2018）は、方法を次のように整理している。

| 方法 | 平たくいうと | 主な限界 |
| :--- | :--- | :--- |
| アンカー法 | 「良くなった」という患者や医療者の評価を物差しにして、点数の差を読む | 物差しの選び方で値が変わる。物差しと点数の相関、推定の精度などの確認が要る（Devji ほか 2020） |
| 分布法 | 測定の誤差やばらつきより大きい差を取る | 測れる差は分かるが、重要かどうかには答えない（Mouelhi ほか 2020）。DELTA2 は使うべきでないとする |
| 医療経済的方法 | 費用と、健康上の利益に払える額から決める | 払える額を誰かが決める必要がある |
| 意見の聴取 | 専門家、患者などに、意味のある差を尋ねる | 尋ねる相手と尋ね方に左右される |
| 既存の証拠の検討 | 過去の研究から、重要な差や現実的な差を探る | 過去に観測された差が、重要な差とは限らない |
| 標準化効果量 | 標準偏差を単位にする（0.2、0.5、0.8 など） | これだけに頼るのは最後の手段とされる |

意見の聴取と既存の証拠の限界は本文書による補足で、DELTA2 の記述ではない。DELTA2 は、重要さを決める方法としてアンカー法と意見の聴取を勧めている。検証的な試験で目標とする差は、少なくとも一つの関係者にとって**重要**であるべきとし、重要かつ**現実的**であるべきだという意見も紹介している。

### 2.2 MCID は一つに決まらない

生活の質の質問票を調べた総説では、値が一つに定まった質問票はなく、方法、患者の開始時の状態、背景によって変わっていた（Mouelhi ほか 2020）。「この尺度の MCID は X 点」とだけ書いた資料は、誰の、どの方法による値かを確かめてから使う。

### 2.3 個人の変化と、群の間の差を混ぜない

| 問い | 比べるもの | 例 |
| :--- | :--- | :--- |
| この患者は良くなったか | **一人の**前後の変化 | 点数が 5 点下がった |
| この治療は意味があるか | **群の平均や割合**の差 | 平均の差が 2 点、改善した人の割合の差が 8 ポイント |

個人にとって重要な差と、集団にとって重要な差は同じとは限らない（Cook ほか 2018）。測定誤差は群の平均では打ち消し合うが、個人では残るので、個人の変化を判断するには、より大きな変化が要る（King ほか 2019）。個人の基準を、そのまま群の平均の差の合否に使わない。

### 2.4 益と害の大きさを段階で決める：GRADE の方法

診療ガイドラインの作成で使われる GRADE では、益と害の大きさを「わずか・小さい・中くらい・大きい」に分ける。その境目を、結果の重み（効用値）から計算する方法と、意思決定者への調査で決める方法が示されている（Wiercioch ほか 2025）。境目を実際に求める無作為化研究も行われた（Morgano ほか 2025）。

有害事象にも使える枠組みで、「重い事象ほど、小さな差でも大きいとみなす」という考え方を扱える点が、このリポジトリの課題に近い。具体的な数値は要旨では確認できず、本文書には載せていない。

---

## 3. ポリシー・キャプチャリング：何を見て判断したかを逆算する

複数の手がかり（差の大きさ、重篤度、件数など）を持つ事例を判断者に見せ、判断を集め、どの手がかりをどれだけ重く見たかを推定する方法である。推定には重回帰がよく使われる。本人が説明する基準ではなく、**実際の判断に表れた基準**を取り出そうとする点に特徴がある。

使うときの要点は次のとおり。

- 事例の現実味、手がかり同士の相関、事例の数、判断のぶれの確認が、結果の質を左右する（Karren・Barringer 2002）。
- 同じ事例をもう一度判断してもらったときの信頼性は、報告のある研究の平均で約 0.78 だった。ただし、調べた 955 研究のうち、報告していたのは約 17% である（Zhu ほか 2021）。
- 分かるのは「どう判断しているか」までである。**その判断が正しいかは分からない。** 比べる正解が含まれていないからである。

---

## 4. レンズモデル：判断と現実を並べて比べる

レンズモデルは、心理学者ブランズウィック（Brunswik 1955 など）の考えに基づき、ハモンドらが臨床の判断に応用した枠組みである。人は、見たいもの（例: 本当に害があるか）を直接は見られず、不完全な手がかりを通して推し量る。そこで、次の 2 つを別々に式にして比べる。

- **現実の側:** 手がかりは、実際の結果とどう結び付いているか
- **判断の側:** 手がかりは、その人の判断とどう結び付いているか

両者の関係は、レンズモデル方程式で表される（Hammond ほか 1964、Karelaia・Hogarth 2008）。

```math
r_a = G R_e R_s + C \sqrt{1 - R_e^2} \sqrt{1 - R_s^2}
```

| 記号 | 意味 |
| :--- | :--- |
| $r_a$ | 判断の当たり具合（判断と実際の結果の相関） |
| $G$ | 手がかりの重み付けが、現実とどれだけ合っているか |
| $R_e$ | 手がかりから結果をどれだけ予測できるか（環境の側の限界） |
| $R_s$ | 判断がどれだけ一貫しているか |
| $C$ | 線形の式で説明できない部分どうしの相関 |

判断が外れる理由を、「重み付けが違う」「そもそも予測しにくい」「判断がぶれる」に分けて考えられる。ただし、この式を使うには、**判断の後の実際の結果**が要る。結果がなく、判断の側だけを調べる使い方が、§3 のポリシー・キャプチャリングに当たる（Dhami・Mumpower 2018）。

---

## 5. 判断のブートストラッピング：本人の代わりに、本人のモデルを使う

ある人の判断を線形の式で表し、その式を本人の代わりに使う方法である。式は疲れや気分でぶれないので、本人より当たることがある。

> [!WARNING]
> このリポジトリの IPTW やマッチドセットで使う**統計のブートストラップ（データの再標本化）とは、名前が同じだけの別の方法**である。

確かめられている効果は、次のとおり控えめである。

- **古典的な例:** 臨床心理士 29 人が 861 人の検査結果を判定した研究では、86% の人で、本人のモデルが本人を上回った。ただし典型的な判定者では、妥当性（相関）は 0.28 から 0.31 への改善だった（Goldberg 1970）。
- **全体の傾向:** レンズモデル研究のメタ分析では、判断の相関は平均 0.55、一貫性を完全にした線形モデルでは 0.64 だった（Karelaia・Hogarth 2008）。これは公開されているワーキングペーパー版（78 論文、259 の課題環境）の値で、掲載版は対象が 86 論文、249 の課題環境に変わっているため、数値が少し違う可能性がある。
- **医療では未決着:** 別のメタ分析では、全 52 課題でモデルが平均 0.07 上回った。医療の 14 課題では差が 0.00（95% 信頼区間 −0.10〜0.12）だった。著者は、分野による明確な違いは見つからず、医療の結果は過小評価かもしれないとしている。測定誤差を補正した別の集計では差が大きくなるが、対象の課題が違うため、直接は比べられない（Kaufmann・Wittmann 2016）。
- **専門家の知恵のおかげとは限らない:** 重みの符号だけを合わせたランダムなモデルも、平均すると判断者のモデルと同じくらい当たり、すべて同じ重みのモデルはそれを上回った（Dawes 1979）。利点の多くは、専門家の重みを写し取ったことより、単純な式を一貫して使うことから来ている可能性がある。

---

## 6. 過去の判断から学ぶときの注意

過去の判断を集めて「何ポイントの差なら、どう対応したか」をまとめれば、参考にはなる。ただし、次の 4 点に気を付ける。

1. **癖も写し取る。** 判断を正解とみなして学べば、昔の基準、担当者の癖、組織の都合もそのまま再現する。得られるのは「これまでどう判断してきたか」で、「どう判断すべきか」ではない。
2. **後の結果がなければ、正しさは分からない。** 判断と理由だけの記録からは、判断の一貫性は調べられても、当たっていたかは調べられない（§4）。
3. **見えるのは、選んだ対応の結果だけである。** 対応した事象について、対応しなかった場合の結果は記録されない。記録に結果がある事例は、過去の判断で選ばれた偏った標本になる。これは**選択的ラベル問題**と呼ばれ、保釈の判断、治療、保険の引受などで論じられている（Lakkaraju ほか 2017）。
4. **結果が良かったことと、判断が良かったことは違う。** 同じ情報に基づく同じ判断でも、人は結果が悪いと低く評価する（結果バイアス。Baron・Hershey 1988）。結果を残すなら、**判断した時点で分かっていた情報**も一緒に残し、両者を分けて評価する。

過去の判断と結果を記録する仕組みの検討は保留中で、経緯はルートの [HANDOFF.md](../../HANDOFF.md) にある。

---

## 7. 会話の説明から直した点

| 会話での説明 | 文献で確かめた結果 |
| :--- | :--- |
| ポリシー・キャプチャリングは、レンズモデルが元になっている | 起源は別とされる。1950 年代の米空軍の人事研究所の仕事に始まり、Hoffman（1960）で広まった。ブランズウィックの理論から派生したものではないが、その流れの研究者も使い、結果のない場合のレンズモデルとも位置付けられている（Rogelberg 編 2007、Dhami・Mumpower 2018） |
| 専門家の判断をモデルにすると、本人より当たることが多い | 平均ではそのとおりだが、差は小さい。医療では、補正前の集計で差が見られなかった（§5） |
| 当たるのは、ぶれがないから | 一貫性は理由の一つである。ただし、専門家の重みを使わない同じ重みのモデルが上回る例もある（§5） |

---

## 8. このリポジトリとの対応

| 考え方 | 関係する場所 | 今できること・できないこと |
| :--- | :--- | :--- |
| 意味のある差を先に決める | `primary_delta`（ $\Delta$）。[比較エビデンスの数理](../implementation/comparative_evidence_math.md) | 決めた $\Delta$ に対して、差がそれを超える確からしさを計算する。 $\Delta$ をいくつにするかは答えない |
| 有害事象の既定値 | `vcd-categorical-reporting` の `rare_ae_exploratory_v1` | 1,000 人あたり 1 人の差（0.001）。入力の負担を省く暫定値で、MCID ではない |
| 重さ別の目安 | `.agents/shared/practical_difference_policy.R` | 100 人あたり 1・2・5 人の差を、規範ではない目安として持つ。2026-12-29 時点で、この目安を読み出すのはテストだけで、上の既定値とは別のものである |
| 閾値が文脈で変わること | [FDA White Paper の参照記録](fda_safety_data_mining_white_paper.md) | 事象と治療対象の疾患の重さで閾値が変わりうることの根拠。数値の根拠にはならない |
| 過去の判断を参照する | `evidence-decision-review` の先例検索。[決定監査の数理](../implementation/evidence_decision_audit_math.md) | 似た統計プロファイルの過去の判断を探す。判断の重み付けの推定（ポリシー・キャプチャリング）はしない |
| 判断を記録する | 決定台帳（`schemas/decision-ledger-record-v1.json`） | 判断と理由を記録する。判断の後の結果の欄はない |

> [!CAUTION]
> **質問票の MCID を、そのまま `primary_delta` に入れない。** MCID は多くの場合、尺度の**点数**の差である。`primary_delta` は**割合**の差で、単位が違う。点数の基準を「MCID 以上に改善した人の割合」に直せば割合の差として比べられるが、その割合に何ポイントの差を求めるかは、別に決める必要がある。

$\Delta$ を決めるときは、次を記録しておくと、あとで見直せる。

- 誰にとっての差か（患者、医療者、組織）
- 対象の事象と重さ、観察期間、単位（100 人あたり、1,000 人あたり）
- 使った方法（§2.1、§2.4）と、根拠の資料
- 決めた日と、決めた人。データを見る前だったか

---

## 9. 参考文献と確認した範囲

「本文」は公開された本文、「要旨」は要旨だけ、「書誌」は題名と掲載誌だけを確かめたことを示す。

| 文献 | 確認 |
| :--- | :---: |
| **Baron, J., & Hershey, J. C. (1988)**. "Outcome bias in decision evaluation." *Journal of Personality and Social Psychology*, 54(4), 569–579. [DOI:10.1037/0022-3514.54.4.569](https://doi.org/10.1037/0022-3514.54.4.569) | 本文 |
| **Brunswik, E. (1955)**. "Representative design and probabilistic theory in a functional psychology." *Psychological Review*, 62(3), 193–217. [DOI:10.1037/h0047470](https://doi.org/10.1037/h0047470) | 書誌 |
| **Cook, J. A., et al. (2018)**. "DELTA2 guidance on choosing the target difference and undertaking and reporting the sample size calculation for a randomised controlled trial." *Trials*, 19, 606. [DOI:10.1186/s13063-018-2884-0](https://doi.org/10.1186/s13063-018-2884-0)（BMJ 版: [DOI:10.1136/bmj.k3750](https://doi.org/10.1136/bmj.k3750)） | 本文 |
| **Dawes, R. M. (1979)**. "The robust beauty of improper linear models in decision making." *American Psychologist*, 34(7), 571–582. [DOI:10.1037/0003-066X.34.7.571](https://doi.org/10.1037/0003-066X.34.7.571) | 本文 |
| **Devji, T., et al. (2020)**. "Evaluating the credibility of anchor based estimates of minimal important differences for patient reported outcomes: instrument development and reliability study." *BMJ*, 369, m1714. [DOI:10.1136/bmj.m1714](https://doi.org/10.1136/bmj.m1714) | 本文 |
| **Dhami, M. K., & Mumpower, J. L. (2018)**. "Kenneth R. Hammond's contributions to the study of judgment and decision making." *Judgment and Decision Making*, 13(1), 1–22. [DOI:10.1017/S1930297500008780](https://doi.org/10.1017/S1930297500008780) | 本文 |
| **Goldberg, L. R. (1970)**. "Man versus model of man: A rationale, plus some evidence, for a method of improving on clinical inferences." *Psychological Bulletin*, 73(6), 422–432. [DOI:10.1037/h0029230](https://doi.org/10.1037/h0029230) | 本文 |
| **Hammond, K. R., Hursch, C. J., & Todd, F. J. (1964)**. "Analyzing the components of clinical inference." *Psychological Review*, 71(6), 438–456. [DOI:10.1037/h0040736](https://doi.org/10.1037/h0040736) | 書誌 |
| **Jaeschke, R., Singer, J., & Guyatt, G. H. (1989)**. "Measurement of health status: Ascertaining the minimal clinically important difference." *Controlled Clinical Trials*, 10(4), 407–415. [DOI:10.1016/0197-2456(89)90005-6](https://doi.org/10.1016/0197-2456%2889%2990005-6) | 要旨 |
| **Karelaia, N., & Hogarth, R. M. (2008)**. "Determinants of linear judgment: A meta-analysis of lens model studies." *Psychological Bulletin*, 134(3), 404–426. [DOI:10.1037/0033-2909.134.3.404](https://doi.org/10.1037/0033-2909.134.3.404)（[ワーキングペーパー版](https://econ-papers.upf.edu/papers/1007.pdf)） | 本文（ワーキングペーパー版） |
| **Karren, R. J., & Barringer, M. W. (2002)**. "A review and analysis of the policy-capturing methodology in organizational research: Guidelines for research and practice." *Organizational Research Methods*, 5(4), 337–361. [DOI:10.1177/109442802237115](https://doi.org/10.1177/109442802237115) | 要旨 |
| **Kaufmann, E., & Wittmann, W. W. (2016)**. "The success of linear bootstrapping models: Decision domain-, expertise-, and criterion-specific meta-analysis." *PLoS ONE*, 11(6), e0157914. [DOI:10.1371/journal.pone.0157914](https://doi.org/10.1371/journal.pone.0157914) | 本文 |
| **King, M. T., Dueck, A. C., & Revicki, D. A. (2019)**. "Can methods developed for interpreting group-level patient-reported outcome data be applied to individual patient management?" *Medical Care*, 57(Suppl 5 1), S38–S45. [DOI:10.1097/MLR.0000000000001111](https://doi.org/10.1097/MLR.0000000000001111) | 本文 |
| **Lakkaraju, H., Kleinberg, J., Leskovec, J., Ludwig, J., & Mullainathan, S. (2017)**. "The selective labels problem: Evaluating algorithmic predictions in the presence of unobservables." *KDD '17*, 275–284. [DOI:10.1145/3097983.3098066](https://doi.org/10.1145/3097983.3098066) | 本文 |
| **Lin, M., Lucas, H. C., & Shmueli, G. (2013)**. "Too big to fail: Large samples and the p-value problem." *Information Systems Research*, 24(4), 906–917. [DOI:10.1287/isre.2013.0480](https://doi.org/10.1287/isre.2013.0480) | 要旨 |
| **Morgano, G. P., et al. (2025)**. "Defining decision thresholds for judgments on health benefits and harms using the GRADE evidence to decision (EtD) frameworks: a randomized methodological study (GRADE-THRESHOLD)." *Journal of Clinical Epidemiology*, 179, 111639. [DOI:10.1016/j.jclinepi.2024.111639](https://doi.org/10.1016/j.jclinepi.2024.111639) | 要旨 |
| **Mouelhi, Y., Jouve, E., Castelli, C., & Gentile, S. (2020)**. "How is the minimal clinically important difference established in health-related quality of life instruments? Review of anchors and methods." *Health and Quality of Life Outcomes*, 18, 136. [DOI:10.1186/s12955-020-01344-w](https://doi.org/10.1186/s12955-020-01344-w) | 本文 |
| **Rogelberg, S. G. (Ed.) (2007)**. "Policy capturing." *Encyclopedia of Industrial and Organizational Psychology*, 629–630. SAGE. [DOI:10.4135/9781412952651.n241](https://doi.org/10.4135/9781412952651.n241) | 冒頭のみ |
| **Wiercioch, W., et al. (2025)**. "GRADE Guidance 42: Using thresholds for judgments on health benefits and harms in decision making." *Annals of Internal Medicine*, 178(11), 1644–1652. [DOI:10.7326/ANNALS-24-02013](https://doi.org/10.7326/ANNALS-24-02013) | 要旨 |
| **Zhu, Z., et al. (2021)**. "A test-retest reliability generalization meta-analysis of judgments via the policy-capturing technique." *Organizational Research Methods*, 25(3), 541–574. [DOI:10.1177/10944281211011529](https://doi.org/10.1177/10944281211011529) | 要旨 |

確かめられなかったこと:

- Hoffman（1960）、Brunswik（1955）、Hammond ほか（1964）の本文。内容の説明は、後の総説と事典に基づく。
- Karelaia・Hogarth（2008）の掲載版の本文。
- Goldberg（1970）の DOI のページ。論文の本文と巻・頁は別の公開 PDF で確かめた。
- GRADE の閾値の具体的な数値と、それを有害事象の頻度の比較にそのまま使えるか。
- 市販後の安全性監視の判断に、ポリシー・キャプチャリングや判断のブートストラッピングを使った研究があるか（探していない）。
