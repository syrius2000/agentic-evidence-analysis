# evidence-decision-consistency Specification

## Purpose
Define the specification for the Evidence-Decision Consistency review engine. This component measures concordance between decision-label-free statistical evidence profiles and human expert decisions across historical analyses, performs exploratory evidence clustering, retrieves relevant precedents via unsupervised Gower distance with frozen scaling ranges and explicit overflow clipping policies, evaluates cluster stability or emits unassessed status, presents precedent distributions without imposing automated regulatory decisions, and maintains an append-only, tamper-evident audit ledger.

## Requirements

### Requirement: Decision-Label-Free Evidence Feature Construction

The system SHALL construct standardized evidence feature vectors from statistical analysis summaries, strictly excluding human clinical verdict codes, regulatory outcome labels, and prior decision attributes from the feature representation, while partitioning features into mandatory core attributes and optional delta-dependent attributes. Per-group sample size SHALL be the Kish effective sample size when the evidence reports one (weighted designs) and the crude total otherwise. A change in the meaning of any feature SHALL increment `feature_schema_version`.

#### Scenario: Generating feature vectors from comparative analysis outputs

- **WHEN** a comparative analysis profile is processed for consistency auditing
- **THEN** the system MUST extract purely statistical summary metrics (such as $RD$ median, $RD$ interval width, direction support, effective sample size, and quarantine flags) into a feature vector conforming to `evidence-feature-v1`, handling missing practical-region probabilities appropriately when `primary_delta` is `null`.

#### Scenario: Upgrading stored feature vectors to a new feature schema version

- **WHEN** a stored precedent holds a `feature_schema_version` 1.0.0 vector
- **THEN** the system MUST NOT rank it against 1.1.0 vectors until it is upgraded, MUST upgrade it only when both group sample sizes were recorded, MUST otherwise report that re-extraction from the original evidence is needed, and MUST NOT modify the stored original or its decision context.

### Requirement: Exploratory Evidence Clustering and Stability Evaluation

The system SHALL provide exploratory evidence clustering over historical analysis feature vectors using Gower distance and hierarchical agglomerative clustering as the primary method, with optional standardized K-means restricted strictly to continuous numerical features, evaluating cluster stability via joint patient-level resampling when individual data are present, or explicitly assigning `stability_status = "NOT_ASSESSED"` with reason `CROSS_THEME_DEPENDENCE_UNAVAILABLE` when only marginal term summaries are available. When the share of unusable bootstrap replicates exceeds `max_failure_rate` (default 0.05), the system SHALL assign `NOT_ASSESSED` with reason `BOOTSTRAP_FAILURE_RATE_EXCEEDED` and retain the replicate counts. Stability output SHALL include the pairwise co-clustering matrix and the proportion of ambiguous pairs, and SHALL NOT present the overall mean co-clustering rate as a stability index. An `ASSESSED` result SHALL NOT be attached to a cluster result whose Gower feature keys or `range_version` differ; when either side lacks that provenance the attachment SHALL be marked `UNVERIFIED`. Hierarchical agglomerative clustering SHALL default to average linkage (allowing complete or single; disallowing Ward-family methods for Gower dissimilarities), SHALL partition via an explicit fixed-\(k\) policy without automatic \(K\) inference, SHALL record linkage and \(k\) in provenance, and SHALL treat assignments as exploratory grouping aids only.

#### Scenario: Clustering historical evidence profiles with stability check

- **WHEN** historical evidence profiles without decision labels are clustered
- **THEN** the system MUST compute pairwise Gower distances, generate hierarchical cluster trees with recorded linkage (default average) and fixed-\(k\) assignments, record cluster assignments as exploratory grouping aids (never as decision rules), and evaluate co-clustering probability or record `stability_status = "NOT_ASSESSED"` when cross-theme patient rows are absent.

### Requirement: Gower Distance Precedent Retrieval with Frozen Scaling Ranges and Overflow Policy

The system SHALL calculate pairwise dissimilarities between the active evidence feature vector and historical case vectors using Gower distance with frozen, versioned feature reference ranges (`frozen_reference_range`), applying contribution clipping ( $`d_j = \min(1, |x_i - x_j| / R_j)`$) on the original observations (without clipping inputs to range boundaries before differencing) and logging diagnostic warning `GOWER_REFERENCE_RANGE_EXCEEDED` when a new observation exceeds the frozen range boundaries. A frozen range MAY define `distance_keys`, the features that enter the distance by default, and MAY define a `log10` transform for a numeric feature, in which case $x_i$, $x_j$ and $R_j$ are taken on the transformed scale. Features that are deterministic functions of other distance features, or that no analysis engine emits, SHALL be left out of the default `distance_keys` while remaining in the feature vector. Earlier frozen ranges SHALL be retained so that earlier distances can be reproduced.

#### Scenario: Querying historical precedents with frozen ranges and overflow handling

- **WHEN** an evidence feature vector is submitted to the consistency engine
- **THEN** the system MUST compute Gower distance using versioned reference ranges across available attributes against historical cases, clip per-feature contributions at 1 via $d_j = \min(1, |x_i - x_j| / R_j)$ while emitting `GOWER_REFERENCE_RANGE_EXCEEDED` when observations exceed frozen bounds, expose version differences across cases, rank historical cases by proximity, and retrieve the nearest precedent cohort.

#### Scenario: Separating precedents whose distance keys differ from the query

- **WHEN** the frozen range defines `distance_keys` and a precedent's distance keys differ from the query's (for example, only one of them has a `primary_delta`) and no explicit keys are given
- **THEN** the system MUST list that precedent as `NOT_COMPARABLE` with reason `feature_keys_not_comparable` instead of ranking it.

#### Scenario: Reporting comparability limits of a precedent ranking

- **WHEN** a ranking contains precedents whose `inferential_semantics` differs from the query, or distances computed from different feature-key sets
- **THEN** the system MUST expose the semantics mismatch per precedent and in total without altering any distance, and MUST emit `PRECEDENT_GOWER_KEYS_MIXED` when the key sets differ.

### Requirement: Precedent Distribution and Context Presentation

The system SHALL present retrieved historical precedents along with their recorded decisions, supporting statistical evidence, documented reviewer rationales, and context metadata side-by-side with the active analysis case.

#### Scenario: Displaying precedent review profile

- **WHEN** historical precedents are retrieved for an active review session
- **THEN** the system MUST display the distribution of historical expert decisions, associated interval widths, sample sizes, and qualitative justification notes without presenting a singular prescriptive decision.

### Requirement: Configurable Discordance Advisory as QA Review Candidates

The system SHALL evaluate case decisions against precedent distributions using a configurable discordance policy (neighborhood size $k$ or distance radius), flagging divergence as an informational "QA Review Candidate" prompting expert rationale documentation, and SHALL NOT classify divergence as a fatal error, system defect, or automatic rejection.

#### Scenario: Identifying discordant decision relative to precedent cluster

- **WHEN** an expert's provisional decision diverges from the dominant pattern of its nearest precedent neighborhood under the active discordance policy
- **THEN** the system MUST generate an advisory notification flagging the case as a "QA Review Candidate", prompting the reviewer to document their context-specific rationale, without halting workflow progression or labeling the state as an error.

#### Scenario: Applying the discordance policy to a truncated retrieval

- **WHEN** a discordance policy is evaluated on a retrieval result that returned fewer precedents than fall within the policy neighborhood
- **THEN** the system MUST apply the distance radius or neighborhood size $k$ to every distance-scorable precedent, not only to the returned `n_neighbors`.

### Requirement: Append-Only Tamper-Evident Decision Ledger

The system SHALL maintain an append-only, tamper-evident audit ledger recording every decision submission and modification, capturing record ID, previous record SHA-256 hash, evidence profile checksum, decision state, reviewer justification markdown, actor identifier, and JST timestamp.

#### Scenario: Logging expert decision rationale

- **WHEN** a reviewer submits or updates a decision for an analysis case
- **THEN** the system MUST append a new tamper-evident audit record linking to the previous record hash, recording the complete rationale and timestamp, and verifying cryptographic chain integrity.
