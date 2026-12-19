# Lean 4 形式化対応表・数理監査レポート

- 対象文書: [`docs/weft-mathematical-foundations.md`](../../../docs/weft-mathematical-foundations.md)（Issue #142 / PR #144 / Linear `UOB-96`）
- 形式化ディレクトリ: `formal/weft-math/`
- ツールチェーン: `leanprover/lean4:v4.37.0` + `mathlib4` `v4.37.0`
- 作成: Gemini（数理研究・Lean 4 実装担当）

---

## 1. 原文との対応表（一般定理 vs 有限反例・存在例の区別）

### 1.1 Section 1：定義と仮定（`FootprintWeftMath/Basic.lean`）

| 原文の概念 | Lean 上の定義 | 厳密性の担保 |
|---|---|---|
| 固定モデル `M`, `Ω_M` | `PublicModel.modelSpace : Set Ω` | モデル閉包 `h* ∈ Ω_M` を公理化せず明示的仮定として保持 |
| `Person` と `Device` | `EntityKind.person` / `EntityKind.device`, `personRegion` / `deviceRegion`, `personUnits` / `deviceUnits` | 型・射影を分離し Device の単位を Person へ暗黙変換不可に |
| 観測時刻と受領時刻・cutoff `τ` | `EvidenceProp.obsTime`, `EvidenceProp.receiptTime`, `EvidenceProp.isAdmissible` | `receiptTime ≤ τ ∧ visibility = .public_ ∧ state = .confirmed` を厳格要求（`obsTime ≤ τ` では不十分） |
| 履歴集合・地域集合・確認単位集合 | `Set Ω`, `Set R`, `Set U` と2段階射影 `personRegion` → `regionToUnits` | `|H|`, `|R|`, `|C*|` の独立性を明示 |
| `JointRequirement` / `Alternative` / `EquivalentSupport` / `NonRestricting` | `LogicalRole`, `LogicalGroup.eval` | `SourceAncestry`（`sourceGroupId`, `sourceObservationId`）と完全分離（F14 準拠） |
| 未知（`Unknown`）と矛盾（`H_M = ∅`） | `ConsistencyStatus`（`consistent` / `inconsistentEmpty` / `unresolvedPartial`）, `LogicalGroup.nonRestricting → Set.univ` | `Unknown` は `Set.univ`（制約なし）、矛盾は `∅`（空虚な探索不要ではない） |
| 完全写像と部分写像（F20） | `PartialUnitImage U`（`known : Set U`, `hasUnresolved : Bool`）, `twoStageCoversTruth` | `hasUnresolved = false` の場合のみ完全外側包含を保証 |
| 理想集合 `C*` と実装近似 `C_alg` | `idealOuterUnits q H` vs 独立した `C_alg : Set U` | `C* ⊆ C_alg` を明示仮定とし、同一視しない |

### 1.2 第一優先：命題II-1（`FootprintWeftMath/PropositionII.lean`）

| 原文の主張・反例 | Lean の定理名 | 種別 |
|---|---|---|
| `H_M(E ∧ e) = H_M(E) ∩ S_M(e)` | `propII_1_history_eq` | **一般定理**（任意の型 `Ω`） |
| `H_M(E ∧ e) ⊆ H_M(E)` | `propII_1_history_inclusion` | **一般定理**（任意の型 `Ω`） |
| `C*_t(E ∧ e) ⊆ C*_t(E)` | `propII_1_unit_projection_inclusion` | **一般定理**（任意の `Ω, U, q`） |
| `h* ∈ H_M(E) ∧ h* ∈ S_M(e)` による非空性 | `propII_1_nonvacuous_history` | **一般定理**（空虚な前提の排除） |
| `h* ∈ H_M(E) ∧ h* ∈ S_M(e) ∧ u* ∈ q_t(h*) → u* ∈ C*_t(E ∧ e)` | `propII_1_conditional_truth_inclusion` | **一般定理**（任意の `Ω, U, q`） |
| 2段階完全性（地域＋単位写像）による真値包含 | `propII_1_two_stage_truth_inclusion` | **一般定理**（任意の `Ω, R, U, M`） |
| 保守的外側近似 `C*_t(E ∧ e) ⊆ C_alg → u* ∈ C_alg` | `propII_1_conservative_approx_truth_inclusion` | **一般定理**（任意の `Ω, U, q, C_alg`） |
| `H_M = ∅ → C*_t = ∅`（矛盾による空虚包含の警告） | `propII_1_empty_history_gives_empty_outer` | **一般定理** |
| 反例1：誤った証拠による真値除外 | `counterexample_false_evidence_excludes_truth` | **有限反例**（`TwoHist`, `TwoUnit`） |
| 反例2：モデル拡張 `M₁ → M₂` による単調性破綻 | `counterexample_model_expansion_breaks_monotonicity` | **有限反例** |
| 反例3a：保守的 `C_alg` は `C*` 縮約時にも縮約しないことがある | `counterexample_conservative_approx_not_shrinking` | **有限反例** |
| 反例3b：誤った hard 除外は `C* ⊆ C_alg` を破り真値を除外 | `counterexample_unsafe_approx_excludes_truth` | **有限反例** |
| 反例4：部分写像で `known = ∅` でも `hasUnresolved = true` なら探索対象 0 でない | `counterexample_partial_mapping_empty_known_not_zero_search` | **有限反例**（F20 境界） |
| 追加反例：`|H|` と `|R|` が減っても `|C*|` が変わらない | `counterexample_history_and_region_shrink_unit_unchanged` | **有限反例**（多対一写像） |

### 1.3 第二優先：命題I-1（`FootprintWeftMath/PropositionI.lean`）

| 原文の主張・対照 | Lean の定理名 | 種別 |
|---|---|---|
| 同一受領入力・異なる真の単位 → 決定的単一候補は不可能 | `propI_1_deterministic_single_unit_impossible` | **一般定理**（任意の `Ω, Input, U`） |
| 安全な決定的外側集合は `{u_A, u_B}` を包含必須 | `propI_1_safe_outer_must_contain_both` | **一般定理** |
| 有限外側集合の要素数下界 `2 ≤ |F(input)|` | `propI_1_safe_outer_finset_card_ge_two` | **一般定理**（任意の `Finset U`） |
| 理想外側集合 `C*_t(E_τ)` の両単位包含 | `propI_1_ideal_outer_contains_both` | **一般定理** |
| 観測済・未来受領（`τ < receiptTime`）は `E_τ` 採用不可 | `propI_1_future_receipt_inadmissible` | **一般定理** |
| 非公開記録（`private_`）は `E_τ` 採用不可 | `propI_1_private_inadmissible` | **一般定理** |
| 手計算例：Person/Device 分離後の `D@A` のみでは識別不可 | `witness_person_device_separation` | **有限存在例**（`SepWorld`, `SepUnit`） |
| 正対照：cutoff 以内受領の公開 Person 観測で前提消失・一意化 | `contrast_public_received_person_obs_breaks_premise` | **有限対照例** |
| 負対照：未来受領・private の Person 観測は不採用 | `contrast_future_or_private_inadmissible` | **有限対照例** |
| 限界の区別：異なる2履歴でも現在 unit が同じなら識別可能 | `contrast_distinct_histories_same_unit_identifiable` | **有限反例** |
| 集合値 `q_t` の注意点：単一履歴でも `|q_t(h)| ≥ 2` なら単位は非一意 | `contrast_set_valued_single_history_ambiguity` | **有限反例** |

### 1.4 第三優先：命題III（`FootprintWeftMath/PropositionIII.lean`）

| 原文の主張・反例 | Lean の定理名 | 種別 |
|---|---|---|
| 投影順序の一般包含 `q_t(A ∩ B) ⊆ q_t(A) ∩ q_t(B)` | `propIII_projection_inter_subset` | **一般定理**（任意の `Ω, U, q, A, B`） |
| 同一命題の重複に対する冪等性（履歴集合） | `propIII_idempotent_history` | **一般定理** |
| 同一命題の重複に対する冪等性（確認単位集合） | `propIII_idempotent_units` | **一般定理** |
| `JointRequirement`（`∩`）⊆ `Alternative`（`∪`） | `propIII_joint_subset_alternative` | **一般定理** |
| `Alternative` に未知枝がある場合は `Set.univ`（F14 安全側） | `propIII_unknown_branch_alternative_nonrestricting` | **一般定理** |
| 4履歴/2unit 表：単独価値0・組合せで縮約1（`h₁` 保持） | `witness_complementarity_4hist_2unit` | **有限存在例**（`decide` 検証） |
| 投影順序の厳密包含 `q_t(S₁ ∩ S₂) ⊂neq q_t(S₁) ∩ q_t(S₂)` | `witness_projection_order_strict_subset` | **有限反例** |
| 情報価値 `V` の非劣モジュラ性（`0 < 1`） | `counterexample_value_not_submodular` | **有限反例** |
| **追加発見**：`V` は一般に優モジュラでもない（`0 < 1`） | `counterexample_value_not_supermodular` | **有限反例** |
| `Alternative` 役割では `{U1, U2}` のまま（AND化は虚偽縮約） | `counterexample_alternative_role_no_reduction` | **有限反例** |
| **追加発見**：`Alternative` の未知枝切捨てによる真値除外 | `counterexample_alternative_unknown_branch_unsafe_drop` | **有限反例** |
| 同出所（`sourceGroupId = 7`）別命題の正当な `JointRequirement` | `witness_same_source_distinct_joint_valid` | **有限存在例**（F14 整合） |

---

## 2. 形式化によって発見された数理的問題・不足仮定・修正提示

形式化を通じて、`docs/weft-mathematical-foundations.md` 自体は全体として誠実かつ堅実な構成である一方、厳密な機械検証の観点からは以下の **6点の不足仮定・曖昧さ** が特定された。これらは黙って仮定を追加せず、形式化側で明示的に分離・反例化した。

1. **命題I-1：受領チャネル写像 `obsInput : Ω → Input` と実現単位 `realizedUnit : Ω → U` の未定義**
   - **問題**：原文 Section 1 は `q_t(h) ⊆ U` を集合値写像として定義する一方、命題I-1では「受領可能なすべての入力が一致する2履歴 `h_A, h_B ∈ H_M(E_τ)`」「実際の対象Personの確認単位がそれぞれ異なる単位 `U_A ≠ U_B`」と記述している。`h ∈ H_M(E_τ)` のみでは「両世界が同じ入力 `E_τ` を生成する」こと（チャネル一致 `obsInput(h_A) = obsInput(h_B)`）が形式的に表現されず、また集合値 `q_t(h)` と単一の実現真値 `u*_t(h)` の関係が暗黙化されている（実際 `q_t(h) = {u_A, u_B}` なら単一履歴でも非一意：`contrast_set_valued_single_history_ambiguity`）。
   - **修正提示**：世界から受領情報への写像 `obsInput : Ω → Input` と、世界ごとの実現単位 `realizedUnit : Ω → U`（および整合条件 `realizedUnit h ∈ q_t h`）を明示定義する。

2. **命題II-1：`H_M(E ∧ e) = H_M(E) ∩ S_M(e)` は定理ではなく構成規則（合成意味論の前提）**
   - **問題**：原文では `H_M(E ∧ e) = H_M(E) ∩ S_M(e) ⊆ H_M(E)` を命題の結論側に置いているが、前段の `=` は「`E` にトップレベルの `JointRequirement` を追加すると集合交差になる」というモデル合成意味論の定義そのものであり、`E` 内の既存 `Alternative` グループへ枝を追加する場合や、証拠追加がモデル `Ω_M` の拡張を伴う場合には成立しない。
   - **修正提示**：`JointRequirement` の連言的合成規則（`consistentHistoriesJoint_cons`）を前提・定義として明示し、その下での包含・投影単調性を定理として切り分ける。

3. **命題II-1：空集合 `H_M(E ∧ e) = ∅` における単調性の空虚成立**
   - **問題**：`C*_t(E ∧ e) ⊆ C*_t(E)` は `H_M(E ∧ e) = ∅`（矛盾・誤証拠）でも `∅ ⊆ C*_t(E)` として自明に成立する。単調性のみを安全性の根拠と誤読すると危険である。
   - **修正提示**：`h* ∈ H_M(E)` かつ `h* ∈ S_M(e)` から非空性 `(H_M(E ∧ e)).Nonempty` を明示的に導出する補題（`propII_1_nonvacuous_history`）と、矛盾時の空虚性警告（`propII_1_empty_history_gives_empty_outer`）を併置する。

4. **命題II-1：2段階完全性（`R_t(h)` の遷移完全性と `regionToUnits` の単位写像完全性）の混同リスク**
   - **問題**：Section 1 で `R_t(h)` と `q_t(h)` を分けているが、命題II-1では `u*_t ∈ q_t(h*)` に一括化されている。実際には (i) `r* ∈ R_t(h*)`（遷移モデルの完全性）と (ii) `(regionToUnits r* t).isComplete ∧ u* ∈ known`（F20 単位写像の完全性）の双方が独立に必要である。
   - **修正提示**：2段階完全性述語 `twoStageCoversTruth` を明示し、欠落時の反例（`counterexample_partial_mapping_empty_known_not_zero_search`）で境界を固定する。

5. **命題III：情報価値 `V(A) = |C*(∅)| - |C*(A)|` の有限性条件と「非劣モジュラかつ非優モジュラ」性**
   - **問題**：`V(A)` の定義は `U` の有限性（`Finset.card`）を前提とし、また「劣モジュラでない」と示すだけでは「では常に相乗的（優モジュラ）か？」という逆方向の誤解を招き得る。
   - **修正提示**：有限性（`Finset`）を明示し、非劣モジュラ反例（`counterexample_value_not_submodular`）に加えて**非優モジュラ反例**（`counterexample_value_not_supermodular`：重複・冗長な2制約では限界価値が `1 → 0` へ減少）を併記し、`V` が一般には劣モジュラでも優モジュラでもないことを確定する。

6. **命題III：`Alternative` の `S(e₁) ∪ S(e₂)` 表現における「全枝既知」の暗黙前提**
   - **問題**：原文 Section 4 は `Alternative` を `S(e₁) ∪ S(e₂)` と表現しているが、F14（`m1f14-constraint-composition-contract.md` §5）の通り、枝の一つが `Unknown` または cutoff 後受領（`Unavailable`）である場合に既知枝だけで和集合を取ると安全性を破る。
   - **修正提示**：`LogicalGroup.alternative branches hasUnknownBranch` として未知枝の有無を明示し、`hasUnknownBranch = true` なら `Set.univ`、切捨て時は真値除外が起こる反例（`counterexample_alternative_unknown_branch_unsafe_drop`）を明示した。

---

## 3. 証明済み・未証明・実測依存の範囲

| 区分 | 内容 |
|---|---|
| **Lean 4 で機械証明済み（一般定理）** | 固定モデル `M` 下での整合履歴包含、確認単位投影の単調性、条件付き真値包含（1段階・2段階）、保守的外側近似 `C* ⊆ C_alg` の真値包含十分条件、空履歴の空虚性、同一受領入力下での決定的単一候補の不可能性と外側集合の下界（`{u_A, u_B} ⊆ F`, `card ≥ 2`）、cutoff/visibility による未来受領・private の排除、投影順序の一般包含 `q_t(A ∩ B) ⊆ q_t(A) ∩ q_t(B)`、重複命題の冪等性、`Joint ⊆ Alternative`、未知枝を含む `Alternative` の非制約性。 |
| **Lean 4 で機械検証済み（有限反例・存在例）** | 仮定欠落反例（誤証拠、モデル拡張、保守近似の非縮約、危険な hard 除外、部分写像での `known = ∅`、`|H|, |R|` 縮約かつ `|C*|` 不変）、Person/Device 分離例と正負対照、異履歴同一単位例、集合値 `q_t` 単一履歴曖昧性例、4履歴/2unit 相補性例、投影順序の厳密包含、非劣モジュラ反例、非優モジュラ反例、`Alternative` 役割反例、`Alternative` 未知枝切捨て反例、同出所別命題 `JointRequirement` 例。 |
| **未証明（本形式化の対象外・今後の理論課題）** | 現行 Footprint C# 実装（`RescueInference.cs` や `PublicCandidateWarpPropagator` 等）が実際に `C* ⊆ C_alg` を満たすこと（プログラム検証）、未知関係候補の計算可能性・計算量上界、確率的信頼度・相互情報量・ベイズ更新に基づく最適探索方策。 |
| **実測・シミュレーション依存（数学証明では置き換え不可）** | 現実の移動モデル `Ω_M` の閉包性（`h* ∈ Ω_M`）、現場観測の正確さ・誤識別率（`h* ∈ S_M(e)`）、Person/Device 分離率と再結合頻度、受領遅延分布、公開地図・地域→確認単位写像の網羅性、確認単位数と実地捜索時間・費用・救命率の校正。 |

---

## 4. 独立検証による訂正・注記（2026-12-17、もち）

独立検証（隔離環境でのクリーンビルド再実行・公理監査・原文/F14との直接照合）で、定理の真偽に影響しない軽微な不整合を3点訂正した。

1. **2段階完全性の表現（§2-4の訂正）**：`twoStageCoversTruth` は完全性述語を含むが、包含定理 `mem_personUnits_of_twoStageCoversTruth` の証明は完全性を使わない（`r* ∈ R_t(h*)` と `u* ∈ known(r*)` だけで `u* ∈ personUnits` は成立する）。完全性が必要なのは「known が完全な外側集合である」という解釈側であり、包含そのものではない。§2-4の「双方が独立に必要」は包含に関しては強すぎる表現であり、本注記をもって訂正する。
2. **未知枝の扱いとF14の区別（§1.1・§2-6の注記）**：F14契約 §5 では、能動述語と未知/利用不可枝を混ぜたAlternative群は `Invalid` であり、部分和集合はunsafeとされる。Leanの `LogicalGroup.eval` が未知枝ありの場合に `Set.univ` を返すのは、F14の `Invalid` 状態そのものではなく、derivation層が作る「non-restricting結果」側の保守的抽象化である。候補安全の方向では過大近似であり危険ではないが、Invalidという状態情報はこの形式化では表現していない。
3. **同出所例のobservationId（コード訂正済み）**：`witness_same_source_distinct_joint_valid` の e1/e2 は sourceGroupId=7 の共有に加え sourceObservationId も両方100となっていた。「同じ出所の異なる妥当な命題」の例として、e2側を101に訂正した（再ビルド・公理監査で再確認済み）。定理の主張自体は observationId を使わないため影響はない。

あわせて、公理監査の対象を Basic.lean の補助定理6件にも拡張した（計43宣言）。命題I/II/IIIの「37件」という内訳自体は従来どおり正確である。

また、配布された git bundle は基点コミット dda4875 を前提とする差分バンドルであり、bundle単体では clone できない。再現時は基点を持つrepoから fetch すること。
4. **既知の簡略化（未対応として保持）**：命題Iの `sepModel` witness は Region 型と Unit 型に同じ `SepUnit` を使っている（型分離の例としては簡略化）。主張は person/device の射影分離によって成立しており定理の真偽に影響しないため、今回は注記のみとし、型を分けた witness への置換は将来課題とする。
