# Timely

Timely is an iPhone + Apple Watch app that shows a child their day as **big icons, two words, and a voice**.

Parents keep using the regular iOS **Calendar**. Timely reads those events, gives each one an icon (a colored symbol or a photo), and sends today's events to the watch. A few minutes before each event the watch vibrates and shows the icon, the event's name and its time. Tapping the watch reads the event out loud, and a second tap reads a sentence the parents wrote for it (e.g. *"Everybody's wearing pink."*).

The watch screen is built for someone who can't read well yet or needs a calm, predictable reminder. The whole screen is one button, there's very little text, and everything is drawn on pure black.

---

## Table of contents

- [How it works](#how-it-works)
- [What you see: iPhone app](#what-you-see-iphone-app)
- [What you see: Apple Watch app](#what-you-see-apple-watch-app)
- [The "backend": data and sync](#the-backend-data-and-sync)
- [Technologies and frameworks](#technologies-and-frameworks)
- [Project structure](#project-structure)
- [Building and running](#building-and-running)
- [Testing the reminders quickly](#testing-the-reminders-quickly)
- [Known limitations / next steps](#known-limitations--next-steps)

---

## How it works

```
┌──────────────────┐      ┌───────────────────────────┐      ┌──────────────────────┐
│  iOS Calendar    │      │      iPhone app           │      │   Apple Watch app    │
│  (EventKit)      │─────▶│  TimelyStore              │─────▶│  PhoneSync           │
│                  │      │   • reads today's events  │  WC  │  ReminderFlow        │
│  title, place,   │◀─────│   • applies icon rules    │      │   • reminder timing  │
│  notes           │ save │   • per-event overrides   │      │   • vibration        │
└──────────────────┘ notes│  WatchSync                │      │   • text-to-speech   │
                          └───────────────────────────┘      └──────────────────────┘
```

1. **Parents add events in Calendar** as usual (any calendar synced to the phone works: iCloud, Google, Exchange…).
2. **The iPhone app reads the selected day** with EventKit and turns each `EKEvent` into a `TimelyEvent`. It reloads automatically whenever the Calendar changes.
3. **Each event gets an icon**, picked in this order:
   1. the icon the parents chose for that specific event,
   2. otherwise the first **icon rule** whose keyword appears in the event's title, location or notes. Matching ignores case and accents, so `ecole` matches `École`.
   3. otherwise no icon. The Today screen shows a yellow banner asking the parents to choose one.
4. **Today's events are sent to the watch** over WatchConnectivity whenever something changes (events, icons, rules, reminder lead time).
5. **The watch reminds the child** `leadTimeMinutes` before each event (5 / 10 / 15 / 30 min, 10 by default).

### The two-tap reminder flow (watch)

| Step | What happens |
|---|---|
| Reminder arrives | ~1 s vibration (4 strong haptic pulses), then **icon + 2 words + time**. Stays on screen until tapped. |
| Tap 1 | Reads the title, time and place: *"Soccer at 5:00 PM, Gatineau park."* |
| Tap 2 | Reads the parents' sentence (the event's **Notes**), if there is one. |
| Tap 3 | Stops talking and goes back to the watch face. |

When no reminder is open, the watch face shows, in order of priority:
1. an upcoming event whose reminder time has come,
2. otherwise the event happening right now (the most recent one if events overlap),
3. otherwise the next event,
4. once the day is over, just the time in large digits.

Tapping the watch face reads the event it is showing, the same way as on a reminder.

---

## What you see: iPhone app

The iPhone app is for the **parents**. It has three tabs, plus a short onboarding on first launch.

### Onboarding
- **Welcome**: explains the app and asks for **Calendar access**.
- **Write a sentence for her**: shows that the event's *Notes* field in Calendar is what the watch reads on the second tap.

### Today tab
- Events for the selected day, each with its icon, name, place, start time, and a "Your note" badge when it has a sentence.
- **Date bar**: previous / next day, or pick any date. A **Today** button jumps back.
- **Yellow banner** when events have no icon yet, with a **Choose** button that opens the first one.
- Separate screens for when Calendar access is denied (link to Settings) or not asked yet.
- Tapping an event opens the **event detail screen**:
  - a preview of how it will look on the watch,
  - **Details**: the sentence read on the 2nd tap. It's saved straight into the event's Notes in Calendar (read-only calendars show an error),
  - **Icon | Photo** editor to override the icon for just this event.

### Icons tab
- The list of **icon rules** ("if one of these words is in the event, show this icon"). Default rules:

  | Rule | Keywords | Icon |
  |---|---|---|
  | Sport | match, game, soccer, practice | ⚽ green |
  | School | school, class, cours, école | 🎓 blue |
  | Doctor | doctor, dentist, orthodontist | ⚕️ pink |
  | Homework | homework, devoir, study | 📖 purple |

- Add, edit or delete rules. Each rule has a name, keywords, and an icon: an approved SF Symbol with a color from the palette, or a photo with a colored ring.
- **Save** syncs the watch.

### Settings tab
- **Voice**: when the watch speaks (*Off*, *On tap* (recommended), *Automatic*), voice speed (Slow / Medium / Normal), which voice to use, **Personal Voice** support (the parents' own recorded voice), a **Play an example** button, and a **Vibration** toggle.
- **Reminders**: how many minutes before an event the watch reminds her.
- **Watch**: **Sync watch now** and the time of the last sync.
- **Testing** (Debug builds only): adds 5 test events to today's Calendar, see [below](#testing-the-reminders-quickly).

### Design and accessibility
- A limited, team-approved set of **vivid colors** (`Palette`) with black glyphs for strong contrast. Secondary text and blue colors are tuned to keep at least **4.5:1 contrast** in light and dark mode.
- Dynamic Type: event rows switch to a vertical layout at accessibility text sizes.
- VoiceOver labels and hints on every row, card and button.

---

## What you see: Apple Watch app

The watch app is for the **child**. It has four states (`ReminderFlow.Step`):

| State | Screen |
|---|---|
| `idle` | **Watch face**: small clock, the current/next event's icon, 2 words and time. Just a big clock once the day is over. |
| `alert` | **Reminder**: large icon (100 pt), 2 words, time. Comes with the vibration. |
| `speakingTitle` | Icon + title + animated "Speaking" indicator; first of two dots lit. |
| `speakingDetails` | Same, second dot lit, reading the parents' sentence. |

Design choices:
- **Pure black background.** On the OLED screen black pixels are off, so only the icon and text use battery. Symbols are drawn in black on a colored circle for the same reason.
- **The whole screen is the tap target**, so she never has to aim.
- **Always On**: everything dims to 50% when luminance is reduced.
- Titles are limited to **2 words** so they stay big and readable.

---

## The "backend": data and sync

There is **no server, no account and no network API**. All data stays on the user's devices, and the "backend" is these on-device parts:

### Data source: EventKit (iOS Calendar)
- `TimelyStore` asks for **full Calendar access** (`requestFullAccessToEvents`) and reads the selected day with `predicateForEvents(withStart:end:calendars:)`. Cancelled events are skipped.
- It listens for `.EKEventStoreChanged`, so edits made in Calendar show up right away.
- The only thing Timely **writes** to Calendar is the event's **Notes** (the details sentence).
- Each occurrence of a repeating event gets its own id (`calendarItemIdentifier@occurrenceTimestamp`) so each one can have its own icon.

### State: `TimelyStore` (iPhone)
An `@Observable` class injected into the SwiftUI environment. Views only read its state and call its methods; they never touch EventKit or WatchConnectivity directly. It holds:
- `events` for the selected day, with icons already resolved,
- `rules` (keyword → icon) and per-event icon overrides,
- voice, vibration and lead-time settings,
- sync status (`lastSync`, `isSyncing`).

Photos picked for icons are cropped to a **300×300 JPEG** (`ImageProcessing`) and saved in `Application Support/Photos/`.

`TimelyStore.mock()` gives fixed sample data for SwiftUI previews. `TimelyStore.live()` uses the real Calendar.

### Sync: WatchConnectivity
- **iPhone → watch** (`WatchSync`): sends `updateApplicationContext` with
  - `events`: today's `[TimelyEvent]` encoded as JSON,
  - `leadTimeMinutes`,
  - `sentAt`: a timestamp so every sync counts as a change.

  Application context keeps **only the latest copy** and is delivered even if the watch app was asleep. If the session isn't active yet, the context waits and is sent once activation completes. Only **today** is sent, even when the parents are looking at another day.
- **Watch** (`PhoneSync`): reads `receivedApplicationContext` at launch, so the watch has its events even when the iPhone is out of reach. It then applies every new context it receives. `WatchReminder` uses the same JSON keys as `TimelyEvent`, so the data decodes as-is.

### Data model

```swift
struct TimelyEvent: Codable, Identifiable {
    let id: String
    let start: Date
    let end: Date
    let label: String          // event title (watch shows the first 2 words)
    let location: String?      // short place, read on the 1st tap
    let extraText: String?     // parents' sentence (Calendar Notes), read on the 2nd tap
    let colorHex: String       // icon color, "#FFFFFF" when there's no icon
    let symbolName: String?    // SF Symbol name
    let imageFileName: String? // photo file name
}

enum IconSource { case symbol(name:colorHex:), photo(fileName:colorHex:) }
struct IconRule { id, name, keywords: [String], icon: IconSource }
```

---

## Technologies and frameworks

**Only Apple frameworks. No third-party libraries or package dependencies.**

| Technology | Used for |
|---|---|
| **Swift** + **SwiftUI** | All UI on iPhone and watch (`TabView`/`Tab`, `NavigationStack`, `TimelineView(.everyMinute)`, `ContentUnavailableView`, `AnyLayout`, `symbolEffect`) |
| **Observation** (`@Observable`) | `TimelyStore`, `ReminderFlow`, `SpeechPreview` state |
| **Swift Concurrency** (`async`/`await`, `Task`) | Calendar permission, async notification streams, vibration timing (no Combine) |
| **EventKit** | Reading Calendar events and saving their Notes |
| **WatchConnectivity** | Sending events and settings from iPhone to watch |
| **AVFoundation** (`AVSpeechSynthesizer`) | Text-to-speech on the watch, and the voice preview on iPhone (Premium/Enhanced voices, **Personal Voice**) |
| **WatchKit** (`WKInterfaceDevice`) | Haptic pulses for the ~1 s vibration |
| **PhotosUI** (`PhotosPicker`) | Picking a photo for an icon |
| **UIKit** (`UIGraphicsImageRenderer`) | Cropping and downsizing photos to JPEG thumbnails |
| **SF Symbols** | Event icons |
| **@AppStorage** | Remembering that onboarding is finished |
| **Swift Testing** / **XCUIAutomation** | Unit and UI test targets |

**Targets / requirements**

| | |
|---|---|
| iOS deployment target | 27.0 |
| watchOS deployment target | 27.0 |
| iPhone bundle ID | `les-5-fantastiques.timely` |
| Watch bundle ID | `les-5-fantastiques.timely.watchkitapp` |
| Xcode | 27 or later |

---

## Project structure

```
timely/
├── timely/                         # iPhone app (parents)
│   ├── timelyApp.swift             # App entry, creates TimelyStore.live()
│   ├── ContentView.swift           # Tabs + onboarding cover
│   ├── Design/Palette.swift        # Approved colors and icon choices
│   ├── Models/
│   │   ├── TimelyEvent.swift       # Shared event model (sent to the watch)
│   │   ├── IconSource.swift        # Symbol or photo + color
│   │   └── IconRule.swift          # Keywords → icon
│   ├── Store/
│   │   ├── TimelyStore.swift       # EventKit, rules, settings, mock data
│   │   └── WatchSync.swift         # WatchConnectivity sender
│   └── Views/
│       ├── Onboarding/             # First launch
│       ├── Today/                  # Day list + event detail
│       ├── Icons/                  # Rules list + rule editor
│       ├── Settings/               # Voice, reminders, watch sync
│       └── Components/             # Cards, icon view, icon/photo editor,
│                                   # image processing, speech preview
├── timely Watch App/               # Watch app (child)
│   ├── timelyApp.swift             # Entry (mock day in Debug)
│   ├── ContentView.swift           # Watch face, alert, speaking screens
│   ├── ReminderFlow.swift          # State machine, timing, haptics, speech
│   ├── WatchReminder.swift         # Watch-side event model + mock day
│   └── PhoneSync.swift             # WatchConnectivity receiver
├── timelyTests/  timelyUITests/
└── timely Watch AppTests/  timely Watch AppUITests/
```

---

## Building and running

1. Open `timely/timely.xcodeproj` in Xcode.
2. Pick a scheme and destination:
   - **`timely`** → *iPhone 17 Pro* simulator
   - **`timely Watch App`** → *Apple Watch Series 10 (46mm) via iPhone 17 Pro*
3. Press **⌘R**.

To test sync, the watch simulator must be **paired** with the iPhone simulator you run on (Xcode → Window → Devices and Simulators, or `xcrun simctl pair <watch-udid> <phone-udid>`). Run the iPhone app first, then the watch app.

On first launch, allow **Calendar access** on the iPhone.

---

## Testing the reminders quickly

- **iPhone (Debug)**: *Settings → Testing → Add test events* adds 5 events to today's Calendar, starting 12 minutes from now (Soccer game, Math class, Dentist, Homework, and "Mr. Ali", which has no icon on purpose). They show up on Today and are sent to the watch.
- **Watch (Debug)**: the watch starts with a **mock day built around launch time** (`WatchReminder.mock`), so the watch face, a reminder and every state can be tried without the iPhone. Real events from the iPhone replace it when they arrive.
- **Watch long-press**: shows the next reminder right away (or the last one of the day).

---

## Known limitations / next steps

- **Rules and settings aren't saved yet.** Icon rules, per-event icon overrides, and voice/vibration/lead-time settings live in memory and reset when the app relaunches. Only onboarding completion is saved.
- **Voice settings don't reach the watch yet.** Only the events and `leadTimeMinutes` are synced. The watch always uses the system voice for its language at "Moderate" speed, speaks only on tap, and always vibrates. The *Off / Automatic* modes, the speed, the chosen voice and the vibration toggle only affect the iPhone preview for now.
- **Photos aren't sent to the watch.** Only the file name is synced, so a photo icon shows as a person glyph inside the colored ring on the watch.
- The watch only checks for due reminders while the app is on screen (once a minute through `TimelineView`). There are no local notifications or complications yet.
- The test targets still contain the Xcode template tests.
