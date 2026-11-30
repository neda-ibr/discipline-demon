# Discipline Demon v1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A native macOS planner with a brain-dump inbox, drag-to-schedule Day/Week views, three kinds of routines, checkboxes, carry-over, read-only Google (iCal) calendars, "Email my day", a menu-bar icon, and launch at login.

**Architecture:** All pure logic (dates, routine planning, carry-over, iCal parsing and recurrence, email text) lives in a local Swift package `DisciplineCore`, tested with `swift test` and free of SwiftData/SwiftUI. The app target `DisciplineDemon` (SwiftUI + SwiftData) holds the persistent models, services that bridge models ↔ core value types, and the views. The Xcode project is generated from `project.yml` by XcodeGen. Both `project.yml` and the generated `.xcodeproj` are committed so others can build without XcodeGen.

**Tech Stack:** Swift 6, SwiftUI, SwiftData, Swift Testing, XcodeGen, macOS 15+, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-11-30-discipline-demon-design.md`

## Global Constraints

- App name "Discipline Demon"; bundle id `io.github.disciplinedemon.app`; repo `discipline-demon`.
- macOS deployment target 15.0. No third-party runtime dependencies.
- Weeks start on Monday (`Calendar.firstWeekday = 2`, `minimumDaysInFirstWeek = 4`).
- Data is saved on every change (SwiftData autosave on plus an explicit `try context.save()` after each user action).
- No accounts, passwords, or servers. Email goes through `NSSharingService(named: .composeEmail)`, falling back to `mailto:`.
- iCal addresses and event data are never printed with `print`/`os_log` at public level and never committed. Test fixtures are synthetic.
- Calendar refresh: on launch, every 30 minutes, and from a manual Refresh button. Expand events for the visible range ± 1 week.
- Carry-over and routine occurrences are shown neutrally: secondary text color, never red.
- Default task duration is 30 minutes. Calendar grid snaps to 15 minutes and shows 06:00–24:00 by default.
- License MIT.

## Review Focus

1. **Laptop asleep across midnight / app open for days.** Carry-over must run on wake and on day change, and running it twice the same day must not double-count. → Task 3 test `carryOverIsIdempotent`, Task 7 test `dayRolloverRunsOnce`.
2. **Daylight-saving and time zones.** A weekly 09:00 `America/New_York` event stays at 09:00 local across the DST change, and an all-day event never shifts to the previous day in any viewer time zone. → Task 5 tests `weeklyAcrossDSTKeepsWallClock`, `allDayEventStaysOnDate`.
3. **Bad calendar address.** A URL that returns HTML (e.g. a Google sign-in page), a 404, or garbage keeps the previous cached events and records an error on that calendar. → Task 4 test `rejectsNonCalendarText`, Task 10 test `failedFetchKeepsCache`.
4. **Relaunching or re-opening a day creates duplicate routines.** Materializing occurrences is idempotent. → Task 2 test `noDuplicatesWhenExisting`, Task 7 test `materializeTwiceCreatesOnce`.
5. **Empty brain-dump input.** Whitespace-only text adds nothing, and text is trimmed. → Task 7 test `addTaskTrimsAndRejectsEmpty`.

---

## File Structure

```
discipline-demon/
├── project.yml                         # XcodeGen spec (app + app tests, depends on DisciplineCore)
├── DisciplineDemon.xcodeproj/          # generated, committed
├── DisciplineCore/                     # Swift package, pure logic
│   ├── Package.swift
│   ├── Sources/DisciplineCore/
│   │   ├── PlannerCalendar.swift       # Monday-first calendar, day/week keys
│   │   ├── RoutinePlanner.swift        # routine kinds, occurrences to create, tray
│   │   ├── CarryOver.swift             # which tasks return to inbox
│   │   ├── ICSParser.swift             # text → [ICSEvent]
│   │   ├── ICSRecurrence.swift         # [ICSEvent] + range → [EventInstance]
│   │   └── DaySummary.swift            # email plain text
│   └── Tests/DisciplineCoreTests/      # one test file per source file + Fixtures/*.ics
├── DisciplineDemon/                    # app target
│   ├── App/DisciplineDemonApp.swift    # @main, WindowGroup, MenuBarExtra, Settings scene
│   ├── Models/                         # SwiftData @Model classes
│   ├── Services/
│   │   ├── PlannerStore.swift          # all mutations + day rollover
│   │   ├── CalendarSync.swift          # fetch, parse, cache iCal
│   │   ├── LoginItem.swift             # SMAppService wrapper
│   │   └── EmailComposer.swift
│   └── Views/                          # Sidebar, Inbox, Tray, DayView, WeekView, TimeGrid, Settings, MenuBar
├── DisciplineDemonTests/               # app tests (in-memory SwiftData)
├── .github/workflows/build.yml
├── scripts/make-release.sh
├── README.md
└── LICENSE
```

---

### Task 1: Scaffold repo, core package, and empty app

**Files:**
- Create: `DisciplineCore/Package.swift`, `DisciplineCore/Sources/DisciplineCore/PlannerCalendar.swift`, `DisciplineCore/Tests/DisciplineCoreTests/PlannerCalendarTests.swift`
- Create: `project.yml`, `DisciplineDemon/App/DisciplineDemonApp.swift`, `DisciplineDemonTests/SmokeTests.swift`, `.gitignore`, `LICENSE` (MIT, "Copyright (c) 2026 Neda"), `README.md` (one-paragraph stub)

**Interfaces:**
- Produces:
  - `public enum PlannerCalendar { public static func make(timeZone: TimeZone = .current) -> Calendar }`: Gregorian, `firstWeekday = 2`, `minimumDaysInFirstWeek = 4`.
  - `public struct DayKey: Hashable, Codable, Comparable, Sendable { public let year: Int, month: Int, day: Int; public init(_ date: Date, calendar: Calendar); public func startDate(in calendar: Calendar) -> Date; public func adding(days: Int, calendar: Calendar) -> DayKey }`
  - `public func weekStart(of day: DayKey, calendar: Calendar) -> DayKey` (the Monday on or before `day`).

- [ ] **Step 1: Install XcodeGen** — run `brew install xcodegen`. Expected: `xcodegen --version` prints a version.
- [ ] **Step 2: Write failing tests** in `PlannerCalendarTests.swift`:

```swift
@Test func weekStartIsMonday() {
    let cal = PlannerCalendar.make(timeZone: TimeZone(identifier: "UTC")!)
    let sunday = DayKey(year: 2026, month: 12, day: 6)
    #expect(weekStart(of: sunday, calendar: cal) == DayKey(year: 2026, month: 11, day: 30))
    #expect(weekStart(of: DayKey(year: 2026, month: 11, day: 30), calendar: cal) == DayKey(year: 2026, month: 11, day: 30))
}
@Test func dayKeyRoundTripsLocalMidnight() {
    let cal = PlannerCalendar.make(timeZone: TimeZone(identifier: "America/Los_Angeles")!)
    let key = DayKey(year: 2026, month: 3, day: 8) // DST day
    #expect(DayKey(key.startDate(in: cal), calendar: cal) == key)
    #expect(key.adding(days: 1, calendar: cal) == DayKey(year: 2026, month: 3, day: 9))
}
```

  (Add a memberwise `public init(year:month:day:)`.)
- [ ] **Step 3:** Run `swift test --package-path DisciplineCore`. Expected: FAIL (symbols missing).
- [ ] **Step 4: Implement** `PlannerCalendar.swift` per the Interfaces block.
- [ ] **Step 5:** Run `swift test --package-path DisciplineCore`. Expected: PASS.
- [ ] **Step 6: App shell.** `project.yml`: app target `DisciplineDemon` (macOS app, deployment 15.0, bundle id per Global Constraints, `LSUIElement` false, local package dependency `DisciplineCore`), test target `DisciplineDemonTests` (unit tests hosted by the app), and scheme `DisciplineDemon` with tests. `DisciplineDemonApp` shows a `WindowGroup` with `Text("Discipline Demon")`. `SmokeTests` has `@Test func coreLinks() { #expect(PlannerCalendar.make().firstWeekday == 2) }`.
- [ ] **Step 7:** Run `xcodegen generate && xcodebuild -project DisciplineDemon.xcodeproj -scheme DisciplineDemon -destination 'platform=macOS' test`. Expected: `** TEST SUCCEEDED **`.
- [ ] **Step 8: Commit** — `git add -A && git commit -m "chore: scaffold app, core package, and calendar helpers"`

---

### Task 2: Routine planning

**Files:**
- Create: `DisciplineCore/Sources/DisciplineCore/RoutinePlanner.swift`, `DisciplineCore/Tests/DisciplineCoreTests/RoutinePlannerTests.swift`

**Interfaces:**
- Consumes: `DayKey`, `weekStart(of:calendar:)`.
- Produces:
  - `public enum RoutineKind: String, Codable, Sendable { case fixedDaily, flexibleDaily, weekly }`
  - `public struct RoutineSpec: Sendable { public let id: UUID; kind: RoutineKind; defaultMinuteOfDay: Int? /* fixed only */; durationMinutes: Int; isActive: Bool }`
  - `public struct OccurrenceRecord: Sendable { public let routineID: UUID; periodKey: DayKey; scheduledDay: DayKey?; startMinuteOfDay: Int?; isDone: Bool; isSkipped: Bool }`. `periodKey` is the day for daily kinds and the Monday for weekly. `scheduledDay` is the day it was placed on (always equal to `periodKey` for daily kinds).
  - `public struct NewOccurrence: Equatable, Sendable { public let routineID: UUID; periodKey: DayKey; startMinuteOfDay: Int? }`
  - `public enum RoutinePlanner { static func periodKey(for kind: RoutineKind, day: DayKey, calendar: Calendar) -> DayKey; static func occurrencesToCreate(day: DayKey, routines: [RoutineSpec], existing: [OccurrenceRecord], calendar: Calendar) -> [NewOccurrence]; static func trayRoutineIDs(day: DayKey, routines: [RoutineSpec], occurrences: [OccurrenceRecord], calendar: Calendar) -> [UUID] }`

Rules:
- Inactive routines create nothing.
- Fixed → start = `defaultMinuteOfDay` and `scheduledDay` = day.
- Flexible daily and weekly → start nil and `scheduledDay` nil.
- The tray for `day` lists active flexible-daily and weekly routines whose occurrence for the period is not done and not skipped, and is either unplaced (`startMinuteOfDay == nil`) or a weekly one placed on an earlier day (`scheduledDay < day`, i.e. missed).

- [ ] **Step 1: Write failing tests:** `fixedGetsDefaultTime` (fixed 07:00 → `NewOccurrence(start: 420)`), `flexibleHasNoStart`, `weeklyKeyedByMonday` (Wed 2026-12-02 → periodKey 2026-11-30), `noDuplicatesWhenExisting` (existing record for the same routine+period → `[]`), `inactiveCreatesNothing`, `weeklyHiddenAfterDone` (done on Tue → not in tray Wed through Sun, back in tray Mon 2026-12-07), `weeklyMissedReturnsToTray` (scheduled Tue, not done, viewed Wed → in tray), `skippedNotInTray`.
- [ ] **Step 2:** `swift test --package-path DisciplineCore --filter RoutinePlannerTests`. Expected: FAIL.
- [ ] **Step 3: Implement** `RoutinePlanner` per the rules above.
- [ ] **Step 4:** Same command. Expected: PASS.
- [ ] **Step 5: Commit** — `feat(core): routine occurrence planning and tray`

---

### Task 3: Carry-over

**Files:**
- Create: `DisciplineCore/Sources/DisciplineCore/CarryOver.swift`, `DisciplineCore/Tests/DisciplineCoreTests/CarryOverTests.swift`

**Interfaces:**
- Produces: `public struct TaskSnapshot: Sendable { public let id: UUID; scheduledStart: Date?; isDone: Bool }` and `public enum CarryOver { static func tasksToReturn(_ tasks: [TaskSnapshot], today: DayKey, calendar: Calendar) -> [UUID] }`. Returns ids of tasks with `scheduledStart` on a day strictly before `today` and `!isDone`.

- [ ] **Step 1: Write failing tests:** `returnsUndoneFromYesterday`, `keepsDoneTasks`, `keepsTodayAndFuture` (a task at today 00:00 stays), `ignoresInboxTasks` (nil start), and `carryOverIsIdempotent` (applying the result, i.e. setting start nil, then calling again returns `[]`).
- [ ] **Step 2:** Run the filter `CarryOverTests`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4:** Expected: PASS.
- [ ] **Step 5: Commit** — `feat(core): carry-over of unfinished tasks`

---

### Task 4: iCal parser

**Files:**
- Create: `DisciplineCore/Sources/DisciplineCore/ICSParser.swift`, `DisciplineCore/Tests/DisciplineCoreTests/ICSParserTests.swift`, `DisciplineCore/Tests/DisciplineCoreTests/Fixtures/{basic,allday,tzid,recurring,overrides,folded}.ics` (synthetic, registered as test resources in `Package.swift`)

**Interfaces:**
- Produces:
  - `public enum ICSDate: Equatable, Sendable { case utc(Date); case zoned(DateComponents, TimeZone); case floating(DateComponents); case allDay(DayKey) }` with `func resolve(in viewerTZ: TimeZone) -> Date` (all-day resolves to the viewer's local midnight).
  - `public struct ICSEvent: Equatable, Sendable { uid: String; summary: String; location: String?; start: ICSDate; end: ICSDate?; duration: TimeInterval?; rrule: String?; exdates: [ICSDate]; recurrenceID: ICSDate?; isAllDay: Bool }`
  - `public enum ICSParseError: Error, Equatable { case notACalendar }`
  - `public enum ICSParser { static func parse(_ text: String) throws -> [ICSEvent] }`

Rules: unfold lines (CRLF or LF followed by a space or tab), and unescape `\n \, \; \\`. Parameters are split on `;` and the value starts after the first unquoted `:`. Events with STATUS:CANCELLED are skipped. A missing SUMMARY becomes `"(No title)"`. Input that doesn't contain `BEGIN:VCALENDAR` throws `.notACalendar`.

- [ ] **Step 1: Write failing tests:** `parsesBasicUTC`, `parsesAllDay` (`DTSTART;VALUE=DATE:20261201` → `.allDay`, `isAllDay`), `parsesTZID`, `unfoldsAndUnescapes` (summary `"Lunch, with Sam; then gym\nbring towel"`), `collectsRRuleAndExdates`, `parsesRecurrenceID`, `skipsCancelled`, and `rejectsNonCalendarText` (an `<html>…` page throws `.notACalendar`).
- [ ] **Step 2:** Run the filter `ICSParserTests`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4:** Expected: PASS.
- [ ] **Step 5: Commit** — `feat(core): iCal parser`

---

### Task 5: Recurrence expansion

**Files:**
- Create: `DisciplineCore/Sources/DisciplineCore/ICSRecurrence.swift`, `DisciplineCore/Tests/DisciplineCoreTests/ICSRecurrenceTests.swift`

**Interfaces:**
- Consumes: `ICSEvent`, `ICSDate`, `DayKey`.
- Produces: `public struct EventInstance: Equatable, Sendable { uid: String; title: String; location: String?; start: Date; end: Date; isAllDay: Bool }` and `public enum ICSRecurrence { static func expand(_ events: [ICSEvent], in range: DateInterval, viewerTimeZone: TimeZone) -> [EventInstance] }`, sorted by start.

Rules: support FREQ DAILY/WEEKLY/MONTHLY/YEARLY, INTERVAL, COUNT, UNTIL, BYDAY (weekly list such as `MO,WE`; monthly with ordinal, such as `2TU` or `-1FR`), and WKST. Generate in the event's own time zone so the wall-clock time holds across DST. Drop EXDATE matches. A RECURRENCE-ID event replaces the generated instance with the same uid and original start. An unsupported rule part (BYSETPOS, BYHOUR, etc.) falls back to the first instance only, and nothing crashes. End = DTEND, else start + DURATION, else start + 1 day (all-day) or start (timed). Cap generation at 2,000 instances per event.

- [ ] **Step 1: Write failing tests:** `dailyWithCount`, `weeklyByDay` (`FREQ=WEEKLY;BYDAY=MO,WE` → Mondays and Wednesdays only), `monthlyNthWeekday` (`2TU`), `untilIsInclusive`, `exdateRemovesInstance`, `overrideReplacesInstance` (moved title/time), `weeklyAcrossDSTKeepsWallClock` (09:00 America/New_York weekly from 2026-10-26 through 2026-11-09: every instance at 09:00 local), `allDayEventStaysOnDate` (all-day 2026-12-01 viewed in `Pacific/Auckland` and `America/Los_Angeles` starts at local midnight of Dec 1 in each), `unsupportedRuleFallsBack`.
- [ ] **Step 2:** Run the filter `ICSRecurrenceTests`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4:** Expected: PASS.
- [ ] **Step 5: Commit** — `feat(core): iCal recurrence expansion`

---

### Task 6: Email day summary

**Files:**
- Create: `DisciplineCore/Sources/DisciplineCore/DaySummary.swift`, `DisciplineCore/Tests/DisciplineCoreTests/DaySummaryTests.swift`

**Interfaces:**
- Produces: `public struct SummaryItem: Sendable { public enum Kind: Sendable { case checkable(isDone: Bool), event(calendarName: String) }; title: String; start: Date?; end: Date?; isAllDay: Bool; kind: Kind }` and `public enum DaySummary { static func subject(day: DayKey, calendar: Calendar) -> String; static func plainText(day: DayKey, items: [SummaryItem], calendar: Calendar) -> String }`

Exact copy (24-hour `HH:mm`, en_US_POSIX day names):

```
Subject: My day — Monday, November 30

All day      Holiday (Holidays)
07:00        [x] Wake up
07:15        [ ] Skincare
10:00–11:00  Lecture (School)

1 of 2 done.

Planned with Discipline Demon
```

All-day items come first, then items sorted by start. Times are padded to 13 columns. Items without a start are excluded. The "N of M done." count uses only checkable items. With no items, the body is `Nothing planned.` followed by the footer.

- [ ] **Step 1: Write failing tests:** `formatsExampleDay` (asserts the exact text above minus the `Subject:` line), `subjectFormat` (`"My day — Monday, November 30"`), `emptyDay`.
- [ ] **Step 2–4:** Run, implement, and pass as in earlier tasks (filter `DaySummaryTests`).
- [ ] **Step 5: Commit** — `feat(core): plain-text day summary for email`

---

### Task 7: Persistent models and PlannerStore

**Files:**
- Create: `DisciplineDemon/Models/{TaskItem,Routine,RoutineOccurrence,CalendarSource,CachedEvent}.swift`, `DisciplineDemon/Services/PlannerStore.swift`, `DisciplineDemonTests/PlannerStoreTests.swift`
- Modify: `DisciplineDemon/App/DisciplineDemonApp.swift` (a shared `ModelContainer` and a `PlannerStore` in the environment)

**Interfaces:**
- Consumes: `RoutinePlanner`, `CarryOver`, `DayKey`, `PlannerCalendar`.
- Produces (SwiftData `@Model`, fields per spec "Data model" plus the following):
  - `TaskItem`: `id, title, notes, createdAt, scheduledStart: Date?, durationMinutes = 30, isDone, doneAt: Date?, carryOverCount = 0`
  - `Routine`: `id, title, kindRaw: String, defaultMinuteOfDay: Int?, durationMinutes, isActive, sortOrder`
  - `RoutineOccurrence`: `id, routine: Routine?, periodKey: String /* "yyyy-MM-dd" */, scheduledDay: String?, startMinuteOfDay: Int?, durationMinutes, isDone, isSkipped`, unique on (routine id, periodKey) enforced in the store.
  - `CalendarSource`: `id, name, icsURL, colorHex, isEnabled, lastFetchedAt, lastError: String?, rawICS: String?` (the last good fetch).
  - `CachedEvent` is **dropped**: instances are expanded on demand from `rawICS` (simpler than the spec's cache table, with the same offline behavior). Note this deviation in the spec's data model section in this commit.
  - `@MainActor @Observable final class PlannerStore { init(context: ModelContext, now: @escaping () -> Date = Date.init, calendar: Calendar = PlannerCalendar.make()); func addTask(_ text: String) -> TaskItem?; func schedule(_ task: TaskItem, at start: Date); func unschedule(_ task: TaskItem); func resize(_ task: TaskItem, minutes: Int); func toggleDone(_ task: TaskItem); func delete(_ task: TaskItem); func materialize(day: DayKey); func scheduleOccurrence(_ o: RoutineOccurrence, day: DayKey, minuteOfDay: Int); func toggleDone(_ o: RoutineOccurrence); func skip(_ o: RoutineOccurrence); func trayOccurrences(day: DayKey) -> [RoutineOccurrence]; func items(on day: DayKey) -> [DayEntry]; func rolloverIfNeeded(); func seedIfEmpty() }`
  - `enum DayEntry: Identifiable { case task(TaskItem), routine(RoutineOccurrence), event(EventInstance, CalendarSource) }`. The `items(on:)` result excludes skipped occurrences and includes events through `CalendarSync.instances(on:)` from Task 10 (until then, return none).
  - `rolloverIfNeeded()` stores the last processed `DayKey` in `UserDefaults` key `lastRolloverDay`. When today is later, it runs `CarryOver`, sets each returned task's `scheduledStart = nil` and `carryOverCount += 1`, then materializes today.
  - Seed routines (only when no routines exist): Wake up (fixed 07:00, 15m), Skincare (fixed 07:15, 15m), Breakfast (fixed 07:30, 30m), Lunch (flexible, 45m), Dinner (flexible, 60m), Wind down (fixed 22:00, 45m), Sleep (fixed 23:00, 30m), Laundry (weekly, 90m).
  - Every mutating method ends with `try? context.save()`.

- [ ] **Step 1: Write failing tests** (in-memory `ModelContainer`, injected `now` and UTC calendar): `addTaskTrimsAndRejectsEmpty` (`"  "` → nil, `" call mom "` → title `"call mom"`), `seedCreatesEightRoutinesOnce`, `materializeTwiceCreatesOnce`, `trayHasLunchDinnerLaundry` (after seed + materialize), `dayRolloverRunsOnce` (task scheduled yesterday and undone; calling `rolloverIfNeeded()` twice → inbox, `carryOverCount == 1`), `skipRemovesFromDayAndTray`.
- [ ] **Step 2:** Run `xcodebuild … test -only-testing:DisciplineDemonTests/PlannerStoreTests`. Expected: FAIL.
- [ ] **Step 3: Implement** the models and the store. In the app, call `seedIfEmpty()` and `rolloverIfNeeded()` on launch, on `NSWorkspace.didWakeNotification`, and on `.NSCalendarDayChanged`.
- [ ] **Step 4:** Same command. Expected: PASS.
- [ ] **Step 5: Commit** — `feat: persistent models, planner store, rollover, seeding`

---

### Task 8: Main window — Inbox, tray, Day view with drag and drop

**Files:**
- Create: `DisciplineDemon/Views/{MainView,SidebarView,InboxView,TrayView,DayView,TimeGrid,EntryBlock}.swift`, plus `DisciplineDemon/Views/DragPayload.swift`
- Modify: `DisciplineDemonApp.swift` (WindowGroup shows `MainView`)

**Interfaces:**
- Consumes: `PlannerStore`, `DayEntry`.
- Produces: `struct DragPayload: Codable, Transferable { enum Kind: String, Codable { case task, occurrence }; let kind: Kind; let id: UUID }`, a custom UTType `io.github.disciplinedemon.item` declared in `project.yml` exported types. `TimeGrid(day: DayKey, entries: [DayEntry], startHour: 6, endHour: 24, snapMinutes: 15, onDrop: (DragPayload, Date) -> Bool, onResize: (DayEntry, Int) -> Void)`, reused by Week view.

Behavior: the sidebar has the Inbox (a text field on top, where Return adds; rows draggable; carried-over rows show "carried over (N×)" in secondary text) and "To place today" (draggable tray occurrences). The day pane has prev/today/next buttons and a Day/Week picker (Week disabled until Task 9). Blocks show a checkbox (none for events), a title, and a time. Done items are struck through in secondary color. Context menus: tasks → "Move to Inbox", "Delete"; occurrences → "Skip today", "Back to tray". Dragging the bottom edge resizes in 15-minute steps (minimum 15). Dropping onto the inbox list unschedules a task. Events use their calendar color and can't be dragged.

- [ ] **Step 1:** Build and run (`xcodebuild … build`, then `open` the built app). Verify by hand and with a screenshot: add 3 inbox tasks → drag one to 13:00 → it appears at 13:00 → check it → strike-through → quit and relaunch → still there and checked. Drag Lunch from the tray to 12:30 → it leaves the tray. Right-click Skincare → Skip today → it's gone.
- [ ] **Step 2: Commit** — `feat: inbox, tray, and day view with drag and drop`

---

### Task 9: Week view

**Files:**
- Create: `DisciplineDemon/Views/WeekView.swift`
- Modify: `MainView.swift` (enable the picker and week navigation)

**Interfaces:** Consumes `TimeGrid` (one column per day, Monday–Sunday, shared hour gutter) and `PlannerStore.items(on:)`. The tray shown alongside the week view is today's tray. Dropping a weekly occurrence on any day of its week sets its `scheduledDay`. Dropping a flexible-daily occurrence on another day is rejected (`onDrop` returns false) because it belongs to its own day.

- [ ] **Step 1:** Run the app. Verify: switch to Week → drag Laundry onto Thursday 18:00 → it disappears from the tray → check it on Thursday → it doesn't reappear in the tray on Friday (use the view's next arrows) → it reappears next Monday. Drag an inbox task onto Saturday.
- [ ] **Step 2: Commit** — `feat: week view`

---

### Task 10: Google calendars (read-only iCal)

**Files:**
- Create: `DisciplineDemon/Services/CalendarSync.swift`, `DisciplineDemon/Views/CalendarsSettingsView.swift`, `DisciplineDemonTests/CalendarSyncTests.swift`

**Interfaces:**
- Consumes: `ICSParser`, `ICSRecurrence`, `CalendarSource`.
- Produces: `@MainActor @Observable final class CalendarSync { init(context: ModelContext, load: @escaping @Sendable (URL) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(from: $0) }); func refreshAll() async; func refresh(_ s: CalendarSource) async; func instances(on day: DayKey, calendar: Calendar) -> [(EventInstance, CalendarSource)]; func start() /* refreshAll now and every 1800 s */ }`. `PlannerStore.items(on:)` now includes these instances for enabled sources.

Rules: accept `webcal://` by rewriting it to `https://`. A non-2xx response, a non-UTF8 body, or `ICSParseError` sets `lastError` to a short human message ("Couldn't reach calendar", "That link isn't a calendar — use the 'Secret address in iCal format'") and leaves `rawICS` untouched. On success, set `rawICS`, set `lastFetchedAt`, and clear `lastError`. Cache parsed instances in memory per source and invalidate them on refresh. Settings tab "Calendars": a list with name, color well, enabled toggle, last-updated time, and any error. "Add" asks for a name and the URL, with a help line on finding the secret iCal address in Google Calendar settings. The main window toolbar gets a Refresh button.

- [ ] **Step 1: Write failing tests** with an injected `load`: `successStoresRawAndClearsError`, `failedFetchKeepsCache` (first load OK, then the second returns an HTML 200 → `rawICS` unchanged, `lastError` set), `webcalRewritten` (records the URL passed to `load`), `disabledSourceHasNoInstances`.
- [ ] **Step 2:** Run with `-only-testing:DisciplineDemonTests/CalendarSyncTests`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4:** Expected: PASS. Then add a real Google secret iCal address by hand in the running app and check events appear in Day and Week.
- [ ] **Step 5: Commit** — `feat: read-only iCal calendars`

---

### Task 11: Email my day, menu bar, login item, routines settings

**Files:**
- Create: `DisciplineDemon/Services/{EmailComposer,LoginItem}.swift`, `DisciplineDemon/Views/{MenuBarView,RoutinesSettingsView,GeneralSettingsView,SettingsView}.swift`
- Modify: `DisciplineDemonApp.swift` (`MenuBarExtra`, `Settings` scene, keep running when the window closes)

**Interfaces:**
- Consumes: `DaySummary`, `PlannerStore.items(on:)`, `CalendarSync`.
- Produces: `enum EmailComposer { @MainActor static func compose(subject: String, body: String) }` (`NSSharingService(named: .composeEmail)` with `subject` set; when unavailable, open `mailto:?subject=…&body=…` with percent-encoding). `enum LoginItem { static var isEnabled: Bool; static func set(_ on: Bool) throws }` wraps `SMAppService.mainApp`.

Behavior: an "Email my day" toolbar button in Day view formats the displayed day. The menu bar label is the next undone item's `HH:mm title`, or "All done 😈" when there is none. Its menu lists the remaining items, "Open Discipline Demon", "Email my day", and "Quit". `applicationShouldTerminateAfterLastWindowClosed` returns false. The General settings toggle "Open at login" is on by default (call `LoginItem.set(true)` once on first launch and record it in `UserDefaults` key `didSetLoginDefault`). The Routines settings tab adds, edits, deletes, and reorders routines (title, kind, time for fixed, duration, active).

- [ ] **Step 1:** Run the app. Verify: Email my day opens Mail with the subject and body matching Task 6's format. Close the window → the app stays in the menu bar → the menu bar shows the next item. Toggle Open at login → it appears in System Settings → General → Login Items. Edit Breakfast to 08:00 → tomorrow shows 08:00 (today's existing occurrence keeps 07:30).
- [ ] **Step 2: Commit** — `feat: email my day, menu bar, login item, routine settings`

---

### Task 12: Release packaging and README

**Files:**
- Create: `.github/workflows/build.yml`, `scripts/make-release.sh`, `DisciplineDemon/Assets.xcassets/AppIcon.appiconset` (a simple devil-with-checkmark icon drawn as vector shapes and exported to the required sizes)
- Modify: `README.md`

**Interfaces:** `scripts/make-release.sh <version>` → `build/DisciplineDemon-<version>.zip` containing `Discipline Demon.app` (Release config, ad-hoc signed with `codesign -s -`). The CI runs `swift test --package-path DisciplineCore` and `xcodebuild test` on `macos-latest` for pushes and PRs.

README: what it is (with a screenshot), the features, how to install (download the zip from Releases → drag to Applications → the first time, right-click → Open → Open), how to add a Google calendar (Google Calendar → Settings → your calendar → "Secret address in iCal format"), where data lives (`~/Library/Application Support/`), building from source (`brew install xcodegen` optional, then open `DisciplineDemon.xcodeproj`), and the license.

- [ ] **Step 1:** Run `scripts/make-release.sh 0.1.0`. Expected: the zip exists, and unzipping and opening it launches the app.
- [ ] **Step 2:** Run `swift test --package-path DisciplineCore && xcodebuild -project DisciplineDemon.xcodeproj -scheme DisciplineDemon -destination 'platform=macOS' test`. Expected: all pass.
- [ ] **Step 3: Commit** — `chore: release script, CI, icon, README`
- [ ] **Step 4:** Publishing to GitHub (`gh repo create` and the first release) happens only after Neda confirms. It's outward-facing.
