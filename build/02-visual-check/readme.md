# Catching broken layouts before clients do

**Context:** Small web agency maintaining production WordPress sites across shared infrastructure.
**Role:** Sole designer and implementer
**Stack:** n8n · ApiFlash · Claude Sonnet (vision) · Telegram Bot API · SMTP
*(v1–v2 used Google Gemini; see "v3" below for why and what changed)*

---

## The problem

Plugin updates, theme changes and cache misconfiguration break layouts
silently. HTTP monitoring returns 200 on a page whose stylesheet failed to
load — the server is healthy, the page is unusable. We found out when a
client called, which meant the problem had already been live for hours or days.

**Constraints:**
- No budget for a commercial visual regression platform
- Traditional pixel-diff tools produce constant false positives on sites with rotating content, dynamic banners and A/B tests
- Had to work across sites on different builders (Divi, Bricks)

---

## The approach

Pixel-diffing was the obvious answer and the wrong one. These sites change
legitimately every week — a diff-based tool would have cried wolf until we
stopped reading the alerts.

| Option | Why rejected / chosen |
|---|---|
| Pixel-diff against a baseline | Rejected — dynamic content makes every run a false positive |
| Commercial visual testing SaaS | Rejected — per-site pricing, more capability than needed |
| Synthetic browser tests with assertions | Rejected — brittle selectors, high maintenance across 7 different themes |
| **Screenshot + multimodal LLM judgment** | **Chosen — evaluates "does this look broken" the way a human would, tolerant of legitimate change** |

The insight: I didn't need to detect *change*, I needed to detect *breakage*.
Those are different questions, and a vision model can answer the second one.

**Prompt engineering was the actual work.** The first version flagged every
site with a lazy-loaded image as broken. The working version explicitly
instructs the model to ignore missing images when the overall layout holds,
ignore text content entirely, and return a strict JSON object rather than
prose. Constraining the output shape is what made it usable downstream.

---

## Implementation (current, v3)

1. Weekly schedule trigger, Saturday 06:00 local time (before business hours,
   after the week's updates have landed)
2. Site list defined in code — a deliberate choice over a database, since
   it changes rarely and lives with the workflow
3. Loop per site, sequential rather than parallel, to stay inside API rate limits
4. Fresh full-page screenshot at 1920px: captured after network idle, with
   page scroll to trigger lazy-loaded content, cookie banners hidden
5. Downscale only if taller than 7,900 px (vision API limit is 8,000 px per side)
6. Vision model classifies the image, returns `{"broken": bool, "reason": str}`
7. A parse step extracts the verdict defensively; a failed analysis becomes an alert
8. On breakage: Telegram message and email, both with the reason and the original screenshot

📄 `workflow.json` — current version, importable, keys and identifiers removed
📄 `workflow-v2-copy-audit.json` — earlier experiment that added a copywriting audit to the same check

---

## v3 — the monitor that was silently not monitoring (Dec 2026)

A routine review found the workflow had been reporting every site as healthy
without analysing anything. The vision node had been disconnected during an
earlier edit; the condition downstream evaluated an empty value as "not
broken", so every run finished green. No errors, no alerts — the exact
failure mode the workflow was built to catch, one level up.

Rebuilding it surfaced four more real-world problems, each found by running
it against live sites rather than by reading the code:

| Problem found in testing | Root cause | Fix |
|---|---|---|
| Every page "OK" for months | Vision node disconnected; empty value read as `false` | Rewired; a failed or unreadable analysis now raises an alert instead of passing |
| False alarm on a healthy site | Screenshot API caches captures for 24 h by default — the run re-used a capture taken while the site was loading slowly | `fresh=true`, wait for network idle, scroll page, 3 s settle delay |
| API rejected one page ("Bad request") | Full-page capture ~10,600 px tall; the vision API refuses images over 8,000 px | Proportional downscale step, only when needed |
| False alarm on another healthy site | The model wrote its JSON answer twice; a greedy parse merged both into invalid JSON | Parser takes the first valid object with a boolean `broken` key |
| Alerts on cosmetic issues (uneven cards) | Prompt asked "does this look broken" — too broad | Prompt scoped to update-induced breakage only: missing CSS, PHP / 500 errors, maintenance mode, raw shortcodes, unrendered builder sections, missing icon fonts. Design choices and not-yet-loaded content are explicitly out of scope; "when in doubt, OK" |

**Lessons I'd apply to any monitor:**
- **Fail loud.** A check that can't complete must alert, not pass. The
  original design defaulted to "healthy" on missing data, which is how it
  stayed blind without anyone noticing.
- **Know your inputs' caching.** The most misleading result came from a
  stale screenshot, not from the model.
- **Define the question narrowly.** "Is this broken after an update?" gets
  far more useful answers than "is anything wrong with this page?".

Also added in v3: Telegram alerts with the screenshot as a document (photos
that tall are rejected by Telegram), and on-canvas notes describing every node
so the workflow can be maintained without opening each node.

---

## Result

| Metric | Before | After |
|---|---|---|
| Detection method | client complaint | automated weekly check |
| Pages covered | 0 | 7 (agency, NGO and client sites) |
| Manual review time | 40 min/week | 0 |
| Alert channels | — | Telegram + email, screenshot attached |
| v3 validation run | — | 7/7 pages classified correctly, 0 false alerts |
| Screenshot cost | — | 7 captures/run on the free tier (100/month) |
