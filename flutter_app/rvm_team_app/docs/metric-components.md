# Metric components (#157)

The `rvm-ds@1` metric components live in two places:

- `packages/core_ui/lib/src/metrics/` — the motion and drawing shared by any
  app: `RvmCountUpText`, `RvmProgressRing`, `RvmProgressBar`, `RvmCountdown`,
  `RvmFirstView` and `RvmMetricColors`/`RvmMetricState`.
- `rvm_team_app/lib/widgets/metric_kit.dart` — the Team layer built from them:
  `TeamMetricTile`, `TeamScorecardGrid`, `TeamLeaderboardRow`,
  `TeamCountdownChip` and `TeamStatusChips`.

All of them are on the `/dev/metrics` preview
(`lib/features/design_preview/metrics_preview_screen.dart`). The route is
registered only when `!kReleaseMode`, and Me shows the way in from its
Developer section in debug builds. No other screen uses the components until
the CEO approves #157.

## Components

### `RvmCountUpText` (core_ui)

A number that counts from zero to its value over 600 ms on first view, and
from the number on screen to a new value when the value changes. The digits are
JetBrains Mono with tabular figures, so they do not jitter, and the box keeps
the width of the widest end of the move. It supports whole numbers, decimals,
percentages (`82.5%`), paise through `RvmMoney` (`₹12,34,567`) and a custom
formatter. It scales down instead of wrapping or overflowing, and screen
readers hear the end value, never a frame of the move.

### `RvmProgressRing` (core_ui) and `RvmProgressBar` (core_ui)

A ring that sweeps from the top clockwise to its value over 700 ms, and a bar
that fills over 600 ms (the same time as the count beside it). Both fill on
first view and move from where they stand when the value changes. Their colours
come from `RvmMetricColors`: `info` is grey, `good` is the yellow on the shell
dark, `warning` is the text colour in a yellow outline, and `bad` is crimson on
its tint. A metric never chooses a state itself; the caller passes the
server's state or a real threshold. There is no orange state (orange is a fill
for the one main action, never small text on white).

### `RvmCountdown` (core_ui) and `TeamCountdownChip`

A one-second ticker. It counts down to a `DateTime` (rounding up: 3:00 shows
at the start, 0:00 exactly at the end) or up from one. It reads the phone clock
and catches up after sleep or a hidden tab instead of counting ticks. The Team
chip adds the kit pill, a timer icon and, only when the caller gives a
threshold, crimson with a warning icon inside it. The known thresholds are the
quiz's 10 seconds and the CRM disposition form's 10 minutes (the form counts
up). There is no punch-cooldown threshold yet: the preview shows the real
cooldown chip without a danger colour, and the question stays open.

### `RvmFirstView` (core_ui)

"On first view" without a visibility package: it watches the `ScrollPosition`
of every `Scrollable` around it and lets the metric play once enough of it has
been seen. Under no `Scrollable`, it plays on its first frame. A tab kept alive
out of view (`TickerMode` off) starts when it is shown.

### `TeamMetricTile` (metric_kit)

The value in mono, an optional unit, the label as a caption, and, only when a
real previous period is given, a change line. The fill follows the tone:
`success` is the good-news yellow, `warning` is the page with the yellow
outline, `danger` is crimson on its tint, `info`/`neutral` is the grey card.
A change line is a fact, never a verdict (more absences and more present days
both go up); it is never coloured good or bad.

### `TeamScorecardGrid` and `TeamLeaderboardRow` (metric_kit)

The scorecard grid draws one card per branch (or person) with each number in
mono and the server's state chip ("On target", "Off target", "No target"), so
colour is never the only signal. A number the server marks unavailable is a
dash. The leaderboard row shows the server's rank, the initials avatar, the
name, an optional line and a bar to the value. The app never re-sorts the
server's order. Quiz results carry no photo, so the avatar uses initials.

### `TeamStatusChips` (metric_kit)

The Punch chips (GPS, device, network, distance from the centre) as kit pills
that wrap at 320 px and text x3. Every level comes with an icon. Every
threshold is the server's: GPS against `max_accuracy_m`, distance against the
branch's radius. A limit or geofence the server did not send is "not judged".
There is no mocked-location flag in the Punch state today, so the preview does
not invent one.

## Motion

Every animated widget is a `StatefulWidget` whose controller is made in
`initState`; it starts in `didChangeDependencies`/`didUpdateWidget` when it
first becomes visible or its value changes, never in `build`. The count and the
bar are 600 ms, the ring 700 ms, on the kit easing
(`cubic-bezier(.2,.8,.2,1)`). Under `MediaQuery.disableAnimationsOf` (or iOS
Reduce Motion) the end state is shown at once, and a move in flight jumps to
its end. A hidden tab (`TickerMode` off) does not start its first move.
Changing the value again mid-move carries on from the number on screen.

## Data sources (the preview, M3)

| Section | Real source | Change line |
|---|---|---|
| Punch month | `GET /api/hr/my-attendance?month=YYYY-MM`; `days[]` tallied as `punch_screen.dart` does | Yes: a second request for the previous month |
| My Team today | ESS `GET /team/today` | No (the endpoint has no previous period) |
| CRM today | `GET /api/crm/dialer/home` | No |
| HOD KPIs | `GET /api/hod/overview?month=YYYY-MM`; each KPI `{value, available, reason, unit, numerator, denominator}` | Yes: a second request for the previous month; the ring is drawn only where `available` |
| Approvals | the existing approvals summary (ESS inbox + Scheduler leave queue) | No |
| Scorecard grid | `GET /api/team/scorecards/me` | No |
| Leaderboard | `GET /api/crm/quiz/results` (this month), the server's order | No |

The punch cooldown chip and the status chips read the same `my-attendance`
reply (and the connection state). No endpoint returns a previous-period value
unless it takes `?month=`, so every other tile has no change line. Leave month
also takes `?month=`, so it may use a change line when it is wired; it is not
in this preview.

Where the signed-in role has no surface, that section shows its empty state and
makes no request (CRM for a role without CRM, HOD without Faculty Development,
scorecards without the module, My Team today for an attendance-only sign-in).
A real failure shows the kit error with Retry; a forbidden/module-off reply is
an empty state, not an error.

## Waiting for the CEO

- Rolling the components onto Punch, My Team, CRM, HOD, approvals, scorecards,
  quiz, leave and polls (the issue says only after the CEO approves). Nothing
  outside `/dev/metrics` uses them yet.
- Goldens are still images. The count-up, the ring sweep and the ticking
  countdown need a debug run or a screen recording to show; AGENTS.md does not
  allow either unless the owner asks.
- The quiz and CRM countdown thresholds (10 s, 10 min) are known from the
  existing screens; the punch cooldown has no threshold (question open).
- A punch cooldown with no threshold is shown, but never crimson.
- The HOD KPIs have no state or threshold from the server, so their rings are
  `info` (grey), not good/warning/bad. A designer/CEO decision is needed before
  they carry a verdict.
- The leaderboard has no employee photos (the quiz reply carries no photo), so
  it uses initials. There is no per-person leaderboard in the Leaders overview;
  the quiz results are the only per-person ranking the app has.
- The scorecard "rows per person" has no data source; rows are the server's
  branches (or whatever audience `myScorecard` returns).

## Defaults taken

- The preview is debug-only and reachable from Me; it is a plain builder route,
  so `sensitive_registry_issue52_test.dart` stays green and screenshots work.
- Change lines are shown for all four punch counts and each HOD KPI where both
  months answered; no change line is invented for any other surface.
- An unavailable HOD KPI shows its reason, not a 0% ring.
- The approvals preview shows the summary counts only (pending and phones), not
  the requests themselves.
- The leaderboard shows the server's order and this month's results, since the
  endpoint takes no period other than its explicit `from`/`to`.
