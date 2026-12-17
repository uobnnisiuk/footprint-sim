# Phase 1 成果の自己検証レポート（Issue #190 コメント `7807486798` への精査回答）

本ドキュメントは、ChatGPT による予備評価（[Issue #190 コメント 7807486798](https://github.com/uobnnisiuk/footprint-sim/issues/190#issuecomment-7807486798)）で挙げられた独立検証上の確認事項について、実物の Lean 4 コード・定理・実験に照らして自己検証した結果と、Phase 2 で実施した修正・再証明の記録である。
（※本自己検証はもち・Claude による独立レビューの代替ではない。）

---

## 1. PR #192 の Basic 補助定理 6 件と公理監査総数（85 vs 91）

- **指摘の検証結果**: **妥当（実物で漏れを確認・修正済み）**。
- **詳細**: GitHub 上のマージ済み PR #192 の `AxiomAudit.lean` は 43 件（`Basic.lean` 補助定理 6 件＋命題 I〜III 37 件）を監査していたが、Phase 1 のローカルブランチの起点 `18f57c8` の `AxiomAudit.lean` には `Basic.lean` の 6 件（`proj_mono`, `mem_proj`, `proj_empty`, `PublicModel.mem_personUnits_of_twoStageCoversTruth`, `consistentHistoriesJoint_nil`, `consistentHistoriesJoint_cons`）が含まれていなかった。
- **修正**: Phase 2 で `FootprintWeftMath/AxiomAudit.lean` に 6 件すべてを追加し再実行した結果：
  - Core（Basic 6 + 命題 I〜III 37）= **43 件**
  - Phase 1 Advanced（テーマ A〜F）= **48 件**（小計 **91 件**）
  - Phase 2 Engine（研究 1〜4）= **26 件**
  - **総合計 118 件すべて `sorryAx` ゼロ・独自公理ゼロ**（`docs/axiom-audit-evidence.txt`, `axiom-audit-advanced.txt`, `axiom-audit-phase2.txt`）。※本節の当初の数えでは 117 件だったが、独立検証（2026-12-17、もち）で監査漏れの補題 1 件（`mem_violatedEvidence`）が見つかり、文末の追補のとおり 118 件に訂正した。

---

## 2. CEGAR の健全性と単調精緻化条件の区別（Theme A）

- **指摘の検証結果**: **妥当（記述の明確化＋反例および構造定義を追加）**。
- **詳細**: Phase 1 の `ThemeA_AbstractInterpretation.lean` では、定理自体は `cegar_refinement_monotone`（`a' ≤ a` を明示仮定）と `cegar_information_limit_barrier`（`H ⊆ γ a'` を仮定）を分けていたが、研究ノートの散文では「健全な精緻化列は単調縮小する」と読める表現があった。実際には、健全性（`H ⊆ γ a₀` かつ `H ⊆ γ a₁`）のみからは `γ a₁ ⊆ γ a₀` は従わない。
- **修正（Phase 2 `Phase2_04_SoundAbstractAcceleration.lean`）**:
  - `counterexample_sound_without_nesting_not_monotone` を Lean で証明し、「健全だが入れ子でない 2 つの抽象状態では単調縮小しない」ことを明示。
  - 健全性（`∀ n, H ⊆ γ (seq n)`）と入れ子条件（`∀ n, seq (n+1) ≤ seq n`）の双方を明示要求する `NestedRefinementSeq` を定義し、`nested_refinement_monotone_and_bounded_below` を証明。

---

## 3. テーマ E の計算量：固定履歴あたり vs 履歴探索全体

- **指摘の検証結果**: **妥当（表現を厳密化）**。
- **詳細**: Phase 1 の `kFaultHistories_iff_violation_count_le` は固定履歴 $h$ に対する所属判定を $O(\binom{|G|}{k})$ から $O(|G|)$ に削減する定理であり、履歴空間全体 $\Omega$ を明示列挙する場合は依然 $O(|\Omega| \cdot |G|)$ がかかる（履歴探索自体の困難性は消えない）。また、568.1 倍という実測値は $|G|=18, k=3, |\Omega|=64$ の小規模合成条件に限定された結果であり、実データでの $k=1$ 適用根拠も未確立である。
- **修正**: Phase 2 の `Phase2_02_CommonCauseFaultModels.lean` および研究ノートにおいて「固定履歴 $h$ あたり $O(|G|)$」と明記し、さらに Phase 2 研究 4 で**履歴空間 $\Omega$ を明示列挙しない抽象空間箱プルーニング**（PoC S8：64,004 履歴を列挙せず 6 箱証明書のみで 1,512 倍高速化）へ発展させた。

---

## 4. ルートソースの相違と故障原因の独立性の区別（Theme E）

- **指摘の検証結果**: **極めて重要かつ妥当（新モデル＋反例で完全解消）**。
- **詳細**: Phase 1 の考察で「レコード件数ではなくルートソース単位で数える」と述べたが、**異なるルートソースであっても同一の物理原因（例：Person–Device 分離が BLE ログと基地局ログの両方を同時汚染）で相関故障しうる**ため、ルートソースの相違は故障の独立性を保証しない。
- **修正（Phase 2 `Phase2_02_CommonCauseFaultModels.lean`）**:
  - 互いに素なグループ故障（`groupFaultHistories`：固定履歴あたり $O(|G|)$ のグループ計数と同値）と、重複を許す一般共通原因モデル（`CauseModel`：集合被覆 / Hitting Set と厳密同値）を明確に分離。
  - **異なるルートソース（`root 0 ≠ root 1`）が単一の共通原因で同時故障し、`k = 1` ルートグループ耐性を破る反例** `counterexample_distinct_roots_same_cause_breaks_group_fault` を Lean で機械証明し、PoC シナリオ S2 でも再現確認した。

---

## 5. テーマ F の検証器：全履歴再探索 vs 簡潔な証明書の独立検査

- **指摘の検証結果**: **極めて重要かつ妥当（Phase 2 の主課題として根本再設計）**。
- **詳細**: Phase 1 の `ThemeF.verifyExclusion` は `∀ h ∈ Ω_fin, ...` を走査しており、有限領域 $\Omega_{\text{fin}}$ の全列挙を再実行する検証器（コスト $O(|\Omega|)$）であった。また、証明書と `(modelId, cutoff τ, targetKind, targetTime, unit)` の結び付け、証拠撤回後の無効化、タイムアウト時の保持が未形式化だった。
- **修正（Phase 2 `Phase2_01_CompactProofCarrying.lean` & `Phase2_03_FaultTolerantProofCarrying.lean`）**:
  - 履歴 $\Omega$ を一切列挙せず、**任意（無限でもよい）履歴空間 $\Omega$ 上で** $O(|E|)$ または $O(|\text{blocks}| \cdot |E|)$ で検査できる `CompactExclusionCert`（直接単位反証 / 抽象分割反証）と、`QueryContext` 結び付けを持つ実行可能検証器 `verifyCompactCert` / `verifyFTCert` を Lean で実装・健全性証明した。
  - さらに NEX-6 についても「単一正半環の零吸収性（$a \cdot 0 = 0$）だけで拡張来歴一般が不可能とは言えない」との指摘を受け入れ、正確には「標準的な単一チャネル正半環（不成立＝0）では除外来歴が消失する」という限定命題として記述を厳密化した。

---

## 6. テーマ G の計算量主張と入力表現・紙面証明の位置付け

- **指摘の検証結果**: **妥当（位置付けを明確化）**。
- **詳細**: テーマ G は紙面解析であり Lean 監査の対象外である。また `UnitPossibility` の NP 完全性は「遷移関係や横糸制約をコンパクトな CSP / グラフとして与える入力表現」を前提としており、全履歴集合 $\Omega$ を明示リストとして入力するなら自明に線形時間となる。
- **修正**: Phase 2 研究ノートで、紙面解析は Lean 機械検証の対象外であることを明示し、入力表現（コンパクト表現 vs 明示履歴列挙）と決定問題・最適化問題の区別を明確に記述した。

---

## 追補：独立検証による補正（2026-12-17、もち）

- §1 の総合計 **117 件**には、Phase 2 / Research 2 の補題 `mem_violatedEvidence`（`Phase2_02_CommonCauseFaultModels.lean`）が監査リストに含まれていなかった。依存先の定理の `#print axioms` には推移的に現れるため健全性への影響はないが、監査の完全性のため `AxiomAuditPhase2.lean` に追加した。訂正後の監査対象は **118 件**（Core 43 + Advanced 48 + Phase 2 27）。
- あわせて Phase 1 README の旧数「85 件」を 91 件（Phase 1 時点）へ訂正し、Phase 2 README・owner-guide の総数を 118 件に統一した。
- 保証境界の明記と独立検証の証跡は `docs/independent-verification-phase1-phase2-20261217.md` を参照。
