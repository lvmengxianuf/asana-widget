# Asana Widget for macOS

English | [简体中文](README.zh-CN.md)

A native macOS desktop widget for [Asana](https://asana.com) tasks, in the style of TickTick's list widget. Asana itself doesn't offer one.

> Not affiliated with or endorsed by Asana, Inc.

## Features

- **Widget sizes**: small, medium, large, extra large, and the tall extra-large portrait size (macOS 27)
- **Per-widget settings** (right-click → Edit Widget): workspace, and what to show — My Tasks, Today & Overdue, Due This Week, or a single project
- **Check off tasks** right in the widget; the change syncs back to Asana
- **Subtasks** are indented under their parent; tasks are sorted by due date, with overdue dates in red
- **Quick add**: click **+** on the widget, or press **⌃⌥A** anywhere
- **Click a task** to open it in the Asana desktop app (or the browser if the app isn't installed)
- **Click anywhere else on the widget** to open the same list in Asana — the project, or My Tasks for that workspace
- English and Simplified Chinese, following the system language

## Requirements

- macOS 27 or later
- Xcode 27 or later
- An Apple ID signed in to Xcode (a free Personal Team is enough)
- An Asana personal access token

No third-party dependencies — only Apple frameworks.

## Build and install

1. Clone the repo and create your local signing config:

   ```bash
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```

   Edit `Config/Local.xcconfig`:
   - `DEVELOPMENT_TEAM`: your team ID (Xcode → Settings → Apple Accounts → your team)
   - `BUNDLE_ID_PREFIX`: something unique to you, e.g. `com.yourname.asanawidget`

2. Build. In Xcode, open `AsanaWidget.xcodeproj`, choose the **AsanaWidget** scheme and **My Mac**, then Product → Build. Or from the command line:

   ```bash
   xcodebuild -project AsanaWidget.xcodeproj -scheme AsanaWidget -configuration Release \
     -destination 'platform=macOS' -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
     -derivedDataPath build
   ```

   The first build registers your Mac with your (free) developer team. That's needed because the app and widget share the token through the keychain.

3. Copy `build/Build/Products/Release/AsanaWidget.app` to `/Applications` and open it. A checklist icon appears in the menu bar.

## Setup

1. In Asana: profile photo → **Settings → Apps → Manage developer apps → Create new token**.
2. Click the menu bar icon → **Settings…**, paste the token, click **Save & Verify**, and pick a default workspace.
3. Right-click the desktop → **Edit Widgets** → search for “Asana” and drag a widget onto the desktop.
4. Right-click the widget → **Edit Widget** to choose its workspace and list.

Turn on **Launch at login** in Settings if you want the ⌃⌥A shortcut to work after a restart. The widget itself works without the app running.

To use Chinese while your system is in English, set it per app: System Settings → General → Language & Region → Applications → add Asana Widget → 简体中文.

## Privacy

- The token is stored in your keychain and is shared only between the app and its own widget.
- The app talks only to `app.asana.com`. There is no analytics or other server.

## How it works

| Folder | What's in it |
|---|---|
| `Shared/` | Asana API client, token storage, task-list building, string catalog — used by both targets |
| `Widget/` | WidgetKit extension: timeline provider, widget views, App Intents for configuration and checking off tasks |
| `App/` | Menu bar app: settings window, quick-add panel, global shortcut, opening tasks in Asana |
| `Config/` | Info.plist files, entitlements, xcconfig files |

Widget refresh timing is controlled by macOS (roughly every 15 minutes). Changes you make from the widget or quick add refresh it immediately.

## License

MIT
