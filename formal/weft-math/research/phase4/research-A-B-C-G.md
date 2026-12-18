# Phase 4 詳細研究ノート：研究 A・B・C・G（時空間ネットワーク・一般化伝播・相転移検証・理論限界）

---

## 研究 A：経糸・横糸の時空間ネットワークの数学的定式化

- **Lean 4 モジュール**: `FootprintWeftMath/Phase4/Phase4_A_TemporalWeftNetwork.lean`

### A.1 既存ネットワーク表現の比較と Footprint 固有モデルの選択

| 表現形式 | 強み | Footprint 意味論に対する不足点 |
|---|---|---|
| Temporal Graph | 時刻付き辺の到達性を扱える | 空間距離誤差・異種移動速度・人物/端末分離・受領cutoffを表現できない |
| Multilayer Network | 人物層と端末層を分離可能 | 時間窓・共通原因故障・Blank種の区別が標準枠組みにない |
| Event Graph / Hypergraph | 多者同時遭遇・複合証拠を表現可能 | 経糸の連続時間的な到達制約（プリズム）を別途結合する必要がある |
| Factor Graph | 制約の局所結合・メッセージ伝播に適合 | 共通原因相関や受領cutoff・最悪ケース集合論保証の型付けが弱い |
| Cellular Sheaf | 制限写像と大域整合・MUC 抽出に強い | 動的時刻窓や異種速度の計量緩和を直接扱うには抽象度が高すぎる |

**採用モデル（Typed Temporal Warp–Weft Network）**:
Temporal Multilayer Graph の骨格に、計量空間上の不確かさ窓（`UncertainEncounter`, `UncertainObs`）、`EntityKind`（`person`/`device`）、`Visibility`/`EvidenceState`、`receiptTime ≤ τ`、共通原因タグ `causes : Finset C`、および 4 種の `BlankKind`（`unobserved`, `unreceived_post_cutoff`, `unidentifiable_symmetric`, `device_separated`）を統合した。

- **受領カットオフ vs 論理的時間伝播**: `cutoff_monotonicity_candidates` は、`receiptTime ≤ τ` の証拠のみを許容しつつ、許容済み証拠からイベント時刻上は過去・将来の任意時刻 `tQuery` へ双方向に制約を伝播する意味論を形式化した。**単調性の成立範囲（第2段で明記）**: この単調性は「モデル固定・クエリ固定・証拠の追加のみ（受領 cutoff の拡大）」の範囲でのみ成立する。証拠の撤回・訂正、遭遇モデルや速度上限の変更、故障予算の変更に対して単調性を主張するものではない。
- **連結性 ≠ 削減**: `counterexample_connected_network_zero_reduction` により、100% 連結でも遭遇スラック `epsDist = D` で削減 0 になることを証明。

---

## 研究 B：横糸の伝播原理と伝播限界

- **Lean 4 モジュール**: `FootprintWeftMath/Phase4/Phase4_B_GeneralPropagationLimits.lean`

### B.1 Phase 3 理想化モデルの緩和と任意長伝播定理
Phase 3 の `transitive_encounter_chain_sound`（2ホップ・同時刻・同一地点・均一速度）を、任意長チェーン `WeftChain` へ一般化した（`arbitrary_chain_propagation_sound`）：
- 各主体の異種速度上限 $v_{\max}(e)$、
- 遭遇距離誤差 $\varepsilon_i$（BLE RSSI 等）、
- 遭遇時間窓 $[t_{\mathrm{lo}}, t_{\mathrm{hi}}]$ の最悪時間差 `maxWindowGap`（`timeDiff_le_maxWindowGap`）、
- 公開観測の空間半径 $r_{\mathrm{obs}}$ と時間窓 $[t^{\mathrm{obs}}_{\mathrm{lo}}, t^{\mathrm{obs}}_{\mathrm{hi}}]$。

これにより、$L$ ホップ伝播時の累積半径は正確に加法膨張する：
$$R(\text{chain}) = \sum_{i=1}^{L} \bigl(v_{\max}(e_i)\cdot \Delta t_i + \varepsilon_i\bigr) + v_{\max}(e_{\mathrm{end}})\cdot \Delta t_{\mathrm{obs}} + r_{\mathrm{obs}}$$

### B.2 単一最良経路 vs 多経路共通部分 vs 厳密オラクル
- **`multipath_intersection_sound`**: 複数経路の距離球の共通部分 $B_1 \cap B_2$ は健全に候補を絞り込む。
- **`witness_shortest_path_not_optimal_candidate_set`**: 空間境界や複数経路の交差により、**伝播半径最小（あるいはホップ数最小）の単一経路が最小候補集合を与えるとは限らない**ことを証明（`Fin 7` 上で半径 2 の中心球は 5 候補残すが、半径 3 の境界球は 4 候補、半径 3 の 2 球の交差は 1 候補のみ）。
- **Exp 1 厳密オラクル検証**: `DirectOnly`（6候補）→ `SingleBestPath`（3候補）→ `MultiPathIntersection`（1候補 == `ExactOracle`、誤除外 0）。
- **Person–Device 分離**: `counterexample_device_separation_breaks_chain` により、分離端末経由の伝播が真値を誤除外することを証明。

---

## 研究 C・G：相転移の慎重な検証、8トポロジー比較、および理論限界

- **Lean 4 モジュール**: `FootprintWeftMath/Phase4/Phase4_C_PercolationAndLimits.lean`

### C.1 先行研究との位置づけ
Erdős–Rényi ランダムグラフの巨大連結成分相転移（$d_c = 1$）、Percolation Theory、Temporal Percolation、Network Observability、Bootstrap Percolation は、いずれも**連結性・到達性**を秩序変数とする。しかし Footprint の本質的秩序変数は「連結率」ではなく **有効候補削減率（Effective Candidate Reduction Rate）** である。

### C.2 実験結果（Exp 2・Exp 3）と陰性結果の保存
1. **8トポロジー比較（Exp 2、同一横糸予算 $N=48, |E|\le 72$、誤除外全 0）**:
   - `random_er`: 連結 96.7% / 全体削減 **73.5%** / 直接未観測者削減 **70.1%**
   - `grid_geo`: 連結 100.0% / 全体削減 **70.6%** / 未観測者削減 **66.9%**
   - `scale_free`: 連結 82.9% / 全体削減 **68.6%** / 未観測者削減 **64.5%**
   - `community_clustered`: 連結 92.5% / 全体削減 **68.1%** / 未観測者削減 **64.0%**
   - `time_varying_burst`: 連結 **97.1%**（`random_er` より高い！）なのに全体削減 **61.5%** / 未観測者削減 **56.4%**（時刻ずれによるスラック膨張）
   - `mobility_generated`: 連結 62.1% / 有効伝播 91.7% / 全体削減 **61.5%** / 未観測者削減 **56.4%**
   - `small_world`: 連結 87.1% / 全体削減 **51.6%** / 未観測者削減 **45.1%**
   - `disaster_outage`: 連結 45.8% / 全体削減 **35.1%** / 未観測者削減 **26.3%**
2. **密度掃引と有限サイズスケーリング（Exp 3、$N=30, 60, 120$）**:
   - **タイトな時間スラック**: $N=120$ で平均次数 $d: 1.0 \to 2.0$ にかけて `TightRed` が `26.8% → 58.4%` と急上昇し、$d=8.0$ で `86.5%` に達する。ただし $N=30, 60, 120$ の比較は有限サイズでの急峻な立ち上がりを示すに留まり、熱力学極限 $N \to \infty$ での数学的相転移を主張する根拠としては不十分（仮説・観測傾向として記録）。
   - **緩い時間スラック（重要陰性結果）**: $N=120$ で連結率が **100.0%**（$d=6, 8$）に達しても、`LooseRed` は **13.8%〜16.0%** に張り付き、直接観測のみの $d=0$（8.8%）からほとんど向上しない。`propagation_horizon_trivial_ball` および `witness_connected_giant_component_zero_reduction` がこの現象の厳密な数理的理由を与える。
3. **感度分析（追加実験 Exp 8、第2段）**: Exp 3 は 3 シード・平均のみだったため、10 シードで反復し標準偏差・最小最大・中央値を記録した（データ: `poc_phase4_additional_deterministic.json`、`exp8_density_sensitivity`。シード生成方法が Exp 3 と異なるため絶対値は一致しない）。
   - **急上昇の頑健性**: タイト条件（obs 10%, side 12）では $d: 1.0 \to 2.0$ の上昇（$N=120$: `25.9% ± 4.8 \to 58.1% ± 4.3`）は $N=30, 60, 120$ の全てで、10 シードを通じて再現した。ただしこれは検証した設定の範囲内での再現であり、設定外（異なる生成器・観測配置）への一般化は主張しない。
   - **急上昇が消える・弱まる条件**: 時間スラックを緩めると消える（slack/eps = 3/4 では $d: 1.0 \to 2.0$ で `10.2% \to 11.8%` とほぼ平坦）。空間直径が小さい（side 8）と弱まる（`24.0% \to 35.2%`）。観測密度 5% では絶対水準が下がる（`13.5% \to 39.1%`）。
   - **位置づけの厳密化**: これは有限サイズ系における非線形な能力向上であり、熱力学極限での数学的相転移とは厳密に区別する。秩序変数は連結率ではなく有効伝播ホライズン内の削減率であり、急上昇の有無はスラック・直径・観測密度に条件付けられる。
