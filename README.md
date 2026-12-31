# Harbor

**Website: [jrtechman.github.io/harbor](https://jrtechman.github.io/harbor/)**

A harbor is where many boats dock side by side, each tied up at its own berth,
safe and separate, but sharing the same stretch of water. That's the idea behind
the name: every Claude or Codex account you add is its own boat, moored in Harbor's map,
coming and going independently without ever getting in each other's way.

Use several Claude and Codex accounts on this Mac at the same time. Each profile is its own
window with its own sign-in and chat history — no logging in and out,
no profile folders to manage by hand.

<p align="center">
  <img src="docs/day-view.jpg" alt="Harbor's map by day: two Claude profiles at one dock and a Codex profile at the other" width="420">
  <img src="docs/map-view.jpg" alt="The same map at night, with lit pier ends and lighthouse" width="420">
  <img src="docs/list-view.jpg" alt="Harbor's list view, with a profile's settings open below it" width="420">
  <img src="docs/menu-bar-2.2.jpg" alt="Harbor's menu bar window, with Claude and Codex accounts grouped and each one's usage" width="260">
</p>

## What's new in 2.3.1

- Restores now report an incomplete result when a session is unreadable. Existing profile data is preserved when a
  restore can't safely replace it.
- Rebuilding a standalone profile leaves its older app in place while that app is running.
- Standalone launchers keep the profile's display name when stored under the profile's id.

[Download Harbor 2.3.1](../../releases/tag/v2.3.1)

## What's new in 2.3.0

<p align="center">
  <img src="docs/radar-day.jpg" alt="The Radar theme by day: the same rings and blips on a pale green screen" width="420">
  <img src="docs/theme-night-radar.jpg" alt="The Radar theme at night: each profile is a blip that drifts toward the rocks as usage is used" width="420">
  <img src="docs/theme-settings.jpg" alt="Settings, Theme tab: Harbor, Canal locks and Radar, each with a preview of the map and the menu bar window" width="300">
</p>

- **Radar by day.** The radar theme now has a light look as well as the dark one, so it's called Radar instead of Night
  radar. All three themes now follow System, Day or Night. If you already use Night radar, it stays dark until you
  change the look in Settings → Theme.

## What's new in 2.2.1

- **Launch at login works again.** macOS can refuse apps that aren't signed with an Apple Developer ID. Harbor now falls
  back to its own startup file when that happens. Turning the switch off removes it.

## What's new in 2.2.0

<p align="center">
  <img src="docs/theme-canal-locks.jpg" alt="The Canal locks theme: each boat floats in its own lock, and the water rises as usage is used" width="420">
</p>

- **Codex profiles.** Run several Codex accounts side by side, the same way as Claude. Choose Codex when you create
  a profile. Harbor opens the installed Codex app (ChatGPT.app) as its own window with its own sign-in and chats, and
  never copies or changes the app. Each profile also has its own Codex CLI sign-in.
- **Codex usage.** Each Codex account's 5-hour and weekly limits, from OpenAI, beside Claude's in the main window and
  the menu bar. Harbor reads the profile's own sign-in and never refreshes or saves a token.
- **A new harbor.** Claude and Codex each have their own dock, with a channel between them.
- **Themes.** Settings → Theme has Harbor, Canal locks and Night radar, with System, Day or Night. The menu bar window
  can match the theme or keep the standard look, remembered for each theme.
- **Menu bar window.** Accounts are grouped by agent, with an All / Claude / Codex switch. With more than five accounts,
  closed ones take one line.
- **All settings is a button.** It was a small text link under a profile's colors.
- **Fixes.** The menu bar window's Settings button works again. Deleting a profile no longer leaves an empty box over
  the window. If macOS blocks Launch at login, Harbor says why and opens Login Items.

Claude-only features stay Claude-only: Standalone Copy, importing Code sessions and claude:// link routing.
Going back to 2.1 is safe: Codex profiles are kept in their own list and folders, which 2.1 doesn't read. They're
hidden there and come back when you return to 2.2.
Codex's separate-window setting isn't documented by OpenAI, so a Codex update could change it. Usage has been checked with one signed-in Codex account, not yet with two at once.

## What's new in 2.1.0

<p align="center">
  <img src="docs/menu-bar-2.1.jpg" alt="The menu bar meter showing 77% left, with the usage panel open: the regular Claude app, Claude Work and Claude Personal, each with session and week bars and reset times" width="340">
  <img src="docs/main-window-2.1.jpg" alt="Harbor's main window: the harbor map with the selected profile's usage panel beside it, showing session, week and per-model usage" width="520">
</p>

- **Real usage from Anthropic.** Each account's actual usage, the same numbers as Claude's own usage page
  (chats, Claude Code and other devices included), instead of an estimate. Harbor reads each profile's own
  Claude sign-in and never refreshes or saves a token. The first time, macOS asks to let Harbor use
  "Claude Safe Storage" in your keychain: choose **Always Allow**.
- **New menu bar.** A two-bar meter (session over week) with the percentage left, following the account
  closest to running out. Click it for a panel with every account's session and week, reset times and
  per-model limits. The percentage can be turned off from the panel's ⋯ menu.
- **Same-account warning.** If two profiles end up signed in to the same Claude account (they'd keep signing
  each other out), the profile shows a warning and how to fix it.
- **The main window fits without scrolling.** The selected profile's usage sits beside the harbor map.
- **Expanded get-started guide** with screenshots, covering profile folders, link routing, customization
  and Claude Code.

## Why

Claude Desktop only supports one signed-in account at a time, and so does Codex. If you use them for
both work and personal accounts — or run a few side projects under different
organizations — switching back and forth means signing out and back in every time.
Harbor runs each account in its own window, side by side, so none of that is
necessary.

## Download

Grab the latest `.dmg` from the [Releases page](../../releases/latest). It's a
universal app (Apple silicon and Intel) for macOS 14 or later.

## Getting started

1. Open Harbor and click **+ New profile**. Choose Claude or Codex, then give it a
   name (e.g. "Work") and a color.
2. Click the profile, then **Show window** (or double-click it on the map). Sign in
   to that account — Harbor remembers it from then on.
3. Repeat for each account. Harbor shows a short walkthrough the first time it
   opens, and you can bring it back later from Settings → Help.

## Features
- Create, rename, recolor, reorder and delete profiles (one per account)
- **Codex profiles**: each opens the installed Codex app in its own window, and "Open Codex CLI" runs `codex` in Terminal
  signed in as that profile
- **Themes** for the map, main window and menu bar window, by day or night (Settings → Theme)
- Open a profile, or every profile at once, from the window or the menu bar icon
- "Create Launcher" makes an app named after the profile in `~/Applications/Harbor Profiles`
  with a color-badged icon, for Spotlight / Launchpad / the Dock. It works with Harbor closed.
- Pick your own icon for each profile (any PNG, JPEG, HEIC or .icns image),
  with the color badge on or off
- "Open Claude Code" runs `claude` in Terminal with that profile's own `CLAUDE_CONFIG_DIR`
- Optional: send `claude://` links (browser sign-in, magic links, shared chats) to the
  profile you were last using, or ask which profile if it can't tell

- Choose a **launch mode** for each profile (see below)

- **Usage from Anthropic**: the menu bar shows how much of the current 5-hour limit is left, and each profile shows
  its session, weekly and per-model limits and extra usage, the same numbers Claude's own usage page shows (chats,
  Claude Code and other devices included). Harbor asks Anthropic's usage endpoint with each profile's own Claude
  sign-in, at most every two minutes, and never refreshes or saves a token. macOS asks once to let Harbor use
  "Claude Safe Storage" in your keychain: choose Always Allow. Turn it off in Settings → Advanced.

- **Menu bar**: a two-bar meter (session over week) with the percentage left, following the account closest to
  running out (or, in Settings, the profile used last). Click it for a panel with every account's session and week.
- **Same-account warning**: if two profiles end up signed in to the same Claude account, which happens when a `claude://` sign-in link reaches the wrong open Claude window, the profile
  shows a warning and how to fix it. Two windows on one account keep signing each other out.

- "Import…" copies the Code tab's chat list from the regular Claude app into a profile (preview first, undoable).
  Permissions, connector settings and cached prompts are removed from each copy; nothing in the regular app changes.
  If anything goes wrong partway, the sessions already copied are taken out again.

## Launch modes

| | Signed Claude (default) | Standalone Copy |
|---|---|---|
| What opens | The installed Claude app, unchanged | A copy of Claude that Harbor makes for the profile |
| Open window's Dock and ⌘-Tab icon | Claude's own, the same for every profile | Its own name and badged icon |
| Computer link (Claude using this Mac, including from your phone or the web) | Available, if your plan and organization allow it | May not work |

Quit a profile before switching its mode. Both modes use the same profile folder.

Each profile has one app that matches its mode: a launcher in `~/Applications/Harbor Profiles`, or a
standalone copy in `~/Applications/Harbor Profiles/Standalone`. The files are named after the profile's id, so two
profiles never share one and renaming a profile doesn't move its app. macOS shows the profile's name. Apps made by
2.3 and earlier are moved to their new place when Harbor opens, so add any Dock pin or Stream Deck button that
opened one again. An app Harbor can't confirm is yours stays where it is.

## Telling profiles apart with icons

Pick one of nine badge colors for a profile, or use your own image (PNG, JPEG, HEIC or `.icns`) from
"All settings…". In Signed Claude mode the icon appears on the profile's launcher (Finder, Spotlight,
Launchpad, a Dock pin), not on the open window. In Standalone Copy mode it also appears on the open window.

## How it works
Claude Desktop is started with `--user-data-dir=<profile folder>`. Profile data lives in
`~/Library/Application Support/Harbor/Profiles/<id>/Data`. The installed Claude app is never modified,
so it keeps updating itself normally. Standalone Copy mode works from a copy of it.

Codex is started the same way, with its own `CODEX_HOME` and app data folder in
`~/Library/Application Support/Harbor/CodexProfiles/<id>`. The installed Codex app is never modified or copied.

## Limits
- Signed Claude windows all use Claude's normal Dock icon. The launchers carry the colored badge.

## Good to know

- **Requirements:** macOS 14 or later, and the apps you use already installed: Claude Desktop from
  [claude.ai/download](https://claude.ai/download) or, for Codex, the ChatGPT app from
  [chatgpt.com/download](https://chatgpt.com/download). Harbor never replaces or modifies them.
- **Do you need to keep Harbor running?** No — once a profile's window (or standalone app) is open, it keeps
  working even if you quit Harbor. Quitting only pauses: live status in Harbor's window and menu bar, automatic
  daily backups, standalone-app update checks, and instant `claude://` link routing (macOS will still relaunch
  Harbor to handle a link, just a bit slower).
- **Your history is backed up.** Harbor snapshots your Claude Code sessions and transcripts once a day, and
  again before anything risky, like deleting a profile. If it can't back up everything that's affected, it stops and
  says what's in the way. Restore from Settings → Backups.
- **Updates are checked.** With automatic updates on, Harbor installs only the release's own ZIP, and only if it
  matches the checksum GitHub lists for it. The version you have is kept until the new one opens.
- **Uninstalling:** quit Harbor, then trash `/Applications/Harbor.app`. Your Claude accounts themselves aren't
  touched — to also remove profile data, delete `~/Library/Application Support/Harbor` and, if you made any
  launchers or standalone apps, `~/Applications/Harbor Profiles`. If Launch at login was on, turn it off first, or delete
  `~/Library/LaunchAgents/app.harbor.Harbor.login.plist`.

## Standalone apps: trade-offs
- Computer link: the re-signed copies we tested stayed offline. Use Signed Claude for a profile that needs it.
- Keychain: copies are signed with "Harbor Local Signing" (Harbor's own keychain, nothing added to system trust).
  macOS asks for "Claude Safe Storage" once per standalone app, and again only if the certificate is reset
  (Settings > Advanced) or signing falls back to ad-hoc.
- Disk: copies are APFS clones (nearly free). On non-APFS volumes each copy is Claude's full size.
- Managed installs: Harbor warns before copying a Claude that has MDM managed preferences.
- The copy's own updater may report errors; that's harmless, Harbor rebuilds from the updated Claude.app.

## First launch

Harbor is a universal macOS app and is ad hoc signed. On first launch, follow the
instructions in the disk image's “Read me first” note.

## Credits
The usage reader is adapted from [agent-profiles](https://github.com/ajipurn/agent-profiles) by Aji Purnomo
(MIT License). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
