# Execution app contract (UNS Bridge Connector 2.1)

UNS Bridge Connector 2.1 is the Business Central side of the PREKIT Execution app.
The Execution app's BC adapter (alpamayo-chocolate-2, `erp-bridge`, `ERP_KIND=businesscentral`)
reads the order book from these API pages and writes the operator's execution facts back.

Base URL (SaaS):

```
https://api.businesscentral.dynamics.com/v2.0/{tenant}/{environment}/api/alpamayo/shopfloor/v1.0/companies({companyId})/
```

On-prem/container: `http(s)://{host}:{odataPort}/{instance}/api/alpamayo/shopfloor/v1.0/companies({companyId})/`.

All DateTime values are UTC (ISO 8601, `Z`). The plant's time zone, production day start and shifts are read
from `shopfloorSetup` and the shop calendars (see "Plant clock and periods"); the Execution app has no clock
settings of its own.

## Errors

| HTTP | Meaning | Adapter reaction |
|---|---|---|
| 201 / 200 / 204 | Accepted (including an idempotent repeat) | Done |
| 400 | Business Central refused the data (validation, posting error). Body: `{"error":{"code","message"}}` | Permanent refusal: log and skip |
| 401 | Token expired | Re-authenticate, retry |
| 404 | Entity not found | Permanent refusal |
| 409 / 412 | Concurrency conflict | Retry |
| 429 / 5xx | Throttled / unavailable | Retry with backoff |

## Step id

A step is one released production order routing line. Its id is

```
stepId = "{prodOrderNo}:{routingReferenceNo}:{operationNo}"     e.g. "101001:10000:10"
```

`stepId` keeps its value when the order is Finished (same order no.). Every write takes `stepId`.
`stepId` is computed, so it cannot be used in `$filter`: filter on `prodOrderNo`, `routingReferenceNo`
and `operationNo` instead.

## Read: plant clock and periods

### `shopfloorSetup` (new, read-only, one row)

| Field | Type | Notes |
|---|---|---|
| `postOutput` | Boolean | Step reports post output journal lines |
| `timeZone` | Text | Windows time zone id as Business Central keeps it (`W. Europe Standard Time`); empty = UTC. The adapter maps it to an IANA zone (`Europe/Zurich`) |
| `productionDayStartsAt` | Time | Local time a production day starts (`06:00:00`); `00:00:00` = midnight |
| `plantShopCalendarCode` | Code | Shop calendar for plant-wide periods (reports over all stations) |
| `personTimeSplit` | enum | `None`, `Calendar Day`, `Production Day`, `Shift`: where person time slices are cut |
| `interimOutput` | enum | `None`, `Calendar Day`, `Production Day`, `Shift`: where step reports are cut |
| `allowPostingFrom`, `allowPostingTo` | Date | Dates the integration user may post on (its User Setup, else General Ledger Setup); empty = open |

Rules, the same on both sides:

- **Local time** is UTC shifted by the zone's offset at that instant (daylight saving included).
- **Production date** of an instant: the local date of (instant - `productionDayStartsAt`). With 06:00, 05:59 on
  16 December belongs to 15 December.
- A **period** belongs to the production date of its last moment: a period ending exactly at a day start belongs
  to the day before.
- **Shifts** of a station come from its place's shop calendar: a work center's `shopCalendarCode`; a machine
  center uses its work center's. `shopCalendarWorkingDays` gives the shifts per weekday in local time. A shift
  that runs over midnight is kept in Business Central as two rows with the same `workShiftCode` (22:00-24:00 on
  Monday, 00:00-06:00 on Tuesday); the adapter joins rows of the same shift that touch into one shift.
  A place without a calendar uses `plantShopCalendarCode`.
- **Splits** (`personTimeSplit`, `interimOutput`): `Calendar Day` cuts at local midnight, `Production Day` at
  `productionDayStartsAt`, `Shift` at each shift start and end of the place's calendar.

## Read: place tree

A step's place is a work center or a machine center. Work centers belong to a work center group; machine centers
to a work center. The Execution app maps each level to a PREKIT element.

### `workCenterGroups` (new, read-only)

`id, code, name, systemModifiedAt`. Group codes are their own number range: the adapter keeps them apart from
work and machine center numbers.

### `workCenters`, `machineCenters`

`workCenters.workCenterGroupCode` and `machineCenters.workCenterNo` link the levels.

**A place's subtree.** A step planned on a work center may run on any machine center of that work center: that is
inside its planned place. Business Central then keeps the step on the work center (capacity, posting and dates
stay as planned) and records the machine center as `ranOnNo` on the report. A step planned on a machine center has
no subtree. Running anywhere else is a reroute (`stepMoves`, or `ranOn` on the first report).

## Read: order book

### `productionOrders` (existing, extended)

Filter with `$filter=status eq 'Released'` for open orders and
`$filter=status eq 'Finished' and finishedDate ge 2026-10-21` for recently closed ones.

| Field | Type | Notes |
|---|---|---|
| `id` | GUID | SystemId |
| `status` | enum | `Released`, `Finished`, ... |
| `number` | Code[20] | Order id |
| `description` | Text | Product name on the order |
| `sourceType` | enum | `Item`, `Family`, `Sales Header` |
| `sourceNo` | Code[20] | Item no. when `sourceType` = `Item` |
| `itemNo` | Code[20] | Item of the first order line (product) |
| `customerOrderNo` | Code[20] | Sales order no. when `sourceType` = `Sales Header`, else empty |
| `quantity` | Decimal | |
| `dueDate` | Date | |
| `startingDateTime`, `endingDateTime` | DateTime | Planned |
| `finishedDate` | Date | Set when Finished |
| `held` | Boolean | Order is on hold (no new execution) |
| `systemCreatedAt`, `systemModifiedAt` | DateTime | Delta reads: `systemModifiedAt ge ...` |

### `prodOrderRoutingLines` (existing, extended)

Filter `$filter=status eq 'Released'` (optionally `and prodOrderNo eq '...'`).

| Field | Type | Notes |
|---|---|---|
| `id` | GUID | SystemId |
| `stepId` | Text | See above |
| `status`, `prodOrderNo`, `routingReferenceNo`, `routingNo`, `operationNo` | | Key |
| `sequenceNo` | Integer | 1-based position within the order line's routing, by operation no. |
| `previousOperationNo`, `nextOperationNo` | Code | Parallel routings separate several with `|` |
| `type` | enum | `Work Center` or `Machine Center` |
| `no` | Code[20] | Work or machine center no. (the ERP "place") |
| `workCenterNo`, `workCenterGroupCode` | Code | Alternatives: machine centers of the same work center, or work centers of the same group |
| `description` | Text | Operation name |
| `setupTime`, `runTime`, `waitTime`, `moveTime`, `inputQuantity` | Decimal | Raw BC values |
| `plannedMinutes` | Decimal | Setup + run x input quantity, in minutes |
| `routingStatus` | enum | `Planned`, `In Progress`, `Finished` (BC standard) |
| `startingDateTime`, `endingDateTime` | DateTime | BC planned dates |
| `executionFinished` | Boolean | The Execution app finished this step |
| `executionFinishedAt` | DateTime | |
| `outputQuantity`, `scrapQuantity` | Decimal | Reported by the Execution app |
| `plannedStart`, `plannedEnd` | DateTime | Fine plan written by the Execution app |
| `queuePosition` | Integer | Fine plan order at the station |
| `systemModifiedAt` | DateTime | |

A step is done when `executionFinished` is true or `routingStatus` is `Finished`.

Places are named by number only. Work centers and machine centers should not share numbers; the adapter
cannot tell them apart in the PREKIT element mapping.

### `machineCenters` (new, read-only)

`id, number, name, workCenterNo, blocked, capacity, efficiency`.

### `workCenters`, `items`, `prodOrderComponents`, `routings`, `workShifts`, `shopCalendars`, `shopCalendarWorkingDays`

Unchanged from 1.x (`items`: `number, description, itemCategoryCode, baseUnitOfMeasure, ...`). Employees come from the standard API (`/api/v2.0/companies({id})/employees`, `number` = the Employee No. that PREKIT identities carry as `employee_id`).

## Write

Every write is a POST of one command row. Each carries an idempotency key; a repeat with the same key
returns 201 with `result = "Duplicate"` and changes nothing.

### `stepReports`

What a step produced and how long its machine ran in one **period**. The final report of a step finishes it.

- `interimOutput = None`: one report per step, at the finish, for the period from the step's first start to its
  finish.
- Otherwise: a report for each period (calendar day, production day or shift) in which the step had machine time
  or output, sent when the period ends; the final period's report, at the finish, is `final`.

Every report carries the **totals of its period**, not running totals. A period is identified by `reportKey`
(unique per step, e.g. `{stepId}@{periodStart}`). A **revision** of a period (a correction) is the same
`reportKey` with a new `eventId`: the earlier row becomes `Superseded`, and Business Central books only the
difference, on the period's production date.

With **Post Output** on, a report posts one output journal line for that difference (output, scrap, setup and run
time; `Finished` = yes on the final report) on the period's production date, so the routing status becomes
Finished at the final report and, on the last operation, output goes to inventory. With it off, the report is
recorded only. In both modes Business Central takes a report also before earlier operations are done.

| Field | Type | Req. | Notes |
|---|---|---|---|
| `eventId` | Text[100] | yes | Idempotency key |
| `reportKey` | Text[100] | yes | The period; the same key revises it |
| `stepId` | Text[100] | yes | |
| `periodStart`, `periodEnd` | DateTime | yes | `periodEnd` >= `periodStart` |
| `final` | Boolean | no | This report finishes the step. A revision cannot take it back |
| `ranOnType`, `ranOnNo` | | no | Where it ran. Outside the planned place's subtree, the first report moves the step there first (while nothing is booked on it) |
| `setupMinutes`, `runMinutes` | Decimal | no | Of the period; run = machine time |
| `outputQuantity` | Decimal | yes | Good quantity of the period, >= 0 |
| `scrapQuantity` | Decimal | no | Of the period |
| `scrapCode` | Code[10] | no | Must exist in Scrap codes |
| `employeeNo` | Code[20] | no | Who finished it (final) |
| `productionDate` | Date | read | Production date of the period = posting date |
| `status` | Text | read | `Active`, `Superseded` |
| `result` | Text | read | `Recorded`, `Posted`, `Duplicate` |
| `postedOutputQuantity`, `postedScrapQuantity`, `postedSetupMinutes`, `postedRunMinutes` | Decimal | read | What is booked for the period after this report |
| `itemLedgerEntryNo` / `capacityLedgerEntryNo` | Integer | read | When posted |

GET `stepReports?$filter=stepId eq '...'` returns a step's reports.

Refusals (400):

- the order is on hold, the step is not a released routing line, a field is missing or negative;
- a revision takes back `final`;
- with Post Output on, a revision that **lowers output or scrap already posted on the last operation**: that
  output is in inventory, so the Execution app does not offer that correction;
- the posting itself fails, e.g. the period's production date is outside `allowPostingFrom`..`allowPostingTo`.
  The Execution app does not offer corrections of periods outside that range when Post Output is on.

A new period for a step that is already done is answered `Duplicate`: the first finish wins.
Exception: a further period that is not `final`, on a step a report finished, is recorded and posted on its own
production date (time entered later for an earlier day).

A revision keeps the production date of the report it revises, also when the plant clock was set up differently then.
The Execution app keeps the periods BC holds (key and bounds) when a setting changes, and reports only the rest.

### `personTimes`

Person time on a step (the ERPNext Timesheet analogue). One row per time slice. The Execution app cuts slices
at the `personTimeSplit` boundary (and where the person's sessions overlap, 1/n each), so a slice never crosses
it. Rows with the same
`sessionId` and a different `sessionKey` supersede the earlier rows of that session. A row with
`cancelled = true` cancels every row of the session.

| Field | Type | Req. | Notes |
|---|---|---|---|
| `eventId` | Text[100] | yes | `{sessionKey}:{sliceNo}` |
| `sessionId` | Text[50] | yes | |
| `sessionKey` | Text[100] | yes | Revision key of the session |
| `employeeNo` | Code[20] | yes when not cancelled | Must exist |
| `stepId` | Text[100] | no | |
| `workPlaceType`, `workPlaceNo` | | no | Where the person worked |
| `startedAt`, `endedAt` | DateTime | yes when not cancelled | |
| `cancelled` | Boolean | no | |
| `productionDate` | Date | read | Production date of `startedAt` |
| `status` | Text | read | `Active`, `Superseded`, `Cancelled` |

A cancel needs only `eventId`, `sessionId` and `cancelled = true`. GET `personTimes?$filter=sessionId eq '...'`
returns the rows of a session (with `eventId`, `sessionKey`, `status`).

### `orderNotes`

A note on a released production order. It appears in the Notes FactBox of the order.

POST `noteId, orderNo, text (<= 2048), author`. To remove it, GET `orderNotes?$filter=noteId eq '...'`
and DELETE `orderNotes({id})` for every row returned (`id` is the row's SystemId). A repeat POST with the
same `noteId` adds a row with `result = "Duplicate"` and no second note.

### `stepMoves`

Move a not-yet-started step to another work or machine center.

POST `eventId, stepId, toType, toNo`. Refused (400) when the step has output or is finished.
The move validates the routing line's new center the standard way, so Business Central recalculates the
order's starting and ending dates exactly as when a planner changes the center by hand. The Due Date of the
order and its lines stays, also when the order now ends after it. The operation keeps its description.

### `stepPlans`

Fine plan. PATCH `stepPlans({id})` (routing line SystemId) with `plannedStart, plannedEnd, queuePosition`.
These are execution-side plan fields; they do not reschedule the BC production order.

## Hold

`held` is set in Business Central on the Released Production Order (actions **Hold** / **Release Hold**).
