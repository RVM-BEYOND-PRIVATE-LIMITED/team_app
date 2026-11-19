# BadaBhai and BadaBhai Campus: Full Brief for Prakash
From Akshit's decisions of 8–12 Nov 2026 · prepared 12 Nov 2026 · GST is always extra

## 0. How to use this file
- Read it together with the **RVM App Plan**. That file covers RVM's own systems (Sales CRM, Team app, student app, website). This file covers BadaBhai, the job portal and how the two connect.
- **On jobs, the portal, companies, pricing and BadaBhai, this file wins** over every earlier file.
- **It replaces two files of 11 Nov:** `BadaBhai_Update_Plan_for_Prakash_2026-11-11.md` and `RVM_BB_Final_Decisions_2026-11-11.md`. Delete those copies. Section 13 lists what changed.
- The research behind the prices is in `BadaBhai_Pricing_Charter_LOCKED_2026-11-11.md`. You do not need it to build.
- Bring any doubt to Akshit before guessing.

---

## 1. The plan on one page

**Three users, three places.**

| Who | Where they work | What they do there |
|---|---|---|
| Companies | **BadaBhai** (app and web) only | Post jobs free, see every applicant, buy credits, ask for a campus drive |
| RVM students | **BadaBhai Campus**, inside the RVM student app's Jobs tab | See jobs and apply. They are never shown in company search |
| RVM's placement team | **BadaBhai Campus**, their existing screens | Approve jobs, run campus drives, post a job for a company, call companies, waive credits |
| Experienced workers | **BadaBhai** app | Chat, get a free profile and résumé, apply to jobs |

- **BadaBhai Campus is today's RVM job portal, renamed.** Same software. Its company login is retired once BadaBhai's company side works.
- **One till, on BadaBhai.** Companies buy credit packs there. Campus stops selling its own plans.
- **We build straight for this.** There is no in-between version where companies use both.
- **Workers and students never pay.**

**Why this comes first:** BadaBhai's first workers and first companies come from RVM. Without this connection BadaBhai cannot start, and it has targets to hit by 31 January 2027.

## 2. What Akshit decided

### Fundraise and targets
- Friends-and-family round: December 2026 to January 2027. VC conversations from end of January.
- Targets for 31 January 2027: 100 paying companies, 300 companies that posted a job, 5,000 completed worker profiles, 100 confirmed hires, 8 weeks of week-on-week growth. Repeat buying is reported as the share of companies buying again within 30, 60 and 90 days.
- The long target shown to VCs: 25,000–30,000 skilled workers active every month.

### Launch scope
- Trades: CNC operator, CNC/CAM programmer, sheet-metal operator and programmer, 3D CAD designer.
- Cities: NCR, Pune and Ahmedabad together. Tamil Nadu from February 2027.

### The locked price list

| Item | Price before GST | With GST | What it buys | Valid |
|---|---|---|---|---|
| Posting, searching, seeing who applied | ₹0 | ₹0 | Unlimited | Always |
| Welcome credits | ₹0 | ₹0 | 5 credits, once per verified company, after one real job post | 30 days |
| Starter | ₹999 | ₹1,179 | 20 credits | 30 days |
| Standard | ₹1,599 | ₹1,887 | 40 credits | 60 days |
| Big | ₹2,999 | ₹3,539 | 100 credits | 90 days |
| Annual, on sale from 1 Apr 2027 | ₹9,999 | ₹11,799 | 360 credits | 12 months |
| Managed Hiring, standard | ₹4,000 prepaid | ₹4,720 | One job, up to 5 vacancies, fresher to mid level. At least 5 phone-confirmed interested workers in 7 working days | Per job |
| Managed Hiring, large or experienced | ₹8,000 prepaid | ₹9,440 | 6–10 vacancies, or a job needing 3+ year skilled workers | Per job |
| Pay on joining, operator level | ₹5,000 per worker | ₹5,900 | Billed after the worker has stayed 30 days | Per worker |
| Pay on joining, experienced skilled | Half of first month's salary | plus GST | Billed after the worker has stayed 30 days | Per worker |

### What one contact costs

| Who the company opens | Credits |
|---|---|
| An RVM student who applied | 1. RVM's placement team can waive it |
| A BadaBhai operator, fresher, or anyone under 3 years (fresher CAD designers included) | 1 |
| A BadaBhai setter, programmer or CAD designer with 3 or more years | 2 |

- An operator with 10 years is still 1 credit.
- A worker who applied and a worker found by search cost the same.
- No discounts, no launch offer, no paid posting, no paid ranking. ₹999 is held until December 2027.

### Middlemen
- An agency or contractor buys the same packs. Limit: 40 unlocks a day. He cannot buy Managed Hiring.
- A partner fills pay-on-joining jobs and keeps 70% of the fee. BadaBhai keeps 30%. He is paid when the factory pays.
- A referrer earns ₹50 per completed profile and ₹500 when his worker is hired on a pay-on-joining job.
- A partner who charges a worker is removed.

## 3. Build order

| Step | What | Notes |
|---|---|---|
| 1 | Rename the portal to BadaBhai Campus | Fix the false claims on the site in the same pass. The web address stays jobs.rvmcad.org for now |
| 2 | Jobs tab in the RVM student app | Opens Campus's student side inside the app. One login by phone number and OTP. Behind the full-fee check |
| 3 | The company side on BadaBhai, app and web | Section 4B |
| 4 | Credits, packs, payments, waiver switch | Section 4C |
| 5 | Link the two | BadaBhai jobs show in the Jobs tab. Student applications go back to the company on BadaBhai. Section 4D |
| 6 | Move companies | Section 5 |
| Alongside | Sales CRM (RVM App Plan) | NeoDove's licence ends 26 December |
| After | Team app features, full student app, website | As in the RVM App Plan |

**Until step 6, companies keep posting on the old portal as today.** Nothing is switched off early.

**Give Akshit one number first:** how many days steps 1 to 6 take with the CRM running alongside.

## 4. What to build

### A. BadaBhai Campus (students and the placement team)
1. **Rename.** Every page carries the BadaBhai Campus name. On the Jobs tab, RVM and BadaBhai Campus logos sit at equal size. Elsewhere in RVM's apps, RVM only.
2. **Remove the false claims:** "28 years", "Established 1998", "21,000+ live verified jobs", the invented live feed, "100% on-site verification", "0ms matching", "India's No. 1", "highest-quality hires guaranteed". Add Lucknow to the campus list.
3. **Student side inside the app.** Every student feature of the portal works in the Jobs tab, already logged in.
4. **The placement team keeps its screens:** approve jobs meant for RVM students, schedule campus drives, post a job on a company's behalf, the company calling list, and a new waiver switch (section 4C).
5. **An "attended" tick** on campus drives. Attendance is not recorded anywhere today.
6. **No new company features on Campus.** The company login is retired at step 6.

### B. The company side on BadaBhai (app and web)
1. **Post a job, free.** The company chooses who sees it: BadaBhai workers, RVM students, or both. For RVM students it can pick a branch or batch.
2. **Ask for a campus drive.** The request goes to RVM's placement team, who schedule it in Campus.
3. **One applicant list.** RVM students and BadaBhai workers appear together, each with a label.
4. **Search workers.** RVM students never appear in search.
5. **What the company sees before paying:** first name, trade or course, level, experience, machines, area, expected salary, availability, last-active date. If a field was never filled, show "not given".
6. **What credits open:** full name, phone number, résumé. Open forever for that company. Re-opening costs nothing.
7. **The posting screen** has two buttons of equal size: **"Post free (5 contacts)"** and **"Post free + Starter ₹999 (20 contacts)"**. The job goes live either way. Record which one was tapped.
8. **Mark a candidate selected or hired.** For an RVM student this tells RVM's system, so the student is asked to upload proof for the ₹1,000 reward and the placement team verifies. The company's mark alone never releases the money.
9. **Managed Hiring order**, prepaid: a 7-working-day clock, a tracker of workers who confirmed interest by phone, free extension up to 30 days if fewer than 5. The page never promises a hire.

### C. Credits, packs and payments
1. **A credit balance per company**, with a ledger of every credit added, spent, returned or expired.
2. **Three packs on sale now.** Build the Annual pack but keep it hidden until 1 April 2027.
3. **Razorpay checkout.** Show every price as "₹999 plus GST (₹1,179)". GST invoice for every payment.
4. **Remove the ₹40 single unlock.**
5. **The button shows the cost** before the tap: "Open for 1 credit" or "Open for 2 credits". Keep the 3-year line and the 2-credit number as settings.
6. **Welcome credits:** 5, once per verified company, after its first real job post, valid 30 days.
7. **Waiver switch for RVM's placement team:** they can make RVM applicants free for one company or one job.
8. **Limits:** a worker's number can be opened at most 5 times a week across all companies. An agency or contractor account can open at most 40 a day and cannot order Managed Hiring.
9. **Working-number guarantee:** a "couldn't reach" button on every opened contact. The worker desk tries for 48 hours. Not reached: the credit returns. Reached and he said no: the credit stays spent.
10. **Unused credits come back:** up to 20, with the next pack, if bought within 6 months.
11. **Refunds,** admin-triggered and logged: a pack with no credits used, within 7 days; or within 30 days if the job drew fewer than 3 matching workers.
12. **Goodwill credits:** admin can add at most 5 per company per quarter, with reason and staff name.

### D. The link between Campus and BadaBhai
1. **One login** by phone number and OTP across the RVM app, Campus and BadaBhai.
2. **Every job lives in BadaBhai.** Campus shows students the jobs marked for RVM, after the placement team approves them.
3. **Applications flow back.** When a student applies in the Jobs tab, the company sees him in its BadaBhai applicant list.
4. **RVM student tag in BadaBhai:** hidden from search, reachable only by applying. Add a field for where a worker came from (for example, an institute).
5. **Named-company search.** The placement team can open RVM students to one company's search. Each student is asked in the app at that time.
6. **What BadaBhai may read about a student from RVM:** name, phone, course, branch, current student or alumnus, test score, and only for students who gave consent. Never fee status or attendance.
7. **Stays in RVM's system:** placement proof, the ₹1,000 reward, referral, the alumni label, the fee check.

### E. Worker side of BadaBhai
1. **Launch trades live** in the standard format with level and years of experience. Check sheet-metal and 3D CAD designer first.
2. **Fresh profiles:** availability on every profile ("can join now", "15 days", "30 days", "working, open to a better offer"); last-active date; a one-tap "Still looking?" check once a month; a switch to leave search; a "not recently active" mark after 90 days.
3. **RVM students can apply to BadaBhai jobs** from the Jobs tab.

### F. Run by hand now, build later
1. **Pay on joining.** Pilot with 3 anchor factories and 5 partners in NCR, December to January. The system needs only a record per hire: factory, job, worker, partner, joining date, 30-day check, fee, invoice date, date paid, partner's 70%, date the partner was paid.
2. **Partners and referrers.** A code or link per person, saved on each profile he brings. The worker confirms his own profile by OTP on his own phone. A payout ledger with PAN.
3. **A confirmed-hire record for every hire.** Suggested: ask the company 7 days after it opens a contact, and ask the worker in the monthly check.

### G. Do not build
- A rebuild of the portal's features, or a separate Campus app in the app store.
- A tick box on Campus that sends a job to BadaBhai. Dropped.
- Any plan, payment or credit screen on Campus.
- A partner app, lending, payroll or contract-staffing features.
- Discount codes, launch offers, paid posting, ranking boosts.
- The old proposed plans: Founding plan, Starter ₹1,999, Growth ₹4,999, Retained Desk, Enterprise, Bench plan, Urgent Drive, skill tests, pay-per-interview, top-up packs.

## 5. Moving companies to BadaBhai
This is the one risky step. If companies cannot post, RVM's placements stop.

1. **Do not switch off company login on the old portal until 4B, 4C and 4D work.**
2. **Move 5 to 10 friendly companies first** and run them for two weeks.
3. **Then move everyone.** Company accounts come across with the same phone number. Live jobs and their applications come with them.
4. **Two weeks' notice** to companies before the date.
5. **After the move,** the old company login sends companies to BadaBhai, and Campus stops selling plans.

## 6. Rules for RVM students
- A student or alumnus never pays for placement.
- Never in company search. A company reaches a student only when he applies.
- Opening an RVM applicant costs 1 credit. The placement team can waive it for a company or a job.
- Jobs open only after the full fee is paid. The check lives in RVM's app.
- Student details move from RVM only with the student's own consent.

## 7. Questions you will hit while building
Akshit has not ruled on these. The right-hand column is a suggested default so work is not blocked. Confirm each with him.

| Question | Suggested default |
|---|---|
| The placement team posts a job for a company. Where does it live? | In BadaBhai, posted from the team's Campus screen under the company's name |
| A company still has an unused Campus plan on the day of the move | Convert unused CV views into BadaBhai credits, one for one |
| Does a company moved from Campus get the 5 welcome credits? | Yes, once |
| Managed Hiring for more than 10 vacancies (Campus sells ₹12,000 and ₹16,000 today) | Not on the list. Route to Akshit or Head of Business |
| What makes a company "verified"? | Admin approval as today, plus a GST number or a phone-verified owner |
| What is "one real job post"? | A job the admin has approved |
| Two packs running. Which credits are spent first? | The ones that expire soonest |
| Returned credits (up to 20): validity | Same as the new pack they come back with |
| "Within 6 months": counted from when? | From the old pack's expiry date |
| A worker costs 2 credits and the company has 1 | Cannot open; show the Starter pack |
| A worker has hit 5 opens this week, then applies to a job | The company he applied to can still open him |
| How long after opening can a company tap "couldn't reach"? | Within 7 days |
| "Fewer than 3 matching workers" for the 30-day refund | Fewer than 3 applicants or recommended profiles in the job's trade and city |
| Are contacts inside a Managed Hiring job charged credits? | No. They are part of the fee |
| Which factories are "mid-size and large" for pay on joining? | Chosen by hand during the pilot |
| Second job by a company that already used its welcome credits | First button reads "Post free" with no contact count |
| What counts as a worker "active this month"? | Opened the app, applied, replied to a company, or answered the monthly check in the last 30 days |

## 8. Numbers Akshit needs on one screen
Weekly, with week-on-week change, split by city and by trade:

- Companies that paid (unique), and how many paid again within 30, 60 and 90 days
- Companies that posted a job
- Completed worker profiles, and workers active in the last 30 days
- Confirmed hires, and contacts opened per hire
- Posting screen: share tapping each button
- Companies that used up welcome credits, and how many then bought a pack
- "Couldn't reach" claims, and credits returned
- Credits waived by the placement team
- Revenue by pack and by Managed Hiring
- Telecaller list: companies whose credits ran out, newest first

## 9. Text to add (drafts, a lawyer must check them)

**Company terms**
- "BadaBhai may show a job to selected candidates, and may limit who sees a job, to keep the quality of applications high."
- "Credits expire on the date shown at purchase. Up to 20 unused credits return with your next pack if you buy it within 6 months."
- "A credit is returned if neither you nor BadaBhai can reach the worker within 48 hours of your report."
- "A pack with no credits used can be refunded within 7 days of purchase, or within 30 days if your job received fewer than 3 matching workers."
- "Managed Hiring is a sourcing and screening service. BadaBhai does not promise a hire."
- "Pay on joining: the fee is due once the worker has completed 30 days with you. No fee is due if the worker leaves earlier."
- "All prices are exclusive of GST."

**Worker sign-up**
- "Companies can see your first name, trade, experience and area. Your full name, phone number and résumé are shown only to a company that chooses to contact you. You can switch this off at any time. BadaBhai is free for workers. Nobody may charge you for a job through BadaBhai."

**RVM student, at sign-up in the app**
- Required: "Share my profile with companies I apply to."
- Optional: "Use my placement story in RVM's marketing."

**Worker brought in by a partner or referrer (shown before the OTP)**
- "[Name] helped you make this profile. Confirm with the OTP only if the details are yours and you have not paid anyone."

Still owed from the October audit: a deletion event for every worker who leaves, and the model-training consent and privacy notice.

## 10. Data to pull from the portal this week
1. Unique paying companies, out of the 178 payments.
2. How many companies paid more than once, and how many days apart.
3. Paid jobs out of jobs posted, month by month.
4. What changed on or around 22 October. Payments fell to one in 19 days.
5. Does the portal collect ₹999 all-in, or ₹999 plus GST?
6. The split of the ₹2,91,337 between plan orders, onboarding payments and Managed Hiring fees.
7. Companies with an unused plan today, and how many CV views each has left.

## 11. Tests before launch
1. **Will factories pay for non-RVM workers on a new app?** 30 factories outside the portal each get 5 real matching profiles and a ₹1,179 payment link.
2. **How many contacts does a hire need?** Log contacts opened and the result for the first 50 BadaBhai hires.

## 12. Open with Akshit (none of it blocks the build)
- **Papers between RVM and BadaBhai run in the background:** the Campus software belongs to BadaBhai; RVM's new app and CRM code belongs to RVM; BadaBhai may call RVM's company list; a service agreement; board approvals in both companies.
- **Money between the two companies.** None is set.
- The date companies move (after section 5's conditions).
- Managed Hiring above 10 vacancies.
- BadaBhai Campus for other institutes.
- When the web address changes.

## 13. What changed since the 11 Nov files
| 11 Nov files said | Now (12 Nov) |
|---|---|
| Companies and the placement team keep using the Campus website; "their app versions come later" | Companies use only BadaBhai. Only the placement team stays on Campus |
| A company posting on Campus ticks a box to show the job to BadaBhai workers | Dropped. Every job is posted on BadaBhai, and the company chooses who sees it |
| Two tills for a while: Campus plans and BadaBhai packs | One till on BadaBhai from the day companies move |
| Billing switches only after the papers are signed | The build goes ahead now. Papers run in the background |
| Campus work first, credits and packs "straight after" | One build order (section 3), with the Sales CRM alongside |
