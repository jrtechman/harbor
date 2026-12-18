# Harbor

A harbor is where many boats dock side by side, each tied up at its own berth,
safe and separate, but sharing the same stretch of water. That's the idea behind
the name: every Claude account you add is its own boat, moored in Harbor's map,
coming and going independently without ever getting in each other's way.

Use several Claude accounts on this Mac at the same time. Each profile is its own
Claude Desktop window with its own sign-in and chat history — no logging in and out,
no profile folders to manage by hand.

<p align="center">
  <img src="docs/day-view.jpg" alt="Harbor's map view in the daytime look, showing two profiles docked in the harbor" width="420">
  <img src="docs/map-view.jpg" alt="Harbor's map view at night, showing two profiles docked in the harbor" width="420">
  <img src="docs/list-view.jpg" alt="Harbor's list view, with a profile's settings open below it" width="420">
  <img src="docs/menu-bar-2.1.jpg" alt="Harbor's menu bar panel, with each account's session and week usage and quick actions" width="260">
</p>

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

[Download Harbor 2.1.0](../../releases/tag/v2.1.0)

## Why

Claude Desktop only supports one signed-in account at a time. If you use Claude for
both work and personal accounts — or run a few side projects under different
organizations — switching back and forth means signing out and back in every time.
Harbor runs each account in its own window, side by side, so none of that is
necessary.

## Download

Grab the latest `.dmg` from the [Releases page](../../releases/latest). It's a
universal app (Apple silicon and Intel) for macOS 14 or later.

## Getting started

1. Open Harbor and click **+ New profile**. Give it a name (e.g. "Work") and a color.
2. Click the profile, then **Show window** (or double-click it on the map). Sign in
   to that Claude account — Harbor remembers it from then on.
3. Repeat for each account. Harbor shows a short walkthrough the first time it
   opens, and you can bring it back later from Settings → Help.

## Features
- Create, rename, recolor, reorder and delete profiles (one per Claude account)
- Open a profile, or every profile at once, from the window or the menu bar icon
- "Create Launcher" makes `Claude <Name>.app` in `~/Applications/Harbor Profiles`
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

## Launch modes

| | Signed Claude (default) | Standalone Copy |
|---|---|---|
| What opens | The installed Claude app, unchanged | A copy of Claude that Harbor makes for the profile |
| Open window's Dock and ⌘-Tab icon | Claude's own, the same for every profile | Its own name and badged icon |
| Computer link (Claude using this Mac, including from your phone or the web) | Available, if your plan and organization allow it | May not work |

Quit a profile before switching its mode. Both modes use the same profile folder.

Each profile has one app that matches its mode: a launcher in `~/Applications/Harbor Profiles`, or a
standalone copy in `~/Applications/Harbor Profiles/Standalone`.

## Telling profiles apart with icons

Pick one of nine badge colors for a profile, or use your own image (PNG, JPEG, HEIC or `.icns`) from
"All settings…". In Signed Claude mode the icon appears on the profile's launcher (Finder, Spotlight,
Launchpad, a Dock pin), not on the open window. In Standalone Copy mode it also appears on the open window.

## How it works
Claude Desktop is started with `--user-data-dir=<profile folder>`. Profile data lives in
`~/Library/Application Support/Harbor/Profiles/<id>/Data`. The installed Claude app is never modified,
so it keeps updating itself normally. Standalone Copy mode works from a copy of it.

## Build
Needs the Xcode Command Line Tools (full Xcode not required):

    ./build.sh

The app is written to `build/Harbor.app` (universal, ad-hoc signed).

## Limits
- Signed Claude windows all use Claude's normal Dock icon. The launchers carry the colored badge.

## Good to know

- **Requirements:** macOS 14 or later, and Claude Desktop already installed from
  [claude.ai/download](https://claude.ai/download). Harbor never replaces or modifies that app.
- **Do you need to keep Harbor running?** No — once a profile's window (or standalone app) is open, it keeps
  working even if you quit Harbor. Quitting only pauses: live status in Harbor's window and menu bar, automatic
  daily backups, standalone-app update checks, and instant `claude://` link routing (macOS will still relaunch
  Harbor to handle a link, just a bit slower).
- **Your history is backed up.** Harbor snapshots your Claude Code sessions and transcripts once a day, and
  again before anything risky, like deleting a profile. Restore from Settings → Backups.
- **Uninstalling:** quit Harbor, then trash `/Applications/Harbor.app`. Your Claude accounts themselves aren't
  touched — to also remove profile data, delete `~/Library/Application Support/Harbor` and, if you made any
  launchers or standalone apps, `~/Applications/Harbor Profiles`.

## Standalone apps: trade-offs
- Computer link: the re-signed copies we tested stayed offline. Use Signed Claude for a profile that needs it.
- Keychain: copies are signed with "Harbor Local Signing" (Harbor's own keychain, nothing added to system trust).
  macOS asks for "Claude Safe Storage" once per standalone app, and again only if the certificate is reset
  (Settings > Advanced) or signing falls back to ad-hoc.
- Disk: copies are APFS clones (nearly free). On non-APFS volumes each copy is Claude's full size.
- Managed installs: Harbor warns before copying a Claude that has MDM managed preferences.
- The copy's own updater may report errors; that's harmless, Harbor rebuilds from the updated Claude.app.

## Sharing
    ./package.sh

Builds the app and writes `dist/Harbor-<version>.dmg`, a `.zip` and a `.sha256` file. The app is
universal (Apple silicon and Intel), needs macOS 14 or later, and is ad-hoc signed, not signed with an
Apple Developer ID or notarized. Anyone who receives it must approve it once the first time it opens
(right-click Open, or System Settings > Privacy & Security > Open Anyway). The disk image includes a
"Read me first.txt" that explains this. Signing with a Developer ID and notarizing it would remove
that step.

## Credits
The usage reader is adapted from [agent-profiles](https://github.com/ajipurn/agent-profiles) by Aji Purnomo
(MIT License). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
