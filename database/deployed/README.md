> **v0.12 additive migration (2026-12-28):** `20261228100127_mpbi_synthetic_draft_batch.sql` adds the authenticated-only batch RPC, delegates every rating to the existing checked single-answer function, and commits atomically. Verified 15 wrappers, no anonymous execution, the valid batch, invalid-item rollback, duplicate rejection, final-response lock and outsider denial in a rolled-back synthetic fixture. Existing 12 answers and two submissions preserved. The advisor additionally reports project-wide leaked-password protection disabled; review before real onboarding, without unilateral shared Auth changes.

# Synthetic database installation — 2026-12-28

The initial MPBI database was installed in the designated multi-project Supabase sandbox (PostgreSQL 17). These files record the **exact applied SQL** under server-reported migration versions. They are historical records, not an automatic deployment pipeline. Do not replay them on the existing instance.

- `20261228082712_mpbi_synthetic_core_and_evidence.sql`: 19 tables in `mpbi_private`, 14 security-invoker wrappers in `mpbi_api`. Corrects two malformed dollar-quoted function bodies in the candidate core. Explicit privileges, RLS deny by default, checked internal functions and synthetic-only study constraint.
- `20261228082751_mpbi_foreign_key_indexes.sql`: eight covering indexes identified by the performance advisor.

## Verified on the designated database
- Preflight: zero application schemas/tables, zero Auth users, zero custom triggers on Auth users. No modification to existing projects or shared Auth configuration.
- Both migrations succeeded and were listed in server history.
- Both existing SQL fixtures (`../test-isolation.sql`, `../test-evidence.sql`) executed successfully with simulated database roles and synthetic Auth identities, within transactions rolled back. They are not real authentication tests; do not use them in a populated/shared production database.
- Final check: 19 private tables, 19 RLS-enabled, 14 wrappers, zero persisted studies, Auth identities, or audit rows, zero public tables. Sequence values may have advanced during rolled-back tests.
- Security advisor: 19 INFO findings for RLS enabled without policies; intentional deny-by-default for private tables accessed only through checked RPCs. No higher severity findings returned. See https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy
- Performance advisor: no unindexed foreign keys after index migration; unused-index INFO findings expected on empty tables. Retain indexes until workload evidence supports changes.

## Deployment boundary
No Data API schema exposure or Auth settings changed; no invitations, real study data, secrets, or browser client configuration. No automatic GitHub/Supabase deployment. Next step: verify actual Auth and API calls on synthetic accounts, implement provisioning and invitation lifecycle, confirm cross-project isolation, and connect frontend. No real panel or patients until institutional governance, protocol and privacy requirements are cleared. Database owner privileges are shared across this Supabase instance; schema isolation is not tenant-level infrastructure isolation. 

For future DDL, create and review migration separately, scope to MPBI schemas, and recheck other applications before any project-wide setting change. Historical candidate fixtures remain restricted to disposable/test environments.
