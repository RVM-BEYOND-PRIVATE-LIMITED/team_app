# RVM App Plan

Build file for the development team: Prakash, Divyanshu, Rishi.
12 November 2026. Company: RVM Beyond Private Limited. Decision owner: Akshit Makhija (CEO).
Updated 12 November 2026 to match `BadaBhai_Brief_for_Prakash_2026-11-12.md`.

---

## 0. Read this first

1. This is the single source for what to build. Where it differs from the two student app specs of 28 October 2026 (Flutter Mobile Spec, Backend Spec), **this file wins**. Those specs remain the reference for engineering conventions (stack, CI, error shapes, test layout). Section 11 lists every change.
2. There are no dates in this file on purpose. The order of work is section 3.
3. Anything missing or unclear is either in section 13 (open decisions) or goes to the CEO. Never guess on money, access rights or student data.
4. Every outside API named here (Meta, Google, Razorpay, VdoCipher, Gallabox) changes often. Check the provider's current documentation before coding against it; do not trust the field names in this file.
5. Read this file together with `BadaBhai_Brief_for_Prakash_2026-11-12.md`. **On jobs, the job portal, companies, pricing and BadaBhai, that brief wins** over this file. This file covers RVM's own systems and RVM's side of the connection.

### 0.1 How to use this file with Claude

1. Put this file in each repository at `docs/RVM_App_Plan.md`.
2. Copy the block in 0.2 into `AGENTS.md` and `CLAUDE.md` at the repository root.
3. Give Claude one module at a time (sections 4 to 9), starting with "read `docs/RVM_App_Plan.md` sections 0 to 3 and section N; investigate the existing code and schema first; report before changing anything".
4. Each module ends with a **Done when** list. A module is finished when that list passes on staging, not when the screens exist.
5. A human reviews every database migration and every change that touches money or permissions.

### 0.2 Hard rules (copy into AGENTS.md)

```markdown
# Hard rules: RVM build

1. The database is SHARED by production systems (Scheduler, job portal, Team RVM backend).
   - Never connect to production from a development or agent session. Staging only.
   - Never create, alter, drop or write any table you do not own (ownership table in the plan, section 2.3).
   - Every migration is reviewed by a human and is reversible, or marked irreversible with a reason.
2. Investigate before changing. Read the existing code and schema, report findings with raw output, then change.
3. The server decides money, prices, dues, fee status, view counts and access. Apps only display.
4. Money is integer paise (bigint). Timestamps are stored in UTC and shown in IST.
5. Every mutating endpoint accepts an Idempotency-Key and is safe to retry.
6. Every state change that matters writes an audit row and an outbox event in the same transaction.
7. No secrets in code, logs or fixtures. Never log phone numbers, ID numbers, tokens or OTPs.
8. One writer per table. Another system reads through a view or calls the owner's endpoint.
9. A change ships with tests: unit tests for rules, an integration test for each endpoint.
10. When the plan is unclear or conflicts with what you find, STOP and ask. List the options. Do not pick silently.
11. Nothing student-facing or lead-facing is exported, downloaded or sent to any outside system unless the plan names it.
```

---

## 1. What is being built

| # | Piece | What it is | Users |
|---|---|---|---|
| A | **BadaBhai Campus and the Jobs tab** | The existing job portal (jobs.rvmcad.org) is renamed BadaBhai Campus. It serves students, inside the student app's Jobs tab, and the placement team. Companies use only BadaBhai | Students, alumni, placement team |
| B | **Sales CRM** | RVM's own lead system that replaces NeoDove: web portal plus a dialer in the Team app | Counsellors, Team Leader, Sales HODs, CEO |
| C | **Team app additions** | New modules inside the existing Team RVM Android app | All staff, by role |
| D | **Social media module** | Content cards, shoots and calendar inside the Team app, plus a data feed for the CEO's Claude project | Marketing, editors, faculty tagged on shoots |
| E | **Student app** | New Android app (Flutter). iPhone app later | Visitors, students, alumni |
| F | **Website backend** | Course purchase, batch choice, lead capture and a web version of classes and videos. The design is handled separately | Public, students on iPhone or laptop |

**Already built and staying:** the Scheduler (scheduler.rvmcad.org, the system of record for students, admissions, batches, fees, receipts, attendance, faculty), the job portal (renamed BadaBhai Campus in this build), and the Team RVM app with its backend (attendance punch, leave and approvals, Inbox and priority tasks, the Wall, Helpdesk, Me, My Team, faculty class marking, HR tools, push).

---

## 2. Architecture decisions

### 2.1 Systems

| System | Role in this build |
|---|---|
| **Scheduler** | Stays the system of record. Changes to it are allowed only where this plan names them, and only additive (new columns, tables, endpoints) |
| **Team RVM backend (ESS)** | Hosts every new staff-side module: CRM, social media, scorecards, fees dialer, placement tasks, shoots. Reuse its sign-in, capabilities, audit, notifications and push |
| **Student API** (new) | Serves the student app and the website. Own schema `lms` in the shared database. Deployed separately from the staff backend so student traffic can never slow staff attendance |
| **BadaBhai Campus** (the renamed job portal) and **BadaBhai** | Outside systems from RVM's point of view. Students and the placement team use Campus; companies use only BadaBhai, where every job lives. Reached by login hand-off and three small endpoints (section 4). None of their features are copied |
| **CRM web portal** | New web front end for the CRM, at its own address. Built in the same web stack as the Scheduler front end, so the team maintains one stack |
| **Team app, Student app** | Flutter. Team app: Android, existing codebase. Student app: Android first |

### 2.2 Sign-in

| Who | How |
|---|---|
| Staff | Existing Team RVM sign-in and session. The CRM web portal uses the same staff accounts |
| Student, visitor | Phone number and OTP (WhatsApp through Gallabox, SMS as fallback). One bound phone per student |
| Student into Campus | Hand-off token from the Student API; no second login (section 4.2) |
| Staff actions on student records | The Student API exposes `/staff/*` routes that accept the staff access token and check the staff capability. The Team app calls them directly |

### 2.3 Table ownership (one writer per table)

| Prefix or schema | Owner | Contents |
|---|---|---|
| Scheduler tables | Scheduler | Students, admissions, courses, prices, batches, rosters, instalments, receipts, attendance, faculty, fees follow-up, priority tasks |
| `hr_ess_*` | Staff backend | Existing Team RVM data |
| `crm_*` | Staff backend | Leads, campaigns, calls, dispositions, inbound calls, broadcasts |
| `sm_*` | Staff backend | Social media cards, shoots, accounts, post matches, post metrics |
| `metrics_*` (views) | Staff backend | Read-only scorecard views over Scheduler and CRM data |
| `lms.*` | Student API | Student accounts, devices, consents, bookings, payments, videos, views, classes online, community, complaints, quizzes, placement proofs, payouts, referrals |
| Campus and BadaBhai tables | Campus and BadaBhai | Jobs (all in BadaBhai), applications, company accounts, credits, drives, the company calling list |

Cross-system needs go through an endpoint or a read-only view, never a direct write. Examples: the Student API creates a lead by calling `POST /internal/crm/leads`; a payment captured by the Student API is recorded as a receipt by calling a Scheduler endpoint (section 10.1).

### 2.4 Outside services

| Service | Used for | Notes |
|---|---|---|
| Razorpay | Student payments | Orders created on the server; payment counts only on the signed webhook; nightly reconciliation |
| RazorpayX payouts | ₹1,000 placement cash and referral cash | Verified UPI or bank account; payout only after staff approval |
| Gallabox (WhatsApp Business API) | OTP, transactional messages, month-end bulk messages | Templates approved in advance |
| Meta Lead Ads | Facebook and Instagram leads into the CRM automatically | Needs Meta app review |
| Instagram and YouTube APIs | Reading RVM's own posts and numbers for the social module | Read only. Nothing is ever posted through an API |
| IVR provider | Sends each inbound call to the CRM by webhook | Provider name pending (section 13); build a generic receiver with one adapter per provider |
| Google Calendar and Meet | Online and hybrid classes with automatic recording | Needs Workspace Business Standard or higher for hosting faculty |
| VdoCipher | Protected video playback with watermark | App and web |
| Firebase | Push notifications | Already used by the Team app |

---

## 3. Build order and who builds what

### 3.1 First items

| # | Item | Owner |
|---|---|---|
| 1 | The paper giving RVM's new app and CRM code to RVM Beyond Private Limited, signed by every developer. It runs in the background with the other papers between the two companies and does not hold up the build | CEO, all three developers |
| 2 | Staging database and staging builds for all three codebases; no agent session ever points at production | Prakash |
| 3 | Outside accounts opened (section 14). Meta app review and Play Console take longest, so they start first | Prakash; CEO approves payments |
| 4 | Test export from NeoDove: lead list, disposition log and call log for the Sales pipeline, to find any export limits | Prakash |
| 5 | Read-only discovery of the Scheduler and job portal tables this plan touches, written to `docs/existing-schema.md` | Prakash |
| 6 | One number for the CEO: how many days the brief's steps 1 to 6 take with the Sales CRM running alongside | Prakash |

### 3.2 Streams

| Stream | Lead | Work |
|---|---|---|
| **1. BadaBhai Campus and platform** | Prakash | The brief's steps 1 to 6 (rename, Jobs tab, company side on BadaBhai, credits and payments, the link, moving companies) with RVM's side in section 4; student sign-in and Scheduler bridge; payments and receipts link; NeoDove data move; review of every migration |
| **2. Sales CRM and integrations** | Divyanshu | CRM backend and web portal (section 5), IVR receiver, Meta leads, Gallabox, then the social data feed, Meet and video pipeline |
| **3. Apps** | Rishi | Student app shell with the Jobs tab, then the Team app modules (CRM dialer first), then the full student app |

### 3.3 Order

| Stage | Built in parallel | Done when |
|---|---|---|
| **1** | **1A The brief's six steps, in its order:** (1) rename the portal to BadaBhai Campus and fix the false claims; (2) Jobs tab in the student app, with the student app shell (student sign-in, link to admission, fee gate, consent); (3) the company side on BadaBhai; (4) credits, packs, payments and the waiver switch; (5) the link between Campus and BadaBhai; (6) moving companies. **1B Sales CRM alongside** (backend, web portal, Team app dialer, IVR, lead sources, NeoDove data moved) | A student with full fee paid opens the Jobs tab already logged in and applies, and the company sees him on BadaBhai. Companies have moved under the conditions in the brief's section 5. The sales team works a full day in the CRM with NeoDove switched off |
| **2** | Team app: fees follow-up dialer, scorecards, security items. Social media module and shoot tasks | An Admin Manager chases overdue students from the app with no fee figure on screen. Marketing runs one week of content in the module |
| **3** | Student app core: joining, payments, batch choice, fee plan and fee hold, timetable, complaints, community, visitor features, placement proof with cash, referral. Website backend | A new student joins, pays, picks a batch and attends, with every rupee visible in the Scheduler |
| **4** | Learning: Google Meet classes with recording, recorded videos with one view, test marks, interview prep | An online class runs, records itself and appears as a one-view video for that batch only |
| **5** | Social data feed for the CEO's Claude project, CEO scorecard, items in section 13 once decided | The daily "what went live" check runs without anyone touching a card |

Stage 1A and 1B start together. Until companies move (step 6), they keep posting on the old portal as today; nothing is switched off early. Stages 2 to 5 follow, as before. Nothing in a later stage starts until its Stage 1 dependency is on staging.

---

## 4. Module A: BadaBhai Campus and the Jobs tab

This section covers **RVM's side only**. Everything about BadaBhai, BadaBhai Campus, companies, credits and prices is in `BadaBhai_Brief_for_Prakash_2026-11-12.md`, and that brief wins on those subjects.

### 4.1 Decisions

- The RVM job portal is renamed **BadaBhai Campus**: the same software, nothing rebuilt. The address stays jobs.rvmcad.org for now.
- Campus is for two groups only:
  - **RVM students**, inside the student app's Jobs tab: see jobs and apply.
  - **RVM's placement team**, on their existing screens: approve jobs meant for RVM students, schedule campus drives, post a job on a company's behalf, the company calling list, and a new switch to waive credits.
- **Companies use only BadaBhai** (app and web). They post jobs free, see every applicant, buy credits and ask for a campus drive there. Campus gets no new company features, and its company login is retired once companies have moved.
- **One till, on BadaBhai.** Campus stops selling its own plans once companies move.
- **We build straight for this.** There is no in-between version where companies use both. Until the move, companies keep posting on the old portal as today.
- **Every job lives in BadaBhai.** The company chooses who sees a job: BadaBhai workers, RVM students, or both. Campus shows students the jobs marked for RVM, after the placement team approves them. When a student applies in the Jobs tab, the company sees him in its BadaBhai applicant list, labelled as an RVM student.
- Jobs open **only after the full fee is paid**. The check lives in RVM's Student API.
- Jobs tab header: RVM and BadaBhai Campus logos at equal size. Everywhere else in RVM's apps, RVM only. The header is loaded from the server so it can change without an app update.
- RVM students never appear in company search. A company reaches a student only when he applies. The placement team can open RVM students to one named company's search; each student is asked in the app at that time.
- Opening an RVM applicant's contact costs the company 1 credit. RVM's placement team can waive it for one company or one job.
- RVM students can apply to BadaBhai jobs from the same Jobs tab.
- A student or alumnus never pays for placement, including campus drives for alumni.
- Nothing paid for employers is built in RVM's apps. No plan, payment or credit screen is built on Campus.
- **Stays in RVM's system:** placement proof, the ₹1,000 reward, referral, the alumni label and the fee check.
- The papers between the two companies (the Campus software belongs to BadaBhai; RVM's new app and CRM code belongs to RVM; BadaBhai may call RVM's company list) run in the background and do not hold up the build.

### 4.2 RVM side (Student API and student app)

| Piece | Rule |
|---|---|
| Fee gate | `GET /v1/me/jobs-access` returns allowed or not, with the reason (fee pending, consent missing). Allowed only when the admission's full fee is paid |
| Consent | Required line at sign-up: "Share my profile with companies I apply to." Optional line: "Use my placement story in RVM's marketing." Each stored with text version and date in `lms.consents`. Jobs stay closed without the first |
| One login | The same phone number and OTP works across the RVM app, Campus and BadaBhai |
| Hand-off | `POST /v1/me/campus-handoff` returns a signed token valid for 60 seconds, single use, for this student. The app opens Campus's student side in an in-app web view with that token; Campus exchanges it for its own session. Every student feature of the portal works there |
| Student fields BadaBhai and Campus may read | `GET /internal/campus/students/{ref}` returns only: name, phone, course, branch, current student or alumnus, test score. Only for students with the first consent. Never fee status, attendance or documents |
| Selection signal | `POST /internal/campus/selection-events` (student ref, company, job title, selected or hired, date), sent when a company marks an RVM student selected or hired on BadaBhai. Creates an "upload your proof" prompt for the student and a verification task for the placement team (section 6.5). The company's mark alone never releases money |
| Named-company search | `POST /internal/campus/consent-requests` (student refs, company, job). The app asks each student at that time; the answer is stored and returned |
| Alumni label | One year after the course end date the student's status becomes Alumni. Stored as a field; shown in both apps |

Internal endpoints use a service token and an IP allow-list, and every call is audited.

### 4.3 The BadaBhai and Campus side

Built by Prakash from `BadaBhai_Brief_for_Prakash_2026-11-12.md`, in the brief's order:

| Step | What | RVM-side piece it needs |
|---|---|---|
| 1 | Rename the portal to BadaBhai Campus; remove the false claims; add Lucknow | None |
| 2 | Jobs tab in the RVM student app, behind the full-fee check | Student app shell, fee gate, consent, hand-off (4.2) |
| 3 | The company side on BadaBhai, app and web | Selection signal intake (4.2) |
| 4 | Credits, packs, payments and the placement team's waiver switch | None |
| 5 | The link: BadaBhai jobs show in the Jobs tab; student applications go back to the company on BadaBhai; the RVM-student tag | Student fields endpoint, consent requests (4.2) |
| 6 | Moving companies to BadaBhai, under the conditions in the brief's section 5 | None |

Campus also gets a simple "attended" tick on campus drives.

### 4.4 Done when

- A fully paid student taps Jobs and lands in Campus logged in; a student with fee pending sees why it is closed.
- BadaBhai and Campus can read the six fields for a consenting student and get a refusal for anyone else.
- A test "selected" mark by a company on BadaBhai produces the student prompt and the placement task in RVM.
- A student's application from the Jobs tab appears in the company's applicant list on BadaBhai.

---

## 5. Module B: Sales CRM

Replaces NeoDove. NeoDove licences expire on 26 December 2026.

### 5.1 Structure (copied from NeoDove, which the team already knows)

```
Pipeline: Sales
  Stages (with allowed moves): OPEN → Not connected → IN PROGRESS → CONVERTED / LOST
    Tags per stage
  Campaigns (for example Enquiries, Walk In Form, Inbound Calls)
    Leads: one record per phone number
      Calls, dispositions, follow-ups, remarks, timeline
Users → role → scope
```

**Stages and tags to create (as in RVM's NeoDove today):**

| Stage | Tags |
|---|---|
| OPEN | diploma lead; call did not pick but info sent |
| Not connected | none |
| IN PROGRESS | warm; hot; cold; soon to arrive; registration stage; diploma lead; guaranteed admission |
| CONVERTED | converted; move to enquiry |
| LOST | already purchased; not interested; call not connected; existing student; moved to enquiries; irrelevant |

**Lead properties (the 12 in use, all text):** status, ad type, when student can join, present salary, qualification, work experience, software, details, company name, designation, contact person name, other info. Keep the "up to 40 custom properties" setting.

### 5.2 Roles and what each sees

Everyone below also calls; the higher roles simply see more.

| Role | Who | Sees | Can do |
|---|---|---|---|
| Counsellor | Every caller | Only his own leads. A lead he does not own opens only when he enters its exact phone number | Call, dispose, set follow-up, add a lead, transfer a lead to himself (5.6) |
| Team Leader | Pooja | Every lead of the counsellors in her scope | All of the above, re-allot leads, IVR on/off, live calls screen, alerts |
| Sales HOD | The sales managers | Every lead in their scope | All of the above, campaigns, uploads, bulk actions, reports, bulk WhatsApp, export (every export logged) |
| CEO, Super Admin | | Everything | Everything, plus settings and roles |

Scope is a list of campaigns, brands or branches attached to the user, editable by the CEO. Default for a new user is Counsellor with no scope beyond his own leads.

### 5.3 The dialer (Team app, and the same on web)

- **Home:** Start button serves leads one after another in priority order. Break button. Counts for today: follow-ups due, missed, callbacks waiting.
- **My Leads buckets:** All, Uncontacted, In progress, Follow-up, Not connected; each with View and Start calling.
- **Follow-up calendar (priority feature):** day and week view of the counsellor's follow-ups; overdue in red; tap to open the lead.
- **Lead screen:** name, masked number, Call button, WhatsApp template button, properties, and a timeline of every call, remark, stage change and transfer.
- **Call:** tapping Call opens the phone's own dialer with the number filled in. No call permission and no call-log permission is requested. On web, Call sends a notification to the counsellor's phone; one tap opens the dialer.
- **Dispose (mandatory before the next lead):** "Was the call connected?"
  - **Connected:** call script (education; work experience; course package), then stage, tag, next follow-up date and time, remark. Remark is mandatory. Follow-up is mandatory unless the stage is CONVERTED or LOST.
  - **Not connected:** reason (did not pick, busy, disconnected, switched off, out of coverage, could not be completed, other, invalid number, incoming not available, number not in use), next follow-up (1 hour, 6 hours, 1 day, or pick), remark with voice typing.
- **Retries:** each not-connected reason has a retry count and gap; after the last failed retry the lead closes as lost by the system. Invalid number and number not in use close on the first failure. Copy RVM's current NeoDove retry settings at migration.
- **Auto-dial next lead** toggle.
- **Add lead:** any user; name, number, source, campaign; then dispose it on the spot.
- **Notifications:** callback allotted (high priority), lead assigned, follow-up due, a morning summary of the day's follow-ups, follow-up missed.
- **References:** friend's name and number captured on the lead screen create a new lead tagged with the referrer (feeds the referral reward, section 8.9).

**Order in which the dialer serves leads:** inbound callbacks waiting; follow-ups due now; uncontacted leads assigned to me; uncontacted unassigned leads (on-demand campaigns); in-progress leads with no follow-up; not-connected retries due.

**Known limit, accepted:** because calls go through the phone's own dialer, call recordings and call duration are not captured. The time from tapping Call to submitting the form is recorded instead.

### 5.4 Filters and lists (priority feature)

Lead list columns: name, masked number, campaign, stage, tag, owner, follow-up time, status, attempts, last call date, latest remark, source, properties.

Filters: saved filters; lead details and properties; owner; status (uncontacted, in progress, closed, follow-up, not connected, converted, lost, closed by system); stage; tag; latest disposition (connected or not); merged or reopened; created date; assigned date; source; follow-up (none, missed, today, tomorrow, next 7 days, next 30 days, upcoming, date range); attempts; disposition count and date.

Bulk actions (Team Leader and above): re-allot, move to another campaign, close, update stage or tag. Row actions: edit, view history.

### 5.5 Campaigns and lead intake

- **Campaign settings:** name, managers, agents (each with assignment on or off), priority, distribution (equal round robin; on demand; rule-based by property with a fallback), duplicate rule.
- **Duplicates:** one lead per phone number across the whole pipeline, matched on primary and alternate number. A repeat from any source is merged into the existing lead; if that lead was closed it reopens. No second record is ever created.
- **Sources:**

| Source | How it arrives |
|---|---|
| Facebook and Instagram lead ads | Automatically, through Meta's lead webhook, within a minute of the form being filled; stores ad, form and campaign names |
| Website | Enquiry forms and course purchases, through `POST /internal/crm/leads` |
| Student app | Free lecture, quiz and book-a-visit sign-ups (section 8.10) |
| IVR | Every inbound call (5.6) |
| Manual | Add lead in the dialer |
| Upload | Excel or Google Sheet: choose campaign, map columns, see created, merged and reopened counts |
| Referral | References captured by counsellors, and referral links from the student app |

- **Converted automatically:** when an admission with the same phone number gets its first payment, the lead moves to CONVERTED and the admission stores the lead's source. This makes conversion and cost per admission exact.

### 5.6 Inbound calls and lead ownership

1. A caller dials the central number. The IVR cuts the call and says they will get a callback.
2. The IVR sends the number to `POST /webhooks/ivr/{provider}` (signed). Duplicate webhooks for one call are ignored.
3. The CRM matches the number to a lead (primary or alternate). No match creates a lead in the Inbound Calls campaign.
4. Routing: if the lead's owner is available it goes to the owner. Otherwise it goes to the available counsellor who has waited longest since his last allotment.
5. The counsellor gets a high-priority push and the callback sits at the top of his queue.
6. **Top rule: no lead waits for its owner.** There is no fixed callback time limit. If the counsellor holding a callback goes on break or punches out before calling, the callback returns to the queue and is routed again.
7. The lead belongs, permanently, to whoever handled it last. The sales bonus is team-level, so there is no credit dispute.
8. **Available** means: punched in on the Team app, not on break, and not busy. **Busy** runs from tapping Call to submitting the lead form. If a form stays open longer than a set time (default 10 minutes, a setting), the Team Leader is alerted.
9. **IVR on/off switch** for Team Leader and above. While off, calls are handled by hand with Add lead.
10. **Existing number entered by hand:** the system shows who owns it. The counsellor logs his call on that lead and can transfer it to himself in one tap. No approval; the transfer is logged.
11. **Live calls screen** (Team Leader and above; replaces the WhatsApp group): every inbound call today, who got it, whether it was called back, and callbacks still waiting, oldest first.

### 5.7 WhatsApp

- Template messages from the lead screen (for example "call not connected") through Gallabox.
- **Month-end bulk message:** Sales HOD or CEO picks a saved filter and an approved template, sees the count, and sends. Sends are queued and rate-limited; delivery status is stored per lead; opt-outs are honoured and stored on the lead.
- No personal WhatsApp linking by QR code.

### 5.8 Reports

| Report | Content |
|---|---|
| Counsellor scorecard (per day) | Calls started, connected, not connected; dispositions; leads in progress, converted, lost; follow-ups due and done on time (compliance %); first call time; average form time; breaks and break time; WhatsApp sent |
| Follow-up | Due today, missed, done on time, per counsellor |
| Lead disposition | Connected and not connected by reason |
| Stage and tag | Leads by stage and tag, by counsellor and by campaign |
| Campaign | Leads, uncontacted, in progress, converted, lost, closed by system |
| Source | Leads and conversions by source, ad and form |
| Inbound | Calls received, called back, average wait, still waiting |
| Login and activity | Punch-in, first call, breaks, last activity |

All reports respect role scope. Later, in the same module: ad spend pulled from Meta each day so cost per lead and per admission show beside each source.

### 5.9 Left out on purpose

Personal WhatsApp by QR; SMS and email templates; deal amount; a separate tasks module; trends charts; add-on upsell pages; unused marketplace integrations; branching call scripts.

### 5.10 Moving the data from NeoDove

- **What moves:** every lead in the **Sales** pipeline (55,043 on 8 November 2026) with all follow-up remarks, dispositions, stage and tag history, follow-up dates, properties, source and owner.
- **What does not move:** call recordings; the Placement, Feedback, Other and Singh Furncraft pipelines.
- **How:**
  1. Export lead summary, disposition log and call log from NeoDove as Org Admin (by campaign if the export is capped).
  2. Load into staging with an import script: users matched by mobile number; stages and tags matched by name; NeoDove's lead ID kept on each lead.
  3. Check totals by stage, tag, owner and campaign against NeoDove's own screens. Fix and repeat until they match.
  4. Switch-over day: counsellors stop disposing in NeoDove, a final export is loaded, the CRM goes live.
- Keep the raw export files in private storage.

### 5.11 Tables (staff backend, prefix `crm_`)

```
crm_pipelines, crm_stages (kind, position), crm_stage_moves (from, to), crm_tags
crm_campaigns (priority, distribution, duplicate_rule, paused), crm_campaign_members
crm_leads (phone unique, alt_phone, name, campaign, stage, tag, owner, status,
           next_followup_at, source, source_detail jsonb, props jsonb, attempts,
           last_contact_at, whatsapp_opt_out, neodove_id, admission_id)
crm_lead_events (lead, type, actor, payload jsonb, at)      -- the timeline; append only
crm_calls (lead, user, origin dialer|callback|manual, started_at, disposed_at, connected, reason)
crm_dispositions (lead, call, user, stage, tag, remark, script jsonb, next_followup_at, form_seconds)
crm_inbound_calls (provider, provider_call_id unique, caller, received_at, lead, routed_to, routed_at, status)
crm_user_state (user, on_break, busy_call, last_allotted_at, inbound_enabled)
crm_scopes (user, role, campaigns, brands, branches)
crm_retry_rules, crm_saved_filters, crm_uploads, crm_settings
crm_broadcasts, crm_messages (lead, template, status)
crm_ad_spend (date, ad, form, spend_paise)                  -- later
```

### 5.12 Security

- Numbers are masked in every list. The full number appears only at the moment of calling; every call tap is logged.
- No export or download for Counsellor or Team Leader. Exports by Sales HOD and CEO are logged with the filter used.
- The CRM works only while the user is punched in on shift (CEO and Super Admin excepted) and only on the user's bound phone or a signed-in web session.
- A counsellor cannot browse other people's leads; the only way in is the exact phone number, and that view is logged.

### 5.13 Done when

- A full day of calling runs on staging data: Start, call, dispose, follow-up, retry, auto-close.
- A Facebook test lead, a website form, an upload and an IVR test call each create or merge one lead, never two.
- An inbound call for an absent owner reaches another counsellor at once and the lead moves to him.
- A counsellor's token gets a refusal on another counsellor's lead, on any export, and outside shift.
- Lead totals by stage, tag and owner match NeoDove after the import.

---

## 6. Module C: Team app additions

The Team RVM app and its backend already exist. Everything here is added as new modules that follow the app's existing patterns for roles, capabilities, audit and push. One app for every department: after sign-in each person sees only what the role allows, and the server refuses everything else. Keep the app under 100 MB.

### 6.1 What each role gets (new items only)

| Role | New in this build |
|---|---|
| Everyone | "Shoots" in My Tasks when tagged on a video shoot (section 7.5) |
| Counsellor, Team Leader, Sales HOD | CRM dialer (section 5) |
| Faculty | Meet link on the class card; test marks; fee-hold flag on the roster; shoots |
| Admin Manager (own branch) | Pending counts; branch health without fee figures; fees follow-up dialer; student desk; scorecard |
| Head of Operations (all branches) | The same with fee figures; every Admin Manager's scorecard; complaints past 48 hours |
| Placement team | Company follow-up dialer; placement proof verification |
| Marketing, editors | Social media module (section 7) |
| CEO, Super Admin | Scorecards for all; targets; settings. The web super admin dashboard already exists and is refined later |

### 6.2 Faculty

- **Today's classes and student attendance** already exist and stay the most important screen.
- **Online and hybrid classes:** the class card shows a Join button when the batch has a Meet link (section 8.6). The faculty teaches in the lab and joins the same link; online students watch live; the class records itself. Attendance for online students is filled from Meet's participant list and the faculty can correct it.
- **Fee hold:** a student whose instalment is more than 2 days overdue shows "Fee hold" on the roster and cannot be marked present until paid.
- **Test marks:** at the end of each module the faculty gives a short test and enters each student's marks (about 2 minutes per batch). Stored through `POST /staff/test-scores`. Students see their score; a low score alerts the faculty and the department head.

### 6.3 Admin Manager and Head of Operations

**Pending counts (tap a count to open its list):** fee follow-ups due; students absent 3 classes in a row; app registrations waiting for a fee plan; paid students whose number is not linked; open complaints; phone-change requests; extra-view requests.

**Branch health:** admissions, joining (allotted against joined), attendance %, dropouts, overdue students by age. The Admin Manager sees counts only; the Head of Operations also sees rupee amounts and the total fees report.

**Fees follow-up dialer:** the branch's overdue students from the Scheduler's fees follow-up list: name, course, batch, days overdue, last remark. No amount is shown to the Admin Manager. Tap to call (opens the phone's dialer), then record Answered or No Answer, a remark and the next follow-up date. The record is written back to the Scheduler's follow-up data. The Admin Manager can work it himself or share the list with branch staff.

**Student desk (calls `/staff/*` on the Student API):**
- Link a paid student's phone number to his admission.
- Enter the instalment plan for a student who registered in the app.
- Reply to and resolve complaints.
- Grant extra video views to a student.
- Approve a phone change.

**Dropout reason (additive change in the Scheduler):** marking a dropout requires a reason from a fixed list: fees, got a job, distance, faculty, family, other.

### 6.4 Scorecards

Each person sees only the few numbers that make the level below work. Every number is green or red against its target. All are calculated from records (views named `metrics_*`), never typed.

| Admin Manager (own branch; no rupee figures) | Head of Operations (all branches) | CEO |
|---|---|---|
| Overdue students cleared this week | **Joining against target, per branch (the first number)** | Branches ranked against each other |
| Joining: allotted against joined | Every Admin Manager's scorecard side by side | Collections %, joining against target, joining rate, dropout rate |
| Branch attendance % | Collections against target, per branch (₹) | Fees overdue more than 60 days (₹) |
| Dropouts this week, each with a reason | Overdue fees by age (₹) | The Head of Operations' overdue tasks |
| Complaints resolved within 48 hours | Follow-ups done on time | |
| Fee follow-up calls done on time | | |

**Targets:** the CEO sets every target at first. A setting later lets the Head of Operations set the Admin Managers' targets.

### 6.5 Placement team

- **Company follow-up dialer:** today's follow-ups from the company calling list the placement team keeps in Campus, tap to call, record the outcome and next date. The records stay where they are today; RVM owns them.
- **Placement proof verification:** a task appears when a student uploads proof or when a company marks the student selected or hired on BadaBhai. The team calls the student (testimonial) and the company within 14 days, then approves or rejects with a note. Approval starts the automatic ₹1,000 payout (section 8.9). Tasks older than 14 days are flagged.
- Job and campus drive screens are not built in the Team app. The placement team's other work (approving jobs for RVM students, scheduling drives, posting a job for a company, the credit waiver switch) stays on their Campus screens.

### 6.6 Security (applies to the whole Team app)

1. One bound phone per employee. Signing in on a new phone needs HR approval (extends the existing device list and HR phone reset).
2. CRM, student data and fee screens work only while the person is punched in during the shift. CEO and Super Admin are exempt.
3. Phone numbers are masked in lists; calling is by tap; every reveal is logged.
4. No export or download of lists. Screenshots are blocked on sensitive screens.
5. One active session per person; sensitive modules lock after 30 minutes idle.
6. Alerts to HR and Super Admin: sign-in from a new phone, use outside shift hours, unusually many records opened.
7. Access ends the same day an employee exits.
8. Every view and edit of sensitive data is written to the audit log.
9. An independent security test of both apps, the CRM portal and the APIs before launch.

### 6.7 Done when

- An Admin Manager's token cannot fetch any rupee figure from any endpoint.
- A fee follow-up recorded in the app appears in the Scheduler.
- A student marked "Fee hold" cannot be marked present, and can the moment the payment lands.
- Sensitive screens refuse a user who has punched out.

---

## 7. Module D: Social media module

Replaces the old tool at social.rvmcad.org, which the team stopped using because it was web-only, showed everyone everything and needed many clicks per change. Retire that site once this module is live; its stored passwords are readable, so none of them may be reused.

### 7.1 Decisions

- WhatsApp stays for updates and draft review. **No drafts or footage are uploaded into the app.**
- **Nothing is ever posted from the app.** Marketing uploads directly in Instagram and YouTube.
- **No analytics in the app.** The team never sees performance numbers. The CEO analyses them in a separate Claude project.
- **No approvals at any stage.** Marketing can move any card or date at any time. Posting early, late or off-plan is normal.
- No editor scorecard.

### 7.2 Users

| Role | Who | Sees | Can do |
|---|---|---|---|
| Marketing (full access) | Nisha, Mohit Meglan | Everything | Create and allot cards, book and move shoots, set post dates, manage accounts and settings |
| Editor | The video editors | Only cards allotted to him: today, overdue, next | Mark his card Done |
| Tagged staff | Any faculty or employee tagged on a shoot | Only their shoots, in My Tasks | Nothing to tap; they are informed |

### 7.3 Cards: two taps per video

| Stage | Who moves it | How |
|---|---|---|
| **To do** | Marketing | Creating the card and picking the editor puts it here |
| **Done** | The editor | One tap, after the CEO approves the video on WhatsApp |
| **Scheduled** | Marketing | Setting a post date |
| **Live** | The system | Marked automatically when the post is found on the account (7.7) |

A card has: title, account or accounts, brief (hook, reference link, notes), editor, optional deadline, and a time-stamped history of every move. Moving a card is one swipe or tap.

### 7.4 One shoot, many cuts

- A **shoot card** holds one heavy shoot covering several faculty and segments.
- It splits into **cut cards**, one per cut and account, each with its own editor and post date.
- The shoot card shows progress, for example "4 of 9 cuts live".
- When marketing taps **Shot**, the cut cards land in To do.

### 7.5 Shoot tasks and the free-slot finder

- A shoot has a date, start time, length (default 1 hour), place (branch, lab or machine), what to prepare, and the people tagged.
- **Free-slot finder:** when marketing tags someone, the app shows that person's free slots for the next 7 days, worked out from the batch timetable (days and time slot of every active batch), approved leave, batch cover duty, shift hours and shoots already booked. With several people tagged it shows only the slots when all are free. Every batch counts as busy.
- Marketing picks a slot. Each tagged person gets a notification and sees the shoot under Shoots in My Tasks, with reminders the day before and one hour before.
- A tagged person cannot refuse in the app. A change of time is agreed by phone or in person, and marketing moves the shoot; everyone tagged is told the new time.
- If a new batch or approved leave later clashes with a booked shoot, marketing is alerted.

### 7.6 Screens

- **Marketing home, "Needs attention":** stuck cards, the kitty, today's posts and shoots.
- **Stuck cards:** a card in To do for 48 hours, or past its own deadline, nudges the editor and then marketing. A Done card with no post date for 2 days is flagged. Post dates that move or pass are never flagged. One "Pending since long" list, oldest first.
- **The kitty:** every Done card that is not live yet, sorted by how long it has waited.
- **Calendar:** one calendar and list per account, picked from a selector grouped by brand (RVM CAD main and branch pages, RVM Build, RVM Automation, YouTube). The app remembers the last account picked; an All view is available. An editor toggle shows one editor's cards.
- **Accounts:** a list marketing can edit, so a new channel needs no code change.
- Live cards drop off the boards after 7 days and stay searchable.

### 7.7 Finding what went live, and the CEO's Claude project

**Backend job (daily, and on demand):**
1. Reads the recent posts of every connected Instagram account and YouTube channel into `sm_posts`.
2. Matches posts to Done or Scheduled cards by account, then by the post link if marketing pasted one, then by date and caption or title.
3. A confident match marks the card **Live**. An unsure match is listed for confirmation and is never applied by guess.
4. Stores each post's numbers in `sm_post_metrics`. Instagram: views, reach, likes, comments, shares, saves, reposts, average watch time, skip rate (the platform delivers these up to 48 hours late). YouTube: views, watch time, average view duration, subscribers gained.

**Connector for the CEO's Claude project (CEO only):** a read connector built like the existing Scheduler and job portal connectors. Read tools: cards by stage, editor and account; stuck cards; the kitty; calendar; posts with numbers; unmatched posts; unsure matches. One write tool: confirm a match. From this the Claude project produces the daily list of what went live and what was missed, flags accounts with no post for a set number of days, checks the content mix per account, and writes the weekly review.

**Setup:** every Instagram account must be a professional account connected to RVM's Meta app; each YouTube channel's owner grants read access once.

The comment-reply automation is separate, stays where it runs today, and is not part of this build.

### 7.8 Tables (staff backend, prefix `sm_`)

```
sm_accounts (brand, platform, name, handle, active)
sm_cards (kind shoot|cut|single, parent_shoot, title, brief jsonb, accounts, editor, deadline,
          stage todo|done|scheduled|live, post_date, post_url, done_at, live_at)
sm_card_events (card, type, actor, at)
sm_shoots (card, date, start_time, minutes, place, prepare, status booked|moved|shot)
sm_shoot_people (shoot, employee)
sm_posts (account, platform_post_id unique, url, caption, posted_at)
sm_post_metrics (post, pulled_at, metrics jsonb)
sm_matches (card, post, confidence, status auto|needs_review|confirmed|rejected)
sm_settings (stage limits, reminder times)
```

### 7.9 Done when

- An editor's token returns only his own cards.
- A video goes from allotted to Live with exactly two human taps.
- Tagging two faculty shows only slots when both are free, and a booked shoot appears in their My Tasks.
- A post made directly on Instagram marks its card Live on the next run, with no one touching the card.
- No endpoint available to marketing or editors returns any performance number.

---

## 8. Module E: Student app

### 8.1 Basics

- One Flutter app. **Android first.** The iPhone app comes in a later phase; until then iPhone students use the web version (section 9) with the same phone number.
- English and Hindi at launch.
- Launch at all branches together.
- **Offline first:** RVM's business stays offline. Online sales must never become the main way RVM sells. Students who join through the app get the same course, placement and access to RVM's machines.
- Test everything on a ₹10,000 to ₹15,000 Android phone over patchy 4G.

### 8.2 Who sees what

| Stage | Has access to |
|---|---|
| **Visitor** (signed in with phone, not paid) | Free sample lectures, short quizzes, book a visit, course list and next batch dates, "I want to join" |
| **Registered** (paid ₹1,000 or more) | Batch choice, timetable, classes, fees and receipts, complaints, community, tests, interview prep |
| **Fully paid** | All of the above plus recorded videos and the Jobs tab |
| **Alumni** (one year after course end) | Jobs tab for life, community, interview prep, placement proof, referral |

### 8.3 Sign-in and the two doors

- Phone number and OTP. The number is the student's own.
- At sign-up the student ticks **"I am 18 or above"** and accepts the consent lines (section 4.2). No parent step is built.
- First screen after sign-in:
  - **"I have already paid":** if the phone matches an admission in the Scheduler, the app shows the amount paid and the fee plan the branch entered. If not, it shows "Ask your centre" with a call button, and the Admin Manager links the number (section 6.3).
  - **"I want to join":** section 8.4.
- One bound phone per student. A phone change is done only by the Admin Manager on request.

### 8.4 Joining

1. **Pick courses** from the single price list (the Scheduler's). The server returns the price; the app never calculates one.
2. **Registration details and undertaking**, matching the existing undertaking form at scheduler.rvmcad.org/undertaking-form so both routes create the same admission record: personal details, an email (needed for class invites), ID upload, the undertaking video watched to the end, branch contacts, terms ticked one by one. ID images go to private storage; only the last 4 digits of the number are kept.
3. **Pay.** Minimum ₹1,000; the student may pay more, up to the full fee in one go. Razorpay. The app shows, with a tick box before paying: every payment is part of the course fee and is non-refundable and non-transferable in every case.
4. **Pick a batch.** Batches that started up to 3 days ago or start within 14 days. The student sees only the course and timings. No faculty names and no choice of faculty. The server checks the batch still has room at the moment of confirming; there are no timed seat holds.
5. **Fee plan.** The team enters the instalment plan and full break-up at admission. An app registration without a plan appears in the Admin Manager's pending counts.

A student who pays at the centre does not use this flow; he uses "I have already paid".

### 8.5 Fees

- Fee plan, paid, due, next due date, receipts as PDF.
- The first instalment is due on the first day of class. Any instalment can be paid in the app.
- Reminders 3 days before and on the due date. Notification text never contains an amount.
- **Fee hold:** an instalment more than 2 days overdue stops the student from attending. The app shows the pay screen in place of the class; the Join button for online classes is hidden; the faculty roster shows "Fee hold". The hold lifts automatically when the payment is confirmed.

### 8.6 Classes

- Timetable, today's class, attendance % with each session's status, announcements. Attendance is read-only; the student can raise a correction request.
- **Online and hybrid classes on Google Meet, created automatically:**
  1. A batch marked online or hybrid in the Scheduler gets a calendar event with a Meet link for each class. The faculty's @rvmcad.org account is the host; every student in the batch is invited by email.
  2. The app shows a Join button that opens Google Meet. On a laptop the student uses the link from the email.
  3. Each class records automatically. The recording is moved into the protected player and the shared Drive copy removed; it appears under recorded videos for that batch only.
  4. Attendance for online students comes from Meet's participant list.
  5. Rescheduling or cancelling in the Scheduler updates the event and informs everyone.
- No WhatsApp groups and no manual links.
- **Hybrid students** attend online and practise at any RVM centre. They book practice by contacting reception; the app only shows the next available practice timings.

### 8.7 Recorded videos

- Course videos plus the student's own batch's class recordings.
- Open only when the **full fee is paid**. Access ends **6 months after the course ends**.
- **One view per video.** A view is counted once 5% of the video has been watched; opening the player costs nothing. After a crash the student can resume within 60 minutes without using another view. Both numbers are settings.
- The Admin Manager can grant extra views to a student; every grant is logged.
- Protection: screenshots and screen recording blocked, a moving watermark with the student's name and last 4 digits of the phone, no downloads, no casting, one bound phone, rooted phones and emulators refused. On the web: protected player with the same watermark and one active session.
- Flow: the app asks the server for a play session; the server checks fee status, access date and views left, and returns a single-use playback token; the app sends a heartbeat every 15 seconds; the server can stop playback.

### 8.8 Tests and interview prep

- **Test marks:** entered by faculty at the end of each module (section 6.2). The student sees each score and a course score (the average). The course score is the "test score" BadaBhai and Campus may read.
- **Interview prep** (no AI):
  - **Interview packs:** PDF files by job role.
  - **Quiz of the day:** one short quiz each day.
  - **Mock interview quizzes:** the student picks a role, takes a timed multiple-choice quiz, and gets a score with the right answers.
  - Staff upload packs and quiz questions through a simple admin screen on the web.

### 8.9 Placement proof, cash reward and referral

**Placement proof (RVM's own record):**
1. The student uploads proof: company, role, salary, joining date, and the offer or joining letter. A company marking him selected or hired on BadaBhai prompts him to do it.
2. Within 14 days the placement team calls the student (testimonial) and the company, then approves or rejects in the Team app.
3. On approval, **₹1,000 is sent automatically** to the student's verified UPI or bank account through RazorpayX. No one pays by hand. The student sees the status: submitted, being verified, approved, paid, or rejected with the reason.
4. One reward per student per employer.

**Referral:**
- Every student has a referral link and code. A friend who uses it becomes a CRM lead tagged with the referrer.
- The friend gets **₹1,000 off** the course fee.
- The referrer gets **₹1,000 cash**, sent the same automatic way, once the friend has paid (the exact trigger is in section 13).

Placement proof used in marketing needs the optional consent line. No reward is ever tied to a Google review.

### 8.10 Visitor features (first version)

- **Free sample lectures** on AutoCAD, SolidWorks and CNC basics.
- **Short quizzes,** including one that suggests a course.
- **Book a visit:** demo class, centre visit or a counsellor call, with a preferred time.
- Course list with next batch dates.

Every visitor's phone number, with what he did, becomes a CRM lead through `POST /internal/crm/leads`. The CEO will refine this area later (section 13).

### 8.11 Community (the forum)

- Groups by course and by branch, plus a general group. Posts, comments, reactions, polls.
- Students and alumni can post. Visitors cannot see it.
- A report button on every post; a reported post is hidden first and reviewed after.
- No private messages. Phone numbers and requests for money in posts are blocked.
- **Moderators are chosen by RVM** and can be staff or selected students. They hide, restore and warn. Staff moderate from the Team app; student moderators from the student app.

### 8.12 Complaints

- The student raises a complaint with a category and description, tracks it, replies, and can reopen it within 7 days of closure.
- The **Admin Manager replies within 24 hours and resolves within 48.** After 48 hours it goes to the Head of Operations.
- Harassment complaints go straight to HR and are confidential.
- If the Scheduler's existing student tickets table fits, use it as the store; otherwise `lms.complaints`. Decide in discovery.

### 8.13 Notifications and profile

- Push for classes, fees, complaints, community, placement and referral. Text is generic: no amounts, no complaint details.
- Profile: details (read-only except contact preferences), language, consents with dates, bound phone, account deletion request, sign out.

### 8.14 Tables (Student API, schema `lms`)

```
student_accounts (phone unique, admission ref, status, is_alumni, age_confirmed_at)
otp_challenges, devices (one active per student), refresh_tokens
consents (student, purpose, text version, granted_at, withdrawn_at)
kyc_documents, undertaking_versions, undertaking_acceptances
bookings (courses, amounts, status), payments, webhook_inbox
videos, view_policies, entitlements, playback_sessions, view_counters, view_grants
online_classes (batch, calendar event, meet link, recording status, video)
test_scores (student, course, module, marks, entered_by)
quizzes, quiz_questions, quiz_attempts, interview_packs
placement_proofs (student, company, role, salary, joining date, file, status, verified_by)
payouts (kind placement|referral, student, amount, provider ref, status)
referrals (referrer, code, referred phone, lead ref, status)
community_groups, posts, comments, reactions, reports, moderators
complaints, complaint_messages
visitor_events (phone, kind, detail)
notifications, push_tokens, outbox, idempotency_keys, audit_log
```

### 8.15 Done when

- "I have already paid" shows the right amount and plan for a linked number and "Ask your centre" for an unlinked one.
- A new student joins end to end: details, undertaking, payment of ₹1,000 or more, batch choice; the admission, receipt and batch roster appear in the Scheduler.
- A paid instalment lifts a fee hold without anyone's help.
- A video is counted exactly once; a second attempt is refused; an Admin Manager's grant allows one more.
- A screen recording of a video comes out black on Android.
- An approved placement proof pays ₹1,000 to a test account once and only once.

---

## 9. Module F: Website backend

The look of the new website is being designed separately by the CEO and the team. This build provides what sits behind it, on the same Student API:

| Piece | What it does |
|---|---|
| Course list | Courses, prices and next batch dates from the single price list |
| Enquiry forms | Every form creates a CRM lead with its page and source |
| Sign-in | Same phone number and OTP as the app |
| Buy a course | The same joining flow as section 8.4: details, undertaking, payment of ₹1,000 or more, batch choice |
| Web version for students | Timetable, Join for online classes, fees and payment, recorded videos with the watermark and one-view rule, complaints. This is what iPhone students use |
| Jobs | A link into Campus with the same login hand-off, behind the same full-fee check |

The one public line about placement: **"Placement is free for life for every RVM student."** Nothing about employers.

---

## 10. Shared services

### 10.1 Payments and the Scheduler

- Razorpay orders are created on the server with the amount taken from the server's own record.
- A payment counts only when the signed `payment.captured` webhook is processed. The app's success screen is a hint, not proof. Duplicate webhooks do nothing.
- Each captured payment is recorded as a **receipt in the Scheduler** against the admission through a Scheduler endpoint (additive change, built by Prakash). The Scheduler stays the ledger.
- Nightly reconciliation compares Razorpay's settled payments with receipts and lists any mismatch.
- Fee status used anywhere (fee hold, video and jobs unlock) is read from the Scheduler, never stored separately as truth.

### 10.2 Payouts

- RazorpayX: the student's UPI or bank account is verified before it is saved.
- A payout is created only by the server, only after a staff approval (placement) or the referral trigger, with an idempotency key so it can never be sent twice.
- Failed or reversed payouts return to a queue for the accounts team; the student is told.

### 10.3 Messages

- OTP and transactional WhatsApp through Gallabox with approved templates; SMS fallback for OTP.
- Push through Firebase for both apps.
- OTP limits: 3 per phone per 15 minutes, 10 per network address per hour.

### 10.4 Audit, logs, settings

- Every sensitive read and every change writes an audit row: who, what, which record, when.
- Logs never contain phone numbers, ID numbers, OTPs or tokens.
- Numbers that may change (view limits, batch window, stage limits, alert minutes, reward amounts) are server settings, not code.
- Each app checks a minimum supported version at launch and blocks older builds.

### 10.5 Environments and delivery

- Local, staging and production. Staging uses a separate database with made-up data.
- Production deploys and migrations need a manual approval and a fresh backup first.
- Follow the CI, testing and release steps in the 28 October specs.

---

## 11. What changed from the 28 October specs

| Topic | 28 October specs | Now |
|---|---|---|
| Platforms | iOS and Android, phones and tablets, no web | Android first; iPhone later; a web version on the website |
| Live classes | In-app video (100ms or Agora) | Google Meet, created and recorded automatically |
| Seat fee | ₹999, fixed | Minimum ₹1,000; any amount up to the full fee |
| Pay at reception | Booking pass with QR and a hold | Removed. A student who pays at the centre uses "I have already paid" |
| Seat holds | Timed holds and a booking state machine | A capacity check at the moment of confirming |
| Fee plan | Chosen by the student in the app | Entered by the team at admission |
| Batch window | Started up to 7 days ago, starting within 14 | Started up to 3 days ago, starting within 14; no faculty names |
| Under 18 | Guardian OTP and consent flow | Removed. The student ticks "I am 18 or above" |
| Pricing | Bundle discount engine and quotes | Prices come from the single price list |
| Unlocking | Not defined | App on first payment; videos and jobs on full fee |
| Video views | One view; extra views by ticket | One view; Admin Manager grants extra; access until course end plus 6 months |
| Leads | Sent to NeoDove | Sent to RVM's own CRM |
| Tickets | Generic tickets | Complaints with 24 and 48 hour limits and escalation |
| New | | Jobs tab through Campus, placement proof with cash, referral, community, visitor features, tests, interview prep |

Unchanged and still to be followed from those specs: the stack choices, contract-first API with a generated client, error shape, idempotency, the outbox, shared-database safety, device binding, payment webhook handling, playback sessions, observability, CI and release.

---

## 12. Not building

- Posting to Instagram or YouTube from any RVM system.
- Uploading drafts or footage into the social module; analytics inside the Team app; editor scorecards.
- AI doubt solver, AI counsellor, AI mock interview, resume builder, parent view.
- Wallet credit (replaced by cash); a book shop (later).
- Job search, apply, drive scheduling or anything paid for employers inside RVM's apps.
- Call recording, call-log reading, cloud telephony.
- A separate live-video vendor; timed seat holds; a pay-at-reception pass.
- Payroll or payslips in the Team app.
- The iPhone app (later phase); digital purchases inside an iPhone app (never).
- From NeoDove: personal WhatsApp by QR, SMS and email templates, deal amount, tasks module, trends charts, upsell pages, unused integrations, branching scripts.

---

## 13. Open decisions: discuss with the CEO

Build with the default shown, behind a setting, and raise each one with the CEO. Do not let any of these stop the work.

| # | Question | Default until answered |
|---|---|---|
| 1 | Names of the Sales HODs and what each one's scope is (brand or branch); whether Pooja is Team Leader for all counsellors | Scopes left empty; the CEO fills them on the roles screen |
| 2 | IVR provider's name and webhook format | Generic receiver; the adapter is added when the name is shared |
| 3 | Referral cash: paid when the friend pays his first ₹1,000, or when the friend's full fee is received | Full fee received (a first-payment trigger would pay ₹1,000 out against ₹1,000 in) |
| 4 | Fee hold: who may lift it for a day in a genuine case | No one; only payment lifts it |
| 5 | Courses taken together: a package price in the price list, or a discount rule | Package prices as entries in the price list |
| 6 | The full editor list for the social module, and exact spellings of names | Marketing adds editors on the users screen |
| 7 | Visitor features: the final shape | The first version in section 8.10 |
| 8 | Digital certificates and student ID with a verification QR; a "placed students" wall | Not built |
| 9 | Who writes and uploads interview packs, quiz questions and free lectures | Content waits for an owner; the screens are built |
| 10 | Which courses are offered online or hybrid, and who records the course videos | No course is marked online until the CEO says |
| 11 | Hybrid practice timings: who enters them | The Admin Manager enters weekly practice slots per branch |
| 12 | Community moderators: names | None appointed; the CEO appoints |
| 13 | Scorecard target values | Targets empty; scorecards show the number without a colour |
| 14 | Who may send a bulk WhatsApp message | Sales HOD and CEO |
| 15 | Cap on extra video views an Admin Manager may grant | No cap; every grant is logged |
| 16 | Placement reward: one per student per employer | As stated |
| 17 | Call duration and recordings are not captured (section 5.3) | Accepted |
| 18 | BadaBhai and Campus items still open with the CEO (the brief's sections 7 and 12): the papers and any money between the two companies, the date companies move, Managed Hiring above 10 vacancies, Campus for other institutes, a new web address | The brief's suggested defaults; none of it blocks the build |
| 19 | The brief lets a company show a job to one RVM branch or batch, but batch is not among the six student fields BadaBhai may read | Jobs are targeted by branch and course only; batch is not shared until the CEO rules |

---

## 14. Outside accounts checklist

Owner: Prakash. The CEO approves payments and signs.

| Account | Needed for | Note |
|---|---|---|
| Google Play Console, in RVM Beyond's name | Publishing the student app; the Team app's release | Company verification takes time; start first |
| Meta developer app with review | Lead ads into the CRM; reading Instagram posts and numbers | Every Instagram account must be a professional account linked to a Facebook Page |
| Google Cloud project | Calendar, Meet and YouTube read access | Each YouTube channel's owner grants access once |
| Google Workspace Business Standard or higher | Recording Meet classes | For every faculty account that hosts |
| Gallabox WhatsApp API | OTP, messages, bulk sends | Templates submitted for approval early |
| Razorpay and RazorpayX | Payments and automatic payouts | Prove one live payment and one live payout of ₹1 before launch |
| VdoCipher | Protected video | First course videos uploaded by module |
| IVR provider | Inbound call webhook | Name pending |
| Firebase | Push for the student app | The Team app's project already exists |
