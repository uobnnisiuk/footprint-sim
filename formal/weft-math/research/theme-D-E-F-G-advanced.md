# テーマ D・E・F・G 数理研究ノート：相補性・誤証拠耐性・証明付き除外・計算量限界

本ノートは [Issue #190](https://github.com/uobnnisiuk/footprint-sim/issues/190) の問い D・E・F・G に対する形式証明（Lean 4）、計算機実験、および計算量解析の詳細記録である。

---

## テーマ D：横糸相補性・劣モジュラ性の回復条件・PID との非同値性

**対応 Lean モジュール**: [`FootprintWeftMath/Advanced/ThemeD_ComplementaritySubmodularity.lean`](../FootprintWeftMath/Advanced/ThemeD_ComplementaritySubmodularity.lean)

### 1. 厳密相補性の必要条件（ファイバー重複度定理）【新命題】
PR #192（命題 III）では「単独では候補削減 0 なのに、2本の横糸を組み合わせると削減が起きる」存在例と非劣モジュラ性反例を示した。本研究では一歩進め、**厳密相補性が起きるための厳密な必要条件**を Lean で証明した（`strict_complementarity_necessary_fiber_multiplicity`）：

> **定理（ファイバー重複度 $\ge 2$ の必要性）**:
> $\operatorname{proj}(q, H \cap S_1) = \operatorname{proj}(q, H)$ かつ $\operatorname{proj}(q, H \cap S_2) = \operatorname{proj}(q, H)$ であるにもかかわらず、ある確認単位 $u \in \operatorname{proj}(q, H) \setminus \operatorname{proj}(q, H \cap S_1 \cap S_2)$ が除外されるならば、$u$ のファイバー $q^{-1}(u) \cap H$ には**互いに異なる少なくとも2つの履歴** $h_1 \ne h_2$ が存在し、$h_1 \in S_1 \setminus S_2$ かつ $h_2 \in S_2 \setminus S_1$ を満たさなければならない。

### 2. 単射投影下での劣モジュラ性回復定理【新命題】
上記の対偶として、各履歴が単一の確認単位 $q(h) = \{f(h)\}$ に対応し、かつ $f : \Omega \to U$ が**単射**（各確認単位のファイバー重複度が $\le 1$）であるとき：
1. **投影と交差の完全可換性**（`injective_single_proj_inter_eq`）：$\operatorname{proj}(q, A \cap B) = \operatorname{proj}(q, A) \cap \operatorname{proj}(q, B)$。
2. **厳密相補性の不可能性**（`injective_single_no_strict_complementarity`）：単独無効な横糸の結合による新規除外は起きない。
3. **被覆関数同値性と劣モジュラ性回復**（`injective_single_eliminated_eq_biUnion`, `injective_single_value_monotone`, `injective_single_value_submodular`）：
   除外確認単位集合 $\operatorname{Elim}(A) = f(H) \setminus C^*(A)$ が単一証拠除外集合の和集合 $\bigcup_{e \in A} \operatorname{Elim}(\{e\})$ と厳密一致し、情報価値 $V(A) = |\operatorname{Elim}(A)|$ は**単調劣モジュラ関数**になる。

### 3. 能動横糸選択における 1 段貪欲の相転移（反例＋実験）
- **単射 $f$（劣モジュラ領域）**: Nemhauser–Wolsey–Fisher (1978) により 1 段貪欲は $(1 - 1/e) \approx 63.2\%$ 近似保証を持つ。Python 実験（Exp 4a、200試行）では最小比 `0.9000`、平均比 `0.9898` と極めて高い精度を達成した。
- **多対一 $q$（ファイバー重複度 $\ge 2$）**: `counterexample_greedy_zero_optimal_full`（Lean 証明）および Exp 4b（11履歴・6単位・予算2）が示す通り、すべての単一横糸の限界価値が `0` になるため 1 段貪欲の近似比は **`0.0`**（0/5 単位削減）まで崩壊する一方、最適ペアは 5/5 単位を完全削減する。

### 4. 集合論的相補性 vs Williams–Beer PID シナジーの非同値性【新反例・実測】
Issue #190 では横糸相補性と部分情報分解（PID）の Synergy の関係が問われていた。Python 実験（Exp 3）で Williams–Beer $I_{\min}$ PID を厳密計算した結果：
- **一致する典型例（Exp 3a）**：4履歴・2単位の一様分布モデルでは $I(U;E_1)=I(U;E_2)=0$, $I(U;E_1,E_2)=1.0\text{ bit}$, $\text{Synergy}=1.0\text{ bit}$（完全 XOR 構造）となり両者が一致する。
- **非同値の反例（Exp 3b：Noisy XOR 全台分布）**：全 $(u, e_1, e_2)$ に正の確率を持つノイズ付き XOR では **$\text{Synergy} = 0.278072\text{ bit} > 0$** であるにもかかわらず、**すべての観測結果で集合論的候補削減は常に 0** となる。よって **PID Synergy $> 0 \not\Rightarrow$ 集合論的相補性** である。
- **逆方向のズレ（Exp 3c）**：確率が偏った4履歴・2単位では実現値 $(1,1)$ 上で集合論的厳密相補性が成立しつつ $I(U;E_1)=I(U;E_2)=0.0731\text{ bit} > 0$ となる。

**本質的結論**：集合論的相補性は**台（support）上の最悪ケース（ゼロ誤り情報理論的）性質**であり、PID Synergy は**事前分布に依存する平均エントロピー的性質**である。両者は構造的に似て非なる概念であり、安全外側集合の設計には台上の性質を直接扱う必要がある。

---

## テーマ E：誤証拠耐性と矛盾耐性（$k$-Fault-Tolerant 外側集合）

**対応 Lean モジュール**: [`FootprintWeftMath/Advanced/ThemeE_FaultTolerance.lean`](../FootprintWeftMath/Advanced/ThemeE_FaultTolerance.lean)

### 1. 定義と違反計数厳密同値定理【新命題】
Issue #190（ChatGPT 提案 R-B）で提案された $k$-誤証拠耐性外側集合：
$$H_k(G) := \{h \in \Omega_M \mid \exists F \subseteq G,\ |F| \le k \land \forall g \in G \setminus F,\ h \in S(g)\}, \qquad C_k(G) := \operatorname{proj}(q, H_k(G))$$
は、素朴な定義通りに計算すると $\sum_{j=0}^k \binom{|G|}{j}$ 個の部分集合 $F$ を列挙する必要があり、$k$ に対して組合せ爆発するように見える。

本研究では、以下の**厳密同値定理**を Lean で機械証明した（`kFaultHistories_iff_violation_count_le`）：
$$h \in H_k(G) \iff h \in \Omega_M \land \left|\{g \in G \mid h \notin S(g)\}\right| \le k$$

### 2. 帰結と計算機実験（Exp 1）
- **無近似の指数→線形高速化**：履歴1件あたりの所属判定が $O(\binom{|G|}{k})$ から $O(|G|)$ へ崩壊する。Exp 1（$|G|=18, k=3, |\Omega|=64$）では 100/100 ランダム試行で完全一致し、素朴法（988部分集合列挙、`19.67 ms`）に対し違反計数法は `0.035 ms`（**568.1倍高速化**、出力完全一致）を記録した。
- **真値包含・単調性・$k+1$ 反証閾値**（`kFault_truth_inclusion`, `kFault_mono_k`, `kFault_refutation_iff_k_plus_one`）：真値 $h^*$ に対する誤証拠が $\le k$ 件なら $u^* \in C_k(G)$ が絶対保証され、逆に履歴 $h$ を除外するには少なくとも $k+1$ 件の独立反証が必要となる。
- **安全性と候補サイズのトレードオフ（Exp 1c）**：12単位・12証拠で実誤報1件のとき、$k=0$ では真値保持率が **3.0%** に崩壊するが、$k=1$ では **100%** を維持（平均候補数 `3.56 / 12` 単位）、$k=2$ で `7.10 / 12` 単位、$k=3$ で `9.88 / 12` 単位となる。
- **本質的限界（共通原因相関故障の反例）**（`counterexample_k_plus_one_faults_excludes_truth`, `counterexample_common_cause_correlated_failure`）：
  $k+1$ 件の証拠が同一の物理原因（例：Person から離れた同一 Device を BLE と基地局の両方が観測）に由来するとき、**たった1つの現実事象**が $k+1$ 件の違反を同時発生させ、$k$-fault 耐性を破る。したがって実装上の違反計数は「レコード件数」ではなく**独立なルートソース（`SourceAncestry.sourceGroupId` や物理エンティティ）単位**で重み付けする必要がある。

---

## テーマ F：証明付き除外と双対来歴半環（NEX-6 の解消）

**対応 Lean モジュール**: [`FootprintWeftMath/Advanced/ThemeF_ProofCarryingExclusion.lean`](../FootprintWeftMath/Advanced/ThemeF_ProofCarryingExclusion.lean)

### 1. NEX-6 の一般代数証明【Footprint 拡張】
Neon が指摘した NEX-6（正の来歴半環では除外された候補の来歴が $0$ で消える問題）を、特定の半環に限定せず**任意の半環 `Semiring K`** 上で形式証明した（`nex6_semiring_zero_absorption_erases_exclusion_provenance`）：
$$\forall p_1, p_2 \in K,\quad p_1 \cdot 0 = p_2 \cdot 0 \land 0 \cdot p_1 = 0 \cdot p_2$$
したがって、Green et al. (2007) の単一チャネル正半環で「不成立＝$0$」と表現する限り、どの証拠によって候補が除外されたかという**除外来歴は構造的に消去される**。

### 2. 双対来歴 `DualProvenance (pos, neg)` と証明付き除外（Proof-Carrying Exclusion）
1. **双対来歴**（`DualProvenance.conj`, `witness_dual_provenance_preserves_distinct_exclusions`）：正の支持来歴 `pos` は乗算し、負の反証来歴 `neg` は加算蓄積することで、`pos = 0` となっても異なる除外理由を区別保存できる。
2. **独立検証器 `verifyExclusion` とフェイルセーフ保持定理**（`verifyExclusion_sound`, `proofCarrying_failsafe_retention`, `witness_forged_cert_rejected_and_truth_retained`）【新命題】:
   - 任意の（バグ入り・ヒューリスティック・未信頼 AI を含む）ソルバが確認単位 $u$ の除外を主張するとき、$u$ をカバーする全履歴 $h \in \Omega_{\text{fin}}$ に対し「実際に $E$ に属し $h$ を反証する証拠 $e$」を明示した証明書 `ExclusionCert` の提出を要求する。
   - 小さく独立した決定可能検証器 `verifyExclusion` が `true` を返した単位だけを除外し、それ以外はすべて保持する `verifiedOuterUnits` を定義すると、**ソルバがどれほど壊れていても常に $C^*_{\text{fin}}(E) \subseteq C_{\text{verified}}$ が成り立つ**。
   - 偽造証明書を提出したバグソルバの例でも検証器が `false` を返し、真値 $u^*$ が安全に保持されることを Lean で検証した。

---

## テーマ G：計算可能性・計算量・扱いやすい部分クラス（理論解析）

本テーマは計算複雑性理論に基づく形式定式化と帰着証明（紙面証明）であり、Lean による多項式時間チューリング機械の形式化は将来課題とする。

### 1. Footprint 固有の3決定問題と計算量
有限状態空間 $S$、離散時刻 $0, \dots, T$、時刻ごとの遷移関係 $R_t \subseteq S \times S$、証拠集合 $E$、確認単位射影 $q_T : S \to \mathcal{P}(U)$ を入力とする。

| 問題 | 定義 | 計算量クラス | 根拠（帰着 / アルゴリズム） |
|---|---|---|---|
| **`UnitPossibility`** | 与えられた確認単位 $u \in U$ について $u \in C^*_T(E)$ か判定する | **一般2項横糸（任意時刻間・多主体）で NP 完全**；**1次マルコフ単項横糸で P（$O(T \cdot |S|^2)$）** | 一般2項横糸はグラフ $k$-彩色 / 2-CSP（任意の制約グラフ）を直接表現できるため NP-hard（NP 所属は履歴 $h$ を証人とするため自明）。一方、証拠が単一時刻 $t$ の状態制約 $S_t \subseteq S$ のみのときは動的計画法（到達可能状態集合 $A_t$ の前向き伝播）で $O(T \cdot |S|^2)$ 時間。 |
| **`kFaultTolerantUnitPossibility`** | $u \in C_k(G)$ か判定する | **一般横糸で NP 完全**；**1次マルコフ単項横糸で $O(T \cdot k \cdot |S|^2)$（P）** | テーマ E の違反計数同値定理により、単項横糸では DP 状態を `(state s, violations v ∈ {0..k})` に拡張するだけで厳密多項式時間計算が可能（$\binom{|G|}{k}$ を完全回避！）。一般横糸では $k=0$ の特殊ケースが `UnitPossibility` なので NP 完全。 |
| **`MinDistinguishingEvidence`** | 予算 $b$ 以内の横糸部分集合 $A \subseteq E_{\text{cand}}$ で $|C^*(A)| \le 1$（または目標単位 $u'$ を除外）できるか判定する | **単射 $f$ でも NP 完全**（Set Cover / Hitting Set と同値）；**多対一 $q$ ではさらに貪欲近似不能** | 単射 $f$ のとき $\operatorname{Elim}(A) = \bigcup_{e \in A} \operatorname{Elim}(\{e\})$ なので、$U \setminus \{u^*\}$ を最小個数の証拠で被覆する問題は古典的 **Set Cover** と厳密同値（NP 完全、多項式時間では $(1-o(1))\ln |U|$ 近似が限界、Feige 1998）。多対一 $q$ では Exp 4b の通り 1 段貪欲の近似比が `0.0` に落ちる。 |

### 2. 扱いやすい部分クラス（Tractable Fragments）と知識コンパイル
1. **1次マルコフ単項横糸 + $k$-fault DP**：単一主体の時刻別制約＋最大 $k$ 誤報は $O(T \cdot k \cdot |S|^2)$ で**厳密かつ高速**に解ける。
2. **有界木幅（Bounded Treewidth）横糸グラフ**：主体間・時刻間の横糸制約グラフの木幅が $w$ 以下であれば、木分解上の動的計画法により $O(|V| \cdot |S|^{w+1})$ 時間で厳密な `UnitPossibility`・層大域切断の存在判定・除外証明書の生成が可能。
3. **知識コンパイル（d-DNNF / BDD, Darwiche & Marquis 2002）**：モデル $\Omega_M$ と静的地形・公開規則をオフラインで d-DNNF にコンパイルしておけば、オンラインでの単項証拠条件付け（Conditioning）と単位到達可能性判定（Clausal Entailment）がコンパイル済み回路サイズに対し**線形時間**で実行可能になる。ただし、動的に多数の長距離サイクル横糸が追加されると回路サイズが指数増大するリスクがあり、実都市マップでの実測検証が不可欠である。
