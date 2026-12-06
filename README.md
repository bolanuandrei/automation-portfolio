# Automation Portfolio — Andrei Bolânu Teslaru

Production automations I designed and shipped: process mapping, low-code implementation, API integration, and the results they produced.

**Stack:** n8n · Google Apps Script · REST APIs · Make · ZapierDocker · Python (basic) · Third-party SAAS

📍 Timișoara, Romania · Open to remote / hybrid
🔗 LinkedIn (https://www.linkedin.com/in/bolanuandrei/) · ✉️ bolanu.andrei@gmail.com

---

## Case studies

| # | Project | Problem solved | Stack | Result |
|---|---|---|---|---|
| 01 | [Self-service sponsorship contract generator](./build/01-contract-generator/) | Manual contract drafting for every NGO sponsor | n8n, Gotenberg, Google Sheets, company registry API | Contract issued in under 2 min, unattended |
| 02 | [AI visual check monitoring](./build/02-visual-check/) | Sites broken by WordPress/plugin updates discovered by clients, not by us | n8n, ApiFlash, Claude Vision, Telegram, SMTP | 7 pages checked weekly, zero manual review, fails loud |
| 03 | [Multi-site uptime monitoring with alert suppression](./build/03-uptime-monitoring/) | No visibility when a client site went down | n8n, HTTP checks, workflow static data | 10 endpoints, 30-min interval, no alert spam |
| 04 | [RSS-to-Google Business Profile publishing](./build/04-gbp-publishing/) | Manual reposting of every new article | n8n, RSS, GPT, Google Business Profile API | Weekly publishing, duplicate-safe |
| 05 | [Quiz lead capture with conditional routing](./build/05-lead-capture/) | Leads sat in a form, follow-up depended on memory | n8n, webhooks, AcyMailing REST API | Instant list subscription + owner alert |
| 06 | [Centralized failure alerting](./build/06-error-handler/) | Automations failed silently | n8n error trigger, SMTP | Single handler wired into every workflow |
| 07 | [Self-maintaining servers with one-tap approval](./build/07-server-maintenance/) | Manual patching of 2 servers and 11 WordPress sites, late vulnerability awareness | n8n, Python, Bash, Hetzner Cloud API, Telegram, GitHub, Coolify API | Daily monitoring, snapshot-first runs, one Telegram tap per maintenance |
---

## Background

13 years across enterprise networking (Nokia/Alcatel-Lucent), security support
(Juniper JTAC), QA automation, and process digitalization. Currently leading
digital transformation at a public social services institution and running
automation projects through my own agency.

**Certifications:** JNCIA (expired 2025) · ISTQB Foundation · CCNA 1–4 · NRS1 · Docker Fundamentals

---

## Note on client data

All workflows are anonymized. Credentials, endpoints, workspace IDs and
identifying client information have been removed. Work performed under public
sector employment is described at process level only, without implementation
detail.
