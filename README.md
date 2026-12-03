# Timely

Timely is an iPhone + Apple Watch app that shows a child their day as **big icons, two words, and a voice**.

Parents keep using the regular iOS **Calendar**. Timely reads those events, gives each one an icon automatically (a colored symbol or a photo), and sends the upcoming events (and the parents' photos) to the watch. Five minutes before each event the watch vibrates and shows the icon and the event's name. Tapping the watch reads the event out loud, a second tap reads a sentence the parents wrote for it (e.g. *"Everybody's wearing pink."*), and tap and hold repeats it.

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
│                  │      │   • reads the next 7 days │  WC  │  ReminderFlow        │
│  title, place,   │◀─────│   • picks each icon       │      │   • reminder timing  │
│  notes           │ save │   • saves icon choices    │      │   • vibration        │
└──────────────────┘ notes│  WatchSync                │      │   • text-to-speech   │
                          └───────────────────────────┘      │ ReminderNotifications│
                                                             └──────────────────────┘
```

1. **Parents add events in Calendar** as usual (any calendar synced to the phone works: iCloud, Google, Exchange…).
2. **The iPhone app reads the selected day** with EventKit and turns each `EKEvent` into a `TimelyEvent`. It reloads automatically whenever the Calendar changes.
3. **Each event gets an icon automatically**, picked in this order:
   1. the icon the parents chose for that specific event,
   2. otherwise the icon they last chose for an event **with the same title** (case and accents ignored), so one choice covers every "Piano" event, including future occurrences of repeating events,
   3. otherwise the first **icon rule** whose keyword appears in the event's title, location or notes,
   4. otherwise the closest **automatic icon** (`AutoIcons`): a built-in list of about 90 SF Symbols, each with the common English (and some French) words that pick it. A specific word beats a general one, so "Soccer practice" gets the soccer ball and "Dentist appointment" the tooth,
   5. otherwise no icon. The Today screen shows a yellow banner asking the parents to choose one.

   Rules and automatic icons match **whole words, with plurals**, ignoring case and accents: `ecole` matches `École`, `game` matches `Games`, but `art` doesn't match `party`.
4. **Today's events are sent to the watch** over WatchConnectivity whenever something changes (events, icons, rules, reminder lead time).
5. **The watch reminds the child** `leadTimeMinutes` before each event (5 / 10 / 15 / 30 min, **5 by default**), as a watch notification even when the app is closed.

### The two-tap reminder flow (watch)

| Step | What happens |
|---|---|
| 1 · Reminder arrives | **One big vibration** (the watch's strongest built-in haptic, the one it uses for notifications), then **icon + 2 words**, silent. Stays on screen until tapped. When the app is closed, it arrives as a watch **notification** with the same big icon; tapping it opens the app on the reminder. |
| 2 · Tap | Reads what, when and where: *"Soccer game at 5:00 PM, Gatineau park."* In a friendly tone: the best voice installed (Premium first), a slightly warmer pitch, and a short pause between sentences. |
| 3 · Tap | Reads the parents' sentence (the event's **Notes** in Calendar). |
| Tap | Stops talking and goes **back to stage 1** (silent icon + words, no new vibration). With no Notes there's no stage 3: the tap after the title goes back to stage 1. |
| Tap and hold | **Only on stage 3** (anywhere else it counts as a tap). Depends on the parents' choice in *Settings → Reminders*: **While holding** repeats the sentence as long as her finger stays down and stops when she lets go; **Read to the end** reads the sentence once, to the end, even after she lets go. Both only read the sentence (the event's Notes), never the title. |

A new reminder never interrupts her: it waits while the watch is talking, while her finger is down, and for 30 seconds after her last tap or the last reminder. Each stage stays on screen after its reading ends, until her next fast tap. A small icon in the corner shows the stage, a speaker for the event (stage 2) and a speech bubble for the details (stage 3), and pulses while the watch is talking.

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
- **List | Day** switch (remembered): **Day** shows the day like a calendar, with an hour scale (only from 1 hour before the first event to 1 hour after the last one, within the day) and one block per event, as tall as the event is long, with its icon, name and times. Events at the same time sit side by side, a red line shows the current time, and it opens around now (or at the first event on other days). Tapping a block opens the event.
- **Drawing a new event on the day**: in **Day** view, press, hold and drag on a free spot to draw it (the form then opens with those times). In the form, the times are picked on a graph of the day showing the other events: press-and-drag to draw, tap a free spot to move it, or drag its handles. Times go by **5 minutes**, and since nothing should overlap, a new event stays in the free time between the existing ones (dragging stops at the next event; **Add** is disabled if exact times overlap).
- **+** adds an event (title, day and times, place, details). It's saved in the iPhone's Calendar, so it shows in the Calendar app too, and events added or changed in the Calendar app show up here: a **two-way sync**. New events get their icon automatically and go to the watch.
- **Date bar**: previous / next day, or pick any date. A **Today** button jumps back.
- **Yellow banner** when events have no icon yet, with a **Choose** button that opens the first one.
- Separate screens for when Calendar access is denied (link to Settings) or not asked yet.
- Tapping an event opens the **event detail screen**:
  - a preview of how it will look on the watch,
  - **Details**: the sentence read on the 2nd tap. It's saved straight into the event's Notes in Calendar (read-only calendars show an error), so it can also be written in the Calendar app,
  - **Icon | Photo** editor to choose the icon. The choice also applies to every event with the same title. **Your photos** lists the photos already used, to reuse one in a tap.
  - Replacing one of the app's icons with a photo (e.g. the soccer ball with a photo of a real one) **saves it for that icon**: every event that would get the soccer ball (automatic icons, rules, same title) shows the photo instead, from now on. Picking the icon again for an event gives it back.
- **Colors**: the 7 palette colors, plus a last **rainbow circle** that opens the **color wheel** full screen, with only a very big preview of the icon and the wheel to pick any exact color (brightness stays at full so the black symbol stays readable). The preview changes live under the finger; the color is saved once, with the big **Save** button at the bottom (**Cancel** keeps the old color).

### Icons tab
- The list of **icon rules** ("if one of these words is in the event, show this icon"). Default rules:

  | Rule | Keywords | Icon |
  |---|---|---|
  | Sport | match, game, soccer, practice | ⚽ green |
  | School | school, class, cours, école | 🎓 blue |
  | Doctor | doctor, dentist, orthodontist | ⚕️ pink |
  | Homework | homework, devoir, study | 📖 purple |

- Add, edit or delete rules. Each rule has a name, keywords, and an icon: an approved SF Symbol with a color from the palette, or a photo with a colored ring.
- **Your own icons** lists the app's icons replaced by the parents' version (a photo, or another icon or color), each with a **Use icon** button to get the icon back.
- **Automatic icons** shows the built-in list and the words that pick each icon. **Tapping an icon customizes it**: her own photo (e.g. a real soccer ball for the soccer icon) or another icon or color, with **Save**. The words stay the same, so every event they pick gets her version, on the iPhone and the watch. Customized icons are marked **Yours**, and **Use the app's icon again** resets one.
- **Save** syncs the watch. Rules and icon choices are saved on the iPhone and survive relaunches.

### Settings tab
- **Voice**: when the watch speaks (*Off*, *On tap* (recommended), *Automatic*), voice speed (Slow / Medium / Normal), which voice to use, **Personal Voice** support (the parents' own recorded voice), a **Play an example** button, and a **Vibration** toggle. The **speed and voice are saved and sent to the watch**: it uses the chosen voice when the watch has it, otherwise its most natural one (Premium, then Enhanced, then the basic voice).
- **Reminders**: how many minutes before an event the watch reminds her (5 by default), and what **tap and hold** does on the watch (*While holding* or *Read to the end*). Both are saved on the iPhone.
- **Watch**: **Sync watch now** and the time of the last sync.
- **For teachers**: **Send an event to parents** opens a form (name, title, day and times on the same time graph, place, details) and shares the event as a **link** with the share sheet (Messages, Mail, AirDrop…). Nothing is added to the teacher's own Calendar.
- **Testing** (Debug builds only): adds 5 test events to today's Calendar, see [below](#testing-the-reminders-quickly).

### Teacher invites (parents' side)
- Tapping a teacher's link opens Timely on a **New event** screen: who sent it, the title, day, times, place and details, plus a note if it's at the same time as one of their events or was already accepted.
- **Add to my Calendar** saves it like an event added with **+** (asking for Calendar access first if needed), so it gets its icon and goes to the watch. **Decline** just closes it.

### Design and accessibility
- A limited, team-approved set of **vivid colors** (`Palette`) with black glyphs for strong contrast. Secondary text and blue colors are tuned to keep at least **4.5:1 contrast** in light and dark mode.
- Dynamic Type: event rows switch to a vertical layout at accessibility text sizes.
- VoiceOver labels and hints on every row, card and button.

---

## What you see: Apple Watch app

The watch app is for the **child**. It has four states (`ReminderFlow.Step`):

| State | Screen |
|---|---|
| `idle` | **Watch face**: the current/next event's icon, 2 words and time. Just a big clock once the day is over. |
| `alert` | **Reminder**: the same screen. Comes with the vibration. |
| `speakingTitle` | Same screen, plus a flashing speaker in the top-left corner. |
| `speakingDetails` | Same, reading the parents' sentence. |

Every screen uses one layout: the **icon on top** (58% of the screen height), then the **2 words, one per line**. There's no time on screen: the voice says it on the first tap. All sizes are shares of the screen height, so nothing is cut from the smallest to the largest Apple Watch; a very long word shrinks to fit.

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
- Timely **writes** to Calendar in four cases only: new events added with **+** (to the default calendar for new events), teacher invites the parents accept (same way), the event's **Notes** (the details sentence, from the event detail screen), and the Debug-only test events.

### Teacher invites: links, no server
- A teacher's event travels **inside the link itself** (`TeacherInvite`): `timely://invite?title=…&start=…&end=…&place=…&details=…&from=…`, with times in seconds since 1970 so they're right in any time zone. The `timely` URL scheme is declared in `timely-Info.plist` (next to the `.xcodeproj`, merged with the generated Info.plist).
- `ContentView` receives it with `onOpenURL` and shows `InviteRequestView`. The links already accepted are saved in `UserDefaults` (`acceptedInviteIDs`).
- Each occurrence of a repeating event gets its own id (`calendarItemIdentifier@occurrenceTimestamp`) so each one can have its own icon.

### State: `TimelyStore` (iPhone)
An `@Observable` class injected into the SwiftUI environment. Views only read its state and call its methods; they never touch EventKit or WatchConnectivity directly. It holds:
- `events` for the selected day, with icons already resolved,
- `rules` (keyword → icon), the icons picked per event and per title, and `symbolPhotos` (the parents' photos replacing one of the app's icons),
- voice, vibration and lead-time settings,
- sync status (`lastSync`, `isSyncing`).

Everything the parents set **survives a relaunch**: the rules and icon choices are saved as JSON in `Application Support/IconChoices.json` (previews never save), and every setting (when the watch speaks, voice, speed, vibration, reminder time, tap and hold, List/Day view) is saved in `UserDefaults`. Onboarding completion is saved too.

Photos picked for icons are cropped to a **300×300 JPEG** (`ImageProcessing`) and saved in `Application Support/Photos/`.

`TimelyStore.mock()` gives fixed sample data for SwiftUI previews. `TimelyStore.live()` uses the real Calendar.

### Sync: WatchConnectivity
- **iPhone → watch** (`WatchSync`): sends `updateApplicationContext` with
  - `events`: the next **7 days** of `[TimelyEvent]` (with their icons) encoded as JSON, whatever day the parents are looking at,
  - `leadTimeMinutes`, `holdMode`, `voiceSpeed` and `voiceIdentifier` (empty for "most natural"),
  - `sentAt`: a timestamp so every sync counts as a change.

  Application context keeps **only the latest copy** and is delivered even if the watch app was asleep. If the session isn't active yet, the context waits and is sent once activation completes. Sending a week ahead means the reminders keep coming even if the parents don't open the app every day.
- **Photos** (`WatchSync.sendPhotos`): each photo used by an upcoming event is sent once with `transferFile`, and sent again if the transfer fails. Whenever events arrive, the watch also asks for the photos it's missing (`transferUserInfo` with `missingPhotos`), so a lost transfer or a reinstalled watch app still gets them, and **Sync watch now** sends every photo again. File transfers only work between real devices, not in the Simulator.
- **Watch, in the background**: `PhoneSync` is created by the app at launch and the app handles `.backgroundTask(.watchConnectivity)`, so watchOS can wake it to receive new events and schedule the notifications even if she never opens it.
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
| **EventKit** | Reading Calendar events (and adding test events in Debug) |
| **UserNotifications** | Reminder notifications on the watch when the app is closed |
| **WatchConnectivity** | Sending events and settings from iPhone to watch |
| **AVFoundation** (`AVSpeechSynthesizer`) | Text-to-speech on the watch, and the voice preview on iPhone (Premium/Enhanced voices, **Personal Voice**) |
| **WatchKit** (`WKInterfaceDevice`) | The reminder's vibration |
| **PhotosUI** (`PhotosPicker`) | Picking a photo for an icon |
| **UIKit** (`UIGraphicsImageRenderer`) | Cropping and downsizing photos to JPEG thumbnails |
| **SF Symbols** | Event icons |
| **@AppStorage** | Remembering that onboarding is finished |
| **Swift Testing** / **XCUIAutomation** | Unit and UI test targets |

**Targets / requirements**

| | |
|---|---|
| iOS deployment target | 27.0 |
| watchOS deployment target | 26.0 (runs on Apple Watch Series 8 for testing, and on Series 10 with watchOS 27) |
| iPhone bundle ID | `les-5-fantastiques.timely.najib` |
| Watch bundle ID | `les-5-fantastiques.timely.najib.watchkitapp` |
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
│   │   ├── IconRule.swift          # Keywords → icon
│   │   └── AutoIcons.swift         # Built-in keywords → closest SF Symbol
│   ├── Store/
│   │   ├── TimelyStore.swift       # EventKit, rules, settings, mock data
│   │   └── WatchSync.swift         # WatchConnectivity sender
│   └── Views/
│       ├── Onboarding/             # First launch
│       ├── Today/                  # Day list, Day view, add event, event detail
│       ├── Icons/                  # Rules list, rule editor, automatic icons
│       ├── Settings/               # Voice, reminders, watch sync
│       └── Components/             # Cards, icon view, icon/photo editor,
│                                   # image processing, speech preview
├── timely Watch App/               # Watch app (child)
│   ├── timelyApp.swift             # Entry (mock day in Debug)
│   ├── ContentView.swift           # Watch face, alert, speaking screens
│   ├── ReminderFlow.swift          # State machine, timing, haptics, speech
│   ├── WatchReminder.swift         # Watch-side event model + mock day
│   ├── ReminderNotifications.swift # Schedules reminders as notifications
│   ├── ReminderNotificationController.swift # Notification's big-icon screen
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

- **iPhone (Debug)**: *Settings → Testing → Add test events* adds 5 events to the Calendar, **one hour apart**, starting 12 minutes from now (Soccer game, Math class, Dentist, Homework, and "Mr. Ali", which has no icon on purpose). They show up on Today and are sent to the watch.
- **Watch (Debug, Simulator only)**: the watch starts with a **mock day built around launch time** (`WatchReminder.mock`), so the watch face, a reminder and every state can be tried without the iPhone. Real events from the iPhone replace it when they arrive.


---

## Known limitations / next steps

- **Some voice settings don't reach the watch yet.** The speed and the voice do; the *Off / Automatic* modes and the vibration toggle only affect the iPhone preview for now (the watch speaks only on tap or hold, and always vibrates).
- **Voices are per device.** A Premium voice must also be downloaded on the watch (its Settings → Accessibility → Spoken Content), otherwise the watch uses its best installed voice. A **Personal Voice** recorded on the iPhone may not be available on the watch.
- Until a photo has arrived on the watch, its icon shows as a person glyph inside the colored ring.
- watchOS can't open the app by itself when a reminder comes: she has to tap the notification. There are no complications yet.
- **Teacher links use the custom `timely://` scheme.** Some apps (WhatsApp, some mail apps) don't make custom-scheme links tappable, and a parent without Timely can't open one. A Universal Link (`https://<your domain>/invite?…`, with an `apple-app-site-association` file and the Associated Domains capability) would fix both. The link format stays the same.
- The watch test targets still contain the Xcode template tests. `timelyTests` covers automatic icons, icon choices and rules.
