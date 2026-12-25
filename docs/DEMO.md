# Synthetic Delphi workflow v0.2
The web application is a demonstration only. It simulates 12 panelists and six illustrative items, each rated independently on relevance, clarity and feasibility. It does not collect real data, has no sign-in, and resets on page reload. Roles are selectable only for demonstration and not a security boundary.

## Walkthrough
1. Open coordinator view with Round 1 seeded open (eight final submissions, four pending).
2. Switch to panelist E09; rate the six items on three criteria (or explicit abstention); submit final responses.
3. Switch to coordination, close the round; pending drafts excluded. Inspect criteria separately (valid denominator, abstentions, low/high percentages, consensus). Export synthetic CSV.
4. Release aggregate feedback; select items for the next round (suggestions include unresolved, insufficient or divergent criteria). Create draft, then open it.
5. Panelists see the previous aggregate and their own former final rating only. End-to-end audit is synthetic, in-memory only.
6. Reset the demo anytime.

Run locally with a static HTTP server (e.g. python -m http.server) and visit localhost. Run tests: node tests/consensus.test.mjs && node tests/delphi.test.mjs.

Config is deliberately provisional. No clinical instrument scoring, actual questionnaire, ethical approval, database migration, production authorization, immutable server audit, revised-item versioning or participant authentication implemented. A future backend must enforce all state transitions and authorization independently of browser controls. The app uses no network connections and contains no free-text patient fields. CSV rows contain only final synthetic rating records; absences and assignment counts require the separately displayed participation report.
