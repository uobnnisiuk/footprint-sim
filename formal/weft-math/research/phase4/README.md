# Footprint 先端数理研究 Phase 4：横糸ネットワークの創発的推論能力と情報伝播の研究

- **ベースコミット**: `9e5ebb1`（`origin/main`、PR #194 マージ済み：144宣言・`sorryAx` 0・独自公理 0）
- **研究ブランチ**: `research/phase4-weft-network-propagation`
- **Phase 4 新規機械検証済み宣言**: **24件**（累計 **168件**、`sorryAx` 0・独自公理 0・`Lean.ofReduceBool` 0）
  - うち 9 件は独立検証（第2段、2026-12-18）で追加した接続形式化モジュール `Phase4_G_PathCoreConnection` の宣言。経緯は `formal/weft-math/docs/independent-verification-phase4-20261218.md` を参照。
- **公理監査ログ**: `formal/weft-math/docs/axiom-audit-phase4.txt`
- **再現可能実験・PoC**（決定論データと性能計測を厳密分離・`sha256sum` バイト一致検証済み）:
  - 実験コード: `formal/weft-math/poc_phase4/run_phase4_experiments.py`
  - 決定論的結果データ: `formal/weft-math/poc_phase4/poc_phase4_deterministic.json`
  - 独立性能計測: `poc_phase4_profiling.json` は**生成物であり、本リポジトリには含めない**（実行時に PoC が再生成する。決定的結果と非決定的な計測を混在させないため、第2段で追跡対象から除外した）
  - 追加実験（独立検証第2段）: `formal/weft-math/poc_phase4/run_phase4_additional_experiments.py` ／ 決定的結果 `formal/weft-math/poc_phase4/poc_phase4_additional_deterministic.json`（Exp 7 共通原因ケース群・Exp 8 密度感度分析・Exp 9 公平なクラスター比較）
- **実験グラフ（決定論的ベクタ SVG）**:
  - ![Fig 1: Network Structure vs Search Capability](./figures/fig1_topology_comparison.svg)
  - ![Fig 2: Density Scaling & Phase Transition](./figures/fig2_density_scaling_phase_transition.svg)
  - ![Fig 3: Adoption Rate Uniform vs Clustered](./figures/fig3_adoption_rate_uniform_vs_clustered.svg)
  - ![Fig 4: Fault Amplification vs Cause-Disjoint Resilience](./figures/fig4_fault_amplification_vs_compound_ft.svg)
- **詳細ノート**:
  - 研究 A・B・C・G 詳細: [`research-A-B-C-G.md`](./research-A-B-C-G.md)
  - 研究 D・E・F 詳細: [`research-D-E-F.md`](./research-D-E-F.md)
  - オーナー向け平易な解説（11の問いへの回答）: [`owner-guide.md`](./owner-guide.md)

---

## 1. 中心結論：横糸ネットワークの潜在能力と本質的限界

1. **連結性 $\not\Rightarrow$ 捜索能力（有効伝播ホライズンの法則）**:
   静的グラフで巨大連結成分（Giant Component）が 100% に達しても、経路に沿った時空間スラック（遭遇距離誤差 $\varepsilon_i$ + 移動速度×時間差 $v_{\max}(e_i)\Delta t_i$ + 観測誤差 $r_{\mathrm{obs}}$）の総和が空間直径 $D$ に達すれば候補削減は **0%** になる（Lean 4 定理 `propagation_horizon_trivial_ball`・反例 `witness_connected_giant_component_zero_reduction`、Exp 3 陰性結果で実証）。
2. **相転移の慎重な位置づけ**:
   タイトな時間制約下では平均次数 $d \approx 1.0 \to 2.0$ 付近で急激な候補削減上昇（$N=120$ で `26.8% → 58.4%`）が観測されたが、これは**有限サイズかつ有効伝播ホライズン内での急峻な立ち上がり**であり、時間スラックが緩い領域では $d=8$・連結率 100% でも `16.0%` に留まるため、「任意の横糸ネットワークで普遍的に捜索能力相転移が起きる」という主張は**反証（否定）**された。
3. **普及率の $p^2$ ボトルネックと、条件付きのクラスター普及の優位**:
   ランダム均一普及では 2 者がともに利用者である遭遇が $p^2$ でしか記録されないため、普及率 20% でも全体削減率は `15.8%`（直接観測のみの `14.5%` とほぼ同等）に留まる。一方、家族・職場・地域などの**クラスター単位で普及**した場合、同じ 20% 普及でも全体 `25.9%`、**普及コミュニティ内の利用者に対しては `75.0%`** の候補削減を達成した（Exp 4。均一普及側の利用者限定削減率は `25.7%` であり、全体削減率 `15.8%` とは分母が異なる）。ただし Exp 4 はモードごとに異なる世界を生成しており比較に交絡があったため、第2段で同一世界・同一観測条件で全モードを比較する Exp 9 を追加した。Exp 9 でも接触構造と整合したクラスター普及は利用者・未観測者の双方で最良だったが、**公開観測から遠い集団への集中普及では利用者の削減率が全普及率で `0.0%` となり均一普及より明確に不利**であり、接触構造と整合しないクラスターや複数コミュニティへの分散普及も条件によっては均一普及を下回った。クラスター普及の優位は無条件ではない（詳細は research-D-E-F.md の D.2）。いずれも合成モデル上の条件付き傾向であり、現実の普遍的必要普及率を断定するものではない。
4. **連結性による誤証拠増幅と「辺素 $\neq$ 原因素」の決定的証明**:
   $k=1$ の共通原因誤証拠（同一故障原因を共有する 2 件の誤観測）が存在するとき、無防備な $k=0$ 伝播は連結密度が上がると誤除外率が **`17.8% → 91.7%` へ爆発**する。さらに **辺素な 2 経路を要求しても誤除外率は `3.3% → 43.9%` に達する**（Lean 4 反例 `counterexample_edge_disjoint_paths_share_cause`）。Phase 3/4 の**原因素複合コアパッキング（`CompoundFTCert`）**のみが、Exp 6 の合成実験の範囲（共通原因 1 件・原因タグ完全・予算内）では全密度で **誤除外 0.0%** を維持しながら安全削減率を `16.7% → 89.9%` へ向上させた（Exp 6）。ただしこれは一般的な安全性の証明ではない。保証は `CompoundCheckerContract` の健全性を前提とする条件付きのものであり、第2段の追加実験 Exp 7 では、**原因タグが欠落（依存過小評価）した場合は誤除外 `0.56%`、故障予算 k を超過した場合は誤除外 `61.1%`（k=1）が発生し、予算を k=2 に上げると 0.0% に戻る**ことを確認した。保証条件の内側（単一共通原因・タグ完全）では時刻同期障害・単一起点故障・中継器共有のいずれでも誤除外 0.0% だった。なお Exp 6 / Exp 7 の上記数値は標準実行（主体あたり保持上限 10 球）の値であり、保持上限を外した感度測定では無防備・辺素の誤除外はさらに大きくなる（次数 8 でいずれも 100.0%、Exp 7 の予算超過は 91.1%。詳細は research-D-E-F.md の F.2 / F.3 の感度測定）。感度測定は専用スクリプト `poc_phase4/run_phase4_cap_sensitivity.py` で再現でき、決定的な結果は `poc_phase4/poc_phase4_cap_sensitivity_deterministic.json` に収録されている。ただし上限なし測定も、各方式の候補評価に残る原因集合ベースの枝刈りのため、全経路を完全に保持した厳密解とは区別する。

---

## 2. 厳密な認識論的区分（Phase 4 全24件の Lean 4 機械検証済み宣言）

| 区分 | モジュール | Lean 4 宣言名 | 内容と位置づけ |
|---|---|---|---|
| **Footprint独自拡張** | `Phase4_A` | `cutoff_monotonicity_candidates` | 受領カットオフ $\tau_1 \le \tau_2$ に対する候補集合の単調縮小性（受領cutoffと論理的過去・将来伝播の厳密分離） |
| **新規反例・証人** | `Phase4_A` | `counterexample_connected_network_zero_reduction` | 100%連結な経糸・横糸ネットワークでも遭遇距離スラックが空間直径に達すると候補削減が 0 になる反例 |
| **新規命題・定理** | `Phase4_B` | `timeDiff_le_maxWindowGap` | 不確かな時間窓 $[lo_1, hi_1], [lo_2, hi_2]$ 間の最悪時間差上界 |
| **新規命題・定理** | `Phase4_B` | `arbitrary_chain_propagation_sound` | Phase 3 `transitive_encounter_chain_sound` の**任意長・異種速度 $v_{\max}(e)$・遭遇距離誤差・時間窓誤差・観測誤差**への完全一般化 |
| **Footprint独自拡張** | `Phase4_B` | `multipath_intersection_sound` | 複数伝播経路から得られる距離球の共通部分 $B_1 \cap B_2$ の健全性 |
| **新規反例・証人** | `Phase4_B` | `witness_shortest_path_not_optimal_candidate_set` | 最小半径・最短ホップ経路（半径 2 で 5 候補残存）より、大半径 2 経路の共通部分（半径 3×2 で 1 候補残存）や境界寄り経路（4 候補）の方が候補集合が真に小さい反例 |
| **新規反例・証人** | `Phase4_B` | `counterexample_device_separation_breaks_chain` | 人物と分離した端末を経由した無検査伝播が人物の真値を誤除外する反例 |
| **新規命題・定理** | `Phase4_C` | `propagation_horizon_trivial_ball` | 空間直径 $D \le \mathrm{rad}$ で伝播球が全空間 `Set.univ`（削減 0）に退化する有効伝播ホライズン定理 |
| **新規反例・証人** | `Phase4_C` | `witness_connected_giant_component_zero_reduction` | 100% 巨大連結成分（4 頂点連結パス）でありながら累積時間スラック $= D$ のため削減 0 となる反例 |
| **新規反例・証人** | `Phase4_C` | `witness_bridge_weft_multi_entity_jump` | 2 つの到達球の基数（半径 0 で 1 候補・半径 1 で 2 候補）と、その補集合の合計が 11 単位になることの証人。到達した球の小ささが削減量を決める最小例であり、横糸 1 本の追加前後の限界効果そのものの証明ではない |
| **新規反例・証人** | `Phase4_E` | `witness_centrality_fails_to_explain_weft_value` | 既観測クラスタ内の高次数冗長辺が限界価値 0 である一方、周縁のブリッジ横糸が価値 5 を持つ反例 |
| **新規反例・証人** | `Phase4_E` | `witness_superadditive_weft_pair_intersection` | 単体では各削減 0 の 2 本の横糸が結合して初めて 1 単位を除外する超加法的横糸ペアの証人 |
| **新規反例・証人** | `Phase4_F` | `counterexample_single_fault_propagates_to_distant_target` | 1 件の誤観測が正当な遭遇連鎖を経由して遠方の対象人物の真値を誤除外する誤情報増幅反例 |
| **新規反例・証人** | `Phase4_F` | `counterexample_edge_disjoint_paths_share_cause` | **完全に辺素（`Disjoint P1 P2`）な 2 経路**が単一の共通原因を共有し、1 故障で同時に崩壊する反例（Menger 定理型の辺素性 $\not\Rightarrow$ 共通原因耐性） |
| **Footprint独自拡張** | `Phase4_F` | `network_cause_disjoint_paths_sound` | ネットワーク伝播経路を Phase 3 `CompoundFTCert` へ接続する入口の定理。受理された証明書からの除外の健全性は `verifyCompoundFTCert` の受理を前提とする**条件付き**保証（前提は下記「境界の明示」参照）。経路→コア接続そのものの形式化は第2段で `Phase4_G` に追加した |

| **新規命題・定理** | `Phase4_G` | `evidenceCauses` / `mem_evidenceCauses` / `cause_of_origin_mem` / `evidenceCauses_mono` | （第2段追加）伝播経路の依存証拠集合と、その全登録原因の集合 `evidenceCauses CM K` の構成。起点の公開観測を含む全証拠の原因を含むこと、証拠の追加で原因集合が縮まないことを証明 |
| **新規命題・定理** | `Phase4_G` | `pairwiseCoreCauseDisjoint_iff_evidenceCauses` | （第2段追加）複数経路間の原因素性が「全原因集合どうしの素性」と同値であることの判定 |
| **新規命題・定理** | `Phase4_G` | `path_cores_connection_accepted` / `path_cores_connection_sound` | （第2段追加）原因集合を過小評価しない（コアが全原因集合を含む）場合に、組立証明書が `verifyCompoundFTCert` に受理され、Phase 3 の条件付き保証へ健全に接続すること |
| **新規反例・証人** | `Phase4_G` | `counterexample_truncated_cores_fake_disjointness` | （第2段追加）原因集合を切り捨てたコアでは、実際には共通原因を共有する経路対が「原因素」に見えてしまう反例（過小評価の危険の形式化） |
| **新規反例・証人** | `Phase4_G` | `counterexample_device_separation_breaks_chain_strengthened` / `witness_bridge_weft_multi_entity_jump_strengthened` | （第2段追加）Phase 4 B/C の弱い証人 2 件の強化版：端末分離反例は「端末側で実際に実現される連鎖が存在し、その結論を人物へ誤適用すると真位置が除外される」ことまで、ブリッジ証人は「2 つの球が実際に実現される連鎖から生じる」ことまで証明を届かせた（ただし横糸追加前後の限界削減の比較は形式化していない） |

### 境界の明示（誠実な制限事項）
- **Lean と PoC の対応境界**: Lean 4 は数理モデル上の健全性定理・反例を検証しており、Python PoC 実装そのもののコード等価性証明は未実施である。
- **現行 .NET Footprint との比較境界**: 本実験は独立した合成ベンチマークであり、現行 .NET 本番実装との直接実行比較は行っていない。
- **モデル外の真値**: 速度上限 $v_{\max}$ や共通原因グラフ $CM$ の仮定自体が実世界で破れた場合、安全性は保証されない。
- **ソルバ独立性 ≠ 無前提の保証**: 「どの検証器でも受理される」という性質と「前提なしに安全である」ことは異なる。複合証明書の保証は `CompoundCheckerContract` の健全性（具体チェッカーが契約どおり正しいこと）を前提とし、その具体実装の健全性自体は証明されていない。
- **合成実験の 0% は証明ではない**: Exp 6 / Exp 7 の誤除外 0.0% は合成モデル上の実験結果であり、一般的な安全性の証明ではない。原因モデルの過小評価・故障予算の超過・世界モデル（`ValidWorld`）違反はいずれも保証の外であり、Exp 7 ではその場合に実際に誤除外が発生することを記録した。
- **cutoff 単調性の成立範囲**: `cutoff_monotonicity_candidates` の単調性は「モデル固定・クエリ固定・証拠の追加のみ」の範囲で成立する。証拠の撤回・訂正、モデル変更、故障予算の変更に対して単調性を主張するものではない。
- **PoC 伝播の枝刈り（支配関係）と保持上限**: `propagate_multipath_balls` の支配関係は 2026-12-18 に修正済みである（PR #195 の自動レビュー P2 への対応。当初の実装は状態 `(主体, 時間窓)` ごとに最小半径のみを保持し、ホップ数を支配関係に含めなかったため、有効な経路が存在しても球が届かない場合があった）。現在の支配は、同一状態キー内で「半径 ≤ かつホップ数 ≤ かつ証拠集合 ⊆」を満たす状態による場合に限って破棄するパレート保持であり、出力球も観測・主体ごとに（半径・ホップ数・原因集合）のパレートフロンティアを保持する。証拠集合の包含を条件に含めるため、既に使った横糸の違いで継続可能性が異なる状態や、原因集合の異なる代替球は失われない。小規模問題では全経路列挙の参照実装とフロンティア・候補集合が一致することを回帰試験（`poc_phase4/test_propagation_dominance.py`）で確認している（一致の範囲：評価モードは無防備 k=0 と原因素 FT の k=0,1,2 で、辺素方式は含まない。比較は保持上限を事実上無制限にした条件で行い、参照実装は許容判定・時間窓ギャップ等の基礎部品を被試験実装と共有する）。**ただし完全性は以下の上限の内側でのみ主張する**：(i) 探索深さの上限 `max_hops`、(ii) 主体あたりの球の保持上限 `max_balls_per_node`（既定 8。Exp 6 / Exp 7 は 10 を明示指定）。保持上限は実際に効いている：修正後の伝播では上限超過が全実験を通じて 10,169 回発生した（検証側の計装実行による実測。上限前のフロンティアは最大で約 1,955 球）。上限は観測をまたいで主体ごとに最小半径順で適用されるため、半径の小さい球が枠を占め、原因・証拠の多様な球が落ちる。このため多様性に依存する量（辺素方式の誤除外率、FT の削減率など）は上限によって押し下げられ、削減率・誤除外率の解釈は保持条件とセットである。Exp 6 / Exp 7 については上限なしの感度測定を併記し（research-D-E-F.md の F.2 / F.3）、その再現手順と決定的結果を `poc_phase4/run_phase4_cap_sensitivity.py` / `poc_phase4_cap_sensitivity_deterministic.json` として成果物化した。なお上限なし測定でも、方式ごとの候補評価における原因集合ベースの選択・枝刈り（辺素方式の原因素パッキング等）と `max_hops` の上限は残るため、全経路を完全に保持した厳密解とは区別すること：伝播フロンティアに忠実な測定では、無防備・辺素方式の誤除外は標準実行の値よりさらに大きく、原因素 FT の誤除外 0.0% は上限の有無によらず不変だった。なお Exp 1〜9 の数値はこの修正後の伝播で再計測した値であり、修正前後および保持条件による差分は検証記録の追記に残している。
- **未形式化の接続**: `WeftChain` のホップは証拠 ID を保持しないため、幾何的な連鎖から依存証拠集合を抽出する手続きは Lean の外にある。`Phase4_G` は証拠集合が与えられた後の接続を形式化したものであり、この抽出ステップと、モデル内での依存関係の完全性をもって現実世界の原因モデルの完全性とみなしてはならない。

---

## 3. 研究結果と Footprint 実装・設計提案の分離

### A. 確立された研究結果（理論・実験）
- 連結性ではなく「有効伝播ホライズン $R(\text{path}) < D$ 内の多経路共通部分」が候補削減を決める。
- ランダム均一普及は $p^2$ の壁に阻まれるが、接触構造と整合したコミュニティ単位の局所普及は低全体普及率でも普及圏内で高い削減効果を発揮する。一方、観測から遠い集団への集中など、普及の置き方によっては均一普及より不利になる（Exp 9）。
- 無防備なネットワーク伝播や単なる辺素 2 経路チェックは共通原因誤証拠で崩壊する。

### B. 実装・設計への還元提案（現行 .NET コード非変更・将来検討事項）
1. **普及戦略**: 薄い全国均一普及よりも、**家族・学校・職場・地域コミュニティ単位のクラスター導入**を優先することで、初期段階から実用的な横糸伝播効果を得やすい。ただしこれは接触構造と整合し公開観測に届く範囲への導入の場合であり、観測から遠い集団への集中は逆効果になり得る（Exp 9）。
2. **推論アーキテクチャ**: 経路探索は「最短 1 経路」ではなく「**異なる観測・異なる原因からの複数経路の共通部分**」を保持し、Phase 3/4 の `verifyCompoundFTCert`（原因素 $k+1$ 経路検証）を通過した除外のみを採用する。
3. **時間鮮度と伝播打ち切り**: 累積スラックが空間直径 $D$ に近づいた経路（$R \ge D$）は即座に伝播を打ち切る（安全性を一切損なわない計算量削減）。
