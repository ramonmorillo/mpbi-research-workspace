> **2026-12-28 update:** The synthetic-only core and evidence have now been applied and tested on the designated sandbox. See [verified installation record](deployed/README.md). The following historical candidate design notes predate installation; do not replay draft scripts on the installed database.

# MPBI database boundary — draft v0.7 (NOT deployed)
This PR deliberately contains a **candidate SQL script**, not a generated migration. There is no Supabase CLI, Docker or PostgreSQL executable in the authoring environment; SQL has not been executed. Do not copy it into a live project. No Supabase account/project has been created or modified.

## Current slice
12 private tables (study boundaries, membership, pseudonymous panels, isolated identity mapping, immutable instrument versions, rounds, assignments, draft/final responses, frozen feedback, audit). Study IDs propagate through composite foreign keys. A synthetic-only CHECK prevents using this schema as a real study without a separately approved migration. No patient data, email fields, free text comments, source/evidence data or actual clinical scoring. Supabase Auth identity is referenced but invitation and consent collection are not implemented. Evidence/decision persistence, provisioning endpoints, invite service, frontend adapter, reporting export, UX and operational controls are next steps.

### Roles
- Coordinator: counts, closed aggregates and open/close/release actions in own study. Cannot read identities or analyst raw dataset.
- Analyst: pseudonymized final-only export after close in own study. No identity map or unsubmitted answers.
- Panelist: assigned round, own answers, save/submit, prior released feedback restricted to repeated item IDs with valid N >= max(5, current minimum). No direct access to other submissions or coordinators' APIs.
- Recruiter: reserved for future invitation workflow; no callable recruiter API yet. Membership and panelist consent/assignment provisioning currently trusted admin-only.

Every API operation authorizes current role, active membership and where applicable assignment/consent. No authorization from user-editable metadata. Single role per study; multiple studies allowed. Pseudonyms study-local random UUIDs. No table access granted to anon/authenticated. RLS deny-by-default on 12 private tables, explicit privileges, private SECURITY DEFINER helpers/wrappers with empty search path and allowlisted execute: 6 checked public-facing SECURITY INVOKER wrappers in dedicated mpbi_api schema. Keep mpbi_private unexposed. The authenticated role can execute the six internal checked functions but cannot access base tables; none of the authorization/aggregate helpers are executable by browser roles. Elevated database owner/service credentials remain privileged; owner-level tampering is not prevented. Audit is append-only against ordinary application operations, not a cryptographic ledger.

### Lifecycle
Trusted provisioning creates study, membership, panelists, assignments, draft round and item versions. Opening locks configuration and assignment/item snapshot; save and submit lock round row so close cannot race final submission; database constraints enforce one rating/abstention per item/criterion and complete final submission. Close excludes drafts; release freezes item/criterion JSON (counts, quantiles type 7, unrounded proportions for consensus). Method defaults provisional. Analysts receive final raw pseudonymous values only after close. Future round creation/configuration via admin for now; real operational authorization, consent events, revocation/session policy, correction workflows and exports need review. No UI adapter in this PR; existing browser demo remains synthetic/offline.

## Before actual Supabase integration
1. Create a dedicated disposable development project or local stack after agreement, EU region subject to institutional approval. Do not use any existing operational projects. Follow current CLI --help; do not link a production project.
2. On local stack, execute candidate schema/test SQL in disposable environment, fix failures, run database advisors; review RLS/catalog privileges and REST API exposed schemas. Run concurrent submit/close and deadline tests, Auth JWT expiry/revocation, small-cell disclosure / feedback suppression and REST tests for each role; test private schema inaccessible via REST. Test fixture writes only to disposable local auth.users and rolls back.
3. Create actual migration via supabase migration new, verify migration history and clean rebuild. No fabricated timestamp filename in repository. Include approved seed data only after schema review.
4. Configure Auth invite-only and verify disabling public signup/anonymous sign-in, invitation callbacks/redirect allowlist/SMTP and email rate limits, short session expiry, MFA for privileged roles. Invitation backend uses privileged key solely server-side. Do not commit any privileged key, email list or secret. Dedicated mpbi_api is the only app API schema allowed; explicitly grant access after inspection, keep mpbi_private unexposed.
5. Connect a frontend adapter and test with synthetic personas. No real data before ethics and institutional information security review, approved protocol/data governance, availability/backups/retention, incident plan and explicit release. The synthetic CHECK must stay until separately authorized.
6. Rollback by reverting the GitHub PR while no DB applied. Once database deployed, use reviewed forward migration/backup restore; never drop operational schemas without approval.

## Verification status
SQL inspection and static contract tests only, not a security certification. Existing JavaScript regression tests and DOM-shim test remain applicable. database/test-isolation.sql includes local fixtures for cross-study denial, direct identity denial, role separation, incomplete/final submission lock, draft exclusion, abstentions, analyst export, anonymous denial. Auth fixture compatibility and SQL syntax/runtime/concurrency remain unverified until real local PostgreSQL/Supabase available.

Official references checked:
- https://supabase.com/changelog.md (CLI v3 local default and explicit Data API grants)
- https://supabase.com/docs/guides/api/securing-your-api
- https://supabase.com/docs/guides/database/postgres/row-level-security
- https://supabase.com/docs/guides/database/functions

## v0.8 extension (candidate only)
Apply evidence-draft.sql **after** schema-draft.sql only on disposable local Supabase. It adds seven private append-only tables: source, source review, version-bound link, link review, decision, frozen decision references, decision review. Coordinator-only read/write through checked RPCs; no identity actor fields returned. One terminal review per entry; correction requires separate approved design (no overwrite). Decisions retain evidence status and content at proposal time, and never edit instrument versions. No evidence source verification or scientific approval implied. Workspace context exposes active study membership and role-filtered rounds; role checks still occur independently on every operation. Evidence test fixture and static contract check are prepared but not executed on PostgreSQL. Read backend/AUTH-CONTRACT.md before enabling Auth. No create-study/round/item provisioning API or real invitations yet; no live frontend adapter imported. Existing v0.7 notes describe the core slice.
