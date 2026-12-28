# MPBI Research Workspace

Research infrastructure for the development and validation of the Multidimensional Pharmacotherapy Burden Index (MPBI).

Scientific lead: Ramón Morillo-Verdugo.

## Status

Development, December 2026. No real participant or patient data may be entered. The research protocol, scoring rules and data governance procedures require approval before use.

## Scientific foundation

Morillo-Verdugo R et al. The Multidimensional Pharmacotherapy Burden Index (MPBI): A proposed model integrating pharmacological, functional, social, and technological dimensions. *Research in Social and Administrative Pharmacy*. DOI: [10.1016/j.sapharm.2026.11.011](https://doi.org/10.1016/j.sapharm.2026.11.011).

## Scope

- MPBI-CONSENSUS: content validity and modified Delphi.
- Future studies: feasibility, validation, prediction and impact.
- ES/EN, protocol versioning, reproducible analysis and privacy by design.

GitHub stores public source code and non-sensitive documentation only. Never commit credentials, contact lists, participant responses, patient data or private research documents.

## Synthetic demonstration v0.2

See [demo walkthrough](docs/DEMO.md) and [architecture](docs/ARCHITECTURE.md). The demo supports individual ratings, explicit abstentions, round close, separate criteria, anonymized aggregate feedback, coordinator-selected next round, synthetic CSV and audit log. Data exist only in page memory. It is not a production or authenticated system. Tests: `node tests/consensus.test.mjs && node tests/delphi.test.mjs`.

## Synthetic demonstration v0.3

Versioned bilingual indicator bank, archived entries, draft-only questionnaire application, criterion-level distribution charts, median and quartiles, aggregate CSV. Earlier rounds are immutable in the simulated workflow. These features remain in-memory demonstrations pending Supabase and protocol review. Run `node tests/questionnaire.test.mjs` as well as previous tests.

## Synthetic demonstration v0.4

Scientific reporting module: participation and retention, adjacent-round comparison with explicit exclusion of revised/unrepeated/new items, paired valid-rating changes, Markdown/CSV/JSON outputs and data dictionary. Run `node tests/scientific-report.test.mjs` as well as previous tests. Descriptive only, no real data, no production deployment.

## Evidence trace v0.5

Version-scoped evidence links, candidate references from the conceptual MPBI publication, simulated source/link reviews, proposed and reviewed decision events, coverage metrics, CSV/JSON exports. Primary-text evaluation remains pending. No clinical scoring or automatic changes to questionnaires. Run `node tests/evidence.test.mjs` as well as previous tests.

## Scoring Lab v0.6

Synthetic-only numerical sandbox with normalized relative weights, five predefined complete/incomplete domains, equal-weight sum, exploratory observed-only renormalization, mathematical missing-data bounds, illustrative max comparator, one-at-a-time sensitivity, complete-case rank effects, CSV/JSON. Not a clinical scoring algorithm: no clinical cutoffs, recommendations or individual patient data. Run `node tests/scoring.test.mjs` as well as previous tests.

## Supabase boundary v0.7 — candidate, NOT deployed

See [database design and release gates](database/README.md), [draft SQL](database/schema-draft.sql) and [local isolation test fixture](database/test-isolation.sql). The draft covers core Delphi persistence only, restricts all records to synthetic studies, and is not a generated migration. It has not been executed against PostgreSQL. All browser modules remain offline. `node tests/sql-contract.test.mjs` verifies static contract markers, not runtime database security. No Supabase project has been created or modified.

## v0.8 — evidence persistence and inactive API adapter

See [candidate evidence extension](database/evidence-draft.sql), [SQL fixture](database/test-evidence.sql) and [authentication/integration contract](backend/AUTH-CONTRACT.md). No actual migration, connection or Auth deployment. Mock adapter and static contract tests only; PostgreSQL execution required before deployment. The existing offline browser is unchanged.

## v0.9 — verified synthetic database installation

See [installation record](database/deployed/README.md). Historical v0.7–0.8 deployment statements above predate this milestone.

## v0.10 — session boundary and bilingual role pilot

Open [local role pilot](pilot/index.html) for a separate offline demonstration of panelist, coordinator, analyst and reserved recruiter flow. See [pilot activation gates](backend/PILOT-PLAN.md). Real Auth, API schema exposure, provisioning and invites are not activated. Node tests: `node tests/session-controller.test.mjs && node tests/pilot-ui.test.mjs` (mock transport and DOM shim).

## v0.11 — live synthetic pilot build (activation pending)

[Live pilot instructions](live/README.md): official pinned Supabase SDK, exact project and fictional-account allowlists, memory-only sessions, explicit build CSP and a separate build output. Provisioning script verified using rolled-back synthetic fixtures against PostgreSQL. Actual API exposure and test Auth accounts require dashboard configuration, and actual authenticated REST/browser validation remains outstanding. The offline demo is unchanged. No deployment, no real data, no invitations.

**Activation checkpoint:** API exposure and fictional-user provisioning have been verified in the database; a separate static pilot candidate is available under `connected-pilot/` for owner-reviewed Pages publication. Actual authenticated login and browser workflow are pending. The published test client is synthetic-only and separate from the offline workspace.
