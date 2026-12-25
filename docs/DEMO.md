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

## v0.3: questionnaire editor and scientific dashboard
- Open Indicator Bank to create or revise a synthetic indicator in both languages; ID is stable and each revision increments version. Archive/restore also records a revision. The history shows previous wording. No edits to existing open or closed snapshots.
- To apply revised or new items, close and release Round 1, create Round 2 as draft, select Round 2 and open Indicator Bank. Choose active indicators and apply to the draft explicitly, then open round. Revised items display previous-version feedback with a warning, not a direct change comparison.
- After closing a round, view coordinator results and filter the distribution chart by criterion; counts, valid N, explicit abstentions, median and Q1–Q3 shown. Quantiles use type 7; a single rating has identical quartiles. No pooling across criteria. Download aggregate CSV containing item versions, thresholds, status and denominators; raw CSV adds item version. Both synthetic.
- The synthetic item bank and audit are not database-backed or protected by authentication. Edits and exports must be reviewed, and production must enforce these constraints server-side. No clinical instrument thresholds, real data or deployment.

UI smoke check with a minimal DOM shim: `node tests/ui-smoke.test.mjs`. It does not replace browser, accessibility or visual verification.

## v0.4: scientific reporting
- The Scientific report tab is available after closing a round. Report participant flow, response rate, previous final participants reinvited, retained, not retained/not reinvited, and current final without previous final. Retention uses only previous final participants reinvited as denominator.
- Adjacent rounds: compare same item version and wording under identical configuration, by separate criterion, showing previous/current valid N, high share, difference in percentage points, paired valid N and median of individual rating differences. New/revised/not repeated items remain listed with reason and no quantitative difference. Configuration changes disable quantitative comparison. No imputation, significance tests or causal conclusions.
- Download synthetic Markdown report, participation CSV, comparison CSV when available, a JSON snapshot containing aggregate report data and versioned item wording, and JSON codebook. Reports contain no identifiers of panelists. Raw response export stays separate. Snapshot includes configuration, counts and item wording but is not a cryptographic signature or official approved report.
- Tests: node tests/scientific-report.test.mjs. Browser/visual QA and production governance still required.

## v0.5: evidence matrix and decision log
- Initial bibliographic candidates: the parent MPBI article and cited references 35, 36, 38, 40, 42, 43. Entries are references, not independent evidence appraisal; no primary full-text verification or clinical weighting implied. Candidate links to illustrative items are not validated item mappings.
- Select exact item version, view and add sources (normalized DOI optional), create candidate links with rationale and limitations. A simulated reviewed link requires simulated review of its source first. A source may be excluded; excluded sources cannot provide current coverage. Review states append events rather than overwrite history. Candidate links do not automatically carry over when item wording/version changes.
- Propose retain/revise/remove/defer with rationale, optional closed round matching exact item version, evidence link snapshots, and review decision separately. A decision does not mutate any questionnaire, published round or scoring rule. No permanent records or real reviewer identity until backend enforcement.
- Export versioned evidence, decisions, and full synthetic history; CSV protects common spreadsheet formula prefixes. Text is plain text in browser. Do not enter actual confidential or copyrighted source content.

## v0.6: synthetic MPBI Scoring Lab
- Choose one of six fictional profiles A–F (including missing and completely missing examples). Sliders modify only already normalized 0–10 illustrative domain values; checkbox marks a domain missing. Re-enabling a missing value initializes it at zero (explicitly interactive, not imputation).
- Equal sum = sum of all 5 domains (0–50) only when complete. Weighted = 5 × sum(normalized weight × domain). Relative weights are normalized to sum 1. Complete-case mode is default; optional observed-only renormalization = weighted known contribution / observed weight, only when observed weight >0. Partial unweighted sum with count is shown separately, never presented as comparable. Bounds set missing domains to 0 or 10 in the full weighted sum; mathematical bounds, not confidence intervals. Maximum × 5 is a deliberately extreme noncompensatory comparator for complete profiles only.
- Sensitivity changes one normalized weight by ± selected percentage points, clipping to [0,100], redistributing remaining weights proportionally (evenly when all other weights are zero). Ten cases retained, minimum/maximum over calculable cases, not probabilistic uncertainty. Rank effects compare equal versus weighted order among complete synthetic profiles only, distinguish strict reversals, gained/lost ties, and report denominator. No clinical levels or intervention recommendations.
- CSV and JSON include inputs, missing policy, normalized weights, results, sensitivity and rank metadata. No persistence beyond page memory. All proposed formulas are research alternatives, not protocol-approved or empirical findings.
