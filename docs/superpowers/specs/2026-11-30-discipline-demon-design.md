# Discipline Demon — Design

Date: 2026-11-30
Status: Draft, awaiting approval

## Intent

A native macOS planner that Neda will use to "fix my life": dump every loose task somewhere,
then turn the day into a real schedule built from fixed routines, flexible routines, chores,
and Google Calendar commitments, and tick things off as they happen. It must feel like a real
Mac app that is always there, never loses data, and is good enough to publish on GitHub for
anyone who wants it.

## Goals (v1)

1. **Inbox (brain dump).** Type a task and press Return. No date, time, or category required.
2. **Schedule by dragging.** Drag an inbox task onto a time slot in the Day or Week view. Drag it
   back to the inbox to unschedule it. Drag within the calendar to move it, and drag its bottom
   edge to resize it.
3. **Routines**, in three kinds:
   - **Fixed daily**: same time every day (wake up, skincare, breakfast, wind down, sleep).
     They show up automatically at their set time.
   - **Flexible daily**: every day, time varies (lunch, dinner). Each day they appear in a
     "To place today" tray, and the user drags them to a time.
   - **Weekly, flexible**: once a week, time varies (laundry). They sit in the tray every day of
     the week (Mon–Sun) until scheduled *and* ticked that week. After that they are hidden until
     next Monday.
4. **Checkboxes** on every scheduled task and routine occurrence. Done items stay visible
   (struck through) so the day reads as a record.
5. **Carry-over.** On the first launch or wake of a new day, unchecked *tasks* from past days go
   back to the Inbox, marked "carried over (N×)". Unchecked routine occurrences just stay
   unchecked in history and are never carried over.
6. **Google calendars, read-only.** The user pastes a calendar's secret iCal (.ics) address and
   gives it a name and color. Calendars can be toggled on and off or removed at any time. Events
   show in the Day and Week views, cannot be edited, and have no checkbox. They refresh on launch,
   every 30 minutes, and from a manual Refresh button. The last good copy is cached on disk so
   the app works offline.
7. **Email my day.** A button that opens a new email in the user's mail app with the day's
   schedule as plain text (time, title, done state; Google events included). The user picks
   the recipient and sends it. The app never handles email credentials.
8. **Always there.** All data is saved to disk the moment it changes. An option (on by default)
   starts the app at login. A menu-bar icon shows the next item and "N left today", and clicking
   it opens the main window. Closing the window does not quit the app.

## Non-goals (v1)

- Writing anything back to Google, or any two-way sync.
- Sync across devices, an iPhone app, or accounts and logins of any kind.
- Month view, statistics, streaks, and notifications/reminders (candidates for later).
- Windows or Linux.

## Anti-goals (a failure even if it works)

- Losing or corrupting the user's data, including after a crash, restart, or update.
- Needing a password, an account, or a server.
- A guilt-trip UI: carry-over and unchecked items are shown neutrally, never with red alarms.
- Slow or fiddly dragging. Scheduling must take one drag.

## Constraints

- macOS app, built with Xcode, which is already installed (Swift 6). It must be buildable from
  the public repo by others.
- Distributed as an unsigned `.zip` on GitHub Releases. The README explains the first-launch
  right-click → Open step. Signing and notarization ($99/yr Apple account) are out of scope.
- Google event data and iCal addresses are private: they stay on the Mac and are never
  logged or committed.

## Approaches considered

| Approach | Trade-off | Decision |
|---|---|---|
| **Native SwiftUI app** | Best Mac feel and dragging, menu bar and login item built in, small and fast; Mac-only, and unsigned builds need right-click → Open | **Chosen** by Neda |
| Electron / Tauri desktop app | Cross-platform, but heavier, less native dragging, and solves a problem (other OSes) nobody asked about | Rejected |
| Local web app in the browser | Fastest to build, but only runs while a tab and a local server are alive, which works against "always there" | Rejected |

Google import options: **read-only iCal links** (chosen: simple, no Google review, others can use
it) vs. Google sign-in with two-way sync (needs Google app verification, and Neda doesn't want
their plans in Google).

## Decided how

- **UI:** SwiftUI, main window with a sidebar (Inbox, To place today) and a Day / Week calendar
  pane. A `MenuBarExtra` for the menu-bar icon.
- **Storage:** SwiftData in the app's Application Support container, autosaved on every change.
- **Login item:** `SMAppService.mainApp`, toggled in Settings.
- **Email:** `NSSharingService(named: .composeEmail)` with a plain-text body, falling back to a
  `mailto:` URL.
- **Name:** app "Discipline Demon", repo `discipline-demon`.

## Data model (proposed)

- `TaskItem`: id, title, notes?, createdAt, scheduledStart?, durationMinutes (default 30),
  isDone, doneAt?, carryOverCount. In the inbox when `scheduledStart == nil`.
- `Routine`: id, title, kind (`fixedDaily` | `flexibleDaily` | `weekly`), defaultTime? (fixed
  only), durationMinutes, isActive, sortOrder.
- `RoutineOccurrence`: id, routine, day (date only), start?, durationMinutes, isDone. Created
  lazily when a day is first viewed. Fixed routines get `start = defaultTime`. Weekly routines get
  one occurrence per ISO week, keyed by the week's Monday.
- `CalendarSource`: id, name, icsURL, colorHex, isEnabled, lastFetchedAt?, lastError?.
- ~~`CachedEvent`~~ (changed during planning): `CalendarSource.rawICS` keeps the last good calendar file, and
  events are expanded from it on demand. Offline behavior is the same.

## iCal handling

Fetch with `URLSession` and parse with a small in-house parser (or a well-maintained Swift
package, builder's call). It must handle: VEVENT; DTSTART/DTEND with TZID, UTC, and all-day
dates; line unfolding; escaped text; RRULE with FREQ DAILY/WEEKLY/MONTHLY/YEARLY, INTERVAL,
COUNT, UNTIL, and BYDAY; EXDATE; and RECURRENCE-ID overrides. It expands events only for the
visible range ± 1 week. On a failed fetch it keeps the old cache and shows the error on that
calendar in Settings.

## Testing

Unit tests (Swift Testing) for: routine occurrence generation (including weekly hiding after
done), carry-over at day change, the iCal parser and recurrence expansion against fixture `.ics`
files, and the email text formatter. The UI is checked manually by running the app.

## Calls made without asking (check these)

- Weeks start on **Monday**.
- First launch seeds an editable starter set of routines (wake up, skincare, breakfast, lunch,
  dinner, wind down, sleep, laundry) so the app isn't empty. Any of them can be edited or deleted.
- Any routine occurrence can be **skipped for today** (right-click → Skip) without changing the
  routine itself.
- A fixed routine has one time for every day of the week (no separate weekend times in v1).

## Left to the builder

- Project generation (plain Xcode project or XcodeGen), file layout, and minimum macOS version
  (suggest macOS 15).
- Exact visual styling, colors, app icon (idea: small devil with horns and a checkmark).
- Calendar time grid details (suggest 15-minute snapping, 06:00–24:00 visible by default).
- Settings screen layout for routines and calendars.
- License (suggest MIT), README, and a GitHub Actions build workflow.
