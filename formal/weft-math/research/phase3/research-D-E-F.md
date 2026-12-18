# Phase 3 詳細研究ノート：研究 D・E・F（残存原因分解・追加観測価値・複合証明付き安全推論）

本ノートは、Phase 3 の後半3テーマ（推論不足と情報不足の分離、追加観測の価値と観測設計、Phase 2 証明付き安全推論との接続）の数理定式化と Lean 4 機械検証結果を詳述する。

---

## 研究 D：推論不足 vs 情報不足の分離と理論下界

- **Lean 4 モジュール**: `FootprintWeftMath/Phase3/Phase3_D_GapDecompositionAndDiagnostics.lean`

### D.1 4つの候補集合の包含菱形と「非線形鎖」の発見
固定モデル $M$・モデル不確かさ族 $\mathcal{M} \ni M$・共通原因予算 $k$・健全アルゴリズム $C_{\mathrm{alg}}$ に対し、4つの候補集合を比較する：
- $C_{\mathrm{ideal}}(M, E)$：固定モデル・無誤証拠下の理論下界（$C^*$）。
- $C_{\mathrm{robust}}(\mathcal{M}, E) = \bigcup_{M' \in \mathcal{M}} C_{\mathrm{ideal}}(M', E)$：モデル不確かさに対するロバスト外側集合。
- $C_k^{\mathrm{cause}}(M, E)$：最大 $k$ 個の共通原因誤証拠を許容する耐故障外側集合。
- $C_{\mathrm{alg}}(M, E)$：実際の健全アルゴリズムが出力する候補集合。

**機械検証済み定理と反例**（独立検証 2026-12-18 で言明範囲に合わせて訂正）:
1. **`gap_inclusion_diamond`**: この定理が実際に示すのは2辺だけである：$C_{\mathrm{ideal}} \subseteq C_{\mathrm{alg}}$（これは健全性仮定 `hsound` そのもの）と、$C_{\mathrm{ideal}} \subseteq C_k^{\mathrm{cause}}$（Phase 2 の $k$ 単調性）。**$C_{\mathrm{ideal}} \subseteq C_{\mathrm{robust}}$ はこの定理の言明に含まれていなかった。**
2. **`causeFaultOuterUnits_zero_subset_robust`（独立検証で追加）**: 欠けていた $C_{\mathrm{ideal}} \subseteq C_{\mathrm{robust}}$ の辺は、$k=0$ の特徴付け `causeFaultOuterUnits_zero_eq` を介して証明した。ただしこの証明は、原因故障側の証拠データ $(S, G)$ と、モデル族 $\mathcal{M}$ の基準モデル $M \in \mathcal{M}$ の証拠リスト $E$・単位射影が対応する（満足集合が点ごとに同値）という**明示的な対応仮定**を必要条件とする。両運算子はパラメータ化が異なるため、対応なしに包含は成立しない。
3. **`no_sound_algo_reduces_information_limit`（不可能性定理）**: 任意の健全アルゴリズム（$C_{\mathrm{ideal}} \subseteq C_{\mathrm{alg}}$）に対し、$|C_{\mathrm{alg}}| < |C_{\mathrm{ideal}}|$ は**不可能**であり、$C_{\mathrm{ideal}}$ 内部の候補はアルゴリズム変更だけでは絶対に削減できない（健全性の定義から直ちに従う言明であり、その範囲で読むべきものである）。
4. **`witness_robust_and_ft_incomparable`（抽象証人）**: $C_{\mathrm{robust}}$ と $C_k^{\mathrm{cause}}$ の比較不能性について、裸の集合 $\{0\}, \{0,1\}, \{0,2\}$ に対する存在文を示したもの。実際の運算子を構成してはいない。
5. **`witness_robust_and_ft_incomparable_concrete`（独立検証で追加した具体反例）**: 実際の運算子 `robustOuterUnits` / `causeFaultOuterUnits` を具体インスタンス（$M_1$ のモデル空間 $\{0,2\}$、$M_2$ は $\{0,1\}$、証拠は $\{0,1\}$ で満たされる1件、原因はその証拠を汚染する1件）に適用し、$C_{\mathrm{ideal}} = \{0\}$、$C_{\mathrm{robust}} = \{0, 1\}$、$C_1^{\mathrm{cause}} = \{0, 2\}$ を厳密に計算して比較不能性を演算子レベルで証明した。モデル緩和で復活する単位 $u_1 = 1$ と、1件の誤証拠許容で復活する単位 $u_2 = 2$ が同時に存在する。

### D.2 確認単位ごとの残存原因診断（Per-Unit Retention Diagnostics）
PoC の `compute_gap_diagnostics` では、残存した各単位 $u \in C_{\mathrm{alg}}$ を次の4カテゴリのいずれか1つに自動分類する：
1. `information_deficit_ideal_floor`（$u \in C_{\mathrm{ideal}}$）：**情報不足**（追加観測が必要）。
2. `fault_tolerance_margin`（$u \in C_k^{\mathrm{cause}} \setminus C_{\mathrm{ideal}}$）：**誤証拠耐性マージン**（独立原因の裏付け追加で解消）。
3. `model_uncertainty_margin`（$u \in C_{\mathrm{robust}} \setminus C_{\mathrm{ideal}}$）：**モデル不確かさマージン**（移動・分離モデルの精緻化で解消）。
4. `inference_deficit_approximation_loss`（上記以外）：**推論不足（近似損失）**（Phase 3 の大域・高次・多経糸推論で解消可能）。

**非排他性と単一ラベル規約（独立検証 2026-12-18 で明記）**: 上記の分類は優先順位つきの if-else による**単一ラベルの割り当て**であり、原因の数学的な分解ではない。単位は $C_k^{\mathrm{cause}} \setminus C_{\mathrm{ideal}}$ と $C_{\mathrm{robust}} \setminus C_{\mathrm{ideal}}$ の**両方に同時に属しうる**（モデル不確かさと誤証拠耐性は重なる）。Lean 側には分類関数も排他性・網羅性の定理も存在せず、存在するのはラベル型 `UnitRetentionReason` だけである。追加診断シナリオ（ベンチマーク11本とは別枠）で検証した：
- **S12（原因の重複）**: 単位2が誤証拠耐性マージンとモデル不確かさマージンの両方に属し、単一ラベル診断は `fault_tolerance_margin` のみを報告して第2の原因を隠す。多ラベル診断（`compute_gap_diagnostics_multilabel`）では両方が現れる。
- **S13（マージンの発火）**: 元の11シナリオでは `model_uncertainty_margin` は**一度も発火しなかった**（手与えの追加単位が候補集合に現れないため）。S13 ではベースライン診断でこのカテゴリが実際に発火することを確認した（同時に同単位は近似損失でもあり、多ラベルでは両方が現れる）。
- なお PoC の $C_{\mathrm{robust}}$ は厳密オラクルの $C_{k=0}$ に**手与えの追加単位**（`robust_extra_units`）を和集合した代用であり、モデル族からの実際の計算ではない。この代用の下での診断であることに注意。

---

## 研究 E：追加観測の価値と観測設計（Minimax VOI vs 期待 VOI）

- **Lean 4 モジュール**: `FootprintWeftMath/Phase3/Phase3_D_GapDecompositionAndDiagnostics.lean`（`worstCaseUnitReduction_guaranteed`）
- **PoC 検証**: `poc_phase3/run_phase3_poc.py`（`S06_SparseObservation_VOI`）

### E.1 分布非依存の集合論的最悪ケース保証削減（Minimax VOI）
追加の公開観測 $o$ が取りうる結果の集合を $O$ とし、各結果 $y \in O$ による残存候補集合を $C(E \cup \{y\})$ とするとき、**最悪ケース保証削減数**を次で定義する：
$$V_{\mathrm{minimax}}(o \mid C) = \min_{y \in O} \bigl(|C| - |C \cap C(E \cup \{y\})|\bigr)$$
`worstCaseUnitReduction_guaranteed` は、いかなる観測結果 $y \in O$ が実現しても、新たな残存候補数が $|C| - V_{\mathrm{minimax}}(o \mid C)$ 以下になることを分布仮定なしで保証する。**条件付け（独立検証で明記）**: この保証は「実現した結果が宣言された結果集合 $O$ の要素である」ことに条件付けられる。観測不能・未受領・未知・誤観測・曖昧な結果といった、$O$ の外の結果が起こりうる運用では最悪ケース保証はそのままでは適用できず、結果空間の完全性は利用側が保証する前提である。PoC でも Lean でも、そのような結果はモデル化されていない。

### E.2 Minimax 最適と期待値最適の乖離（PoC `S06` 実証）
PoC の `S06_SparseObservation_VOI`（現在 6 単位残存）では、2つの公開観測候補を比較した：
- **`Obs_Balanced_Station`（中央駅ゲート通過確認：3 vs 3 分割）**: Minimax 保証削減 = **3**、期待削減 = **3.0**。
- **`Obs_Skewed_Shelter`（避難所 A 受付確認：確率 0.7 で 1 単位に特定、確率 0.3 で 5 単位残存）**: Minimax 保証削減 = **1**、期待削減 = **3.8**。

このように、**期待削減最大（平均的に強いが外れるとほとんど絞れない）と Minimax 最大（最悪でも確実に半分削れる）は明確に乖離する**。Footprint では公開情報のみ・受領カットオフ・プライバシー制約を守った上で、災害捜索の運用フェーズに応じて両指標を併記して提示する設計が望ましい。

---

## 研究 F：Phase 2 証明付き安全推論との接続（複合コアパッキング検証器）

- **Lean 4 モジュール**: `FootprintWeftMath/Phase3/Phase3_F_CompoundProofCarrying.lean`

### F.1 Phase 2 単一証拠検証器の不完全性の発見
Phase 2 の `verifyFTCert` は「単一の証拠 $w$ だけで単位 $u$ を反駁できる（`unitRefutedBy w u = true`）」証人を $k+1$ 個集める設計だった。しかし、研究 A（大域サイクル）・研究 B（高次相補性）・研究 C（多経糸遭遇連鎖）で生まれる除外は、**どの単一証拠も単独では $u$ を反駁できず、複数証拠の組（複合コア $K \subseteq E$）で初めて $u$ を反駁する**。
`witness_phase2_incomplete_and_phase3_compound_succeeds` により、Phase 2 の単一証拠検証器は $k=0$ ですら 2 次相補除外を表現できないことが形式証明された。

### F.2 一般化複合コアパッキング証明書（`CompoundFTCert`）と軽量検証器
そこで、単一証拠の代わりに「小さな証拠集合（複合コア $K : \mathrm{Finset}\,\iota$）」を基本単位に昇格させた：
- **複合コア検査契約（`CompoundCheckerContract`）**: `coreRefutesUnit K u = true → ∀ h ∈ Ω_M, u ∈ q h → ∃ e ∈ K, h ∉ sat e`。
- **コア間原因素性（`PairwiseCoreCauseDisjoint CM Cores`）**: どの単一故障原因 $c \in CM.\mathrm{causes}$ も、2つの異なるコア $K_1 \neq K_2 \in \mathrm{Cores}$ に同時に触れない。
- **`compound_pigeonhole_cores_sound`（一般化鳩の巣定理）**: 原因素な複合コアが $k+1$ 個以上あれば、最大 $k$ 個の故障原因 $F$ がどれほど悪意をもって選ばれても、**完全に無傷な複合コア $K \in \mathrm{Cores}$ が必ず 1 つ残る**。
- **`verifyCompoundFTCert_sound` & `compound_ft_failsafe_retention`**: 独立検証器 `verifyCompoundFTCert` は全履歴探索 $\Omega$ も Set Cover も解かずに検証し、任意の未信頼・バグ入りソルバに対して、そのソルバの正しさには依存せずに $C_k^{\mathrm{cause}}(E, \tau, \mathrm{kind}) \subseteq C_{\mathrm{verified\_compound}}$ を保証する。**ただしこの保証は無前提ではない（表現の精密化、Codex レビュー 2026-12-18）**: 証明は `verifyCompoundFTCert_sound` を経由し、固定した `CompoundCheckerContract` の健全性フィールド `coreRefutesUnit_sound` を前提とする条件付き保証である。「無条件」はソルバに対する無条件さ（ソルバ独立性）の意味でのみ正しく、前提なしの意味では誤りであるため、旧版の「無条件に保証する」という表現はここに訂正する。**計算量の限定（Phase 2 保証境界の復元、独立検証 2026-12-18）**: 検証器の構造上の検証コストは $O(|\mathrm{Cores}| \cdot |C| + \sum |K|)$ であるが、これは具体チェッカー `coreRefutesUnit` の計算コストを**含まない**。「全履歴探索が不要」という主張は、**具体的なチェッカーが履歴を列挙しない場合に限る**。実際、PoC の `core_refutes_unit` は単位ごとに全履歴を走査する実装であり、エンドツーエンドの計算量は意味論的な反証検査（チェッカー側）に支配される。証明書の構造上の検証コストと、意味論的な反証検査のコストは分離して理解すべきである。
- **失効条件（独立検証で明記）**: 証明書は文脈（モデルID・受領カットオフ・対象種別・対象時刻・単位）と故障予算に束縛され、検証は検証時点の証拠集合 $E$ と原因モデル $CM$ に対して行われる。証拠の撤回・訂正、故障予算の変更、モデル変更があった場合、過去の検証結果は自動的には失効しないが**再検証が必要**であり、変更後の条件で検証し直さない限り健全性は保証されない。

PoC `S09_CommonCauseFault_k1` において、無防備な $k=0$ 大域 MUC は真値 0 を誤除外（FE=1）したのに対し、Phase 3 複合 FT 検証器は**誤除外 0 で真値 0 を守りつつ、2組の原因素な相補コアにより単位 1 を安全に除外**した。検証時間は全11シナリオ合計で **1.044 ms**（2026-12-18 再計測、K8、プロファイリング成果物 `poc_phase3_profiling.json` の単一実行サンプル。旧版記載の 1.018 ms は計測分離前の単一実行値であり、検証時間を含む性能測定値は非決定的な参考値として結果 JSON から分離済みである）。
