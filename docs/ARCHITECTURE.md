# MPBI Research Workspace — architecture proposal v0.1

Status: draft, December 2026. Scientific lead: Ramón Morillo-Verdugo. Syntax and data models are proposals, not a validated clinical instrument.

## Components
- Static web frontend, ES/EN, deployable on GitHub Pages; no embedded privileged keys.
- Dedicated Supabase project (EU region subject to institutional approval) for Auth and PostgreSQL. No project provisioned, migrations applied or external data transmitted in v0.1.
- Public repo stores source and synthetic examples only. No raw interviews, identities, drafts containing sensitive data, research data or secrets.
- Development preview is a synthetic-only, offline prototype, not an authenticated app.
- Future modules: content validity, evidence matrix, Delphi, scoring laboratory, instrument version registry, study-specific validation, publication exports.

## Logical entities
| Entity | Purpose |
| --- | --- |
| studies | Project boundary, language, status |
| study_members | User ID and authorized study role; membership assigned server-side |
| panelist_directory | Restricted identity/contact mapping; separate schema/grants |
| panelists | Random study-local participant ID, profile fields, consent status |
| instruments, instrument_versions | Immutable released snapshots |
| domains, items, item_versions | Stable keys and multilingual versioned statements |
| consensus_configs | Immutable thresholds, denominators, missing handling, minimum N |
| rounds, round_items | Frozen survey version, open/close state, deadlines |
| round_assignments | Eligible invited panelists for each round |
| submissions, responses | Draft/final state, item ratings, optional comments, one per assigned item |
| feedback_snapshots | Frozen anonymized aggregate and redacted qualitative feedback |
| decision_log | Changes, rationale, approval, version lineage |
| audit_events | Actor pseudonym, action, entity, timestamp; restricted append-only |
| export_manifests | Version/hash, date, filtering, codebook and reproducibility |

## Security gates before any real recruitment
- Institutional review, ethics determination, participant information and data retention plan.
- Invite-only access; no public signup; coordinator/admin changes via protected server action, never client-controlled metadata.
- All exposed tables deny-by-default RLS and least privileges. Enforce study isolation for all roles; no unauthenticated access; panelists see only their own assignments and final released feedback.
- Identity directory accessible solely to designated recruitment personnel. Analysts access pseudonymized dataset; comments manually screened for identifiers before release.
- Server-enforced deadline and immutable submitted responses; any approved correction is an auditable new version, not an overwrite.
- Round publication and final submission transactions; no open-round aggregate visibility for panelists.
- Secret keys never shipped. Auth and storage policies reviewed, tested with two unrelated study memberships and adversarial requests. MFA for privileged accounts where supported.
- Export sanitization, small-group disclosure controls, no raw email in analytical files; CSV formula-injection protection.
- Real patient studies are out of MVP scope and require separate authorization and data impact assessment.

## Delphi state machine
draft → open → closed → analysis → feedback approved → archived.
Round items and thresholds frozen on open; active assignment eligible at opening. Participants draft, submit once; answers immutable after commit. Subsequent round is a new round linked to prior items, selected by coordinator with recorded reasons. Never auto-force consensus.

## Proposed consensus calculation
Each dimension is assessed separately. For valid 1–9 ratings: acceptance >=80% in 7–9 AND <=15% in 1–3; rejection >=80% in 1–3 AND <=15% in 7–9; otherwise no consensus. Denominator = valid item ratings among final submissions only. Explicit abstentions and missing values counted separately; report all denominators and missingness. Minimum valid N must be prespecified; none of these defaults are ratified. No decision if N below minimum. Report median and quartiles using documented interpolation, response rate per round and attrition. No pooling across dimensions. Use exact ratios, not rounded display values. Record raw counts and configuration version. No clinical score thresholds in v0.1.

## Delivery sequence
1. Local synthetic preview and method engine tests.
2. Protocol review: thresholds, panel composition, instruments, missing, ethics, translation, reporting (ACCORD).
3. Review SQL schema and RLS before provisioning a dedicated Supabase project. Migration and seed solely synthetic.
4. Integration tests, security tests, usability, deployment to test environment.
5. Formal approval, data management plan and release sign-off before recruitment.
