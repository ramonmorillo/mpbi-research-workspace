> **v0.10 update:** See [session boundary and activation gates](PILOT-PLAN.md); the database was installed in v0.9. The original plan below predates installation. No live Auth or invitations are activated by this release.

# Inactive Supabase integration contract (v0.8)

No account, project, secret, mail or login flow is provisioned. The public browser still runs the offline demo; the adapter module is not imported by the app. No dependency added. A future pinned supabase-js client can be injected into createApiAdapter; tests use a mock, not real HTTP. Calls use getUser (session verification), only the explicit mpbi_api schema and allowlisted functions; actual authorization is repeated in SQL per action. No generic RPC method, user-supplied actor or role, implicit retry of a write, browser service key, or persistent credential storage implemented. The context endpoint filters active memberships and rounds; it is navigation metadata, not client granted permissions. Synthetic-only check remains at database level.

## Invite and authentication release gates
1. Create dedicated isolated sandbox only after agreement. No existing Supabase projects touched. Confirm institutional data-governance before any real user data.
2. Disable public signup and anonymous sign-in (verify in dashboard), configure allowed callback URLs exactly, approved SMTP, email rate limits, secure session settings, MFA where required. No invitation link or token in logs.
3. Trusted server-only invite service (future): verify caller with Auth getUser then database recruiter role for target study; enforce idempotency, rate limits, explicit intended role and study. Admin inviteUserByEmail is a privileged server operation. Do not expose a service key or trust a user-metadata role. Do not grant membership from a successful link callback alone: map verified Auth user to explicit invitation transaction; conflict/manual reconciliation if Auth and DB steps fail. Existing user handling and revocation path must be tested separately. Provision panelist UUID separately from identity mapping; record consent version/withdrawal before assignment. Review institutional privacy and retention.
4. Middleware or browser workflow loads context only after verified login. Role-specific screens must never substitute for server checks. Handle forbidden/revoked/expired sessions with no data rendering; clear all cached study data on logout. No implicit offline fallback to live data. The current adapter has no actual sign-in/logout or session state manager yet.
5. Expose only mpbi_api; never expose mpbi_private. Confirm grants, RLS and all RPCs by actual REST requests under each role. Validate local schema plus evidence extension using SQL fixture; generate real migration using CLI per current docs after test execution. Check runtime, concurrency, disclosure, backups and advisors before any production integration.

Official references checked:
- https://supabase.com/changelog.md
- https://supabase.com/docs/reference/javascript/auth-admin-inviteuserbyemail
- https://supabase.com/docs/guides/api/using-custom-schemas
