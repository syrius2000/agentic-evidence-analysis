# 決定監査の統計数理（Evidence-Decision Audit Math）

created: 2026-12-28 20:45 (JST)
update: 2026-12-28 22:55 (JST)
author: Claude (Claude Code)
依拠仕様: `openspec/specs/evidence-decision-consistency`
主スキル: `evidence-decision-review`

本文書は、比較解析の統計プロファイルと過去の専門家判断との整合を探索的に点検する**決定監査の統計数理解説**である。Gower 非類似度、階層的凝集型クラスタリング（HAC）、クラスタ安定性、先例検索、Discordance 助言、決定台帳を扱う。

> [!IMPORTANT]
> **本監査が答える問いと答えない問い**
> 答えるのは「統計プロファイルが近い過去の事例で、どのような判断が記録されているか」である。過去の判断の正しさ、今回あるべき判断、因果効果は答えない。クラスタリング、先例検索、助言、軌跡の出力は `exploratory_only = TRUE`、`decision_rule = FALSE` を持ち、承認・棄却・ラベル変更を自動で起こさない。

---

## 1. 概念の分離

| 層 | 内容 | 決定ラベルの有無 | 実装（`.agents/shared/`） |
| :--- | :--- | :---: | :--- |
| Evidence | `comparative-evidence-v1` の推定・区間・診断 | なし | `comparative_contrasts.R` |
| Feature | 特徴量ベクトル $x_i$（`evidence-feature-v1`） | **禁止** | `evidence_feature_extract.R` |
| Distance | Gower 非類似度 $D_{ij}$ | なし | `evidence_gower.R` |
| Grouping | HAC と任意の K-means | なし | `evidence_cluster.R` |
| Precedent | 近傍と、記録済みの判断 `decision_context` | あり（距離の計算後に参照） | `evidence_precedent.R` |
| Advisory | 近傍の最頻判断との乖離 | あり | `evidence_discordance.R` |
| Record | 判断の時系列と改ざん検知 | あり | `evidence_trajectory.R`、`evidence_ledger.R` |

判断 $Y_i$ は距離の引数に入らない。すなわち $D_{ij} = D(x_i, x_j)$ であり、 $Y$ を書き換えても近傍の順位は変わらない。これにより「判断が似ているから近い」という循環を避ける。

ただし、これは**入力変数としての非含有**であり、 $x$ と $Y$ の統計的独立ではない。過去の判断が同じ統計量を見て下されていれば、 $x$ と $Y$ は当然に関連する。

---

## 2. 決定ラベル非含有特徴量

### 2.1 `core` と `delta_dependent`

特徴量は、常に使う `core` 9 キーと、実務閾値 $\Delta$（`primary_delta`）があるときだけ使う `delta_dependent` 4 キーに分かれる。 $R_j$ は既定の凍結範囲 `schemas/fixtures/frozen_reference_range_default_v1.json`（`range_version = 1.0.0`）の幅である。

| 区分 | キー | 定義 | 型 | $R_j$ |
| :--- | :--- | :--- | :--- | ---: |
| core | `rd_estimate` | RD の点推定 | numeric | 2 |
| core | `rd_interval_width` | RD 区間の上限 − 下限 | numeric | 2 |
| core | `direction_support` | 事後 $P(\mathrm{RD}>0)$ またはブートストラップ支持比率 | numeric | 1 |
| core | `resolution_grade` | U-Grade（`U0`〜`U3`、`NONE`） | categorical | — |
| core | `rr_mean_is_finite` | RR の平均が有限か | categorical | — |
| core | `has_zero_reference` | 参照群ゼロの診断があるか | categorical | — |
| core | `target_n` | 処置群の `total`（`null` 可） | numeric | $10^6$ |
| core | `reference_n` | 参照群の `total`（`null` 可） | numeric | $10^6$ |
| core | `quarantine_flag_count` | `diagnostics.quarantine_flags` の個数 | numeric | 100 |
| delta | `primary_delta` | 実務閾値 $\Delta > 0$ | numeric | 1 |
| delta | `target_excess` | $q_T = P(\mathrm{RD} > \Delta)$ | numeric | 1 |
| delta | `practical_neutral` | $q_N = P(-\Delta \le \mathrm{RD} \le \Delta)$ | numeric | 1 |
| delta | `reference_excess` | $q_R = P(\mathrm{RD} < -\Delta)$ | numeric | 1 |

表中の確率は、ブートストラップ推論では反復に占める比率と読み替える。RD、U-Grade、実務領域の定義は [比較エビデンス数理](comparative_evidence_math.md) を正本とする。

### 2.2 不変条件

- **原子性:** `present = true` なら 4 値がすべて数値で、 $\Delta > 0$、 $\lvert q_T + q_N + q_R - 1 \rvert \le 10^{-8}$。`present = false` なら 4 値はすべて `null`（違反は `INVALID_DELTA_DEPENDENT`）。
- **ラベル混入の拒否:** `decision`、`regulatory_label`、`approval_status` など 14 個の禁止キーを、入力の全階層で大文字小文字を区別せず探す（`DECISION_LABEL_IN_FEATURE_SOURCE`、`DECISION_LABEL_IN_FEATURE_KEYS`）。検査対象は**キー名**であり、自由記述の値の中身は検査しない。
- **許可キー:** 上表の 13 キー以外は距離の計算に入らない（`UNKNOWN_CLUSTERING_FEATURE_KEYS`）。

> [!CAUTION]
> `core` は「 $\Delta$ に依存しない」という意味ではない。`resolution_grade` は $\max(q_T, q_N, q_R)$ から決まるので $\Delta$ の関数である。 $\Delta$ 未設定なら `NONE` となり、U0〜U3 のどれと比べても不一致（寄与 1）になる。異なる $\Delta$ で作ったプロファイルの `core` 距離は、同じデータでも 0 とは限らない。

---

## 3. Gower 非類似度

### 3.1 定義

Gower (1971) の一般類似係数は、比較可能な属性にわたる得点 $s_{ijk}$ の平均である。本実装は全属性の重みを 1 とし、 $D_{ij} = 1 - S_{ij}$ を直接計算する。

$$D_{ij} = \frac{\sum_{k \in \mathcal{K}} \delta_{ijk}  d_{ijk}}{\sum_{k \in \mathcal{K}} \delta_{ijk}}, \qquad
\delta_{ijk} = \begin{cases}
1 & x_{ik}, x_{jk} \text{ がともに観測} \\
0 & \text{それ以外}
\end{cases}$$

$$d_{ijk} = \begin{cases}
\min\left(1,\ \dfrac{\lvert x_{ik} - x_{jk} \rvert}{R_k}\right) & \text{numeric},\quad R_k = \mathrm{max}_k - \mathrm{min}_k \\
\mathbb{I}(x_{ik} \ne x_{jk}) & \text{categorical（論理値を含む）}
\end{cases}$$

比較可能な属性が 1 つもなければ $D_{ij}$ は未定義で、`GOWER_NO_COMPARABLE_FEATURES` で停止する。

### 3.2 原著との対応

| 論点 | Gower (1971) | 本実装 |
| :--- | :--- | :--- |
| $R_k$ | 母集団全体または標本の範囲 | 版付きの**凍結範囲**（標本から再計算しない） |
| 範囲超過 | 標本範囲を使う限り生じない | 寄与を 1 で上限にし、警告を残す |
| 二値の両方「なし」 | 存在・不在型の属性では比較対象外（ $\delta = 0$） | 対称な 2 水準として扱い、`FALSE` 同士も一致（ $\delta = 1$、 $d = 0$） |
| 順序カテゴリ | 質的属性なら一致・不一致のみ | U-Grade を名義扱い。`U0` 対 `U1` も `U0` 対 `U3` も寄与 1 |
| 重み | 任意に設定可能 | 全属性 1（重みの引数なし） |

順序情報を使う拡張には Podani (1999) があるが、本実装は採用していない。

### 3.3 凍結範囲と範囲超過

標本範囲を使うと、事例を 1 件加えただけで既存事例同士の距離が変わる。 $R_k$ を凍結すると、キー集合 $\mathcal{K}$ が同じである限り、2 事例の距離はライブラリの構成によらない。

クリップの対象は**寄与**だけである。観測値を先に範囲内へ丸めると、範囲外の値同士の差が消えてしまう。範囲 $[-1, 1]$（ $R = 2$）での違いは次のとおり。

| $x_i$ | $x_j$ | 寄与クリップ（実装） | 観測値クリップ（禁止） |
| ---: | ---: | ---: | ---: |
| 0.2 | 0.0 | 0.1 | 0.1 |
| 5.0 | 0.0 | 1.0 | 0.5 |
| 5.0 | 3.0 | 1.0 | 0.0 |
| 5.0 | 5.0 | 0.0 | 0.0 |

範囲外の数値または未知の水準があれば `GOWER_REFERENCE_RANGE_EXCEEDED` を記録し、計算は続ける。警告は「凍結範囲の前提から外れた」ことを示すもので、距離が 1 であることを意味しない（最終行）。

### 3.4 数学的性質

**完備データでは $\sqrt{D}$ がユークリッド距離として表現できる。** 欠測がなければ $S = 1 - D$ は、属性ごとの類似度行列の平均である。

- categorical: 一致指示行列はブロック対角の全 1 行列に並べ替えられ、半正定値。
- numeric: $s(t) = \max(0,\ 1 - \lvert t \rvert / R)$ は三角形（テント）型の核で、正定値関数である（Pólya の判定条件）。**寄与クリップ後もこの形は保たれる**ので、範囲超過があっても半正定値性は失われない。

半正定値行列の平均は半正定値なので $S \succeq 0$。対角が 1 なので、Gower (1971) の結果により $\sqrt{1 - S_{ij}}$ はユークリッド空間の点間距離になる。 $D$ 自体がユークリッド的とは限らない（Gower & Legendre 1986 が係数ごとの性質を整理している）。

**完備データでは $D$ は三角不等式を満たす。** 各 $d_{ijk}$ が擬距離で、共通の分母による平均も擬距離だからである。

**欠測があると、どちらも保証されない。** 分母が対ごとに変わるためである。Gower (1971) の例では、4 属性で $x_1 = (-,-,+,+)$、 $x_2 = (+,+,+,\ast)$、 $x_3 = (+,+,+,+)$ のとき

$$D_{12} = \tfrac{2}{3},\quad D_{13} = \tfrac{1}{2},\quad D_{23} = 0,\qquad D_{12} > D_{13} + D_{23},\qquad \det S = -\tfrac{1}{36} < 0$$

となる。 $D_{23} = 0$ も「同じプロファイル」ではなく「比べられた属性では差がない」を意味する。

### 3.5 キー集合の決まり方

| 経路 | $\mathcal{K}$ |
| :--- | :--- |
| `keys` を明示 | 指定したキー。凍結範囲に定義がなければ `FROZEN_RANGE_MISSING_FEATURE` |
| `gower_distance_matrix()`、`keys = NULL` | **全事例**の共通キー。 $\Delta$ 未設定が 1 件でもあれば、全対が `core` のみになる |
| `retrieve_nearest_precedents()`、`keys = NULL` | **問い合わせと各先例の対ごと**の共通キー。先例によって 13 キーと 9 キーが混在しうる |

後者では、 $\Delta$ の有無が異なる先例の距離が、違う分母のまま同じ順位表に並ぶ。この場合は検索結果の `warnings` に `PRECEDENT_GOWER_KEYS_MIXED` が付く。そろえる必要があれば `keys` を明示する。

### 3.6 既定範囲での実効的な重み

形式上の重みは等しいが、寄与の大きさは $R_k$ と型で決まる。次の 2 事例（いずれも $\Delta = 0.05$、各群 100 例、参照群ゼロなし）を考える。

| 特徴量 | A | B | 寄与 |
| :--- | ---: | ---: | ---: |
| `rd_estimate` | 0.08 | 0.16 | 0.040 |
| `rd_interval_width` | 0.15 | 0.18 | 0.015 |
| `direction_support` | 0.98 | 1.00 | 0.020 |
| `resolution_grade` | U2 | U0 | 1.000 |
| `target_excess` | 0.78 | 0.99 | 0.210 |
| `practical_neutral` | 0.22 | 0.01 | 0.210 |
| 他の 7 キー | 同値 | 同値 | 0.000 |

$$D_{AB} = \frac{1.495}{13} = 0.115$$

- **カテゴリの不一致が支配的になりやすい。** 上の例では U-Grade だけで総寄与の約 67% を占める。1 件の不一致は 13 キーで $1/13 \approx 0.077$ に当たり、これを RD だけで生むには 2.0 の差が要る。
- **標本サイズはほとんど効かない。** 両群とも 100 例と 10,000 例の違いでも、寄与の和は $2 \times 9900/10^6 = 0.0198$、 $D$ への影響は約 0.0015 である。
- **同じ情報が重複して数えられる。** 事後推論（`posterior`）では `rr_mean_is_finite` と `has_zero_reference` が互いに否定の関係なので、参照群ゼロの有無だけで寄与が 2 になる（13 キーで約 0.154）。また $q_T, q_N, q_R$ は和が 1 なので、3 寄与の和は 2 分布の全変動距離の 2 倍に等しい。

> [!NOTE]
> $D$ は確率でも検定統計量でもない。「 $D < 0.1$ なら同等」といった普遍的な閾値はなく、 $\mathcal{K}$ と `range_version` が異なる距離同士は比較できない。

---

## 4. 階層的凝集型クラスタリング（HAC）

### 4.1 連結法

$n$ 事例を個別のクラスタとして始め、最も近い 2 クラスタを順に併合する。 $A$ と $B$ の併合後の距離は Lance–Williams の更新式（Lance & Williams 1967）で表せる。

| `linkage` | $D(A \cup B,\ C)$ | 傾向 |
| :--- | :--- | :--- |
| `average`（既定） | $\dfrac{n_A D(A,C) + n_B D(B,C)}{n_A + n_B}$ | 全対の平均。両者の中間 |
| `complete` | $\max\lbrace D(A,C),\ D(B,C)\rbrace$ | 直径の小さい塊 |
| `single` | $\min\lbrace D(A,C),\ D(B,C)\rbrace$ | 鎖状につながりやすい |

3 法とも併合の高さは単調非減少で、逆転（inversion）を起こさない。

`ward.D`、`ward.D2`、`ward`、`centroid`、`median`、`mcquitty` は `UNSUPPORTED_HCLUST_LINKAGE` で拒否する。Ward 法は群内平方和の増分を最小にする基準で、ユークリッド幾何を前提とする（Murtagh & Legendre 2014）。§3.4 のとおり Gower の $D$ をそのままユークリッド距離とみなす根拠はなく、欠測があれば $\sqrt{D}$ でも保証されない。`centroid` と `median` は逆転を起こしうる。`mcquitty`（WPGMA）は更新式としては計算可能で、拒否は仕様上の選択である。

### 4.2 分割と同順位

分割は `partition_mode = "fixed_k"` だけで、 $2 \le k \le n$ の整数を明示する（`MISSING_CLUSTER_K`、`INVALID_CLUSTER_K`）。 $k$ の自動推定はしない。**指定すれば必ず $k$ 個に分かれる**ので、 $k$ 個のクラスタが得られたことは、データに $k$ 個の群がある証拠にならない。

最小距離が同順位なら、分割は事例の入力順に依存しうる。回帰テストの 3 点（ $D_{AB} = D_{BC} = 1$、 $D_{AC} = 2$）がその例で、 $k = 2$ の $\lbrace A,B\rbrace ,\lbrace C\rbrace$ と $\lbrace A\rbrace ,\lbrace B,C\rbrace$ は数学的に対等である。カテゴリ特徴が多い場合は同順位が生じやすいため、入力順を固定して記録する。

### 4.3 補助手段：標準化 K-means

`evidence_kmeans()` は numeric 特徴だけを使い、標本平均と標本標準偏差で標準化した $z_{ik} = (x_{ik} - \bar{x}_k)/s_k$ に対して群内平方和を最小化する（Hartigan & Wong 1979、既定 `nstart = 10`）。

$$\min_{C_1, \dots, C_k} \sum_{c=1}^{k} \sum_{i \in C_c} \lVert z_i - \bar{z}_c \rVert^2$$

HAC とは尺度が異なる。 $\bar{x}_k, s_k$ は標本から求めるので、事例を加えると尺度も変わる。凍結範囲は版の照合とキーの型判定に使うだけである。欠測（`KMEANS_NON_FINITE_FEATURE`）と、相異なる標準化ベクトル数を超える $k$（`KMEANS_INSUFFICIENT_DISTINCT_CASES`）は拒否する。両手法の結果の一致は独立した裏付けにはならない。同じ特徴量を使うからである。

---

## 5. クラスタ安定性

### 5.1 患者単位の共クラスタ率

1 人の被験者が複数の事例（テーマ、PT など）に現れると、事例間に相関が生じる。集計値だけではこの相関を復元できない。そこで事例ではなく**被験者**を復元抽出する。反復 $b = 1, \dots, B$ について次を行う。

1. 被験者 $m$ 人から $m$ 人を復元抽出する。
2. 呼び出し側の `refit_features()` で、全事例の特徴量を再推定する。抽出の重複度を保つのは呼び出し側の責任である。
3. 同じ凍結範囲、連結法、 $k$ で HAC をやり直し、割当 $c_b(\cdot)$ を得る。

$$\hat{p}_{ij} = \frac{\sum_{b \in \mathcal{B}_{ij}} \mathbb{I}\lbrace c_b(i) = c_b(j)\rbrace }{\lvert \mathcal{B}_{ij} \rvert}, \qquad
\mathcal{B}_{ij} = \lbrace b : \text{有効な反復で、} i, j \text{ がともに出現}\rbrace$$

これは Monti et al. (2003) のコンセンサス行列と同じ構成である。固定した距離行列の行を再標本化しても患者間相関は反映されないため、その方法は採らない。

### 5.2 状態

| `stability_status` | 条件 | 解釈 |
| :--- | :--- | :--- |
| `NOT_ASSESSED` | `patient_rows`、`refit_features`、`frozen_range` のいずれかがない。`stability_reason = "CROSS_THEME_DEPENDENCE_UNAVAILABLE"` | 安定とも不安定とも言えない |
| `NOT_ASSESSED` | 失敗した反復の割合が `max_failure_rate`（既定 0.05）を超えた。`stability_reason = "BOOTSTRAP_FAILURE_RATE_EXCEEDED"` | 成功した反復だけでは偏りうるので評価しない |
| `ASSESSED` | 3 つがそろい、失敗の割合が上限以下 | $\hat{p}_{ij}$ を計算した、という意味。**安定と判定したわけではない** |

有効な反復が 0 なら `STABILITY_BOOTSTRAP_FAILED` で停止する。`n_bootstrap_requested`、`n_bootstrap_usable`、`n_bootstrap_failed` を必ず併記する。

### 5.3 `mean_co_clustering` の読み方

> [!WARNING]
> **`mean_co_clustering` は安定性の指標として読めない。** 値が大きいことは安定を、小さいことは不安定を意味しない。

`mean_co_clustering` は $i < j$ の $\hat{p}_{ij}$ の平均である。全事例が全反復に出現するとき

$$\overline{p} = \frac{1}{B} \sum_{b=1}^{B} \frac{\sum_{c} \binom{n_{bc}}{2}}{\binom{n}{2}}$$

となり、クラスタの**大きさ**だけで決まる。どの事例が同じ組になったかには依存しない。4 事例、 $k = 2$、各クラスタ 2 事例の場合を示す。

| 反復ごとの分割 | $\hat{p}_{ij}$（6 対） | $\overline{p}$ | 実態 |
| :--- | :--- | ---: | :--- |
| 毎回 AB / CD | 1, 0, 0, 0, 0, 1 | 1/3 | 完全に安定 |
| AB/CD、AC/BD、AD/BC が等頻度 | すべて 1/3 | 1/3 | 完全に不安定 |

また、20 事例が毎回同じ 2 群に分かれても、10 対 10 なら 0.474、19 対 1 なら 0.900 になる。

この値は互換のために残している。安定性は次の 3 つで読む。 $\hat{p}_{ij}$ が 0 か 1 に近ければ安定、中間に多ければ不安定である。

| 出力 | 定義 | 上の 4 事例の例（安定 / 不安定） |
| :--- | :--- | :---: |
| `pair_co_clustering` | $\hat{p}_{ij}$ の行列全体 | 0 と 1 / すべて 1/3 |
| `proportion_ambiguous_pairs` | $0.1 \lt \hat{p}_{ij} \lt 0.9$ の対の割合。PAC（Șenbabaoğlu et al. 2014） | 0 / 1 |
| `stability_cluster_consensus` | 割り当てられたクラスタ内での $\hat{p}_{ij}$ の平均（Monti et al. 2003 の cluster consensus）。1 事例のクラスタは `NA`。`attach_cluster_stability()` が付ける | 1, 1 / 1/3, 1/3 |

**PAC が小さくても、群が存在する証拠にはならない。** 群のない単峰データでも安定に見えることがある（Șenbabaoğlu et al. 2014）。クラスタごとの Jaccard 係数（Hennig 2007）は出力しない。

### 5.4 その他の限界

対ごとの共クラスタ率のモンテカルロ標準誤差は

$$\mathrm{MCSE}(\hat{p}_{ij}) = \sqrt{\frac{\hat{p}_{ij}(1-\hat{p}_{ij})}{\lvert \mathcal{B}_{ij} \rvert}}$$

で、既定の $B = 50$ では最大約 0.071 である。ほかに次の限界がある。

- 失敗の割合が上限以下でも、成功した反復だけに条件付けた偏りは残りうる。`n_bootstrap_failed` を確認する。
- 結合の照合は、件数、 $k$、連結法、ラベル、使用キー、`range_version` で行う。距離行列を直接渡したクラスタには使用キーの記録がなく、`stability_provenance = "UNVERIFIED"` になる。
- 分割が安定でも、その群が臨床的に意味を持つとは限らない。1 事例だけ離れていれば、 $k = 2$ の分割は安定しやすい。

---

## 6. 先例検索

### 6.1 順位付け

問い合わせ $x_0$ と先例 $x_1, \dots, x_M$ について $D_{0m}$ を昇順に並べ、上位 `n_neighbors`（既定 5）件を、判断と根拠 `decision_context` とともに返す。同順位は `case_id` の文字列順で決め、その照合順は R のロケールに依存する。近傍の境界で同順位があると、`case_id` の付け方で最後の 1 件が変わる。

近傍は**相対的な**概念で、ライブラリに似た事例がなくても上位 5 件は必ず返る。順位だけでなく `gower_distance` の値を確認する。

### 6.2 版と比較可能性

版の一致と距離の計算可能性は別々に判定する。

| 状況 | `version_compatible` | `distance_status` | 扱い |
| :--- | :---: | :--- | :--- |
| 3 つの版がすべて一致 | `TRUE` | `COMPARABLE` | 順位に入る |
| 辞書版または $\Delta$ 方針版が不一致 | `FALSE` | `COMPARABLE` | 順位に**入る**。`version_mismatches` に明示 |
| 特徴量スキーマ版が不一致 | `FALSE` | `NOT_COMPARABLE` | 距離を計算せず `unscorable_cases` へ |
| 版不一致で `require_version_match = TRUE` | `FALSE` | `EXCLUDED` | `excluded_cases` へ |

`NOT_COMPARABLE` は「遠い」ではなく「測れない」を意味する。距離 1 を代入してはならない。計算可能な先例が 1 件もなければ `PRECEDENT_NO_SCORABLE_CASES` で停止する。

辞書版が違えば PT の範囲が、 $\Delta$ 方針が違えば $q_T, q_N, q_R$ と U-Grade の意味が変わる。`COMPARABLE` は計算できるという意味で、内容が比較に値するかは人が判断する。

推論の意味論（事後確率かブートストラップか）が問い合わせと違う先例は、`semantics_compatible = FALSE` と `n_semantics_mismatch` で示し、距離は変えない。両者は大標本では近づく（Efron 2012）が、事象が少ないとずれる。たとえば 0/100 対 0/100 では、Jeffreys 事後の $P(\mathrm{RD}>0)$ は約 0.5、経験分布からのブートストラップ支持比率は 0 になる。

### 6.3 判断の分布

`decision_state_counts` は、近傍 $\mathcal{N}$ での各判断の度数である。これは **$P(Y \mid x_0)$ の推定値ではない**。先例は無作為標本ではなく、施設・時期・担当者による選択を受け、同じ製品の事例は互いに独立でもない。

---

## 7. Discordance 助言

近傍 $\mathcal{N}$ を次のいずれかで定める。

| `policy` | $\mathcal{N}$ | 引数 |
| :--- | :--- | :--- |
| `k_neighbors` | 距離順の上位 $k$ 件 | `k`（正の整数） |
| `distance_radius` | $D_{0m} \le r$ の先例 | `radius` $= r \in [0, 1]$ |

最頻の判断 $y^\ast = \arg\max_y \sum_{m \in \mathcal{N}} \mathbb{I}(Y_m = y)$ が一意で、暫定判断 $Y_0 \ne y^\ast$ なら `is_qa_review_candidate = TRUE` とする。

| 結果 | `advisory_flag` | `severity` | `halts_workflow` |
| :--- | :--- | :--- | :---: |
| 乖離 | `QA Review Candidate` | `advisory` | `FALSE` |
| 一致 | `null` | `null` | `FALSE` |
| 最頻が同数（`tie = TRUE`） | `null` | `null` | `FALSE` |

- $y^\ast$ は過半数ではなく**最頻値**である。5 件が 2, 1, 1, 1 に分かれれば、40% の判断が $y^\ast$ になる。必ず `decision_state_counts` と併せて読む。
- 判断は文字列の完全一致で比べる。表記ゆれは別の判断として数える。
- 助言が出ないことは、判断が妥当である証拠にならない。 $\mathcal{N}$ が偏っていれば、偏りに一致しただけかもしれない。
- 助言は判断理由の記録を促すもので、誤りの指摘ではない。

> [!CAUTION]
> `retrieve_nearest_precedents()` の結果をそのまま渡すと、方針は `ranked_candidates`（距離を計算できた全先例）に適用され、`n_neighbors` では頭打ちにならない。表示された近傍より多くの先例が助言に入りうるので、`n_neighborhood` と `neighborhood_case_ids` を確認する。先例のリストだけを渡した場合や、`neighborhood` を編集した場合は、渡された範囲だけに適用される。半径内が 0 件なら、助言ではなく `EMPTY_DISCORDANCE_NEIGHBORHOOD` で停止する。

---

## 8. 軌跡と決定台帳

### 8.1 判断の軌跡

`build_decision_trajectory()` は、同じ `case_id` の判断を `decided_at_jst`、次いで `record_id` の順に並べ、変更回数を数える。

$$n_{\mathrm{changes}} = \sum_{t=2}^{T} \mathbb{I}(Y_t \ne Y_{t-1})$$

記述量であり、変更の多さは質の低さを意味しない。データ追加による変更と再考による変更の区別には、`data_cutoff` と `study_phase` を使う。

### 8.2 ハッシュ連鎖が保証すること

レコード $t$ の本体を $m_t$（`record_sha256` 以外の 8 フィールドで、直前のハッシュ $h_{t-1}$ を含む）とし、 $h_t = \mathrm{SHA256}(\mathrm{JSON}(m_t))$ とする（FIPS 180-4）。ハッシュによる連結の考え方は Haber & Stornetta (1991) による。

| 操作 | 台帳だけで検知できるか |
| :--- | :--- |
| 途中のレコードを書き換え、ハッシュはそのまま | できる（`LEDGER_HASH_MISMATCH`） |
| 途中のレコードを書き換え、そのハッシュだけ再計算 | できる（次のレコードで `INVALID_LEDGER_CHAIN`） |
| 途中のレコードを削除または入れ替え | できる（`INVALID_LEDGER_CHAIN`） |
| **末尾を切り捨てる** | **できない**（残りは正しい連鎖のまま） |
| **途中（または末尾の 1 件）から末尾まで全ハッシュを再計算** | **できない**（鍵のないハッシュなので誰でも計算できる） |

したがって保証は「改ざん不能」ではなく、**信頼できる末尾ハッシュ $h_T$ を別に持つ人に対する改ざん検知**である。監査で使うなら、 $h_T$ と件数を台帳の書き込み権限がない場所に定期的に控える。`decided_at_jst` と `actor_id` は申告値で、連鎖は時刻の正しさや本人性を証明しない。時刻が連鎖の順に進むことも検査しない。

`previous_record_sha256` は最初のレコードで `null` だが、ハッシュの計算時にはこのフィールド自体が JSON から落ちる（R のリストへの `NULL` 代入による）。別の言語で検証器を書く場合は、`"previous_record_sha256": null` を含めずに計算する。

---

## 9. 仕様・理論との差分

執筆時に見つけた差分のうち、D1・D4・D7・D8 は解消した（`docs/Artifacts/plans/implementation_plan_005_1228.md` の第 1 段）。

| # | 解消の方法 | 本文 |
| :---: | :--- | :--- |
| D1 | `proportion_ambiguous_pairs` とクラスタごとの合意度を追加し、`mean_co_clustering` は指標でないと明記 | §5.3 |
| D4 | 方針を `ranked_candidates` の全先例に適用 | §7 |
| D7 | 失敗率の上限を設け、結合時に使用キーと `range_version` を照合 | §5.2、§5.4 |
| D8 | 意味論の不一致を表示する。適切な罰則の大きさに根拠がないため、距離には入れない | §6.2 |

残る差分は次のとおりで、距離の版上げを伴う。

| # | 種別 | 内容 | 影響 |
| :---: | :--- | :--- | :--- |
| D2 | 仕様 | 仕様は特徴量の例に effective sample size を挙げるが、実装は `total` を使い ESS を参照しない。IPTW では両群の `total`、マッチドセットでは参照群の `total` が `null` なので、その標本情報は距離から落ちる | IPTW では標本規模の情報が距離に入らない |
| D3 | 仕様 | `diagnostics.quarantine_flags` を出力する処理がリポジトリ内になく、`comparative-evidence-v1` のスキーマにも定義がないため、`quarantine_flag_count` は常に 0 になる | 全距離が一律に縮む（13 キーで上限 12/13） |
| D5 | 設計 | 既定範囲では標本サイズがほぼ効かず、カテゴリ不一致と重複情報が支配的になる（§3.6） | 距離の順位が U-Grade に左右される |
| D6 | 設計 | 先例検索で `keys` を省くと、分母の異なる距離が同じ順位表に並ぶ（§3.5）。警告 `PRECEDENT_GOWER_KEYS_MIXED` は付くが、順位は分けない | $\Delta$ の有無が混在すると順位の意味が揺れる |

---

## 10. 仕様シナリオと回帰テストの対応

仕様は `openspec/specs/evidence-decision-consistency/spec.md`、テストは `tests/` 配下である。

| 仕様の Scenario | 本文書 | 回帰テスト（見出し番号） |
| :--- | :--- | :--- |
| Generating feature vectors from comparative analysis outputs | §2 | `test_evidence_feature_extract.R`（13.1〜13.3、13.A.R1〜R3） |
| Clustering historical evidence profiles with stability check | §4、§5 | `test_evidence_cluster.R`（13.5、13.6、13.13、13.14 と各 R 項） |
| Querying historical precedents with frozen ranges and overflow handling | §3、§6 | `test_evidence_gower.R`（13.4）、`test_evidence_precedent.R`（13.7、13.8、13.8.R1） |
| Displaying precedent review profile | §6.3 | `test_evidence_precedent.R`（13.8） |
| Identifying discordant decision relative to precedent cluster | §7 | `test_evidence_discordance.R`（13.10、13.11） |
| Logging expert decision rationale | §8 | `test_evidence_ledger.R`（13.9、13.9.R1、13.9.R2）、`test_evidence_trajectory.R`（13.12） |

D1・D4・D7・D8 と D6 の警告は、同じテストファイルの「D1」「D4」「D7」「D4 / D6 / D8」の見出しで確かめる。D2・D3・D5 を検出する回帰テストはない。

---

## 11. 非目標

- 承認・不承認・添付文書改訂などの規制判断を自動化しない。`promote_cluster_to_regulatory_action()` は常に停止する。
- クラスタや近傍を、因果的・臨床的な同質性の証拠としない。
- 近傍の判断分布を、正しい判断の確率としない。
- 多数の事例を走査しても、FWER や FDR は制御されない。

---

## 12. 一次文献（Primary References）

1. **Gower, J. C. (1971)**. "A general coefficient of similarity and some of its properties." *Biometrics*, 27(4), 857–871. [DOI:10.2307/2528823](https://doi.org/10.2307/2528823)
2. **Gower, J. C., & Legendre, P. (1986)**. "Metric and Euclidean properties of dissimilarity coefficients." *Journal of Classification*, 3, 5–48. [DOI:10.1007/BF01896809](https://doi.org/10.1007/BF01896809)
3. **Kaufman, L., & Rousseeuw, P. J. (1990)**. *Finding Groups in Data: An Introduction to Cluster Analysis*. Wiley, New York. ISBN:978-0-471-87876-6
4. **Podani, J. (1999)**. "Extending Gower's general coefficient of similarity to ordinal characters." *Taxon*, 48, 331–340. [DOI:10.2307/1224438](https://doi.org/10.2307/1224438)
5. **Lance, G. N., & Williams, W. T. (1967)**. "A general theory of classificatory sorting strategies: 1. Hierarchical systems." *The Computer Journal*, 9(4), 373–380. [DOI:10.1093/comjnl/9.4.373](https://doi.org/10.1093/comjnl/9.4.373)
6. **Murtagh, F., & Legendre, P. (2014)**. "Ward's hierarchical agglomerative clustering method: Which algorithms implement Ward's criterion?" *Journal of Classification*, 31(3), 274–295. [DOI:10.1007/s00357-014-9161-z](https://doi.org/10.1007/s00357-014-9161-z)
7. **Hartigan, J. A., & Wong, M. A. (1979)**. "Algorithm AS 136: A K-means clustering algorithm." *Journal of the Royal Statistical Society: Series C (Applied Statistics)*, 28(1), 100–108. [DOI:10.2307/2346830](https://doi.org/10.2307/2346830)
8. **Monti, S., Tamayo, P., Mesirov, J., & Golub, T. (2003)**. "Consensus clustering: A resampling-based method for class discovery and visualization of gene expression microarray data." *Machine Learning*, 52, 91–118. [DOI:10.1023/A:1023949509487](https://doi.org/10.1023/A:1023949509487)
9. **Hennig, C. (2007)**. "Cluster-wise assessment of cluster stability." *Computational Statistics & Data Analysis*, 52(1), 258–271. [DOI:10.1016/j.csda.2006.11.025](https://doi.org/10.1016/j.csda.2006.11.025)
10. **Șenbabaoğlu, Y., Michailidis, G., & Li, J. Z. (2014)**. "Critical limitations of consensus clustering in class discovery." *Scientific Reports*, 4, 6207. [DOI:10.1038/srep06207](https://doi.org/10.1038/srep06207)
11. **Haber, S., & Stornetta, W. S. (1991)**. "How to time-stamp a digital document." *Journal of Cryptology*, 3, 99–111. [DOI:10.1007/BF00196791](https://doi.org/10.1007/BF00196791)
12. **National Institute of Standards and Technology (2015)**. *Secure Hash Standard (SHS)*. FIPS PUB 180-4. [DOI:10.6028/NIST.FIPS.180-4](https://doi.org/10.6028/NIST.FIPS.180-4)
13. **Efron, B. (2012)**. "Bayesian inference and the parametric bootstrap." *The Annals of Applied Statistics*, 6(4), 1971–1997. [PMC3703677](https://pmc.ncbi.nlm.nih.gov/articles/PMC3703677)
