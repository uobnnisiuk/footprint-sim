# footprint-sim 構造マップ（PoC版）

- 対象: uobnnisiuk/footprint-sim **main @ dda4875419f1a6f5031fa491f80a5962d33e1fd4**（2026-11-26, PR #187 merge）
- 生成: 機械的抽出（extract.py）＋ FlashNext（EVO-X3, qwen3.8-flash-next-iq3_s）による意味整理。生成物は実ファイルでサンプル検証済み（検証結果は EVALUATION.md）
- 凡例: [事実]＝資料に直接記載・機械的に確認可能、[推測]＝名前・構造からの解釈
- 注意: 本マップは読み取り専用の整理であり、設計判断・変更提案は含まない
- 履歴: 第1〜3部は 2026-12-01 の PoC で生成（対象 commit は上記）。第4部（Issue/PR対応）を 2026-12-02 に追加。2026-12-04 に敵対レビュー AR-111（PR #189 コメント 7320494484）への修正を反映（第4部 PR 表の機械実績化と推測の別欄隔離、#65/#188 行への所在コードと未決指摘 ID の記載、第3部観点1の訂正、第1部の依存展開と型の所在訂正）
- 根拠ファイルについての注記: 本文で根拠として引用される `slice_src.md`、`slice_condition_excerpt.md`、`slice_docs_refs.md`、`slice_filelist.md`、`prs_files.md`、`prs_merged.md`、`issues_open.md`、`extract.py`、`EVALUATION.md` は生成作業フォルダの資料であり、本リポジトリには含まれない。[事実] の検証は、本文に挙げた実ファイルパス（リポジトリ内）と、第4部の「PR→変更ファイル実績（機械取得）」表および GitHub API の変更ファイル実績で行うこと


# 第1部 モジュール役割マップ（FlashNext T1）

---

# FootprintSim.Core モジュール役割マップ

## 1. Evaluation (FootprintSim.Evaluation)
**役割:**
シミュレーション結果の評価・集計を行う層です。戦略ごとの候補領域の正解率（containment）、ペア比較（paired delta）、制約適用の効果測定、および観測アブレーション実験などの評価ロジックを実装します [事実] `architecture.md` "6. Evaluator and aggregate" 参照
評価結果をJSON/CSV等の出力形式に整形するWriter群も含まれます [事実] `src/FootprintSim.Core/Evaluation/*OutputWriter.cs` の存在

**主要な型:**
1. `BatchEvaluationRunner` (class) - 複数シナリオのバッチ評価実行エンジン [事実] `src/FootprintSim.Core/Evaluation/BatchEvaluation.cs`
2. `PerRunEvaluator` (class) - 単一ランの評価指標計算（真値との比較）。所在は名前空間 `FootprintSim.Evaluation.Truth`（`GroundTruthEvaluation.cs:5`）であり、`FootprintSim.Evaluation` の型ではない [事実] `src/FootprintSim.Core/Evaluation/GroundTruthEvaluation.cs`
3. `CausalTracingEvaluationBuilder` (class) - Causal Tracing戦略の結果評価とレポート生成 [事実] `src/FootprintSim.Core/Evaluation/CausalTracingEvaluation.cs`
4. `PastStateReconstructionEvaluationBuilder` (class) - 過去状態再構成の評価とスコアリング [事実] `src/FootprintSim.Core/Evaluation/PastStateReconstructionEvaluation.cs`
5. `SearchStrategyRegistry` (class) - 検索戦略の登録と解決 [事実] `src/FootprintSim.Core/Evaluation/SearchStrategies.cs`

**他モジュールへの依存:**
- `FootprintSim.Evaluation.Truth`, `FootprintSim.Events`, `FootprintSim.Evidence`, `FootprintSim.Hazards`, `FootprintSim.Inference`, `FootprintSim.Inference.Derivation`, `FootprintSim.Inference.PastStates`, `FootprintSim.Inference.SearchProjection`, `FootprintSim.Interactions`, `FootprintSim.Interactions.CandidateWarps`, `FootprintSim.Interactions.Tracing`, `FootprintSim.Model`, `FootprintSim.Scenarios`, `FootprintSim.Serialization`, `FootprintSim.Simulation`, `FootprintSim.Telemetry` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Evaluation/...` [事実]
- 名前空間: `FootprintSim.Evaluation` [事実]
- アーキテクチャ: "Evaluator and aggregate" セクションで、戦略結果確定後に真値を受け取る役割と記載 [事実]

---

## 2. Evaluation.Truth (FootprintSim.Evaluation.Truth)
**役割:**
評価専用であり、推論入力には渡されない「正解（Ground Truth）」データおよびその評価コンテキストを閉じ込めた層です。真値型の露出を防ぐ境界として機能します [事実] `architecture.md` "Trust boundary" 参照

**主要な型:**
1. `GroundTruthEvaluationContext` (record) - 評価時にのみ利用可能な正解データセット [事実] `src/FootprintSim.Core/Evaluation/GroundTruthEvaluation.cs`
2. `PastStateTruthEvaluation` (record) - 過去状態再構成の正解評価結果 [事実] `src/FootprintSim.Core/Evaluation/Truth/PastStateTruthEvaluation.cs`
3. `GuidanceMetrics` - 検索ガイダンスに関する評価指標。ただし `PerRunEvaluator` 内の `private sealed record`（`GroundTruthEvaluation.cs:451`）であり、「主要な型」ではない（内部の指標型） [事実] `src/FootprintSim.Core/Evaluation/GroundTruthEvaluation.cs`

**他モジュールへの依存:**
- `FootprintSim.Evidence`, `FootprintSim.Interactions.CandidateWarps`, `FootprintSim.Scenarios` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Evaluation/Truth/...` [事実]
- アーキテクチャ: "評価時の真値は`FootprintSim.Evaluation.Truth`に閉じ、truth型をstrategy inputへ追加しません。" と明記 [事実]

---

## 3. Events (FootprintSim.Events)
**役割:**
シミュレーション中の「真のイベント（Truth）」およびライフサイクルイベントの定義です。移動種別（voluntary, hazardDriven等）やイベントIDなどのメタデータを含みます [事実] `model.md` "Event and time" 参照

**主要な型:**
1. `SimulationEvent` (record) - シミュレーションで発生した基本的な真実のイベント [事実] `src/FootprintSim.Core/Events/SimulationEvent.cs`
2. `EventKind` (enum) - イベントの種類分類 [事実] `src/FootprintSim.Core/Events/SimulationEvent.cs`
3. `MovementKind` (enum) - 移動のカテゴリ（voluntary, carrier等） [事実] `src/FootprintSim.Core/Events/SimulationEvent.cs`

**他モジュールへの依存:**
- `FootprintSim.Model` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Events/SimulationEvent.cs` [事実]
- モデルドキュメント: "イベントの `movementKind` は次を区別します..." と記載 [事実]

---

## 4. Evidence (FootprintSim.Evidence)
**役割:**
外部へ公開される「観測（Observation）」および証拠記録の契約定義です。真値から独立したevidence state、publicPayloadなどを持ちます [事実] `architecture.md` "2. Observation generator" 参照

**主要な型:**
1. `ObservationRecord` (record) - 公開される単一の観測記録 [事実] `src/FootprintSim.Core/Evidence/ObservationContracts.cs`
2. `EvidenceState` (enum) - 証拠の確信度（Confirmed, Uncertain等） [事実] `src/FootprintSim.Core/Evidence/ObservationContracts.cs`
3. `DeviceHeldInteractionRecord` (record) - デバイスが保持するインタラクション記録 [事実] `src/FootprintSim.Core/Evidence/DeviceHeldInteractionRecord.cs`

**他モジュールへの依存:**
- `FootprintSim.Interactions`, `FootprintSim.Model` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- アーキテクチャ: "`ObservationRecord` は観測方針に明記した evidence type ... だけで構築します。truth event の subject... は暗黙コピーしません。" と記載 [事実]
- ファイルパス: `src/FootprintSim.Core/Evidence/ObservationContracts.cs` [事実]

---

## 5. Hazards (FootprintSim.Hazards)
**役割:**
災害（Hazard）の定義、確率的な伝播ロジック、および公開可能な「ハザードエンベロープ」の生成を行う層です。真の経路とは別に、外部へ公開される可能性のある領域や時間幅を提供します [事実] `architecture.md` "1. World and hazard engine" 参照

**主要な型:**
1. `StochasticHazardPropagator` (class) - ハザードの確率的伝播シミュレーション実行体 [事実] `src/FootprintSim.Core/Hazards/StochasticHazardPropagator.cs`
2. `PublicHazardEnvelope` (record) - 公開可能なハザード到達領域・時間幅等の情報 [事実] `src/FootprintSim.Core/Hazards/HazardContracts.cs`
3. `HazardNodeDefinition` (class) - ハザード伝播グラフのノード定義 [事実] `src/FootprintSim.Core/Hazards/HazardContracts.cs`

**他モジュールへの依存:**
- `FootprintSim.Events`, `FootprintSim.Model`, `FootprintSim.Scenarios`, `FootprintSim.Simulation` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- アーキテクチャ: "`PublicHazardEnvelopeBuilder`は同じscenario定義から公開可能なbranch、到達region... だけを生成します。" と記載 [事実]
- ファイルパス: `src/FootprintSim.Core/Hazards/...` [事実]

---

## 6. Inference (FootprintSim.Inference)
**役割:**
推論境界（IRescueInference）および基本的な検索戦略の実装を含む層です。公開された証拠とハザードエンベロープのみを用いて、候補領域や検索優先順位を生成します [事実] `architecture.md` "4. Footprint/EBPC inference boundary" 参照

**主要な型:**
1. `IRescueInference` (interface) - 推論エンジンへのインターフェース [事実] `src/FootprintSim.Core/Inference/RescueInference.cs`
2. `BasicRescueInference` (class) - 基準となる推論実装 [事実] `src/FootprintSim.Core/Inference/RescueInference.cs`
3. `SearchStrategyResult` (record) - 検索戦略の実行結果（候補領域等） [事実] `src/FootprintSim.Core/Evaluation/SearchStrategyContracts.cs` ※Evaluation名前空間だがInferenceの出力契約として参照されるため、推論境界の一部と解釈。ただし定義場所はEvaluation。

**他モジュールへの依存:**
- `FootprintSim.Evidence`, `FootprintSim.Hazards`, `FootprintSim.Interactions`, `FootprintSim.Interactions.CandidateWarps`, `FootprintSim.Model` [事実] `slice_src.md` "Namespace dependency edges"（`Interactions*` は機械抽出の名前空間依存辺で展開。`Interactions.Truth` は含まない）

**根拠:**
- アーキテクチャ: "`IRescueInference.Infer` が受け取れるのは `RescueContext` と `ObservationSet` だけです。" と記載 [事実]
- ファイルパス: `src/FootprintSim.Core/Inference/RescueInference.cs` [事実]

---

## 7. Inference.Derivation (FootprintSim.Inference.Derivation)
**役割:**
観測データ（Observation）から、推論に使用可能な制約（Constraint）や候補状態を導出する層です。位置、時間、関係性などの制約を生成します [事実] `architecture.md` "3. Causal interaction representation" 参照

**主要な型:**
1. `LocationObservationDerivedConstraint` (record) - 位置観測から導出された制約 [事実] `src/FootprintSim.Core/Inference/Derivation/LocationObservationConstraintDerivationContracts.cs`
2. `ObservedRegionLocationConstraintDeriver` (class) - 観測領域からの位置制約導出器 [事実] `src/FootprintSim.Core/Inference/Derivation/ObservedRegionLocationConstraintDeriver.cs`
3. `EncounterParticipantLocationConstraintDeriver` (class) - 遭遇参加者の位置制約導出器 [事実] `src/FootprintSim.Core/Inference/Derivation/EncounterParticipantLocationConstraintDeriver.cs`

**他モジュールへの依存:**
- `FootprintSim.Evidence`, `FootprintSim.Inference.PastStates`, `FootprintSim.Interactions`, `FootprintSim.Interactions.CandidateWarps` [事実] `slice_src.md` "Namespace dependency edges"（`Interactions*` は機械抽出の名前空間依存辺で展開。`Interactions.Truth` は含まない）

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Inference/Derivation/...` [事実]
- アーキテクチャ: "`CrossThreadConstraint`はobservationだけから導出され..." と記載 [事実]

---

## 8. Inference.PastStates (FootprintSim.Inference.PastStates)
**役割:**
現在の公開証拠に基づき、過去の状態（Past State）を再構成するロジックを提供します。候補生成と検証を行うReconstructorを含みます [事実] `architecture.md` "M1-Eの`PastStateReconstructor`は..." 参照

**主要な型:**
1. `PastStateReconstructor` (class) - 過去状態再構成の実行エンジン [事実] `src/FootprintSim.Core/Inference/PastStates/PastStateReconstructor.cs`
2. `PastStateCandidateDisposition` (enum) - 候補の処遇（採用/棄却等） [事実] `src/FootprintSim.Core/Inference/PastStates/PastStateReconstructionContracts.cs`
3. `TemporalSlice` (record) - 時間スライス単位の状態情報 [事実] `src/FootprintSim.Core/Inference/PastStates/PastStateReconstructor.cs`

**他モジュールへの依存:**
- `FootprintSim.Evidence`, `FootprintSim.Hazards`, `FootprintSim.Interactions`, `FootprintSim.Interactions.CandidateWarps`, `FootprintSim.Interactions.Tracing` [事実] `slice_src.md` "Namespace dependency edges"（`Interactions*` は機械抽出の名前空間依存辺で展開。`Interactions.Truth` は含まない）

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Inference/PastStates/...` [事実]
- アーキテクチャ: "`PastStateReconstructor`は、target entity/window/cutoffを持つ`PastStateQuery`と... public observation... だけを受け取ります。" と記載 [事実]

---

## 9. Inference.SearchProjection (FootprintSim.Inference.SearchProjection)
**役割:**
検索戦略のために、公開された遷移モデルや領域射影（Projection）を生成・管理する層です。有限な公開エッジから検索空間を構築します [推測] `PublicSearchProjection`等の命名から

**主要な型:**
1. `PublicSearchProjectionResult` (record) - 公開検索投影の結果 [事実] `src/FootprintSim.Core/Inference/SearchProjection/PublicSearchProjection.cs`
2. `FinitePublicTransitionProducer` (class) - 有限な公開遷移の生成器 [事実] `src/FootprintSim.Core/Inference/SearchProjection/FinitePublicTransitionProducer.cs`
3. `ActionSupportProjection` (record) - アクション支援のための投影情報 [事実] `src/FootprintSim.Core/Inference/SearchProjection/PublicSearchProjection.cs`

**他モジュールへの依存:**
- `FootprintSim.Inference.PastStates` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Inference/SearchProjection/...` [事実]
- 名前空間: `FootprintSim.Inference.SearchProjection` [事実]

---

## 10. Interactions (FootprintSim.Interactions)
**役割:**
エンティティ間のインタラクション（遭遇、関係など）のプリミティブ定義および、観測から導出された「クロススレッド制約」の定義です。真実のOccurrenceとは分離されたevidence-sideの表現を含みます [事実] `architecture.md` "3. Causal interaction representation" 参照

**主要な型:**
1. `InteractionObservation` (record) - インタラクションの観測記録（evidence side） [事実] `src/FootprintSim.Core/Interactions/InteractionObservation.cs`
2. `CrossThreadConstraint` (record) - 異なるスレッド（エンティティ）間の制約 [事実] `src/FootprintSim.Core/Interactions/CrossThreadConstraint.cs`
3. `InteractionRelationKind` (enum) - インタラクションの関係種類 [事実] `src/FootprintSim.Core/Interactions/InteractionPrimitives.cs`

**他モジュールへの依存:**
- `FootprintSim.Evidence` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- アーキテクチャ: "`InteractionObservation`はoccurrence objectを保持せず... `CrossThreadConstraint`はobservationだけから導出され..." と記載 [事実]
- ファイルパス: `src/FootprintSim.Core/Interactions/...` [事実]

---

## 11. Interactions.CandidateWarps (FootprintSim.Interactions.CandidateWarps)
**役割:**
検索候補となる「ワープ（Candidate Warp）」の状態定義および、制約を適用して候補状態を更新するApplicatorを含みます。制約適用の監査情報も保持します [事実] `architecture.md` "M1-C2は... `CandidateWarpSet`と... `CrossThreadConstraintApplicator`" 参照

**主要な型:**
1. `PublicCandidateWarpStateDefinition` (record) - 公開候補ワープの状態定義 [事実] `src/FootprintSim.Core/Interactions/CandidateWarps/CandidateWarpContracts.cs`
2. `CrossThreadConstraintApplicator` (class) - クロススレッド制約を候補状態に適用する処理 [事実] `src/FootprintSim.Core/Interactions/CandidateWarps/CrossThreadConstraintApplicator.cs`
3. `CandidateWarpProvenance` (record) - 候補ワープの由来情報 [事実] `src/FootprintSim.Core/Interactions/CandidateWarps/CandidateWarpContracts.cs`

**他モジュールへの依存:**
- `FootprintSim.Evidence`, `FootprintSim.Hazards` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Interactions/CandidateWarps/...` [事実]
- アーキテクチャ: "`CandidateWarpState`はregionだけでなく... provenanceを保持します。" と記載 [事実]

---

## 12. Interactions.Tracing (FootprintSim.Interactions.Tracing)
**役割:**
因果トレーシング（Causal Tracing）のための制約セットおよび、公開データのみを用いたトラバーサル実行体（Tracer）を提供します。過去・未来の整合性を追跡します [事実] `architecture.md` "M1-Dは別のpublic-only `CausalTracingConstraintSet`と`OperationalCausalTracer`" 参照

**主要な型:**
1. `OperationalCausalTracer` (class) - 公開データを用いた因果トレーシング実行体 [事実] `src/FootprintSim.Core/Interactions/Tracing/OperationalCausalTracer.cs`
2. `CausalTracingConstraintSet` (record) - トレーシング用制約セット [事実] `src/FootprintSim.Core/Interactions/Tracing/CausalTracingContracts.cs`
3. `TracingStepDisposition` (enum) - トレースステップの処遇 [事実] `src/FootprintSim.Core/Interactions/Tracing/CausalTracingContracts.cs`

**他モジュールへの依存:**
- `FootprintSim.Evidence`, `FootprintSim.Hazards`, `FootprintSim.Interactions.CandidateWarps` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Interactions/Tracing/...` [事実]
- アーキテクチャ: "`OperationalCausalTracer`は... constraint入力順をcanonical化します。" と記載 [事実]

---

## 13. Interactions.Truth (FootprintSim.Interactions.Truth)
**役割:**
シミュレーション内で実際に発生したインタラクションの「真実（Truth）」表現です。`SimulationEvent`から投影されますが、推論入力には到達不能なprivate truthです [事実] `architecture.md` "3. Causal interaction representation" 参照

**主要な型:**
1. `InteractionOccurrence` (record) - 実際のインタラクション発生（truth side） [事実] `src/FootprintSim.Core/Interactions/Truth/InteractionOccurrence.cs`
2. `InteractionOccurrenceProjector` (class) - World EventからOccurrenceへの投影処理 [事実] `src/FootprintSim.Core/Interactions/Truth/InteractionOccurrence.cs`

**他モジュールへの依存:**
- `FootprintSim.Events` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- アーキテクチャ: "`InteractionOccurrence`は... private truthです。" と記載 [事実]
- ファイルパス: `src/FootprintSim.Core/Interactions/Truth/...` [事実]

---

## 14. Model (FootprintSim.Model)
**役割:**
シミュレーションの基礎となるエンティティ（Person, Device等）、空間モデル（Region, Position）、および状態定義です。すべてのモジュールが参照する共通データ構造を提供します [事実] `model.md` "Model and scenario contract" 参照

**主要な型:**
1. `ScenarioEntities` (class) - シナリオ内のエンティティ集合 [事実] `src/FootprintSim.Core/Model/Entities.cs`
2. `RegionDefinition` (class) - 空間領域の定義 [事実] `src/FootprintSim.Core/Model/SpatialModel.cs`
3. `Position` (record) - 座標情報 [事実] `src/FootprintSim.Core/Model/SpatialModel.cs`

**他モジュールへの依存:**
- なし（コアなデータ構造であり、他のFootprintSim名前空間へ依存しない）[事実] `slice_src.md` "Namespace dependency edges" にModelからの出力エッジなし

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Model/...` [事実]
- モデルドキュメント: "`Position` は `x`、`y` ... を持ちます。" と記載 [事実]

---

## 15. Scenarios (FootprintSim.Scenarios)
**役割:**
シナリオ定義ファイルの読み込み（Loader）、検証（Validator）、および評価条件・再構成条件などのメタデータ定義です [事実] `model.md` "S0 and S1" 参照

**主要な型:**
1. `ScenarioDefinition` (class) - シナリオ全体の構造定義 [事実] `src/FootprintSim.Core/Scenarios/ScenarioDefinition.cs`
2. `ScenarioLoader` (class) - シナリオファイルの読み込み処理 [事実] `src/FootprintSim.Core/Scenarios/ScenarioLoader.cs`
3. `PastStateReconstructionDefinition` (class) - 過去状態再構成の評価条件定義 [事実] `src/FootprintSim.Core/Scenarios/ScenarioDefinition.cs`

**他モジュールへの依存:**
- `FootprintSim.Events`, `FootprintSim.Evidence`, `FootprintSim.Hazards`, `FootprintSim.Interactions`, `FootprintSim.Interactions.CandidateWarps`, `FootprintSim.Interactions.Tracing`, `FootprintSim.Model`, `FootprintSim.Serialization` [事実] `slice_src.md` "Namespace dependency edges"（`Interactions*` は機械抽出の名前空間依存辺で展開。`Interactions.Truth` は含まない）

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Scenarios/...` [事実]
- アーキテクチャ: "`Scenario + seed` から始まるフロー" と記載 [事実]

---

## 16. Serialization (FootprintSim.Serialization)
**役割:**
JSON等のデフォルト設定を提供し、データ出力の一貫性を保つためのヘルパーです。再現性のある決定的な出力を実現するために使用されます [推測] `JsonDefaults` の命名とアーキテクチャの "決定的" 記述から

**主要な型:**
1. `JsonDefaults` (class) - JSONシリアライズのデフォルト設定 [事実] `src/FootprintSim.Core/Serialization/JsonDefaults.cs`

**他モジュールへの依存:**
- なし（または標準ライブラリのみ）[推測] 名前空間エッジリストに出力なし

**根拠:**
- ファイルパス: `src/FootprintSim.Core/Serialization/JsonDefaults.cs` [事実]
- アーキテクチャ: "再現性対象JSON... は時刻や絶対パスを含まず決定的です。" と記載 [事実]

---

## 17. Simulation (FootprintSim.Simulation)
**役割:**
シミュレーションエンジン本体です。イベントの安定整列、決定論的乱数生成、およびシミュレーション実行結果（SimulationRun）の管理を行います [事実] `architecture.md` "1. World and hazard engine" 参照

**主要な型:**
1. `SimulationEngine` (class) - シミュレーション実行コア [事実] `src/FootprintSim.Core/Simulation/SimulationEngine.cs`
2. `StableRandom` (class) - 決定論的な乱数生成器 [事実] `src/FootprintSim.Core/Simulation/DeterministicRandom.cs`
3. `SimulationRun` (record) - シミュレーション実行結果の集約 [事実] `src/FootprintSim.Core/Simulation/SimulationRun.cs`

**他モジュールへの依存:**
- `FootprintSim.Events`, `FootprintSim.Evidence`, `FootprintSim.Hazards`, `FootprintSim.Interactions`, `FootprintSim.Interactions.Tracing`, `FootprintSim.Interactions.Truth`, `FootprintSim.Model`, `FootprintSim.Scenarios` [事実] `slice_src.md` "Namespace dependency edges"（`Interactions*` は機械抽出の名前空間依存辺で展開）

**根拠:**
- アーキテクチャ: "`SimulationEngine` は整数tickとscenario内の入力順を用いてイベントを安定整列します。" と記載 [事実]
- ファイルパス: `src/FootprintSim.Core/Simulation/...` [事実]

---

## 18. Telemetry (FootprintSim.Telemetry)
**役割:**
シミュレーション、推論、評価の各フェーズで生成される情報を、中性（Neutral）な形式で収集・出力する層です。Truth/Evidence/Evaluationストリームを分離して記録します [事実] `architecture.md` "Neutral telemetry boundary" 参照

**主要な型:**
1. `NeutralTelemetryCollector` (class) - テレメトリ情報の中立収集器 [事実] `src/FootprintSim.Core/Telemetry/NeutralTelemetryCollector.cs`
2. `TelemetryOutputWriter` (class) - テレメトリデータのJSONL出力 [事実] `src/FootprintSim.Core/Telemetry/TelemetryOutputWriter.cs`
3. `WorldEventTelemetryRecord` (record) - 世界イベントのテレメトリ記録 [事実] `src/FootprintSim.Core/Telemetry/TelemetryContracts.cs`

**他モジュールへの依存:**
- `FootprintSim.Evaluation`, `FootprintSim.Events`, `FootprintSim.Evidence`, `FootprintSim.Inference.PastStates`, `FootprintSim.Interactions`, `FootprintSim.Interactions.CandidateWarps`, `FootprintSim.Interactions.Tracing`, `FootprintSim.Interactions.Truth`, `FootprintSim.Scenarios`, `FootprintSim.Serialization`, `FootprintSim.Simulation` [事実] `slice_src.md` "Namespace dependency edges"（`Interactions*` は機械抽出の名前空間依存辺で展開）

**根拠:**
- アーキテクチャ: "`NeutralTelemetryCollector`はbatch実行で既に生成された情報を... 3 streamへ投影します。" と記載 [事実]
- ファイルパス: `src/FootprintSim.Core/Telemetry/...` [事実]

---

# FootprintSim.Cli モジュール役割マップ

## 19. Cli (FootprintSim.Cli)
**役割:**
コマンドラインアプリケーションのエントリポイントです。シナリオの読み込み、シミュレーション実行、評価、出力ファイル書き込みなどのワークフロー全体をオーケストレーションします [事実] `architecture.md` "CLI は... 出力" 参照

**主要な型:**
1. `CliApplication` (class) - CLIアプリケーション本体 [事実] `src/FootprintSim.Cli/CliApplication.cs`
2. `Program` (class) - エントリポイント（Mainメソッド） [事実] `src/FootprintSim.Cli/Program.cs`
3. `SeedExpressionParser` (class) - シード値のパース処理 [事実] `src/FootprintSim.Cli/CliApplication.cs`

**他モジュールへの依存:**
- `FootprintSim.Evaluation`, `FootprintSim.Hazards`, `FootprintSim.Inference`, `FootprintSim.Scenarios`, `FootprintSim.Serialization`, `FootprintSim.Simulation`, `FootprintSim.Telemetry` [事実] `slice_src.md` "Namespace dependency edges"

**根拠:**
- ファイルパス: `src/FootprintSim.Cli/...` [事実]
- アーキテクチャ: "`CLI は最終確認位置を anchor にした通常歩行半径と... 出力します。" と記載 [事実]

# 第2部 仕様―実装―テスト対応表（FlashNext T2）

### 文書と実装・テストの対応表

| 文書パス | 対応する実装（候補） | 対応するテスト（候補） | 根拠 | [事実]/[推測] |
| :--- | :--- | :--- | :--- | :--- |
| `docs/architecture.md` | `src/FootprintSim.Core/Simulation/SimulationEngine.cs`<br>`src/FootprintSim.Core/Inference/RescueInference.cs`<br>`src/FootprintSim.Core/Evaluation/SearchStrategies.cs` | なし | 見出し「1. World and hazard engine」「4. Footprint/EBPC inference boundary」「5. Rescue view and search strategies」が、それぞれ `SimulationEngine`, `RescueInference`, `SearchStrategies` のクラス名と概念的に一致する。 | [推測] |
| `docs/model.md` | `src/FootprintSim.Core/Model/SpatialModel.cs`<br>`src/FootprintSim.Core/Scenarios/ScenarioDefinition.cs` | `tests/FootprintSim.Core.Tests/SimulationContractTests.cs` | 見出し「Spatial model」「S0 and S1」が `SpatialModel` やシナリオ定義に関連する。テスト名 `SimulationContractTests` がモデル契約を検証している可能性が高い。 | [推測] |
| `docs/m0-validation-report.md` | `src/FootprintSim.Core/Evaluation/GroundTruthEvaluation.cs`<br>`src/FootprintSim.Core/Scenarios/ScenarioLoader.cs` | `tests/FootprintSim.Core.Tests/SimulationContractTests.cs` | 見出し「Ground truth」「Scenario execution」が `GroundTruthEvaluation` やシナリオ実行に関連する。 | [推測] |
| `docs/m1a-evaluation.md` | `src/FootprintSim.Core/Evaluation/BatchEvaluation.cs`<br>`src/FootprintSim.Core/Evaluation/EvaluationMetrics.cs` | `tests/FootprintSim.Core.Tests/EvaluationHarnessTests.cs` | 見出し「Batch CLI」「Per-run metric definitions」が `BatchEvaluation`, `EvaluationMetrics` と一致。テスト名 `EvaluationHarnessTests` が評価ハーネスを指す。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1b-stochastic-hazard.md` | `src/FootprintSim.Core/Hazards/StochasticHazardPropagator.cs`<br>`src/FootprintSim.Core/Hazards/HazardContracts.cs` | `tests/FootprintSim.Core.Tests/M1BTests.cs` | 見出し「Stochastic hazard propagation」がクラス名 `StochasticHazardPropagator` と一致。テストファイル名 `M1BTests` がドキュメントID `m1b` と一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1c1-interaction-model.md` | `src/FootprintSim.Core/Interactions/InteractionObservation.cs`<br>`src/FootprintSim.Core/Interactions/Truth/InteractionOccurrence.cs` | `tests/FootprintSim.Core.Tests/InteractionModelTests.cs` | 見出し「InteractionOccurrence」「InteractionObservation」がクラス名と一致。テストファイル名 `InteractionModelTests` がモデルを指す。 | [事実] (クラス名の直接対応) |
| `docs/m1c2-cross-thread-constraints.md` | `src/FootprintSim.Core/Interactions/CrossThreadConstraint.cs`<br>`src/FootprintSim.Core/Interactions/CandidateWarps/CrossThreadConstraintApplicator.cs` | `tests/FootprintSim.Core.Tests/M1C3Tests.cs` (注: M1C2専用のテストファイルは見当たらないが、M1C3は関連するweft evaluationを含む) | 見出し「CrossThreadConstraint」「CandidateWarp」がクラス名と一致。 | [事実] (クラス名の直接対応)<br>[推測] (テストの紐付け) |
| `docs/m1c3-weft-evaluation.md` | `src/FootprintSim.Core/Evaluation/WeftSearchStrategies.cs`<br>`src/FootprintSim.Core/Interactions/CandidateWarps/CrossThreadConstraintApplicator.cs` | `tests/FootprintSim.Core.Tests/M1C3Tests.cs` | 見出し「weft evaluation」が `WeftSearchStrategies` と一致。テストファイル名 `M1C3Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1d-causal-tracing.md` | `src/FootprintSim.Core/Evaluation/CausalTracingEvaluation.cs`<br>`src/FootprintSim.Core/Evaluation/CausalTracingStrategies.cs` | `tests/FootprintSim.Core.Tests/M1DTests.cs` | 見出し「Operational Causal Tracing」が `CausalTracing...` クラス群と一致。テストファイル名 `M1DTests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1e-method-composition-fix.md` | `src/FootprintSim.Core/Evaluation/PastStateReconstructionEvaluation.cs`<br>`src/FootprintSim.Core/Inference/PastStates/PastStateReconstructor.cs` | `tests/FootprintSim.Core.Tests/M1ETests.cs` | 見出し「Method A: backward traversal」が過去状態再構築 (`PastState`) に関連。テストファイル名 `M1ETests` がドキュメントIDと一致。 | [事実] (ファイル名の直接対応) |
| `docs/m1e-past-state-reconstruction.md` | `src/FootprintSim.Core/Inference/PastStates/PastStateReconstructor.cs`<br>`src/FootprintSim.Core/Evaluation/PastStateReconstructionEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1ETests.cs` | 見出し「Past-state reconstruction」がクラス名と一致。テストファイル名 `M1ETests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1e2-world-representation-validity.md` | `src/FootprintSim.Core/Evaluation/PastStateReconstructionEvaluation.cs`<br>`src/FootprintSim.Core/Evaluation/GroundTruthEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1ETests.cs` | 見出し「synthetic-world representation」が評価 (`Evaluation`) と真値 (`GroundTruth`) に関連。テスト名 `M1E...` に含まれる可能性が高いが、専用ファイルはない。 | [推測] |
| `docs/m1f-observation-ablation.md` | `src/FootprintSim.Core/Evaluation/ObservationAblationContracts.cs`<br>`src/FootprintSim.Core/Evaluation/ObservationAblationEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1FTests.cs` | 見出し「observation-family ablation」がクラス名と一致。テストファイル名 `M1FTests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f1-later-trace-field-ablation.md` | `src/FootprintSim.Core/Evaluation/LaterTraceFieldAblationContracts.cs`<br>`src/FootprintSim.Core/Evaluation/LaterTraceFieldAblationEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F1Tests.cs` | 見出し「later-trace-a field-level ablation」がクラス名と一致。テストファイル名 `M1F1Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f2-location-resolution.md` | `src/FootprintSim.Core/Evaluation/LocationResolutionContracts.cs`<br>`src/FootprintSim.Core/Evaluation/LocationResolutionEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F2Tests.cs` | 見出し「location resolution」がクラス名と一致。テストファイル名 `M1F2Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f3-time-resolution.md` | `src/FootprintSim.Core/Evaluation/TimeResolutionContracts.cs`<br>`src/FootprintSim.Core/Evaluation/TimeResolutionEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F3Tests.cs` | 見出し「observed-time resolution」がクラス名と一致。テストファイル名 `M1F3Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f4-time-transformation-audit.md` | `src/FootprintSim.Core/Evaluation/TimeResolutionContracts.cs`<br>`src/FootprintSim.Core/Inference/Derivation/ObservationConstraintDerivationContracts.cs` | なし | 見出し「observed-time to historical-constraint-time」が時間解決と制約導出に関連。専用テストファイルは見当たらない（M1F3やM1F8に含まれる可能性はあるが特定不可）。 | [推測] |
| `docs/m1f5-participant-ambiguity.md` | `src/FootprintSim.Core/Inference/Derivation/ParticipantObservationConstraintDerivationContracts.cs`<br>`src/FootprintSim.Core/Evaluation/ParticipantAmbiguityFixtureContracts.cs` | `tests/FootprintSim.Core.Tests/M1F10Tests.cs` (注: F5は監査文書だが、実装はF10/F11の契約や導出器に含まれる) | 見出し「participant-identity ambiguity」がクラス名と一致。専用テスト `M1F5Tests` は存在しない。 | [事実] (キーワードの一致)<br>[推測] (実装/テストの紐付け) |
| `docs/m1f6-relation-semantics-audit.md` | `src/FootprintSim.Core/Inference/Derivation/RelationObservationConstraintDerivationContracts.cs`<br>`src/FootprintSim.Core/Evaluation/RelationDependentFixtureContracts.cs` | なし | 見出し「relation semantics」がクラス名と一致。専用テストファイルは見当たらない。 | [事実] (キーワードの一致)<br>[推測] (実装の紐付け) |
| `docs/m1f7-observation-semantics-integration.md` | `src/FootprintSim.Core/Evaluation/ObservationAblationContracts.cs`<br>`src/FootprintSim.Core/Inference/Derivation/ObservationConstraintDerivationContracts.cs` | なし | 見出し「observation-semantics integration」が観測と導出に関連。専用テストファイルは見当たらない。 | [推測] |
| `docs/m1f8-observation-constraint-derivation.md` | `src/FootprintSim.Core/Inference/Derivation/ObservationConstraintDerivationContracts.cs`<br>`src/FootprintSim.Core/Inference/Derivation/ObservedRegionLocationConstraintDeriver.cs` | `tests/FootprintSim.Core.Tests/M1F8Tests.cs` | 見出し「observation-to-constraint derivation」がクラス名と一致。テストファイル名 `M1F8Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f9-time-resolution-paired-evaluation.md` | `src/FootprintSim.Core/Evaluation/TimeResolutionPairedContracts.cs`<br>`src/FootprintSim.Core/Evaluation/TimeResolutionPairedEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F9Tests.cs` | 見出し「paired time-resolution evaluation」がクラス名と一致。テストファイル名 `M1F9Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f10-participant-ambiguity-derivation.md` | `src/FootprintSim.Core/Evaluation/ParticipantAmbiguityFixtureContracts.cs`<br>`src/FootprintSim.Core/Evaluation/ParticipantAmbiguityFixtureEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F10Tests.cs` | 見出し「participant ambiguity derivation」がクラス名と一致。テストファイル名 `M1F10Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f11-participant-ambiguity-paired-evaluation.md` | `src/FootprintSim.Core/Evaluation/ParticipantAmbiguityPairedContracts.cs`<br>`src/FootprintSim.Core/Evaluation/ParticipantAmbiguityPairedEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F11Tests.cs` | 見出し「paired participant-ambiguity evaluation」がクラス名と一致。テストファイル名 `M1F11Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f12-relation-dependent-derivation.md` | `src/FootprintSim.Core/Evaluation/RelationDependentFixtureContracts.cs`<br>`src/FootprintSim.Core/Evaluation/RelationDependentFixtureEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F12Tests.cs` | 見出し「relation-dependent derivation」がクラス名と一致。テストファイル名 `M1F12Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f13-observation-axis-integration.md` | `src/FootprintSim.Core/Evaluation/CommonWorldObservationFixtureContracts.cs`<br>`src/FootprintSim.Core/Evaluation/CommonWorldObservationFixtureEvaluation.cs` | なし | 見出し「observation-axis integration」が共通世界観測 (`CommonWorld...`) に関連。専用テストファイルは見当たらない（M1F15/etcに含まれる可能性）。 | [推測] |
| `docs/m1f14-constraint-composition-contract.md` | `src/FootprintSim.Core/Inference/Derivation/CandidateGenerationConstraintComposition.cs`<br>`src/FootprintSim.Core/Evaluation/ConstraintCompositionFixtureContracts.cs` | `tests/FootprintSim.Core.Tests/M1F14Tests.cs` | 見出し「constraint composition」がクラス名と一致。テストファイル名 `M1F14Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f15-common-world-observation-vertical-slice.md` | `src/FootprintSim.Core/Evaluation/CommonWorldObservationFixtureContracts.cs`<br>`src/FootprintSim.Core/Evaluation/CommonWorldFieldCombinationPairedContracts.cs` | `tests/FootprintSim.Core.Tests/M1F15Tests.cs` | 見出し「common-world observation」がクラス名と一致。テストファイル名 `M1F15Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f16-common-world-field-combination-paired.md` | `src/FootprintSim.Core/Evaluation/CommonWorldFieldCombinationPairedContracts.cs`<br>`src/FootprintSim.Core/Evaluation/CommonWorldFieldCombinationPairedEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F16Tests.cs` | 見出し「common-world field-combination paired evaluation」がクラス名と一致。テストファイル名 `M1F16Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f17-plateau-domain-audit.md` | `~~src/FootprintSim.Core/Evaluation/CommonWorldPlateauDomainAuditContracts.cs~~（検証で訂正: このファイルは存在しない。契約型は CommonWorldPlateauDomainAudit.cs 内）`<br>`src/FootprintSim.Core/Evaluation/CommonWorldPlateauDomainAuditRunner.cs` | `tests/FootprintSim.Core.Tests/M1F17Tests.cs` | 見出し「plateau domain audit」がクラス名と一致。テストファイル名 `M1F17Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f18-candidate-interval-width-paired.md` | `src/FootprintSim.Core/Evaluation/CandidateIntervalWidthContracts.cs`<br>`src/FootprintSim.Core/Evaluation/CandidateIntervalWidthPublicEvaluation.cs` | `tests/FootprintSim.Core.Tests/M1F18Tests.cs` | 見出し「candidate interval-width paired sensitivity」がクラス名と一致。テストファイル名 `M1F18Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f19-nested-point-support-density.md` | `src/FootprintSim.Core/Evaluation/CandidateDensityContracts.cs`<br>`src/FootprintSim.Core/Evaluation/CandidateDensityRunner.cs` | `tests/FootprintSim.Core.Tests/M1F19Tests.cs` | 見出し「nested point-support density」が密度 (`Density`) クラス群と一致。テストファイル名 `M1F19Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/m1f19-reconciliation-verification.md` | `src/FootprintSim.Core/Evaluation/CandidateDensityRunner.cs`<br>`src/FootprintSim.Core/Evaluation/CandidateDensityOutputWriter.cs` | `tests/FootprintSim.Core.Tests/M1F19Tests.cs` | 文書ID `m1f19` と同じ。再検証 (reconciliation) は実行 (`Runner`) と出力 (`OutputWriter`) を含むプロセスに関連する。 | [事実] (ファイル名の一致)<br>[推測] (具体的な実装の紐付け) |
| `docs/m1f20-public-search-mapping.md` | `src/FootprintSim.Core/Evaluation/PublicSearchDomainProjection.cs`<br>`src/FootprintSim.Core/Inference/SearchProjection/PublicSearchProjection.cs` | `tests/FootprintSim.Core.Tests/PublicSearchProjectionTests.cs` | 見出し「public location and action-footprint mapping」が公開検索投影 (`PublicSearchProjection`) と一致。テストファイル名も一致。 | [事実] (クラス名/ファイル名の直接対応) |
| `docs/m1f21-public-transition-coverage.md` <br> `docs/m1f21-public-transition-coverage-results.md` | `src/FootprintSim.Core/Inference/SearchProjection/FinitePublicTransitionProducer.cs`<br>`src/FootprintSim.Core/Evaluation/PublicSearchDomainProjection.cs` | `tests/FootprintSim.Core.Tests/FinitePublicTransitionTests.cs` | 見出し「bounded public transition coverage」が有限公開遷移 (`FinitePublicTransition...`) と一致。テストファイル名も一致。 | [事実] (クラス名/ファイル名の直接対応) |
| `docs/m1t0-neutral-telemetry.md` | `src/FootprintSim.Core/Telemetry/NeutralTelemetryCollector.cs`<br>`src/FootprintSim.Core/Telemetry/TelemetryContracts.cs` | `tests/FootprintSim.Core.Tests/M1T0Tests.cs` | 見出し「Neutral causal telemetry」がクラス名と一致。テストファイル名 `M1T0Tests` がドキュメントIDと一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/rescuer-receipt-boundary.md` | `src/FootprintSim.Core/Evaluation/RescuerReceiptTimeline.cs`<br>`src/FootprintSim.Core/Evidence/DeviceHeldInteractionRecord.cs` | `tests/FootprintSim.Core.Tests/RescuerEvidenceBoundaryTests.cs`<br>`tests/FootprintSim.Core.Tests/RescuerReceiptTimelineTests.cs` | 見出し「Rescuer receipt boundary」がレスキュー者受信 (`Rescuer...`) クラス群と一致。テストファイル名も `Rescuer...` で始まる。 | [事実] (キーワードの直接対応) |
| `docs/weft-joint-history-contract-boundary.md` | `src/FootprintSim.Core/Interactions/CandidateWarps/CandidateWarpContracts.cs`<br>`src/FootprintSim.Core/Interactions/CrossThreadConstraint.cs` | `tests/FootprintSim.Core.Tests/CandidateWarpTests.cs` | 見出し「Shared uncertain weft history」「unary constraints」が候補ワープ (`CandidateWarp`) とクロススレッド制約に関連。テストファイル名 `CandidateWarpTests` が関連する機能を検証している可能性が高い。 | [推測] |
| `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | 見出し「24 paccaya as question lenses」がクラス名 `ConditionLens...` と一致。テストファイル名も一致。 | [事実] (ファイル名/クラス名の直接対応) |
| `docs/autodev-*.md`<br>(daily, hourly, local, planner, pr-repair, queue, setup) | なし | なし | これらはAutoDev関連の運用・プロセス文書であり、提供された `.cs` ソースコードリストに対応する実装ファイル（クラス）が見当たらない。CI/CDスクリプトやShellスクリプトが対象外のため。 | [事実] (対応ファイルなし) |
| `docs/research-evidence-ci.md`<br>`docs/research-reconciliation-47.md` | なし | なし | CIワークフローやIssue対応に関する文書であり、C#実装ファイルとの直接的な名前・パスの一致がない。 | [事実] (対応ファイルなし) |
| `README.en.md`<br>`README.md`<br>`AGENTS.md` | `src/FootprintSim.Cli/Program.cs`<br>`src/FootprintSim.Cli/CliApplication.cs` | なし | READMEはプロジェクト全体の概要であり、Cliアプリケーションがエントリポイントである可能性が高い。ただし専用テストはない（統合テストの一部かもしれないが特定不可）。 | [推測] |
| `docs/architecture.md` (詳細) | `src/FootprintSim.Core/Simulation/DeterministicRandom.cs`<br>`src/FootprintSim.Core/Model/Entities.cs` | なし | 見出し「World and hazard engine」がシミュレーションエンジンとモデルに関連。 | [推測] |

### 対応不明な文書の一覧

以下の文書は、提供された `src/` および `tests/` のファイルリストにおいて、明確に対応する実装クラスやテストファイルが見つからなかったものです。主に運用・プロセス・CI関連の文書です。

1.  `docs/autodev-daily.md`
2.  `docs/autodev-hourly.md`
3.  `docs/autodev-local.md`
4.  `docs/autodev-planner.md`
5.  `docs/autodev-pr-repair.md`
6.  `docs/autodev-queue.md`
7.  `docs/autodev-setup.md`
8.  `docs/research-evidence-ci.md`
9.  `docs/research-reconciliation-47.md`

### どの文書からも対応付けられなかった主要な実装ファイルの一覧

以下の実装ファイルは、上記の対応表で明示的な見出しや名前一致を持つ主要な研究/機能ドキュメントと直接結びつくことが難しかったもの、または共通基盤・ユーティリティ類です。

1.  `src/FootprintSim.Cli/CliApplication.cs` (CLI関連。READMEには記載があるが専用テストなし)
2.  `src/FootprintSim.Core/Evaluation/Aggregation.cs` (集計用。特定の研究ドキュメントというより共通機能)
3.  `src/FootprintSim.Core/Evaluation/BoundedDurationTimeFixture*` (M1-F8などの時間制約に関連する可能性があるが、専用テストや明確な単一見出しでの対応付けが難しい)
4.  `src/FootprintSim.Core/Serialization/JsonDefaults.cs` (シリアライズ用。共通機能)
5.  `tests/FootprintSim.Core.Tests/Ar101Tests.cs` (Issue #101などの特定バグ修正または要件検証のテストと推測されるが、対応するドキュメントパスがリストに明示されていない)

# 第3部 矛盾・陳腐化候補（FlashNext T3）

### 観点1: AGENTS.md の作業ルールと README.md / architecture.md の記述の食い違い

**候補あり（観点3参照）**
*   **理由**: `AGENTS.md` のルールのうち真値隔離・決定性・SplitMix64 などは `architecture.md`／`README.md` と整合していますが、「Encounter constraint の anchor 使用」については、`architecture.md`／`README.md` に関係アンカー（受領遭遇制約で候補生成を開始する／包絡を開く）の記述がなく、ヒットするのは `architecture.md:82` の「最終確認位置を anchor にした通常歩行半径」だけです。したがって anchor 使用については「整合・候補なし」とは言えず、観点3の「Encounter Constraint の用途」と総括1の「陳腐化の疑い」に合わせ、候補ありとします。

---

### 観点2: condition-lens-integration.md (slice_condition_excerpt.md) の抜粋に含まれる状態記述が他の資料と食い違う箇所

| 対象 | 側A（ファイルと根拠） | 側B（ファイルと根拠） | 種別 | [事実]/[推測] |
| :--- | :--- | :--- | :--- | :--- |
| **Schema Versionの最新値** | **slice_condition_excerpt.md**: 「current v1 baseline (2026-11-24)」セクションで「dedicated report **schemaVersion 14**」と記載。<br>またRev19セクションでも「The dedicated report is now schemaVersion **14**」と明記。 | **architecture.md**: Neutral telemetry boundaryセクションで「`TelemetryOutputWriter`は...telemetry schema version **4**として...」と記載。<br>※注意: `condition-lenses`レポートのschemaと、`telemetry`出力のschemaは別物である可能性が高いが、READMEやarchitectureにはcondition-lens特有のschemaVersion(14)への言及がない。 | 要確認 | [事実]: 各ファイルに記載されたバージョン番号自体は矛盾していない（別オブジェクトのため）。<br>[推測]: `condition-lenses`レポートのschemaVersion 14が、他のドキュメントで参照・整合されているか不明確なため、文書間の最新状態の共有に欠けがある可能性。 |
| **AR-86 の解決状況** | **slice_condition_excerpt.md**: 「Rev8」セクションで「AR-86 truth-exclusion safety issue are independent open items」と記載。<br>また「Rev9」セクションでも「AR-86 false-exclusion remain unresolved」と記載。 | **slice_condition_excerpt.md**: 「current v1 baseline (2026-11-24)」セクションで「The subsequent bounded AR-86 safety correction [PR #183] was merged into main... CI passed」と記載し、解決済み（統合済み）であることを示唆している。<br>**README.md** / **architecture.md**: AR-86への直接的な言及はないが、「真値の誤除外がないこと」をv1の中核約束として挙げている。 | 陳腐化の疑い | [事実]: `slice_condition_excerpt.md` 内部で、Rev8/9セクション（過去）では「unresolved」、最新baselineセクションでは「merged/integrated」と記述しており、時系列による状態変化を反映している。<br>[推測]: 「Historical scope records」セクションの冒頭で「Statements about... AR-86 being unresolved... describe those revision-time states only; the current v1 baseline... supersede them」と明示されているため、文書内矛盾ではなく陳腐化（古い記述）として正しくラベル付けされている。他ファイルとの矛盾ではない。 |
| **Condition Lens の実装件数** | **slice_condition_excerpt.md**: 「current nine-lens count is shown above」および「nine limited question lenses... fifteen unimplemented/unassessed」と記載。<br>Rev19セクションでも「nine remain operational, fifteen remain unimplemented」。 | **README.md**: 研究の到達点として「横糸を用いた過去候補の検討」「複数横糸の追跡」などを挙げるが、Condition Lens（24 paccaya）の実装状況や件数については言及していない。<br>**architecture.md**: M1-C/D/Eの戦略について記述するが、Condition Lens特有の数値は記載なし。 | 要確認 | [事実]: `slice_condition_excerpt.md` は9つ実装済みと主張している。<br>[推測]: 他の主要ドキュメント（README, architecture）にこの「9/24」の実装状態が反映されていないため、プロジェクト全体のステータス表記としては不完全または未整合の可能性がある。 |

---

### 観点3: 同じ対象について文書ごとに異なる説明がある箇所

| 対象 | 側A（ファイルと根拠） | 側B（ファイルと根拠） | 種別 | [事実]/[推測] |
| :--- | :--- | :--- | :--- | :--- |
| **Encounter Constraint の用途**<br>(Anchorとしての使用) | **AGENTS.md**: 「...a received public encounter (co-presence) constraint may be used as a relational anchor in exactly two places: by `cross-thread-constrained` as the historical-warp anchor when the target's own point observation is missing, and by `hazard-aware` to open the declared hazard envelope...」<br>※ Owner decision O2による変更（Changed 2026-11-26）と明記。 | **architecture.md**: M1-C2セクションで「Applicatorはconstraintをhistorical tick/inclusive intervalへ適用し...その後のstateは`PublicHazardEnvelope`だけで前方伝播します」と説明。<br>M1-Dセクションでも「cross-thread constraintをhistorical stateへ適用した後、`PublicHazardEnvelope`だけでforward/backward consistencyをたどります」とある。<br>※ 「anchorとしてopen/startする」というAGENTS.mdの具体的な挙動（特にhazard-awareでのenvelope open）がarchitecture.mdには明示されていない。 | 要確認 | [事実]: AGENTS.mdは2026-11-26の変更を反映し、Constraintが「Candidate generationを開く/開始する」ために使われると指定。<br>[推測]: architecture.mdの記述（applyしてforward propagate）とAGENTS.mdの記述（anchorとしてopen/start）が、実装レベルで完全に一致しているか確認が必要。architecture.md側が古い設計思想を反映している可能性（陳腐化）または、AGENTS.mdのみが新しい仕様を示している可能性がある。 |
| **Telemetry の Schema Version** | **architecture.md**: 「`TelemetryOutputWriter`はevaluation schemaとは独立したtelemetry schema version **4**として...」と記載。<br>「version 4はversion 3の意味を維持し、M1-E method ID...を追加します」と詳細説明。 | **slice_condition_excerpt.md**: Condition LensレポートのschemaVersionは14であると記載。<br>※ Telemetry出力そのもののschema versionについては言及なし。 | 候補なし（異なる対象） | [事実]: `architecture.md` の telemetry schema (v4) と `slice_condition_excerpt.md` の condition-lens report schema (v14) は別の成果物である可能性が高い。<br>[推測]: 文書間で混同されるリスクがあるが、直接の矛盾ではない。 |
| **SplitMix64 と Random Stream** | **AGENTS.md**: 「Keep SplitMix64 test vectors and entity/purpose-derived random streams stable.」<br>「Preserve deterministic ordering... for identical scenario bytes and seed.」 | **architecture.md**: 「乱数は実装を固定したSplitMix64を用います。」「person/device分離後はroot seedからentity別sub-seedを導出し、一方のdraw追加が他方のstreamをずらさないようにします。」 | 候補なし（整合） | [事実]: 両者ともSplitMix64と決定性、ストリームの独立性について同じ方針を述べている。矛盾なし。 |
| **True Value (Ground Truth) の扱い** | **README.md**: 「紫の点線は合成世界の真値（推論には渡されず、事後評価にのみ使う）」<br>**AGENTS.md**: 「Keep ground truth ... out of inference inputs」「Pass truth to `PerRunEvaluator` only after `ISearchStrategy` has returned」 | **architecture.md**: 「Private truth enters only at step 5, after a strategy result has been produced.」「truth event、realized transition、final entity stateはAPIへ入りません。」 | 候補なし（整合） | [事実]: 3つの文書すべてで、真値が推論入力に含まれず、評価段階でのみ使用されるという原則が一致している。 |

### 総括と要確認事項の重点

1.  **AGENTS.md の Owner Decision O2 (2026-11-26)**:
    *   `AGENTS.md` に「Changed 2026-11-26 by owner decision O2」という非常に具体的な変更履歴があります。
    *   これに対し、`architecture.md` や `README.md` の最終更新日付や記述がこれ以前の情報に基づいている場合、**Architectureドキュメントが陳腐化している可能性**が高いです。特に「encounter constraintをanchorとしてhazard envelopeを開く」という挙動は、AGENTS.mdで初めて明確に許可されているように読めるため、実装がそれに追随しているか、またはドキュメントが追随していないかの確認が必要です。（種別: 陳腐化の疑い / 要確認）

2.  **Condition Lens のステータス**:
    *   `slice_condition_excerpt.md` は非常に詳細な状態（Schema v14, 9 lenses operational）を報告していますが、これが `README.md` の「現在の到達点」や `architecture.md` のモジュール説明にどう統合されているかが不明確です。もし `condition-lens-integration.md` が主要な研究テーマの一つであるならば、他ドキュメントでの参照・整合が不足していると言えます。（種別: 要確認）

3.  **AR-86 / #78 AC8 の状態**:
    *   `slice_condition_excerpt.md` 内部で、Revセクション（過去）とCurrent baselineセクション（現在）で「unresolved」と「merged/integrated」が併存していますが、文書内で「Historical scope records... supersede them」と明示されているため、これは矛盾ではなく意図的な履歴保持です。ただし、他ファイルにAR-86の解決状況が反映されていない場合、プロジェクト全体のステータスレポートとしては不完全です。（種別: 陳腐化の疑い - 他ドキュメント側）


# 第4部 Issue・PR ↔ 仕様・実装・テスト対応（2026-12-02 追加）

- 対象: OPEN Issue 26件（2026-12-02 GitHub API取得）、マージ済みPR 20件（#168–#187）
- 生成: FlashNext（T4/T4b）。対応表の行は FlashNext の整理。ただし PR の変更ファイルは機械取得（下記「PR→変更ファイル実績」）が正本であり、FlashNext の推測と異なる場合は実績を優先する。
- 検証で判明した誤り（訂正済み）: PR #186 の対応は SearchStrategies.cs / WeftSearchStrategies.cs / SimulationEngine.cs / M1C3Tests.cs / M1T0Tests.cs / AGENTS.md（実績）。PR #183 の対応は Inference/PastStates/PastStateReconstructor.cs / M1ETests.cs / docs/m1d-causal-tracing.md（実績）。T4 原稿の該当行の推測は誤りだったため、本節末尾の実績表を正とする。PR #187 の実績は WeftSearchStrategies.cs / Ar101Tests.cs のみであり、T4 行にあった CrossThreadConstraint.cs / M1C3Tests.cs は実績に含まれない（旧版の「推測が実績と一致」という記述は誤りのため訂正）。

## PR→変更ファイル実績（機械取得・事実）

# footprint-sim MERGED PR -> changed files (機械取得: GitHub API get_files, 2026-12-02)
- PR #187 :: src/FootprintSim.Core/Evaluation/WeftSearchStrategies.cs, tests/FootprintSim.Core.Tests/Ar101Tests.cs
- PR #186 :: AGENTS.md, src/FootprintSim.Core/Evaluation/SearchStrategies.cs, src/FootprintSim.Core/Evaluation/WeftSearchStrategies.cs, src/FootprintSim.Core/Simulation/SimulationEngine.cs, tests/FootprintSim.Core.Tests/M1C3Tests.cs, tests/FootprintSim.Core.Tests/M1T0Tests.cs
- PR #185 :: README.md, docs/images/footprint-map.svg
- PR #184 :: docs/condition-lens-integration.md
- PR #183 :: docs/m1d-causal-tracing.md, src/FootprintSim.Core/Inference/PastStates/PastStateReconstructor.cs, tests/FootprintSim.Core.Tests/M1ETests.cs
- PR #182 :: docs/condition-lens-integration.md, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #181 :: docs/condition-lens-integration.md, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #180 :: docs/condition-lens-integration.md, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #179 :: docs/condition-lens-integration.md, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #178 :: docs/condition-lens-integration.md, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #177 :: docs/condition-lens-integration.md, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #176 :: docs/condition-lens-integration.md, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #175 :: docs/condition-lens-integration.md, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #174 :: docs/condition-lens-integration.md, experiments/condition_lenses/fixture.json, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #173 :: docs/condition-lens-integration.md, experiments/condition_lenses/fixture.json, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #172 :: docs/condition-lens-integration.md, experiments/condition_lenses/fixture.json, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #171 :: docs/condition-lens-integration.md, experiments/condition_lenses/fixture.json, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #170 :: docs/condition-lens-integration.md, experiments/condition_lenses/fixture.json, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #169 :: docs/condition-lens-integration.md, experiments/condition_lenses/fixture.json, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs
- PR #168 :: docs/condition-lens-integration.md, experiments/condition_lenses/fixture.json, src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs, tests/FootprintSim.Core.Tests/ConditionLensTests.cs

## Issue・PR対応表（FlashNext T4）

# footprint-sim リポジトリ構造マッピングレポート

以下は、提供された資料（`issues_open.md`, `prs_merged.md`, `slice_docs_refs.md`, `slice_filelist.md`, 先行作成済み対応表）に基づき整理したものです。
**注意**: 資料に明示的なIssue番号とファイルパスの直接リンクがない場合、文書タイトルやキーワードからの推測を `[推測]` と明記し、不明な場合は「対応不明」としています。

## (1) OPEN Issue 26件の対応関係

| Issue番号・題名 | 関連する仕様文書（最大2） | 関連する実装ファイル（最大3） | 関連するテスト（最大2） | 根拠 | [事実]/[推測] |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **#1** AutoDev MVP: owner issue → Codex → validation → draft PR | `docs/autodev-setup.md`<br>`docs/autodev-local.md` | `tools/local_autodev.py` (推測)<br>*(C#実装なし)* | なし | Issue #1が`slice_docs_refs.md`で`docs/autodev-setup.md`のissuesリストに含まれる。AutoDev関連はPythonスクリプト中心だが、提供されたファイルリストに`.cs`対応がないため不明確。 | [事実] (Issue参照)<br>[推測] (実装言語/場所) |
| **#8** Local AutoDev phase 2: bounded, owner-approved Issue queue... | `docs/autodev-queue.md`<br>`docs/autodev-daily.md` | `tools/local_autodev_queue.py` (推測)<br>*(C#実装なし)* | なし | Issue #8が`slice_docs_refs.md`で`docs/autodev-queue.md`のissuesリストに含まれる。 | [事実] (Issue参照) |
| **#13** M1-B: reject NaN and infinity in scenario observation... | `docs/m1f19-reconciliation-verification.md`<br>`docs/research-reconciliation-47.md` | `src/FootprintSim.Core/Hazards/StochasticHazardPropagator.cs` (推測)<br>`src/FootprintSim.Core/Scenarios/ScenarioValidator.cs` (推測) | `tests/FootprintSim.Core.Tests/M1BTests.cs`<br>`tests/FootprintSim.Core.Tests/M1F19Tests.cs` | Issue #13が両文書のissuesリストに含まれる。M1-B関連の検証は`StochasticHazardPropagator`や`ScenarioValidator`に関わる可能性が高い。テスト名M1B/M1F19とIssue番号13が対応する調査結果として記載されている。 | [事実] (Issue参照)<br>[推測] (実装ファイル) |
| **#19** AutoDev Planner: roadmap-driven Issue decomposition... | `docs/autodev-planner.md` | `tools/autodev_planner_snapshot.py` (推測)<br>*(C#実装なし)* | なし | Issue #19が`slice_docs_refs.md`で`docs/autodev-planner.md`のissuesリストに含まれる。 | [事実] (Issue参照) |
| **#21** M1-B: reject non-finite observation probabilities... | `docs/m1f19-reconciliation-verification.md`<br>`docs/research-reconciliation-47.md` | `src/FootprintSim.Core/Hazards/StochasticHazardPropagator.cs` (推測)<br>`src/FootprintSim.Core/Evaluation/ObservationAblationEvaluation.cs` (推測) | `tests/FootprintSim.Core.Tests/M1BTests.cs`<br>`tests/FootprintSim.Core.Tests/M1F19Tests.cs` | Issue #21が両文書のissuesリストに含まれる。M1-Bの確率検証はHazardPropagatorやObservationAblationに関連する可能性が高い。 | [事実] (Issue参照)<br>[推測] (実装ファイル) |
| **#24** Planner C: AI proposal driver and approval-gated publishing | `docs/autodev-planner.md` | `tools/autodev_planner_validate.py` (推測)<br>*(C#実装なし)* | なし | Issue #24が`slice_docs_refs.md`で`docs/autodev-planner.md`のissuesリストに含まれる。 | [事実] (Issue参照) |
| **#30** M1-B: validate finite hazard speed and stop-probability inputs | 対応不明<br>(m1b-stochastic-hazard.mdにはIssue参照なし) | `src/FootprintSim.Core/Hazards/StochasticHazardPropagator.cs`<br>`src/FootprintSim.Core/Hazards/HazardContracts.cs` | `tests/FootprintSim.Core.Tests/M1BTests.cs` | Issueタイトルに「M1-B」が含まれるため、M1-B関連の仕様・実装・テストと推測される。ただし資料中のIssue参照リストには記載がない。 | [推測] (キーワード一致) |
| **#33** M1-B: preserve scenario step identity and causal-time validation | 対応不明<br>(m1b-stochastic-hazard.mdなどに対応なし) | `src/FootprintSim.Core/Simulation/SimulationEngine.cs`<br>`src/FootprintSim.Core/Scenarios/ScenarioValidator.cs` | `tests/FootprintSim.Core.Tests/M1BTests.cs`<br>`tests/FootprintSim.Core.Tests/SimulationContractTests.cs` | Issueタイトルに「M1-B」と「causal-time」が含まれる。シミュレーションエンジンや検証器に関連すると推測されるが、直接的なIssue参照はない。 | [推測] (キーワード一致) |
| **#34** M1-B: guard private event payload isolation from public observations | 対応不明<br>(m1b-stochastic-hazard.mdなどに対応なし) | `src/FootprintSim.Core/Events/SimulationEvent.cs`<br>`src/FootprintSim.Core/Evidence/ObservationContracts.cs` | `tests/FootprintSim.Core.Tests/M1BTests.cs` | Issueタイトルに「M1-B」「event payload」「observations」が含まれる。イベントと観測契約の分離に関する実装と推測される。 | [推測] (キーワード一致) |
| **#36** M1-B: reject invalid person/device separation positions... | 対応不明<br>(m1b-stochastic-hazard.mdなどに対応なし) | `src/FootprintSim.Core/Model/Entities.cs`<br>`src/FootprintSim.Core/Simulation/SimulationEngine.cs` | `tests/FootprintSim.Core.Tests/M1BTests.cs` | Issueタイトルに「M1-B」「person/device separation」が含まれる。エンティティ定義とシミュレーションエンジンでの位置検証に関連すると推測される。 | [推測] (キーワード一致) |
| **#37** M1-B: reject contradictory public observation identity... | 対応不明<br>(m1b-stochastic-hazard.mdなどに対応なし) | `src/FootprintSim.Core/Evidence/ObservationContracts.cs`<br>`src/FootprintSim.Core/Scenarios/ScenarioValidator.cs` | `tests/FootprintSim.Core.Tests/M1BTests.cs` | Issueタイトルに「M1-B」「public observation identity」が含まれる。観測契約とシナリオ検証に関連すると推測される。 | [推測] (キーワード一致) |
| **#44** M1-B: test device-only promotion metric at availability... | `docs/m1f19-reconciliation-verification.md`<br>`docs/research-reconciliation-47.md` | `src/FootprintSim.Core/Evaluation/GroundTruthEvaluation.cs` (推測)<br>`src/FootprintSim.Core/Evaluation/RescuerEvidenceMethodComparison.cs` (推測) | `tests/FootprintSim.Core.Tests/M1F19Tests.cs`<br>`tests/FootprintSim.Core.Tests/RescuerEvidenceBoundaryTests.cs` | Issue #44が両文書のissuesリストに含まれる。M1-F19の再検証と関連しており、デバイス限定のプロモーション指標は評価メトリクスやレスキュー証拠比較に関連すると推測される。 | [事実] (Issue参照)<br>[推測] (実装ファイル) |
| **#45** M1-B: preserve first useful guidance tick across timeline... | 対応不明<br>(m1b関連文書にIssue参照なし) | `src/FootprintSim.Core/Evaluation/GroundTruthEvaluation.cs` (推測)<br>`src/FootprintSim.Core/Simulation/SimulationRun.cs` (推測) | `tests/FootprintSim.Core.Tests/M1BTests.cs` | Issueタイトルに「M1-B」「guidance tick」が含まれる。評価メトリクス（GuidanceMetrics）やシミュレーション実行のタイムラインに関連すると推測される。 | [推測] (キーワード一致) |
| **#47** Research restart: reconnect the F18/F19 baseline... | `docs/m1f19-nested-point-support-density.md`<br>`docs/research-reconciliation-47.md` | `src/FootprintSim.Core/Evaluation/CandidateDensityRunner.cs`<br>`src/FootprintSim.Core/Evaluation/CandidateDensityContracts.cs` | `tests/FootprintSim.Core.Tests/M1F19Tests.cs` | Issue #47が両文書のissuesリストに含まれる。F18/F19ベースラインの再接続は、密度評価（CandidateDensity）の実装とテストに関連する。 | [事実] (Issue参照)<br>[推測] (実装ファイル) |
| **#52** M1-F20: map historical candidates to current locations... | `docs/m1f20-public-search-mapping.md`<br>`docs/m1f21-public-transition-coverage.md` | `src/FootprintSim.Core/Evaluation/PublicSearchDomainProjection.cs`<br>`src/FootprintSim.Core/Inference/SearchProjection/PublicSearchProjection.cs` | `tests/FootprintSim.Core.Tests/PublicSearchProjectionTests.cs` | Issue #52が両文書のissuesリストに含まれる。M1-F20の公開検索マッピングは、PublicSearchProjection実装とテストに直接対応する。 | [事実] (Issue参照/ファイル名一致) |
| **#59** AutoDev R1: CI失敗と受入不足を対象headに結び付けて記録する | `docs/autodev-pr-repair.md` | *(C#実装なし)*<br>`tools/pr_repair_evidence.py` (推測) | なし | Issue #59が`slice_docs_refs.md`で`docs/autodev-pr-repair.md`のissuesリストに含まれる。AutoDev R1はCI/CDスクリプト関連であり、C#実装ファイルとの対応は見当たらない。 | [事実] (Issue参照) |
| **#60** AutoDev R2: 修復の承認範囲をmanifestと全差分で検証する | `docs/autodev-pr-repair.md` | *(C#実装なし)*<br>`tools/pr_repair_contract.py` (推測) | なし | Issue #60が`slice_docs_refs.md`で`docs/autodev-pr-repair.md`のissuesリストに含まれる。AutoDev R2はPythonスクリプト関連と推測される。 | [事実] (Issue参照)<br>[推測] (実装言語) |
| **#61** AutoDev R3: 初回実装とPR修復の予約を日8枠で一元管理する | `docs/autodev-hourly.md`<br>`docs/autodev-daily.md` | *(C#実装なし)*<br>`tools/local_autodev_status.py` (推測) | なし | Issue #61はAutoDev R3であり、時間管理・予約に関するもの。`docs/autodev-hourly.md`等の運用文書と関連するが、Issue番号の直接参照はない（R1-R5のグループとして推測）。 | [推測] (キーワード一致) |
| **#62** AutoDev R4: 修復候補を既存PRへ一度だけ安全に反映する | `docs/autodev-pr-repair.md` | *(C#実装なし)*<br>`tools/pr_repair_publish.py` (推測) | なし | Issue #62が`slice_docs_refs.md`で`docs/autodev-pr-repair.md`のissuesリストに含まれる。PR修復パブリッシュはPythonスクリプト関連と推測される。 | [事実] (Issue参照)<br>[推測] (実装言語) |
| **#63** AutoDev R5: 独立レビューから限定修復への引継ぎと導入を検証する | `docs/autodev-pr-repair.md`<br>`docs/autodev-hourly.md` | *(C#実装なし)*<br>`tools/pr_repair_handoff.py` (推測) | なし | Issue #63が`slice_docs_refs.md`で`docs/autodev-pr-repair.md`のissuesリストに含まれる。ハンドオフはPythonスクリプト関連と推測される。 | [事実] (Issue参照)<br>[推測] (実装言語) |
| **#65** [研究継続] Footprint本体研究：F22限定成果と安全修正の進行管理 | `AGENTS.md`<br>`README.en.md`<br>`README.md`<br>`docs/weft-mathematical-foundations.md` | `src/FootprintSim.Core/Evaluation/SearchStrategies.cs`（関係アンカー／HazardAware 分岐、main `dda4875` の85–157行）<br>`src/FootprintSim.Core/Evaluation/WeftSearchStrategies.cs`（B2 経路） | `tests/FootprintSim.Core.Tests/Ar101Tests.cs`<br>`tests/FootprintSim.Core.Tests/M1C3Tests.cs` | Issue #65が複数の文書のissuesリストに含まれる。進行管理の面もあるが、未決の安全指摘 **AR-102**（関係アンカーが発火すると normal-movement フォールバックを置き換え、`access-road` が outer から落ちる。#65 コメント 7206284506）の所在コードは左記のとおりであり、「特定のコードファイルに対応しない」分類は誤りのため訂正する（AR-111(a)）。 | [事実] (Issue参照／所在コード) |
| **#71** R5a: GitHub読み取り証拠の照合を実機なしで実装・検証する | `docs/autodev-pr-repair.md`<br>`docs/autodev-hourly.md` | *(C#実装なし)*<br>`scripts/test_pr_repair_remote_audit.py` (推測) | なし | Issue #71が`slice_docs_refs.md`で`docs/autodev-pr-repair.md`と`docs/autodev-hourly.md`のissuesリストに含まれる。リモート監査はPythonスクリプト関連と推測される。 | [事実] (Issue参照)<br>[推測] (実装言語) |
| **#78** 本体：救助者の明示受領timelineをCLI実行と決定的な結果出力へ接続 | `docs/condition-lens-integration.md`<br>`docs/rescuer-receipt-boundary.md` | `src/FootprintSim.Core/Evaluation/RescuerReceiptTimeline.cs`<br>`src/FootprintSim.Cli/CliApplication.cs` | `tests/FootprintSim.Core.Tests/RescuerReceiptTimelineTests.cs` | Issue #78が両文書のissuesリストに含まれる。救助者受領タイムラインは`RescuerReceiptTimeline`実装とテストに直接対応する。CLI実行は`CliApplication`に関連する可能性が高い。 | [事実] (Issue参照/ファイル名一致) |
| **#88** Infra: K8の運用確認を自動実行し、GitHubへ結果を返す | `docs/autodev-hourly.md` | *(C#実装なし)*<br>`tools/install_local_autodev_hourly.ps1` (推測) | なし | Issue #88が`slice_docs_refs.md`で`docs/autodev-hourly.md`のissuesリストに含まれる。インフラ運用はスクリプト関連であり、C#実装との対応は見当たらない。 | [事実] (Issue参照) |
| **#160** 優先実装：24因（24縁）の探索レンズを既存の受領・質問生成へ組み込む | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs`<br>`src/FootprintSim.Cli/CliApplication.cs` (推測) | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | Issue #160が`docs/condition-lens-integration.md`のissuesリストに含まれる。24因レンズは`ConditionLensAnalysis`実装とテストに直接対応する。 | [事実] (Issue参照/ファイル名一致) |
| **#188** 段階A A2判定：測定結果（主指標33.8%）と閾値ゼロへの照合【敵対レビュー依頼】 | 対応不明 | `src/FootprintSim.Core/Evaluation/SearchStrategies.cs`（HazardAware フォールバック。修正ループ1が隔離コピーで変更） | `tests/FootprintSim.Core.Tests/Ar101Tests.cs`（修正ループ1が隔離コピーで変更） | Issue #188は「段階A A2判定」のレビュー依頼だが、判定の過程で修正ループ1が HazardAware のフォールバック outer と `Ar101Tests.cs` を変更している（#188 コメント 7311159931／7306872946）。「コード変更を伴わない」分類は誤りのため訂正する（AR-111(a)）。 | [事実] (変更記録) |

## (2) マージ済みPR 20件の対応関係

| PR番号・題名 | 関連する仕様文書（変更ファイル実績） | 関連する実装ファイル（変更ファイル実績） | 関連するテスト（変更ファイル実績） | 根拠 | [事実]/[推測]（[推測] は別欄に隔離） |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **PR #187** AR-101対応: own-evidenceのフォールバック経由の横糸漏れを修正 | なし | `src/FootprintSim.Core/Evaluation/WeftSearchStrategies.cs` | `tests/FootprintSim.Core.Tests/Ar101Tests.cs` | GitHub API `pulls/187/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `src/FootprintSim.Core/Interactions/CrossThreadConstraint.cs`<br>`tests/FootprintSim.Core.Tests/M1C3Tests.cs` |
| **PR #186** Adopt relational anchor (B1+B2+H2) into mainline per owner decision O2 | `AGENTS.md` | `src/FootprintSim.Core/Evaluation/SearchStrategies.cs`<br>`src/FootprintSim.Core/Evaluation/WeftSearchStrategies.cs`<br>`src/FootprintSim.Core/Simulation/SimulationEngine.cs` | `tests/FootprintSim.Core.Tests/M1C3Tests.cs`<br>`tests/FootprintSim.Core.Tests/M1T0Tests.cs` | GitHub API `pulls/186/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `src/FootprintSim.Core/Evaluation/CausalTracingStrategies.cs`<br>`src/FootprintSim.Core/Inference/RescueInference.cs`<br>`tests/FootprintSim.Core.Tests/M1DTests.cs`<br>`tests/FootprintSim.Core.Tests/SearchDomainTests.cs` |
| **PR #185** docs: README に候補エリア可視化（模式図）を追加 | `README.md`<br>`docs/images/footprint-map.svg` | なし | なし | GitHub API `pulls/185/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `README.en.md` |
| **PR #184** docs: reconcile Footprint v1 reproduction and completion conditions (C5) | `docs/condition-lens-integration.md` | なし | なし | GitHub API `pulls/184/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `docs/m0-validation-report.md`<br>`README.md` |
| **PR #183** Guard interval Confirmed outer against disagreeing off-query points (AR-86) | `docs/m1d-causal-tracing.md` | `src/FootprintSim.Core/Inference/PastStates/PastStateReconstructor.cs` | `tests/FootprintSim.Core.Tests/M1ETests.cs` | GitHub API `pulls/183/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `docs/condition-lens-integration.md`<br>`docs/m1f2-location-resolution.md`<br>`src/FootprintSim.Core/Evaluation/LocationResolutionEvaluation.cs`<br>`src/FootprintSim.Core/Evaluation/CommonWorldPlateauDomainAudit.cs`<br>`tests/FootprintSim.Core.Tests/M1F2Tests.cs`<br>`tests/FootprintSim.Core.Tests/M1F17Tests.cs` |
| **PR #182** Rev19: audit question resolution separately from newly received evidence | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/182/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `docs/rescuer-receipt-boundary.md`<br>`src/FootprintSim.Core/Evidence/ObservationContracts.cs`<br>`tests/FootprintSim.Core.Tests/RescuerEvidenceBoundaryTests.cs` |
| **PR #181** Rev18: distinguish claimed source signatures from upstream independence | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/181/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `docs/m1d-causal-tracing.md`<br>`src/FootprintSim.Core/Interactions/Tracing/CausalTracingContracts.cs`<br>`tests/FootprintSim.Core.Tests/M1DTests.cs` |
| **PR #180** Audit 02/04/08/09/10/12/21/22 original conditional roles (Rev17) | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/180/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: なし |
| **PR #179** Footprint #160 Rev16: audit original conditions 13–18 against received inputs | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/179/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: なし |
| **PR #178** Footprint #160 Rev15: audit 01/03/19/20 original conditions | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/178/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: なし |
| **PR #177** docs: Rev14 audit original-condition mismatches for five unassessed lenses | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/177/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: なし |
| **PR #176** fix: #160 Rev13 — ask about missing Person evidence after off-tick Device-only receipt | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/176/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `docs/rescuer-receipt-boundary.md`<br>`src/FootprintSim.Core/Evidence/ObservationContracts.cs`<br>`tests/FootprintSim.Core.Tests/RescuerEvidenceBoundaryTests.cs` |
| **PR #175** feat: #160 Rev11 — distinguish 06 source analogy from verified conditional relations | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/175/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致） | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `src/FootprintSim.Core/Inference/Derivation/RelationObservationConstraintDerivationContracts.cs`<br>`tests/FootprintSim.Core.Tests/M1F12Tests.cs` |
| **PR #174** feat: #160 Rev9 — 21 atthi distant received-Person temporal question | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/174/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致）<br>その他: `experiments/condition_lenses/fixture.json` | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `src/FootprintSim.Core/Evaluation/TimeResolutionEvaluation.cs`<br>`tests/FootprintSim.Core.Tests/M1F3Tests.cs` |
| **PR #173** feat: #160 Rev8 — 22 natthi no-receipt question (limited analogy) | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/173/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致）<br>その他: `experiments/condition_lenses/fixture.json` | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: なし |
| **PR #172** feat(condition-lenses): 08 nissaya bounded upstream provenance question (Rev7, #160) | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/172/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致）<br>その他: `experiments/condition_lenses/fixture.json` | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `src/FootprintSim.Core/Interactions/CrossThreadConstraint.cs`<br>`tests/FootprintSim.Core.Tests/CandidateWarpTests.cs` |
| **PR #171** feat(condition-lenses): add 12 āsevana received-observation question (Rev6) | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/171/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致）<br>その他: `experiments/condition_lenses/fixture.json` | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `src/FootprintSim.Core/Evidence/ObservationContracts.cs`<br>`tests/FootprintSim.Core.Tests/M1F8Tests.cs` |
| **PR #170** Footprint #160 Rev5: question conflicting independent roots (AR-88) | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/170/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致）<br>その他: `experiments/condition_lenses/fixture.json` | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `src/FootprintSim.Core/Inference/PastStates/PastStateReconstructor.cs`<br>`tests/FootprintSim.Core.Tests/M1ETests.cs` |
| **PR #169** Footprint #160 Rev4: 10 purejāta prior-tick receipt question | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/169/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致）<br>その他: `experiments/condition_lenses/fixture.json` | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `docs/rescuer-receipt-boundary.md`<br>`src/FootprintSim.Core/Evidence/ObservationContracts.cs`<br>`tests/FootprintSim.Core.Tests/RescuerEvidenceBoundaryTests.cs` |
| **PR #168** Footprint #160 Rev3: 09 received-root dependence question and M1-D/E ablation | `docs/condition-lens-integration.md` | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs` | `tests/FootprintSim.Core.Tests/ConditionLensTests.cs` | GitHub API `pulls/168/files` の変更ファイル実績（2026-12-04 に再照合し、本節冒頭の実績表と全20行一致）<br>その他: `experiments/condition_lenses/fixture.json` | [事実] (変更ファイル実績)<br>[推測] 関連候補（実績外）: `docs/m1d-causal-tracing.md`<br>`docs/m1e-past-state-reconstruction.md`<br>`src/FootprintSim.Core/Evaluation/CausalTracingEvaluation.cs`<br>`src/FootprintSim.Core/Evaluation/PastStateReconstructionEvaluation.cs`<br>`tests/FootprintSim.Core.Tests/M1DTests.cs`<br>`tests/FootprintSim.Core.Tests/M1ETests.cs` |

## (3) 対応不明・コード無関係 Issue と ホットスポット

### A. 対応不明・コードと無関係とみられる Issue（運用・プロセス系など）

以下のIssueは、C#実装ファイル（`src/FootprintSim.Core`, `src/FootprintSim.Cli`）との直接的なマッピングが困難、またはスクリプト/ドキュメント管理のみに関わるものです。なお #65 と #188 は、未決指摘 AR-102 の所在コードと修正ループ1のコード変更があるため、本一覧からは外し、(1) の各行に所在コードと指摘 ID を記載した（AR-111(a)）。

1.  **#1** AutoDev MVP (AutoDevプロセス設定)
2.  **#8** Local AutoDev phase 2 (AutoDevキュー管理)
3.  **#19** AutoDev Planner: roadmap-driven Issue decomposition (計画プロセス)
4.  **#24** Planner C: AI proposal driver (AI提案プロセス)
5.  **#59** AutoDev R1: CI失敗記録 (CI/CDインフラ)
6.  **#60** AutoDev R2: 修復承認範囲検証 (ワークフロー制御)
7.  **#61** AutoDev R3: 予約管理 (スケジューリング)
8.  **#62** AutoDev R4: PR反映 (デプロイ/マージプロセス)
9.  **#63** AutoDev R5: レビュー引継ぎ (レビューワークフロー)
10. **#71** R5a: GitHub読み取り証拠照合 (監査プロセス)
11. **#88** Infra: K8運用確認 (インフラ自動化)

### B. 複数の Issue が集中している実装領域（ホットスポット）

以下の領域は、多数のIssueやPRが関連付けられている主要な開発・検証領域です。

1.  **Condition Lenses / 24 Paccaya (条件レンズ)**
    *   **関連Issue**: #160, #173-#182, #78 (部分的)
    *   **関連PR**: #168-#183 (Rev3〜Rev19の連続的な改善と監査)
    *   **実装**: `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs`
    *   **仕様**: `docs/condition-lens-integration.md`
    *   **根拠**: Issue #160を起点に、Rev3〜Rev19の多数のPRが「24因」の監査と実装を進めている。`ConditionLensAnalysis.cs`がこの機能の中核であり、最も変更頻度が高い領域の一つである。

2.  **Rescuer Receipt & Evidence Boundary (救助者受領境界)**
    *   **関連Issue**: #78, #56 (PR#183のAR-86経由など), #44 (M1-F19関連)
    *   **関連PR**: #176（旧記述の #1 は PR ではなく Issue のため除去）
    *   **注記**: 本項目は旧版で途中で切れていた。関連の確定情報は (2) の機械実績表を正とし、本項目の関連付け自体は [推測] として扱う。

## 総括（FlashNext T4b：対応不明一覧とホットスポット）

# 追加総括節

## (1) 対応不明・コードと無関係とみられる Issue の一覧

以下のIssueは、C#実装ファイル（`src/`, `tests/`）との直接的なマッピングが資料上確認できないか、運用プロセス・研究管理・インフラ設定に特化しているものです。

| Issue番号 | 題名要点 | 理由 |
| :--- | :--- | :--- |
| **#1** | AutoDev MVP: owner issue → Codex... | [事実] `slice_docs_refs.md`で`docs/autodev-setup.md`等と関連付けられているが、C#実装ファイルへの参照がない。ワークフロー設定Issue。 |
| **#8** | Local AutoDev phase 2: bounded... queue | [事実] `docs/autodev-queue.md`と関連。キュー管理という運用プロセスであり、コード実装対象ではない可能性が高い。 |
| **#19** | AutoDev Planner: roadmap-driven... | [事実] `docs/autodev-planner.md`と関連。計画分解プロセスであり、C#実装との対応は見当たらない。 |
| **#24** | Planner C: AI proposal driver... | [事実] `docs/autodev-planner.md`と関連。AI提案ドライバーはツール/スクリプト領域と考えられ、コアライブラリコードとは無関係。 |
| **#59** | AutoDev R1: CI失敗と受入不足... | [事実] `docs/autodev-pr-repair.md`と関連。CI/CDログ記録に関するインフラ・運用Issue。 |
| **#60** | AutoDev R2: 修復の承認範囲をmanifest... | [事実] `docs/autodev-pr-repair.md`と関連。PR修復ワークフローの検証プロセス。 |
| **#61** | AutoDev R3: 初回実装とPR修復の予約... | [推測] タイトルからスケジューリング・予約管理であり、ドキュメントやスクリプトでの対応が中心と推測されるが、直接的なコード参照はない。 |
| **#62** | AutoDev R4: 修復候補を既存PRへ... | [事実] `docs/autodev-pr-repair.md`と関連。デプロイ・マージプロセスの制御Issue。 |
| **#63** | AutoDev R5: 独立レビューから限定修復... | [事実] `docs/autodev-pr-repair.md`と関連。レビュー引継ぎワークフロー。 |
| **#71** | R5a: GitHub読み取り証拠の照合... | [事実] `docs/autodev-pr-repair.md`と関連。監査プロセスの実装であり、コアシミュレーションコードとは無関係。 |
| **#88** | Infra: K8の運用確認を自動実行... | [事実] `docs/autodev-hourly.md`と関連。Kubernetes環境でのインフラ自動化タスク。 |

## (2) 複数の Issue・PR が集中している実装領域（ホットスポット）

`prs_files.md` の実績に基づき、最も多くの変更が集中している領域を抽出します。

| 領域名 | 関連する Issue/PR 番号 | 中核ファイル（prs_files.md 実績優先） | 根拠 |
| :--- | :--- | :--- | :--- |
| **Condition Lenses (24因) / Rev3-Rev19** | **Issue**: #160<br>**PR**: #168, #169, #170, #171, #172, #173, #174, #175, #176, #177, #178, #179, #180, #181, #182 | `src/FootprintSim.Core/Evaluation/ConditionLensAnalysis.cs`<br>`tests/FootprintSim.Core.Tests/ConditionLensTests.cs`<br>`docs/condition-lens-integration.md`<br>`experiments/condition_lenses/fixture.json` (Rev3-Rev10で頻出) | [事実] `prs_files.md`において、PR #168から#182までのほぼすべてが上記4ファイル（特に`ConditionLensAnalysis.cs`と`ConditionLensTests.cs`）を変更している。Issue #160を起点とした継続的な監査・修正フェーズである。 |
| **Weft Search & Relational Anchor** | **PR**: #187, #186 | `src/FootprintSim.Core/Evaluation/WeftSearchStrategies.cs`<br>`tests/FootprintSim.Core.Tests/Ar101Tests.cs`, `M1C3Tests.cs` | [事実] PR #187は`WeftSearchStrategies.cs`と`Ar101Tests.cs`のみを変更。PR #186も`WeftSearchStrategies.cs`および関連する`SimulationEngine.cs`、`SearchStrategies.cs`を含み、「横糸(Weft)」戦略の修正・統合が集中している。 |
| **Past State Reconstruction (M1-E)** | **Issue**: #47 (F18/F19 baseline reconnect)<br>**PR**: #183, #168 | `src/FootprintSim.Core/Inference/PastStates/PastStateReconstructor.cs`<br>`tests/FootprintSim.Core.Tests/M1ETests.cs` | [事実] PR #183は`PastStateReconstructor.cs`と`M1ETests.cs`を直接変更。PR #168 (Rev3)もタイトルに「M1-D/E ablation」を含み、過去状態再構築関連のテスト・実装に触れている可能性が高い（ただし#168のファイルリストには含まれていないため、#183が確定的なホットスポット）。 |
| **Documentation & Integration Docs** | **PR**: #184, #185, #168-#182 (全Rev) | `docs/condition-lens-integration.md`<br>`README.md`, `README.en.md` | [事実] PR #184は`docs/condition-lens-integration.md`のみを変更。PR #185は`README.md`とSVG画像を追加。さらにCondition Lens関連の全PR (#168-#182) で`docs/condition-lens-integration.md`が更新されており、ドキュメント同期が頻繁に行われている領域である。 |
