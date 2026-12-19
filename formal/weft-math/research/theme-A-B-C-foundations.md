# テーマ A・B・C 数理研究ノート：推論安全性・モデル不確実性・層/Blank統一理論

本ノートは [Issue #190](https://github.com/uobnnisiuk/footprint-sim/issues/190) の問い A・B・C に対する形式化・定理証明・反例構成の詳細記録である。対応する Lean 4 ソースコードはすべて `lake build` および `#print axioms` で機械検証済み（`sorryAx` ゼロ）。

---

## テーマ A：推論アルゴリズムの安全性（抽象解釈・ガロア接続・CEGAR）

**対応 Lean モジュール**: [`FootprintWeftMath/Advanced/ThemeA_AbstractInterpretation.lean`](../FootprintWeftMath/Advanced/ThemeA_AbstractInterpretation.lean)

### 1. 問題設定と既存理論との接続
既存数理ノート（PR #144 / PR #192）では、理想候補集合 $C^*_t(E) = \bigcup_{h \in H_M(E)} q_t(h)$ と実装近似集合 $C_{\text{alg}}$ を区別し、$C^*_t(E) \subseteq C_{\text{alg}}$ を十分条件として与えた。しかし「具体的にどのようなアルゴリズム構成規則を守れば $C^*_t(E) \subseteq C_{\text{alg}}$ が壊れないか」は未定式化だった。

そこで、Cousot & Cousot (1977) の抽象解釈および Ore (1944) のガロア接続 $(\alpha, \gamma) : \mathcal{P}(\Omega) \rightleftarrows A$（`GaloisConnection α γ`）を導入し、実装が保持する抽象状態 $a \in A$ から導出される候補集合を
$$C_{\text{alg}}(a) := \operatorname{proj}(q, \gamma(a))$$
と定義した。

### 2. 機械検証済み定理と構成原理
1. **最良抽象変換子の健全性**（`best_abstract_transformer_sound`）【既知定理の適用】:
   任意の具体履歴変換子 $f : \mathcal{P}(\Omega) \to \mathcal{P}(\Omega)$ に対し、$f^\sharp := \alpha \circ f \circ \gamma$ は常に健全（$f(\gamma(a)) \subseteq \gamma(f^\sharp(a))$）。
2. **合成・$n$段反復の健全性保存**（`sound_transformer_comp`, `sound_transformer_iterate`）【既知定理の適用】:
   単調な具体変換子 $f, g$ と健全な抽象変換子 $f^\sharp, g^\sharp$ の合成および任意回数の反復 $f^{[n]}$ に対し、健全性が保存される。
3. **後不動点不変性（Widening 安全性）**（`postfixpoint_sound_invariance`）【既知定理の適用】:
   $H_0 \subseteq \gamma(a)$ かつ $f^\sharp(a) \le a$（拡大演算等で到達した後不動点）ならば、すべての時刻 $n \in \mathbb{N}$ で $f^{[n]}(H_0) \subseteq \gamma(a)$ が保たれる。
4. **安全な枝刈りの十分条件**（`safe_pruning_sufficient`）【Footprint 拡張】:
   抽象領域 $b \in A$ を枝刈りして $\gamma(a) \setminus \gamma(b)$ に縮小しても真値包含が保たれる十分条件は $\operatorname{Disjoint}(H, \gamma(b))$。
5. **抽象交差の健全性と厳密粗化**（`abstract_meet_sound`, `counterexample_abstract_meet_strict_coarsening`）【既知定理の適用＋新反例】:
   任意の半束 $A$ で $\alpha(S_1 \cap S_2) \le \alpha(S_1) \sqcap \alpha(S_2)$ が成り立つが、非関係的抽象（例：区間・バウンディングボックスや空/非空の2値抽象）では $\gamma(\alpha(S_1 \cap S_2)) \subsetneq \gamma(\alpha(S_1) \sqcap \alpha(S_2))$ という**厳密な精度劣化**が起きる。これは命題IIIの「投影後交差の粗化」の抽象解釈版であり、横糸制約は抽象化より先に履歴空間で交差すべき理由を説明する。
6. **CEGAR 情報限界障壁**（`cegar_refinement_monotone`, `cegar_information_limit_barrier`）【新命題】:
   健全な抽象精緻化列 $a_0 \ge a_1 \ge \dots$（常に $H \subseteq \gamma(a_k)$）は $C_{\text{alg}}(a_k)$ を単調縮小させるが、**いかなる $u \in C^*(H)$ も絶対に除外できない**。
   - 帰結：計算資源を投じた CEGAR 精緻化で消せるのは **近似ギャップ** $C_{\text{alg}} \setminus C^*$ のみであり、**情報ギャップ** $C^* \setminus \{u^*\}$ は新たな横糸証拠の取得なしには原理的に縮小不能である。

---

## テーマ B：モデル不確実性下の安全性（部分識別理論・開世界境界）

**対応 Lean モジュール**: [`FootprintWeftMath/Advanced/ThemeB_ModelUncertainty.lean`](../FootprintWeftMath/Advanced/ThemeB_ModelUncertainty.lean)

### 1. 問題設定
PR #144 の命題 II-1 は固定モデル $M$（すなわち $h^* \in \Omega_M$）を前提とする。しかし現実の災害捜索では、徒歩以外の移動手段（車両・自転車・救助搬送）、未公開の抜け道、倒壊による通行止めなど、単一の移動モデル $M$ に収まらない状況が起こりうる。

Manski (2004) の部分識別理論に基づき、許容される世界モデルの族 $\mathcal{M}$ 上のロバスト外側集合を
$$C_{\text{robust}}(\mathcal{M}, E, t) := \bigcup_{M \in \mathcal{M}} C^*_M(E, t)$$
と定義した。

### 2. 機械検証済み定理と反例
1. **多モデル真値包含**（`robustOuterUnits_truth_inclusion`）【Footprint 拡張】:
   真モデル $M^* \in \mathcal{M}$ が1つでも含まれ、$h^* \in \Omega_{M^*}$・証拠正当性・2段階完全性が成り立てば、$\mathcal{M}$ 内の他のモデルがどれだけ誤っていても（あるいは空でも）$u^* \in C_{\text{robust}}(\mathcal{M}, E, t)$ が成り立つ。
2. **モデル族に対する単調性・証拠に対する反単調性**（`robustOuterUnits_mono_models`, `robustOuterUnits_anti_evidence`）【Footprint 拡張】:
   $\mathcal{M}_1 \subseteq \mathcal{M}_2$ で候補は単調増加し、固定 $\mathcal{M}$ への正当な横糸追加で単調減少する。
3. **安全なモデル反証の厳密不変性**（`robustOuterUnits_eq_consistent_union`）【新命題】:
   証拠 $E$ と矛盾するモデル（$H_M(E) = \emptyset$）を $\mathcal{M}$ から棄却し、`consistentModels ℳ E` に絞っても、
   $$C_{\text{robust}}(\{M \in \mathcal{M} \mid H_M(E) \ne \emptyset\}, E, t) = C_{\text{robust}}(\mathcal{M}, E, t)$$
   が**厳密に等号で成立**する。すなわち、証拠が正当である限り「矛盾した世界仮説の棄却」は一切の危険を伴わない。
4. **3つの本質的反例（否定結果）**:
   - **単一モデル選択の危険**（`counterexample_single_model_selection_excludes_truth`）：$M_1 \in \mathcal{M}$ が証拠 $E$ と完全に整合（$H_{M_1}(E) \ne \emptyset$）であっても、$M_1$ だけを選ぶと $M_2$ 側の真値 $u^*$ を誤除外する（AIC/BIC や最尤モデル選択を安全外側集合に使うべきでない数学的根拠）。
   - **誤証拠による真モデル反証**（`counterexample_false_evidence_falsifies_true_model`）：誤証拠が1件混入すると、`consistentModels` が真モデル $M^*$ 自体を棄却してしまい安全性を失う（→ テーマ E の $k$-fault 耐性との結合が必要）。
   - **開世界境界**（`counterexample_open_world_outside_family`）：$M^* \notin \mathcal{M}$ のとき、誤証拠がゼロでも $u^* \notin C_{\text{robust}}(\mathcal{M}, \emptyset, t)$ となる。多モデルロバスト性は「真の世界が $\mathcal{M}$ に含まれる」という被覆仮定を超えることはできない。

---

## テーマ C：経糸・横糸・Blank の統一理論（胞体層・Belnap双束・24縁）

**対応 Lean モジュール**: [`FootprintWeftMath/Advanced/ThemeC_SheafEpistemicBlank.lean`](../FootprintWeftMath/Advanced/ThemeC_SheafEpistemicBlank.lean)

### 1. 胞体層（Cellular Sheaf）による経糸と横糸の統一
Robinson (2016/2017) のグラフ上の胞体層を用い、Footprint の構造を以下のように統一定義した（`CellularWeftSheaf V E`）：
- **頂点 $v \in V$ と茎 $\mathcal{F}(v)$（経糸 / Warp）**：ある時刻における Person または Device の局所状態空間と局所許容集合 `localValid v`。
- **辺 $e \in E$ と制限写像 $\operatorname{res}_{\text{src}}, \operatorname{res}_{\text{dst}}$（横糸 / Weft）**：2つの頂点状態間の関係制約（時間推移、同時観測、BLE近接、同行関係など）。
- **大域切断 $s \in \Gamma(G, \mathcal{F})$**：全頂点で局所許容かつ全辺の横糸制限を満たす大域整合履歴。

### 2. 局所整合・大域矛盾（3-サイクルホロノミー障害）
`witness_local_consistent_global_obstruction` により、3頂点サイクル $C_3$ 上で：
- すべての頂点に非空な局所状態があり、
- すべての辺に局所切断（ペア単位の整合解）が存在するにもかかわらず、
- 大域切断が完全に空（$\Gamma(G, \mathcal{F}) = \emptyset$）となる明示的反例を Lean で構成・証明した。

さらに Python 実験（`experiments/results.json` Exp 2）で、2値不等式制約を持つランダムグラフ $G(12, p)$（各辺は100%局所整合）では、辺密度 $p = 0.10 \to 0.20 \to 0.30 \to 0.40$ に応じて大域矛盾率が `23.3% → 81.0% → 99.0% → 100.0%` と急増することを確認した。これは**局所ペア検査（2-整合性）だけでは横糸ネットワークの矛盾を見抜けない**ことを示す。

### 3. Belnap 4値双束による「未知」と「矛盾」の厳密分離
Belnap (1977) の 4値論理 `FOUR = {neither, true_, false_, both}` を形式化し、知識順序の結び `kJoin`（交換律・結合律・冪等律・単位元 `neither`・吸収元 `both`）を証明した。
- `unknown_ne_contradiction`: 未知（`neither`）と矛盾（`both`）は厳密に別値。
- `belnap_paraconsistent_non_explosion`: 古典論理の爆発律（矛盾から任意命題が導出される）を回避し、地点 $u_0$ で矛盾（`both`）が起きても無関係な地点 $u_1$ は未知（`neither`）のまま安全に隔離される。

### 4. Blank の 5 軸数学的分類と「24縁」への展望
インフォーマルな「Blank（空白・不明）」を、数学的に互いに異なる5概念（`BlankTaxonomy`）へ厳密分離した：
1. **未観測（`unobserved`）**：物理・公開観測自体が存在しない。
2. **未受領（`unreceived`）**：`obsTime ≤ τ` だが `receiptTime > τ` または非公開のため救助者集合 $E_\tau$ に未到達（`witness_unreceived_differs_from_unobserved` で証明）。
3. **原理的非識別性（`nonIdentifiable`）**：全証拠を受領済みでも $|H_M(E)| \ge 2$ かつ $|C^*(E)| \ge 2$（命題 I-1）。
4. **大域層障害（`globalObstruction`）**：全辺で局所整合なのに $\Gamma = \emptyset$（コホモロジー障害）。
5. **モデル欠落（`modelGap`）**：真の世界 $M^* \notin \mathcal{M}$ によりモデル内では説明不能（テーマ B）。

**24縁（仏教の縁起関係・多体関係構造）との接続【未証明の予想 / 理論的展望】**：
2頂点間の辺（2項関係）だけでなく、$k$ 個の主体・場所・時刻を結ぶ高次関係（ハイパーエッジ / 単体複体）へ胞体層を拡張すると、24縁のような多様な関係類型（因縁・所縁・増上縁・無間縁・俱生縁・相互縁など）は、**方向性・時間順序・非対称制限写像・多重度を持つハイパーグラフ上の層（Hypergraph Sheaf）の制限射の類型**として統一記述できる可能性がある。これは現時点では理論的枠組みの提案であり、個別の24縁対応の形式化は今後の独立課題とする。
