# Self-maintaining servers with one-tap human approval

**Context:** Two production VPS on Hetzner Cloud. One hosts 11 WordPress sites (control panel + OpenLiteSpeed); the other runs the agency's automation stack (n8n on Coolify / Docker).
**Role:** Sole designer and implementer
**Stack:** n8n · Python · Bash · Hetzner Cloud API · Telegram Bot API (send-and-wait approval) · GitHub API · WP-CLI · Coolify API · Wordfence Intelligence · CISA KEV

![Architecture](./architecture.jpg)

---

## The problem

Keeping two servers and 11 WordPress sites patched was manual work: log into
each panel, update plugins one by one, hope nothing broke, and hear about
serious vulnerabilities days late from newsletters. The update itself takes
minutes; the risk is in what it touches. A plugin update that breaks a
client site at 7pm on a Friday is worse than no update at all.

Off-the-shelf options split the problem badly. WordPress auto-updates and
WordPress management dashboards cover plugins only, not the OS, the control
panel or the automation host, and none of them take a server snapshot first.
An AI agent with shell access could do everything, which is exactly the
problem.

**Constraints:**
- Every change must be approved by a person, from a phone, in seconds
- Nothing runs without a restorable full-server snapshot taken first
- The automation server has to update itself, including n8n, which goes down mid-run
- No new monthly SaaS cost; everything self-hosted
- Every plan and every run documented, so the history is auditable

---

## The approach

| Option | Why rejected / chosen |
|---|---|
| WordPress auto-updates | Rejected — plugins only, no snapshot, no rollback, failures surface as a broken site |
| WordPress management SaaS | Rejected — still WordPress-only; the OS, control panel and n8n host stay manual |
| AI agent with SSH access | Rejected — non-deterministic actions on production servers |
| **Deterministic scripts on each server + n8n orchestration + Telegram approval** | **Chosen — predictable steps, one human decision, full audit trail** |

**Separation of deciding and doing.** Monitoring finds what needs attention,
a script on each server builds a plan, I approve it on Telegram, and the
same script executes exactly that plan. n8n orchestrates but never improvises.
An AI assistant (Claude, through n8n's MCP server) is limited to read-only
diagnosis and *proposing* fixes, which go through the same approval button.

**A forced-command SSH gate instead of trusting the orchestrator.** n8n's
SSH key on each server is pinned to `gate.sh` in `authorized_keys`, restricted
by source IP. Whatever n8n sends, only seven commands pass, and their
arguments (plan id, domain, plugin slug, version) are regex-validated before
execution. Everything else is refused and logged. If the n8n instance were
ever compromised, the blast radius is "can trigger a pre-approved plan", not
"root shell on the hosting server". This came straight from my network
security background: authorize the action, not the identity.

**Snapshot first, then act.** After approval, n8n asks the Hetzner API for a
full server image and polls it every 30 seconds. If the snapshot fails or
takes longer than ~40 minutes, the run never starts. A daily cleanup
workflow prunes n8n-made snapshots older than three days, always keeping
the newest one, so the safety net costs about €1/month.

**Blast radius control inside the run.** WordPress sites are updated one at
a time, canary site first and the most critical site last. Each site gets a
database dump, updates are pinned to the exact versions in the approved plan,
and a smoke test (origin request, cache-busted, compared to a pre-run
baseline) runs after every single update. A plugin that breaks a site is
reverted automatically and the run stops. A plugin that requires a newer
WordPress core is marked *skipped* and the run continues.

**The self-update problem.** The n8n server cannot be maintained by an n8n
workflow that stays alive: backups, the n8n image update and reboots all
take n8n down. So the workflow only plans, gets approval, takes the snapshot
and starts the run, which detaches on the host (`systemd-run`) after a
60-second pause so the workflow can finish cleanly. The host script then
does the work, reports straight to the Telegram API (so I get the result
even if n8n fails to come back), and calls an n8n webhook at the end. That
webhook writes the log to GitHub and sends a confirmation, which doubles as
proof that n8n and its task runners work after the update. There is no
automatic rollback for n8n: database migrations are one-way, so the safety
net is the verified backup plus the snapshot.

---

## Implementation

Eleven n8n workflows in four groups:

| Group | Workflow | Role |
|---|---|---|
| Monitoring | Inventory push | Each server posts its software inventory daily (WP-CLI, control panel, OS security, Docker) → n8n Data Table |
| | Version & vulnerability monitor | 08:10 daily + `/verifica` `/status` Telegram commands; compares inventory with php.net, GitHub releases/advisories, CISA KEV; deduplicated alerts via workflow static data |
| | Wordfence webhook | Real-time WordPress vulnerabilities matched against installed versions; critical + patch available → triggers maintenance |
| Hosting server | Maintenance (plan + approval + run) | Fri 19:00, manual, or called by a critical alert (rate-limited to one emergency run per 3 h) |
| Automation server | Maintenance (plan + approval + start) | Sat 19:00 or manual; hands over to the detached host script |
| | Maintenance report | Authenticated webhook called by the host script → log to GitHub → Telegram confirmation |
| Tools | Diagnostics | Read-only health check, callable by the AI assistant |
| | Plugin rollback | AI proposes → validation → Telegram approval (30 min, silence = no) → rollback → smoke test |
| | Snapshot on demand | Snapshot or list servers, before manual interventions |
| | Snapshot cleanup | Daily prune of n8n-made snapshots > 3 days, newest always kept |
| | Approval button test | Sandbox for the Telegram approval node |

Main flow of the hosting-server workflow (`workflow.json`):

1. Trigger: weekly schedule, manual, or execute-workflow call from a critical alert through a 3-hour gate
2. `plan` over SSH → JSON with items tagged `auto` / `separate` / `blocked` + a markdown report
3. Plan committed to the documentation repo on GitHub
4. Telegram send-and-wait approval with ✅ / ❌ buttons, 24 h limit
5. Hetzner snapshot via API, wait loop with status check and hard timeout
6. `run <id>` starts the detached execution on the server
7. Status loop every 2 minutes (hard timeout ~90 minutes), collecting failed and skipped steps
8. If a reboot was scheduled: wait, then `postcheck <id>`
9. `log <id>` committed to GitHub, summary sent to Telegram with the snapshot id

**Key technical decisions:**
- **Snapshot inline, not as a sub-workflow.** A Wait node inside a called sub-workflow can let the parent continue before the child finishes. For a safety gate that is unacceptable, so the snapshot loop lives in the main workflow.
- **Loops with an explicit round counter.** Every wait loop reads `$runIndex` and throws after a fixed number of rounds, so a stuck snapshot or a hung run fails loudly instead of waiting forever.
- **Telegram messages in HTML parse mode.** Markdown mode broke on underscores in plugin slugs (400 "can't parse entities").
- **The scheduled and monitoring workflows point to the shared error handler** ([case 06](../06-error-handler/)), so a failure in the orchestration itself is not silent.

📄 `workflow.json` — hosting-server maintenance workflow, importable, anonymized (node names kept in Romanian; a glossary is in the canvas note)
📄 `gate.sh` — the forced-command SSH gate, anonymized
🖼 `architecture.jpg` — end-to-end flow across both servers

---

## Result

| Metric | Before | After |
|---|---|---|
| Servers under maintenance | 0 automated | 2 (11 WordPress sites + automation host) |
| Vulnerability awareness | days, by chance | daily check + real-time WordPress feed |
| Human effort per maintenance run | log into every panel, update one by one | read one Telegram message, tap one button |
| Snapshot before changes | manual, when remembered | every run, enforced |
| Plan generation (hosting server) | — | ~33 s, 54 items on first run (46 auto / 6 separate / 2 blocked) |
| Full-server snapshot (76 GB) | — | ~3 min, sites stay online |
| First real run, hosting server | — | completed in ~15 min, no reboot |
| First real n8n self-update | — | 2.48.8 → 2.49.8 in ~4 min, n8n offline ~2 min |
| Audit trail | none | every plan and run committed to GitHub |
| Additional monthly cost | — | ~€1 (one retained snapshot) |

---

## What I'd do differently

Restore is still manual from the Hetzner console. That was a deliberate
choice for the first version, because a one-tap restore is also a one-tap
way to lose a day of data, but a guarded restore button (snapshot id
pre-filled, typed confirmation) would cut recovery time when it matters.

The Wordfence webhook relies on a secret URL and does not yet verify the
HMAC signature Wordfence sends; that should come before anything else is
attached to it.

The monitor treats n8n and Coolify security advisories as active for 14 days
after publication, even after the fix is installed. Comparing them against
the installed version, the way the Wordfence matcher already does, would
remove the last source of repeated noise.

Finally, approval goes to a single Telegram chat, which means a single
approver. For a client setup I'd add a second approver or an escalation path
for when the first one doesn't answer within the window.
