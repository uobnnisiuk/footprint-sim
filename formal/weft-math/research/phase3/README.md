# Footprint 先端数理研究 Phase 3：推論能力・情報価値・候補縮約の理論的限界

- **ベースコミット**: `c9a737f`（`origin/main`、PR #193 マージ済み：その時点の累計118宣言・`sorryAx` 0・独自公理 0）。なお Phase 3 原版時点の累計は139宣言、独立検証による追加5件を加えた最終累計は144宣言であり、「118宣言」とは基準時点が異なる
- **研究ブランチ**: `research/phase3-inference-power-limits`
- **Phase 3 新規機械検証済み宣言**: **26件**（累計 **144件**、`sorryAx` 0・独自公理 0・`Lean.ofReduceBool` 0）。うち5件（主要な補完証明3件：`causeFaultOuterUnits_zero_eq`、`causeFaultOuterUnits_zero_subset_robust`、`witness_robust_and_ft_incomparable_concrete`、および具体証人の補助補題2件）は独立検証（2026-12-18）で追加した演算子レベルの補完証明である
- **公理監査ログ**: `formal/weft-math/docs/axiom-audit-phase3.txt`
- **実行可能PoC・比較実験**: `formal/weft-math/poc_phase3/run_phase3_poc.py` / `poc_phase3_results.json`（固定シード `20261217`、11シナリオ × 7モード）
- **詳細ノート**:
  - 研究 A・B・C 詳細: [`research-A-B-C.md`](./research-A-B-C.md)
  - 研究 D・E・F 詳細: [`research-D-E-F.md`](./research-D-E-F.md)
  - オーナー向け平易な解説（8つの問いへの回答）: [`owner-guide.md`](./owner-guide.md)

---

## 1. 中心命題と残存原因の診断カテゴリ

Footprint の「誤除外を増やさず、同じ証拠からより多くの候補を削減する」という課題は、残存する候補単位 $u \in C_{\mathrm{alg}}(M, E)$ の原因を以下の3種（＋誤証拠耐性マージン）のカテゴリで診断することで初めて正しく定式化できる。**ただしこれらの原因は排他的ではない**：1つの単位がモデル不確かさマージンと誤証拠耐性マージンの両方に同時に属しうる。Lean 側に存在するのはラベル型 `UnitRetentionReason` のみであり、分類関数や排他性・一意性の定理は存在しない。PoC の `compute_gap_diagnostics` は優先順位つきの if-else で単一ラベルを割り当てる**実装上の規約**であり、数学的な原因分解そのものではない（重複する反例と多ラベル診断は PoC の追加診断シナリオ S12/S13 で検証済み。独立検証 2026-12-18 で明記）。

1. **推論不足（近似損失 / Inference Deficit）**: $u \in C_{\mathrm{alg}} \setminus C_{\mathrm{ideal}}(M, E)$（または $k > 0$ では $C_{\mathrm{alg}} \setminus C_k^{\mathrm{cause}}(M, E)$）。
   - 既存証拠とモデルの制約をアルゴリズムが使い切れていないために残る候補。**アルゴリズム改善によって安全に削減可能**。
2. **表現・モデル粗さ（モデル不確かさマージン / Model Uncertainty Margin）**: $u \in C_{\mathrm{robust}}(\mathcal{M}, E) \setminus C_{\mathrm{ideal}}(M, E)$。
   - 速度上限や Person–Device 結合などのモデル仮定が粗い（あるいは複数モデルの和集合をとる）ために残る候補。モデル精緻化（または実世界制約の正当化）によってのみ縮小可能であり、仮定違反時は誤除外リスクが生じる。
3. **情報不足（原理的識別不能 / Information Deficit）**: $u \in C_{\mathrm{ideal}}(M, E)$。
   - 固定されたモデル $M$ と受領証拠 $E$ の下で、**いかなる健全アルゴリズムも削減できない理論下界**（`no_sound_algo_reduces_information_limit` として Lean 4 で機械検証済み）。追加観測によってのみ縮小可能。
4. **誤証拠耐性マージン（Fault-Tolerance Margin）**: $u \in C_k^{\mathrm{cause}}(M, E) \setminus C_{\mathrm{ideal}}(M, E)$。
   - 最大 $k$ 個の共通原因誤証拠に対する安全保証を守るために意図的に残す候補。なお、$C_{\mathrm{robust}}(\mathcal{M}, E)$ と $C_k^{\mathrm{cause}}(M, E)$ は**一般には包含関係を持たない（比較不能）**。この比較不能性は、裸の集合に対する存在証人 `witness_robust_and_ft_incomparable` に加え、実際の運算子 `robustOuterUnits` / `causeFaultOuterUnits` を具体インスタンスに適用して3集合を厳密に計算した反例 `witness_robust_and_ft_incomparable_concrete`（独立検証 2026-12-18 で追加）によって証明した。

---

## 2. 厳密な認識論的区分（Phase 3 全26件の Lean 4 機械検証済み宣言）

| 区分 | モジュール | Lean 宣言名 | 内容と位置づけ |
|---|---|---|---|
| **既知定理の応用** | `Phase3_C` | `validTrajectory_dist_add` / `validTrajectory_dist_bound` / `bidirectional_prism_sound` | Hägerstrand (1970) の時空間プリズム・三角不等式到達円錐の離散距離空間上の健全性 |
| **Footprint独自拡張** | `Phase3_A` | `globalUnitOuter_subset_localUnitOuter` | セルラーシェーフ大域切断射影 $C_{\mathrm{global}}$ が局所ペア整合 $C_{\mathrm{local}}$ の健全な精緻化であること |
| **新規命題・定理** | `Phase3_A` | `unsatCore_excludes_unit` | 任意の不能コア $M \subseteq E$ が $u \notin C_{\mathrm{global}}$ を保証 |
| **新規反例・証人** | `Phase3_A` | `witness_global_cycle_excludes_locally_valid_unit` | 3者遭遇サイクルで局所整合を通過する偽候補が大域MUC `{0,1,2}` により安全除外される厳密分離証人 |
| **新規反例・証人** | `Phase3_A` | `counterexample_single_global_muc_unsafe_under_1fault` | 1件の誤エッジ存在下で単一の大域MUCが真値 $u^*$ を誤除外する反例 |
| **新規命題・定理** | `Phase3_B` | `strict_order_m_requires_fiber_size_ge_m` | 厳密 $m$ 次相補性の成立には $u$ のファイバー内に $m$ 個の互いに異なる履歴が必要（Phase 1 Theme D の任意次数 $m$ への一般化） |
| **新規命題・定理** | `Phase3_B` | `strict_order_m_fiber_card_ge_m` | 有限ファイバー下界 $m \le |F_u|$（対偶：$|F_u| < m$ なら $m$ 次相補性は不可能） |
| **新規反例・証人** | `Phase3_B` | `witness_order3_strict_complementarity` | 単体もペアも削減0だが3件同時で1単位削減・3次メビウス相互作用 $\mu_3 = +1$（2-step 貪欲法の完全破綻証人） |
| **新規命題・定理** | `Phase3_C` | `transitive_encounter_chain_sound` | 対象人物 $A$ の直接観測ゼロでも $A \leftrightarrow B \leftrightarrow C$ の遭遇連鎖と $C$ の公開目撃から $A$ の距離上界を導く多経糸伝播定理 |
| **新規反例・証人** | `Phase3_C` | `witness_multi_warp_excludes_without_direct_target_obs` | 直接観測ゼロの対象人物 $A$ から到達不能単位を安全除外する具体的証人 |
| **新規反例・証人** | `Phase3_C` | `counterexample_speed_bound_violation_excludes_truth` | 移動速度上限 $v_{\max}$ 違反（車両移動等）により時空間プリズムが真値 $u^*$ を誤除外する境界反例 |
| **Footprint独自拡張** | `Phase3_D` | `gap_inclusion_diamond` | 包含菱形のうち $C_{\mathrm{ideal}} \subseteq C_{\mathrm{alg}}$（健全性仮定そのもの）と $C_{\mathrm{ideal}} \subseteq C_k^{\mathrm{cause}}$（$k$ 単調性）の2辺。$C_{\mathrm{robust}}$ への辺はこの定理には含まれない（下記の対応定理を参照） |
| **新規命題・定理** | `Phase3_D` | `no_sound_algo_reduces_information_limit` | 固定 $(M, E)$ 上のいかなる健全アルゴリズムも $C_{\mathrm{ideal}}$ を縮小できない不可能性定理 |
| **新規反例・証人** | `Phase3_D` | `witness_robust_and_ft_incomparable` | $C_{\mathrm{robust}}$ と $C_k^{\mathrm{cause}}$ が互いに包含関係を持たない（線形鎖ではない）ことの**抽象的な集合レベルの存在証人**（裸の集合に対する言明であり、運算子の具体化ではない） |
| **独立検証で追加** | `Phase3_D` | `causeFaultOuterUnits_zero_eq` / `causeFaultOuterUnits_zero_subset_robust` | $k=0$ の原因故障外側集合の厳密な特徴付けと、それを用いた包含菱形の欠けた辺 $C_{\mathrm{ideal}} \subseteq C_{\mathrm{robust}}$ の証明。ただし後者は、原因故障側の証拠データ $(S, G)$ とモデル族の基準モデル $M \in \mathcal{M}$ の証拠リスト $E$ が対応するという**明示的な対応仮定の下**での証明である |
| **独立検証で追加** | `Phase3_D` | `witness_robust_and_ft_incomparable_concrete` | 実際の運算子 `robustOuterUnits` / `causeFaultOuterUnits` による具体反例：$C_{\mathrm{ideal}} = \{0\}$、$C_{\mathrm{robust}} = \{0, 1\}$、$C_1^{\mathrm{cause}} = \{0, 2\}$ を厳密に計算し、比較不能性を演算子レベルで証明 |
| **Footprint独自拡張** | `Phase3_D` | `worstCaseUnitReduction_guaranteed` | 分布非依存の Minimax（最悪ケース保証）追加観測価値の下界保証定理 |
| **新規命題・定理** | `Phase3_F` | `compound_pigeonhole_cores_sound` | $k+1$ 個の**原因素な複合コア（Compound Cores）**による一般化鳩の巣定理 |
| **新規命題・定理** | `Phase3_F` | `verifyCompoundFTCert_sound` | 複合コアパッキング検証器 `verifyCompoundFTCert` の健全性（任意の $\Omega$、Set Cover 不要） |
| **新規命題・定理** | `Phase3_F` | `compound_ft_failsafe_retention` | 任意の未信頼ソルバに対するフェイルセーフ包含 $C_k^{\mathrm{cause}} \subseteq C_{\mathrm{verified\_compound}}$（ソルバの正しさには依存しないが、`CompoundCheckerContract` の健全性フィールド `coreRefutesUnit_sound` を前提とする条件付き保証であり、無前提ではない。旧版の「無条件」はこの意味に訂正済み） |
| **新規反例・証人** | `Phase3_F` | `witness_phase2_incomplete_and_phase3_compound_succeeds` | Phase 2 の単一証拠検証器が $k=0$ でも相補除外を表現できない不完全性証明と、Phase 3 複合検証器の受理証人 |

- **未証明予想・今後の課題**: 一般の動的ハイパーグラフにおける最大原因素複合コアパッキングの多項式時間近似比（NP困難な Set Packing への還元は既知だが、Footprint の時空間局所グラフでの FPT パラメータ化アルゴリズム設計は未解決）。
- **実世界仮定**: 速度上限 $v_{\max}$、共通原因グラフ $CM$ の網羅性、時刻同期誤差、Person–Device 分離仮定は外部仕様であり、違反時は真値包含が破れる（`counterexample_speed_bound_violation_excludes_truth` で明示済み）。

---

## 3. 11シナリオ × 7モード比較実験結果（再現可能 PoC）

実行コマンド: `python3 formal/weft-math/poc_phase3/run_phase3_poc.py`（シード `20261217`）

> **Baseline の位置づけ（重要・独立検証 2026-12-18 で明記）**: `M0_Baseline` は**現行 Footprint（.NET 実装）の再現ではない**。その実体は「全履歴空間に対する厳密な単一証拠反駁＋原因素パッキング」であり、除外規則は `M2_Phase2_PCE` と同一の **Phase 2 相当の単一証拠方式**である（局所フィルタの実装は PoC 内に存在しない）。現行 .NET 実装との直接比較は本実験のどこにも無い。したがって「総除外 20 → 30」は**現行 Footprint に対する性能改善を意味しない**。これは「除外できた単位数が 50% 増えた」という結果であり、残存候補の総数は 35 → 25（約29%減）である。
>
> **「追加削減」の集計定義**: シナリオごとに `max(0, Baseline残存数 − 当該方式残存数)` を数えるが、**当該シナリオで誤除外が1件でもある方式はそのシナリオの追加削減を 0 に切り捨てる**（安全側の割引。定義は集計コードと出力 JSON の `metric_definitions` に明記）。M3 の総除外25と Baseline 20 の単純差は **5** であり、表の **+3** は S09（誤除外のあるシナリオ）の寄与を 0 にした安全割引後の値である。回収率もこの割引後の値を分子に使う（M3 は 3/10 = 30%）。
>
> **安全割引の保証範囲（明記、Codex レビュー 2026-12-18）**: この安全割引が数えているのは「数えたシナリオにおいて、当該方式がそのシナリオの**特定の真値**を誤除外しなかった」という経験的な事実の集計にすぎない。これは、理想候補集合**全体**の包含 $C_k^{\mathrm{cause}} \subseteq C_{\mathrm{alg}}$ を保証する**健全性**（検証済み方式について Lean で機械証明される性質）とは**異なる**。特に M3 は S09 で真値を誤除外しており包含の保証を持たないので、+3 を健全性に裏付けられた削減として読んではならない（定義文は出力 JSON の `metric_definitions.safety_discount_scope` にも同一内容を記録）。
>
> **M4 と M6 の同等性**: 全11シナリオで M4 と M6 の残存候補集合は**完全に一致**する（M4 の無制限探索が今回のシナリオで必要だったコアを全て含むため）。M6 固有の価値は候補削減能力ではなく、**複合証明書と独立検証による保証**にある。
>
> **決定性と計測の分離（Codex レビュー 2026-12-18 で修正）**: `poc_phase3_results.json` は決定的な結果のみを含み、同一シナリオ・同一シードで**バイト単位に再現できる**（リポジトリ `AGENTS.md` の決定性要件）。実行時間・検証時間・ピークメモリ等の性能測定値は非決定的であるため結果 JSON から分離し、別成果物 `poc_phase3_profiling.json`（任意・実行ごとに再生成・結果としては追跡しない）にのみ記録する。下表の時間列は、そのプロファイリング成果物からの単一実行の参考値であり、再現性のある結果ではない。
>
> **計測区間と M1 の訂正（Codex レビュー 2026-12-18）**: 各方式の計測区間は `run_mode` 全体（許容性フィルタ、単位別履歴バケット化という全方式共通の前処理、各方式の探索、証明書検証、指標計算）であり、シナリオ構築は含まない。`M1_ExactOracle` については、厳密オラクルの計算そのもの（`compute_exact_oracle`）をシナリオごとに計測し、その計算コストを**全額 M1 に帰属**させる（M1 の報告時間＝オラクル計算時間＋区間内の参照・コピー時間、ピークメモリは逐次実行される2フェーズのトレースピークの最大値）。旧版の表が M1 を 0.26 ms としていたのは、オラクル計算を全方式の計測区間の外に置き、M1 には事前計算済み集合のコピー費用だけを数えた**過小評価**であり、本訂正で改める。他方式はオラクル集合を探索に使わず採点にのみ使うため、オラクル計算は帰属させない。計測方法の全文は出力 JSON の `metric_definitions.measurement_methodology` に記録した。

| 推論モード | 誤除外数 (主指標) | $C^*$ 包含シナリオ | 総除外単位数 | Baseline比 追加削減 | 近似損失 回収率 | 合計推論時間 (ms) | 独立検証時間 (ms) |
|---|---:|---:|---:|---:|---:|---:|---:|
| `M0_Baseline`（Phase 2 相当の単一証拠方式） | **0** | 11/11 | 20 | +0 | 0.0% | 2.18 | — |
| `M1_ExactOracle`（理論下界 $C^*$） | **0** | 11/11 | 30 | +10 | 100.0% | 43.27 | — |
| `M2_Phase2_PCE`（Phase 2 単一証拠PCE） | **0** | 11/11 | 20 | +0 | 0.0% | 2.34 | 0.192 |
| `M3_GlobalSheafCSP`（無防備 $k=0$ 大域MUC） | **1 (危険)** | 10/11 | 25 | +3 (安全分) | 30.0% | 2.00 | — |
| `M4_HigherOrderComp`（高次相補コア + FT） | **0** | 11/11 | 30 | +10 | 100.0% | 6.27 | — |
| `M5_MultiWarpPrism`（多経糸プリズム + FT） | **0** | 11/11 | 23 | +3 | 30.0% | 5.54 | — |
| `M6_Phase3_Integrated`（統合 + 複合FT検証器） | **0** | **11/11** | **30** | **+10** | **100.0%** | **15.25** | **1.044** |

> 時間列の出典と訂正履歴: 上表の時間は 2026-12-18 の再計測（K8、プロファイリング成果物 `poc_phase3_profiling.json` の集計）に基づく単一実行の参考値である。旧表との差のうち実質的なものは **M1 の 0.26 ms → 43.27 ms** で、これは上記の計測訂正（厳密オラクル計算そのもの——K8 実測で全シナリオ合計約 43 ms、うち S04 単独で約 39.9 ms——を M1 に帰属）による。その他の方式の時間の差は再計測のノイズの範囲であり、決定的な結果（候補集合・除外数・誤除外数・回収率）は旧版と完全に同一である（結果 JSON は同一シードでバイト単位に再現可能）。

### 主要な実験的発見（誠実な限界を含む）
1. **近似損失が回収できた4シナリオ（計 +10 単位、誤除外 0）**:
   - `S02_MultiEvidenceComplementary`（3次相補性、$\mu_3 = +3$）：Baseline/Phase 2 は 4/4 残存 → Phase 3 は 1/4（+3 削減）。
   - `S03_LocalConsistentGlobalInconsistent`（3者サイクル、$\mu_3 = +3$）：Baseline/Phase 2 は 4/4 残存 → Phase 3 は 1/4（+3 削減）。
   - `S04_MultiWarpEncounterChain`（対象 A 直接観測ゼロ、$\mu_3 = +3$）：Baseline/Phase 2 は 6/6 残存 → Phase 3 は 3/6（+3 削減）。
   - `S09_CommonCauseFault_k1`（$k=1$ 共通原因誤証拠）：無防備な `M3_GlobalSheafCSP` は真値 0 を**誤除外（FE=1）**。Baseline/Phase 2 は 3/3 残存（安全だが縮約不能）。`M6_Phase3_Integrated` は2組の原因素な複合コアを検証し、**誤除外 0 で単位 1 を安全除外**（+1 削減）。
2. **新手法がベースラインを上回れないシナリオ（誠実な報告）**:
   - `S01`, `S05`, `S06`, `S07`, `S08`, `S10`, `S11` の7シナリオでは Baseline が既に $C^*$ に到達しているため、Phase 3 の追加削減は **0** であり、複合証明書生成・検証のオーバーヘッドのみが乗る。
   - 特に `S10`（原理的識別不能）では全健全手法が `{0, 1}` を残存させ、Gap Diagnostics が「情報不足（理論下界）」と自動診断する。
   - `S06`（疎観測 VOI）では、Minimax 最適（`Obs_Balanced_Station`: 最悪保証削減 3, 期待 3.0）と期待値最適（`Obs_Skewed_Shelter`: 最悪保証削減 1, 期待 3.8）が**明確に乖離**することを確認。

---

## 4. 先行研究との比較と Footprint への技術的転用可能性

| 分野 | 代表的先行研究 | Footprint Phase 3 での位置づけと差分 |
|---|---|---|
| 制約充足・大域整合 | Dechter (2003) Constraint Processing / Robinson (2016) Cellular Sheaves | 有限二項CSPと大域切断存在判定は同型であり、シェーフ化自体は最悪計算量を変えない。価値は「部分観測の制限写像（貼り合わせ）」「サイクルのホモノミー可視化」「MUC の証明書化」にある。 |
| 協力ゲーム・高次相互作用 | Rota (1964) Möbius Inversion / Grabisch & Roubens (1999) / Williams & Beer (2010) PID | 確率分布を仮定する相互情報量・PID とは異なり、Footprint では**分布非依存の集合論的除外関数**に対する離散メビウス相互作用 $\mu(A)$ とファイバー多重度下界 $m \le |F_u|$ を定式化した。 |
| 時間地理学・時空間到達性 | Hägerstrand (1970) Space-Time Prisms / Pfoser & Jensen (1999) | 単一主体の双方向プリズムを、対象人物の直接観測がゼロの「多経糸・推移的遭遇連鎖（$A \leftrightarrow B \leftrightarrow C$）」へ拡張し、速度仮定破綻時の反例境界まで形式化した。 |
| 証明付き計算・SAT/MUS | Marques-Silva et al. (2013) MUS / Necula (1997) PCC | Phase 2 の単一証拠検証器の不完全性を補い、**複合コアの原因素パッキング（`CompoundFTCert`）**により、高次相補・大域MUC・多経糸推論を $k$ 件共通原因誤証拠耐性つきで軽量独立検証可能にした。 |

### Footprint 実装への転用ロードマップ（.NET 既存コード非変更・段階的導入案）
1. **即時導入価値が高い層（低リスク・高リターン）**:
   - **Research D の残存原因診断（Gap Diagnostics）**と **Research E の Minimax VOI**：検索・捜索UIで「なぜ候補が絞れないか（推論不足か・情報不足か・誤証拠保護か）」および「次に確認すべき公開観測点」を提示できる。
2. **中核推論アップグレード層（Phase 2 + Phase 3 統合）**:
   - **Research F の `verifyCompoundFTCert`**：探索器（CSP / プリズム / 相補探索）がどれほど複雑化・ヒューリスティック化しても、信頼境界を軽量な複合コア検証器に閉じ込めることで「誤除外 0」の安全性を構造的に保証できる。
3. **慎重な境界管理が必要な層**:
   - **Research C の時空間プリズム**は速度上限 $v_{\max}$ の仮定違反で即座に誤除外を起こすため、徒歩固定ではなく「最大輸送手段速度」やモデル不確かさ集合 $\mathcal{M}$ と併用すべきである。
