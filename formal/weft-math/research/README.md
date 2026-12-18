# Footprint 先端数理研究：統合レポート（Issue #190 / Lean 4 形式検証）

> **中心的な問い**
> 「不完全・分散・欠損・遅延・矛盾を含む証拠から、何を知ることが可能であり、何を安全に否定でき、何を原理的に知ることができないのか」

本ディレクトリは、[Issue #190](https://github.com/uobnnisiuk/footprint-sim/issues/190) に集約された複数AIの学術提案（ChatGPT `7550383401`、Gemini/Neon `7550392317`、統合概念表 `7604540196`、Neon反例確認 `7609341907`、Wave 1研究テーマ案 `7641968337`、Claude文献照合 `7674056829`）を出発点に、**PR #192（`docs/weft-mathematical-foundations.md` の Lean 4 形式化）を基盤として、研究テーマ A〜G を形式証明・反例構成・計算機実験によって深化させた独立研究の成果物**である。

- **既存実装・Stage A 完了条件・CI への影響**: ゼロ（`formal/weft-math/` 配下で完全独立）。
- **ツールチェーン**: `leanprover/lean4:v4.37.0` / `mathlib4 v4.37.0`（PR #192 と同一固定）。
- **機械検証済み宣言数**: Phase 1 時点で計 **91 件**（基盤 43 件＝Basic 補助 6 件＋命題 I〜III 37 件、先端テーマ A〜F: **48 件**）。Phase 2 で 26 件を追加し、独立検証（2026-12-17、もち）で監査漏れの補題 1 件（`mem_violatedEvidence`）を追加して、現在は総計 **118 件**を監査対象とする。全件 `sorry` / `admit` / `sorryAx` / 独自公理 **ゼロ**（[`docs/axiom-audit-advanced.txt`](../docs/axiom-audit-advanced.txt) 等にて確認済み）。※初期報告の「85 件」は Basic 補助 6 件を含まない旧数であり、本行が訂正後の数である。

---

## 1. 成果の認識論的分類（厳密区分マトリクス）

既存理論の言い換えを「新発見」と呼ばず、すべての結果を以下の7区分に厳密分類する。

| テーマ | 既知定理の適用 | Footprint向け拡張 | 新しい反例・否定結果 | 新しい命題・構造定理 | 未証明の予想 / 今後の課題 | 実測依存・現実世界の仮定 |
|---|---|---|---|---|---|---|
| **A. 推論アルゴリズムの安全性** | ガロア接続の健全性転移・合成・$n$段反復・後不動点不変性・抽象交差粗化（Cousot & Cousot 1977; Ore 1944） | `AbstractHistoryDomain` と `proj q` の接続、安全枝刈り条件 `Disjoint H (γ b)` | 非関係的抽象での厳密粗化 `α(S₁ ∩ S₂) < α(S₁) ⊓ α(S₂)`（`ThemeA`） | **CEGAR 情報限界障壁**（`cegar_information_limit_barrier`）：健全な抽象精緻化は近似ギャップ `C_alg \ C*` のみ除去でき、情報ギャップ `C* \ {u*}` は原理的に除去不能 | 実用的な関係的抽象ドメイン（Octagon/Polyhedra）での計算量と精度の最適トレードオフ | 実装の空間離散化・移動速度上限（NEX-5）の現実妥当性 |
| **B. モデル不確実性下の安全性** | 部分識別理論の識別領域和集合原理（Manski 2004） | `PublicModel` 族 $\mathcal{M}$ 上の `robustOuterUnits`・単調性 | 単一モデル選択による真値誤除外、誤証拠による真モデル反証、**開世界境界 `M* ∉ ℳ`**（`ThemeB`） | **安全モデル反証の厳密不変性**（`robustOuterUnits_eq_consistent_union`）：$H_M(E)=\emptyset$ のモデル除去は真値・候補集合を一切変えない | $\mathcal{M}$ が無限次元パラメータ族（連続速度分布等）のときの有限被覆近似 | 現実の未公開経路・異常移動が $\mathcal{M}$ に含まれるという被覆仮定 |
| **C. 経糸・横糸・Blank 統一理論** | グラフ上の胞体層（Robinson 2016/2017）、Belnap 4値双束 `FOUR`（Belnap 1977） | 経糸＝頂点茎・横糸＝辺制限写像・整合履歴＝大域切断 $\Gamma(G,\mathcal{F})$、5軸 Blank 分類 | **3-サイクルホロノミー障害**（全頂点・全辺で局所整合なのに $\Gamma=\emptyset$）、未受領 vs 未観測の厳密分離（`ThemeC`） | 矛盾許容非爆発定理（`belnap_paraconsistent_non_explosion`）＋大域切断の局所誘導定理 | 24縁のハイパーグラフ層（高次単体複体 $H^1, H^2$ コホモロジー）への完全一般化 | 実センサー遅延分布・プライバシー可視性規則の運用妥当性 |
| **D. 横糸相補性と劣モジュラ性** | 有限被覆関数の単調劣モジュラ性（Nemhauser–Wolsey–Fisher 1978）、Williams–Beer $I_{\min}$ PID | 確認単位消去関数 $V(A) = |C^*(\emptyset)| - |C^*(A)|$ の解析 | **多対一 $q$ での1段貪欲の完全崩壊**（比率 `0.0`）、**PID Synergy > 0 $\not\Rightarrow$ 集合論的相補性**（Exp 3b） | **厳密相補性のファイバー重複度 $\ge 2$ 必要条件**、`q` 単射単値での **劣モジュラ性回復定理**（`ThemeD`） | ファイバー重複度 $\le r$ での $r$-曲率 / $k$-step 貪欲近似比の厳密下界 | 実際の災害現場での横糸取得コスト・観測成功率（実測依存） |
| **E. 誤証拠耐性と矛盾耐性** | 診断理論の極小ヒット集合概念（Reiter 1987） | $k$-fault-tolerant 外側集合 $C_k(G)$（Issue #190 R-B）、単調性、$k+1$ 反証閾値 | $k+1$ 誤証拠での破綻、**共通原因相関故障（Person–Device 分離）による破綻**（`ThemeE`） | **違反計数厳密同値定理**（`kFaultHistories_iff_violation_count_le`）：$\binom{|G|}{k}$ 部分集合和集合を $O(|G|)$ 違反計数へ無近似帰着（実測 **568.1倍高速化**） | 共通原因グループ重み付き $k$-fault 許容の最小カット特徴付け | 現実の誤報独立性・Person–Device 分離頻度（実測依存） |
| **F. 証明付き除外と双対来歴** | 半環の零吸収則 $a \cdot 0 = 0$、Proof-Carrying Code（Necula 1997） | **NEX-6 の一般半環での形式証明**、`DualProvenance (pos, neg)`、`ExclusionCert` + 独立検証器 | 単一正半環での除外来歴消失、**偽造証明書の棄却と真値保持**（`ThemeF`） | **検証器健全性定理**・**フェイルセーフ保持定理**（`proofCarrying_failsafe_retention`）：未信頼ソルバのバグでも $C^*(E) \subseteq C_{\text{verified}}$ を無条件保証 | 無限・連続履歴空間での記号的（SMT/DRAT）除外証明書のコンパクト表現 | 現実世界の証拠 $E$ 自体の正当性（検証器はモデル内整合のみ保証） |
| **G. 計算可能性と識別限界** | 3-SAT / Hitting Set / Set Cover の NP 完全性、木幅有界 CSP / d-DNNF（Darwiche & Marquis 2002） | Footprint 固有の3問題（`UnitPossibility`, `MinDistinguishingEvidence`, `kFaultTolerantUnitPossibility`）の計算量定式化 | 多対一投影下での貪欲選択の非近似性障壁 | 1次マルコフ単項横糸での $O(T \cdot |S|^2)$ 多項式時間可解性、一般2項横糸での NP 完全性帰着（紙面証明） | 非マルコフ時間制約（STNU）と d-DNNF コンパイルサイズの実用境界 | 実都市道路網の有効木幅と履歴分岐数（実測依存） |

---

## 2. ドキュメント・コード構成

### Lean 4 / Mathlib 形式証明（[`FootprintWeftMath/Advanced/`](../FootprintWeftMath/Advanced/)）
- [`ThemeA_AbstractInterpretation.lean`](../FootprintWeftMath/Advanced/ThemeA_AbstractInterpretation.lean)（12 宣言）
- [`ThemeB_ModelUncertainty.lean`](../FootprintWeftMath/Advanced/ThemeB_ModelUncertainty.lean)（7 宣言）
- [`ThemeC_SheafEpistemicBlank.lean`](../FootprintWeftMath/Advanced/ThemeC_SheafEpistemicBlank.lean)（10 宣言）
- [`ThemeD_ComplementaritySubmodularity.lean`](../FootprintWeftMath/Advanced/ThemeD_ComplementaritySubmodularity.lean)（7 宣言）
- [`ThemeE_FaultTolerance.lean`](../FootprintWeftMath/Advanced/ThemeE_FaultTolerance.lean)（7 宣言）
- [`ThemeF_ProofCarryingExclusion.lean`](../FootprintWeftMath/Advanced/ThemeF_ProofCarryingExclusion.lean)（5 宣言）
- [`AxiomAuditAdvanced.lean`](../FootprintWeftMath/Advanced/AxiomAuditAdvanced.lean)（全 48 宣言の `#print axioms` 監査）
- 監査エビデンス: [`docs/axiom-audit-advanced.txt`](../docs/axiom-audit-advanced.txt)

### 詳細研究ノート（[`research/`](./)）
- [`theme-A-B-C-foundations.md`](./theme-A-B-C-foundations.md): テーマ A（抽象解釈・CEGAR障壁）、B（モデル不確実性・部分識別）、C（胞体層・Belnap双束・Blank 5軸分類・24縁）
- [`theme-D-E-F-G-advanced.md`](./theme-D-E-F-G-advanced.md): テーマ D（相補性・劣モジュラ回復・PID非同値）、E（$k$-fault耐性・$O(|G|)$同値定理）、F（NEX-6形式証明・双対来歴・証明付き除外）、G（計算量・扱いやすい部分クラス・知識コンパイル）

### 独立計算機実験（[`experiments/`](../experiments/)）
- [`run_research_experiments.py`](../experiments/run_research_experiments.py)（固定シード `20261217`、標準ライブラリのみ）
- [`results.json`](../experiments/results.json)（再現可能な全実測結果）

---

## 3. Issue #190 提案・Wave 1 との接続と優先順位の再評価

Lean 4 による形式検証基盤が整った現在、Issue #190 コメント `7641968337`（Wave 1 6テーマ）および Claude 文献照合 `7674056829` を数理的価値・実現可能性の観点から再評価すると、以下の優先順位が最も合理的である：

1. **最優先（即時実装価値＋最高数理確実性）**:
   - **Theme F（NEX-6 解消：双対来歴 + 証明付き除外 `ExclusionCert`）**: 既存実装（Muse の `CandidateConstraintLogicalRole` / 診断ログ）への最小侵襲で「未信頼ソルバの誤除外ゼロ」を数学的に保証できる。Wave 1 の `K-11 + U-036` を数理的に完全に裏付けた。
   - **Theme E（$k$-fault-tolerant 外側集合の $O(|G|)$ 違反計数アルゴリズム）**: 組合せ爆発 $\binom{|G|}{k}$ が**無近似で消滅**することが Lean で証明されたため、単一誤報耐性 $C_1(G)$ は実装コスト極小で導入可能。ただし **Person–Device 分離など共通原因故障はレコード数ではなくルートソース単位で数える必要がある**。
2. **第2優先（設計指針・理論的ガードレール）**:
   - **Theme A（抽象解釈・CEGAR障壁）** と **Theme B（モデル族 $\mathcal{M}$ の安全反証）**: 「近似改善で減らせる候補」と「追加横糸なしでは絶対に減らせない候補」を分離し、複数モデル（徒歩/車両/未公開経路）の和集合運用と安全反証の規範を与える。
   - **Theme D（ファイバー重複度による相補性・劣モジュラ性境界）**: 確認単位あたり履歴数が1なら貪欲選択が $(1-1/e)$ 保証、重複度 $\ge 2$ なら1段貪欲が比率 `0.0` まで破綻するため、アクティブ横糸選択にはペア評価または履歴レベルエントロピー代理目的が必須であることを確定した。
3. **第3優先（中長期の理論深化・高次構造）**:
   - **Theme C（胞体層コホモロジー・24縁の高次関係）** と **Theme G（木幅有界性・d-DNNF 知識コンパイル）**: 局所整合・大域矛盾（3-サイクルホロノミー）の検出はグラフ循環構造が現れる大規模横糸ネットワークで効いてくる。まずは実シミュレーション上で局所整合・大域矛盾の発生頻度を実測してから導入判断すべきである。
4. **慎重に留保すべき項目（Neon NEX-1〜NEX-3 の再確認）**:
   - **コンフォーマル予測（G-01）**: 有限標本下限 $n_{\text{cal}} \ge \lceil 1/\alpha \rceil - 1$（99%保証には校正点99以上）と交換可能性の破綻（時系列適応サンプリング）により、Stage A の少数シードでは統計的保証が成立しない。集合値・最悪ケース外側保証（Theme A/B/E/F）を主軸とし、確率的校正は独立データ蓄積後に限定すべきである。
