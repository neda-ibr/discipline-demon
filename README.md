# Discipline Demon 😈

A planner for your Mac. Dump every loose task into an inbox, drag them onto your day, keep your
routines, see your Google calendars next to your plans, and tick things off as you go.

## What it does

- **Inbox.** Type a task, press Return. Sort it out later.
- **Drag to schedule.** Drag tasks onto a time in the Day or Week view, or drag them back to the inbox.
- **Create on the calendar.** Click an empty slot (or drag across a range) and type a name.
- **Change the length** by dragging a block's bottom edge, or right-click it and pick a length.
- **Your own routines.** The app starts empty; you add the routines that fit your life, in three kinds:
  - *Every day, set time* (say, skincare at 07:15). These appear on your day by themselves.
  - *Every day, any time* (say, lunch). These wait in "To place today" until you drag them in.
  - *Once a week* (say, laundry). It waits all week until it's scheduled and done.
- **Checkboxes** on everything you plan. Unfinished tasks go back to the inbox the next day.
- **Google calendars, read-only.** Add any calendar by its private iCal link. Your own plans never
  leave your Mac.
- **Email my day** opens a new email with today's schedule written out.
- **Always there.** It lives in the menu bar (showing what's next), can open at login, and saves
  every change immediately.

## Install

1. Download `DisciplineDemon-x.y.z.zip` from [Releases](../../releases) and unzip it.
2. Drag **Discipline Demon** into your Applications folder.
3. Open it once. macOS will say it can't check the app for malware; click **Done**. This happens
   because the app isn't signed with a paid Apple developer account, not because anything is wrong.
4. Open **System Settings → Privacy & Security**, scroll down to the line about Discipline Demon,
   and click **Open Anyway**. Enter your Mac password and click **Open Anyway** again.
   You only do this once.

Prefer Terminal? This does the same as step 4:

```sh
xattr -dr com.apple.quarantine "/Applications/Discipline Demon.app"
```

Requires macOS 15 or later.

## Add a Google calendar

1. Open [Google Calendar](https://calendar.google.com) on the web → ⚙️ **Settings**.
2. On the left, click the calendar you want → **Integrate calendar**.
3. Copy **Secret address in iCal format**.
4. In Discipline Demon: **Settings → Calendars**, paste it, pick a name and color, and click **Add Calendar**.

Calendars refresh every 30 minutes, or when you click ↻. Keep the address private: anyone who has it
can read that calendar.

## Your data

Everything is stored on your Mac in `~/Library/Application Support/Discipline Demon/`. There are no
accounts and no servers.

## Build from source

You need Xcode 16 or later.

```bash
git clone https://github.com/neda-ibr/discipline-demon.git
cd discipline-demon
open DisciplineDemon.xcodeproj
```

Run the tests with `scripts/test-all.sh`. The Xcode project is generated from `project.yml` with
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen && xcodegen generate`).
The generated project is committed, so you only need XcodeGen if you change `project.yml`.

To try a build without touching your own plans, point it at a scratch folder:
`open --env DISCIPLINE_DEMON_DATA_DIR=/tmp/dd-test "build/…/Discipline Demon.app"`.

## Ideas and bugs

Choose **Request a Feature…** from the menu bar icon or the Help menu, or
[open an issue](https://github.com/neda-ibr/discipline-demon/issues/new/choose).

## License

MIT. See [LICENSE](LICENSE).
