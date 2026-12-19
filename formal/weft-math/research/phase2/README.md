# Footprint 先端数理研究 第 2 段階：証明付き・共通原因誤証拠耐性・健全近似推論機構

本ドキュメントは、[Issue #190 コメント 7807486798](https://github.com/uobnnisiuk/footprint-sim/issues/190#issuecomment-7807486798) の予備評価を踏まえ、**Theme F（証明付き除外）・Theme E（共通原因誤証拠耐性）・Theme A（健全な近似推論）** を単一の実行可能な推論・検証アーキテクチャへ統合した第 2 段階研究の専門技術レポートである。

- **ブランチ / 保全**: Phase 1 のコミット `1702aeb`（`research/advanced-weft-math-formalization`）を履歴ごと保全した上で、独立ブランチ `research/phase2-verified-fault-tolerant-engine` 上で実施。
- **既存実装への影響**: ゼロ（Stage A 完了条件・現行 `.NET` 実装・既存 CI は完全無変更）。
- **Lean 4 機械検証総数**: **118 件**（Core 43 件 + Phase 1 Advanced 48 件 + Phase 2 Engine **27 件**。独立検証で監査漏れ補題 1 件を追加した訂正後の数）。全件 `sorry` / `admit` / `sorryAx` / 独自公理 **ゼロ**。

---

## 1. 統合アーキテクチャ：未信頼ソルバと小さな独立検証器の分離

```
[未信頼の推論エンジン（高速近似・CEGAR・ヒューリスティック・将来AI可）]
   │ 除外候補 u（または抽象ブロック b）＋ 簡潔な証明書 cert を生成
   ▼
[小さく独立した決定可能検証器 verifyFTCert（履歴 Ω を一切列挙しない）]
   │ 1. QueryContext（modelId, cutoff τ, EntityKind, targetTime t, unit u）一致検査
   │ 2. 予算適合（requiredBudget ≤ certBudget）検査
   │ 3. 証拠の適格性（public, confirmed, targetKind, receiptTime ≤ τ）検査
   │ 4. (k+1)-原因互いに素性（pairwiseCauseDisjointB：O(|Causes|·k²)）検査
   │ 5. 原子反証補題（unitRefutedBy / blockRefutedBy + coversUnitFiber）検査
   ▼
  受理（true） ──▶ 候補 u を安全に除外
  棄却 / タイムアウト / 計算失敗（false / none） ──▶ 候補 u をフェイルセーフ保持
```

---

## 2. 4 つの研究課題の数理成果と認識論的区分

| 研究項目 | Lean モジュール（宣言数） | 既知定理の適用 | Footprint 固有の拡張 | 新規命題・構造定理 | 反例・否定結果 | 保証の前提条件・未解決事項 |
|---|---|---|---|---|---|---|
| **研究 1：簡潔な証明付き除外** | `Phase2_01_CompactProofCarrying.lean`（6） | Proof-Carrying Code / Certifying Algorithms（Necula 1997; McConnell et al. 2011） | `QueryContext` 結び付け、適格性検査、直接単位反証 / 抽象分割反証の 2 形式 | `verifyCompactCert_sound`（任意・無限 $\Omega$ 上での健全性）、`compact_failsafe_retention`、`compactCert_reusable_under_addition` | 撤回後の証明書失効（`counterexample_retraction_invalidates_cert`）、`Device`/未来受領の棄却（`counterexample_device_or_future_cert_rejected`） | 原子チェッカ契約（`AtomicCheckerContract`）自体の健全性、現実証拠 $E$ の真実性 |
| **研究 2：共通原因誤証拠耐性** | `Phase2_02_CommonCauseFaultModels.lean`（8） | 極小ヒット集合 / 集合被覆診断（Reiter 1987） | 互いに素グループ故障（`groupFaultHistories`）と重複共通原因ハイパーグラフ（`CauseModel`）の分離 | `disjoint_group_fault_iff_group_count_le`（固定履歴あたり $O(|G|)$ 計数への一般化条件）、`cause_fault_iff_set_cover_causes`（重複時の集合被覆同値）、`cause_fault_mono_affects`（依存関係の過大評価は安全） | **異ルートソース同一原因故障の反例**（`counterexample_distinct_roots_same_cause_breaks_group_fault`）、依存過小評価による誤除外、無制限故障での自明化（$H_k = \Omega_M$） | 実際の物理故障がモデル化済み原因 $C$ と予算 $k$ の範囲内に収まる仮定（実測依存） |
| **研究 3：証明付き除外 × 共通原因耐性の統合** | `Phase2_03_FaultTolerantProofCarrying.lean`（7） | 集合被覆のパッキング双対下界（鳩の巣原理） | `(k+1)`-原因互いに素証人集合 `W` による故障許容除外証明書と `verifyFTCert`、双対来歴 `neg` への接続 | `pigeonhole_cause_disjoint_not_covered`（検証器内で Set Cover を解かずに $O(|C|\cdot k^2)$ で不可能性を証明）、`verifyFTCert_sound`、`ft_proofCarrying_failsafe_retention`、`ftCert_valid_under_budget_decrease` | 予算増加による証明書失効（`counterexample_budget_increase_invalidates_cert`）、**共通原因を共有する証人集合の棄却**（`counterexample_shared_cause_witness_rejected`） | パッキング双対は十分条件（健全）だが一般には完全ではない（積分ギャップにより除外可能な単位を保留する安全側過大近似になりうる） |
| **研究 4：健全な抽象近似による高速化** | `Phase2_04_SoundAbstractAcceleration.lean`（5） | 入れ子 CEGAR 精緻化（Clarke et al. 2000）、抽象解釈（Cousot & Cousot 1977） | 共通原因故障下の証明付き抽象ブロック枝刈り（履歴列挙不要） | `nested_refinement_monotone_and_bounded_below`、`abstract_kFault_block_disjoint_of_witnesses`、`abstract_kFault_pruning_sound` | **健全性のみでは単調縮小しない反例**（`counterexample_sound_without_nesting_not_monotone`）、粗い抽象が枝刈りを阻害する反例（`counterexample_coarse_abstraction_blocks_ft_pruning`） | 高次元・複雑地形での抽象箱分割数と CEGAR 収束速度（実測依存） |

### 研究 3 における重要知見（パッキング双対の健全性と非完全性）
共通原因モデル下で「任意の $\le k$ 個の原因集合 $F$ でも説明できない」ことを検証器内で直接チェックすると集合被覆（一般には NP 困難）を解く必要が生じる。これに対し、ソルバが **「どの単一原因 $c$ も 2 つ以上を同時に汚染できない $k+1$ 個の反証証人集合 $W$」** を提示すれば、検証器は $O(|C| \cdot k^2)$ で鳩の巣原理（`pigeonhole_cause_disjoint_not_covered`）を検証でき、**健全性（誤除外ゼロ）を完全保証**できる。一方、ハイパーグラフの集合被覆数とパッキング数には差（integrality gap）があり得るため、この検証方式は「誤除外は絶対に起こさないが、ごく稀に除外できるはずの候補を安全側に保留する」という理想的なフェイルセーフ特性を持つ。

---

## 3. 実行可能 PoC の比較実験結果（`poc/run_phase2_poc.py`, `poc/poc_results.json`）

固定シード `20261217` で 5 方式（厳密全履歴列挙オラクル / 誤証拠非許容 $k=0$ / 共通原因耐性 $k=1$ / 簡潔証明付き除外 / 空間箱抽象加速＋入れ子 CEGAR）を 8 シナリオで比較した。

| シナリオ | 検証内容 | 主な実測結果 |
|---|---|---|
| **S1: 正常系（4×4, 1,104 履歴）** | $k=0, 1$ での包含関係・削減率 | オラクルと完全一致（$k=0$: 5 単位、$k=1$: 8 単位・削減率 50.0%）、真値誤除外 **0 件** |
| **S2: Person–Device 共通原因故障（異ルート `R_BLE ≠ R_CELL`）** | BLE と基地局が別ルートだが単一原因 `C_PD_SEP` で同時汚染 | `ZeroFault`: **真値誤除外（候補 0）**、`Naive RootGroup(k=1)`: **真値誤除外（候補 0）**、`CauseFT(k=1)` / `CompactPCE(k=1)` / `AbstractAccel(k=1)`: **真値保持（候補 5/16、誤除外 0）** |
| **S3: 遅延受領・非公開・未知・NonRestricting** | 適格性フィルタの厳密性 | 全 16/16 単位を保持、受理証明書 **0 件** |
| **S4: 証拠追加（再利用）vs 証拠撤回（失効）** | 証明書のライフサイクル管理 | 追加後の既存証明書再利用率 **100%（8/8）**、引用証拠撤回後の失効率 **100%（0/8 残存）** |
| **S5: 敵対的・偽造証明書（4 種）** | 共通原因証人・`Device` 混同・架空 ID・予算不足の注入 | 独立検証器の棄却率 **100%（4/4）**、真値保持・オラクル包含を維持 |
| **S6: ソルバ 50% タイムアウト** | `None` 返却時のフェイルセーフ動作 | 真値誤除外 **0 件**、オラクル包含を維持（候補 12/16 へ安全拡大） |
| **S7: 故障仮定の破綻（独立故障 2 > 予算 $k=1$）** | 保証外境界の正直な検証 | $k=1$ では真値が除外される（保証外）。予算を $k=2$ へ引き上げると真値を回復 |
| **S8: スケーリング比較（6×6 = 36 単位, $T=5$, 64,004 履歴）** | 時間・メモリ・証明書サイズ・検証コスト | **Oracle 全列挙**: `680.937 ms`, `13,108.8 KB`（候補 4）<br>**CompactPCE (`k=1`)**: 生成 `1.016 ms`, 検証 `0.245 ms`, `20.8 KB`, 32 証明書 (`2,720 B`)（候補 4）<br>**AbstractAccel + CEGAR (`k=1`)**: 生成 **`0.144 ms`**, 検証 **`0.307 ms`**, **`12.0 KB`**, わずか **6 箱証明書 (`546 B`)**（候補 4、**1,512.2 倍高速・メモリ 1/1,092**） |

---

## 4. 先行研究との比較と新規性の厳密な位置付け

- **SAT/SMT 証明証跡（DRAT / LRAT）および Proof-Carrying Code（Necula 1997）**：未信頼ソルバと小さな検証器の分離は確立されたパラダイムである。本研究の固有貢献は、これを **Footprint の時空間確認単位除外＋受領 cutoff $\tau$＋Person/Device 区別＋共通原因故障モデル** へ接続し、Lean 4 で実行可能検証器と健全性を機械証明した点にある。
- **モデルベース診断（Reiter 1987）**：最小診断と極小ヒット集合の同値性は古典的結果である。本研究はそれを Footprint の $k$-fault 外側集合へ適用し、**「互いに素なグループなら $O(|G|)$ 計数、重複共通原因なら Set Cover、検証器側は $(k+1)$-パッキング双対で $O(|C|\cdot k^2)$ 健全検証」** という計算量・検証コストの明確な 3 層構造を確立した。
- **未解決事項（Phase 3 以降の課題）**：
  1. 連続空間・道路網グラフ上での `AtomicCheckerContract`（到達可能多角形・最短路距離）の実装と形式検証。
  2. パッキング双対と集合被覆数のギャップが大きい複雑な重複原因グラフに対する一般化証明書（例：分岐限定証明木）。
  3. 実シミュレーション（Footprint-sim 本体の合成ベンチマーク）での共通原因定義の妥当性検証と、候補削減効果の実測。
