# Open source GitHub survey: Wispr Flow style voice dictation

Surveyed 1 January 2027. Repositories were cloned and read only; nothing was built, installed or run. Code behaviour below is what the source says, not what was observed at runtime. This is for architectural insight only, not a code base to derive from.

## Which repositories matter, and under what licence?

### Takeaway
Seven desktop projects are worth learning from: Handy, OpenWhispr, FluidVoice, Hex, VoiceInk, FreeFlow and Amical, with VoiceTypr useful for latency and VocaPhone for mobile. Handy, OpenWhispr, Hex, FreeFlow and Amical are MIT; VoiceInk and FluidVoice are GPL-3.0; Whispering, VoiceTypr, Tambourine and VocaPhone are AGPL-3.0.

### Cited Findings
Stars and issue counts are from the GitHub pages on 1 January 2027. Release dates are the commit dates of the latest git tags. Licences are from each LICENSE file.

| Project | Stars | Latest tag | Licence | Stack and platforms | Status | Source |
|---|---|---|---|---|---|---|
| Handy | 44.5k | v0.10.3, 7 Dec 2026 | MIT | Tauri 2, Rust, React; Mac, Windows, Linux | Active, 80 open issues | [Handy](https://github.com/cjpais/Handy) |
| OpenWhispr | 14.5k | v1.12.8, 24 Dec 2026 | MIT | Electron, React, native C and Swift helpers; Mac, Windows, Linux, plus mobile folder | Active, commercial cloud attached, 200 open issues | [OpenWhispr](https://github.com/OpenWhispr/openwhispr) |
| FluidVoice | 13.9k | v1.6.16, 25 Dec 2026 | GPL-3.0 | Swift; macOS 15+; iPhone TestFlight, other platforms in beta or waitlist | Active, 134 open issues | [FluidVoice](https://github.com/altic-dev/FluidVoice) |
| Hex (current) | 12.8k | v3.9.1, 19 Dec 2026 | MIT | Rust core with Swift and Kotlin; Mac, Windows, Linux; iOS and Android betas | Very active, 824 open issues, 4.0 beta under way | [Hex](https://github.com/anomalyco/hex) |
| Hex (original) | 2.9k | v0.8.5, 26 Aug 2026 | MIT | Swift, Apple silicon only | Archived 14 Oct 2026, moved to the repo above | [Hex original](https://github.com/kitlangton/Hex) |
| VoiceInk | 7.5k | v2.31, 24 Dec 2026 | GPL-3.0 | Swift, macOS 15+ | Active, does not accept pull requests | [VoiceInk](https://github.com/Beingpax/VoiceInk) |
| Whispering (Epicenter) | 4.9k | v7.11.0, 27 Dec 2025 | AGPL-3.0 | Tauri, Svelte; Mac, Windows, Linux | Commits to 31 Dec 2026, no newer v-tag | [Epicenter](https://github.com/EpicenterHQ/epicenter) |
| FreeFlow | 3.3k | v1.4.0, 17 Dec 2026 | MIT | Swift, macOS, cloud by default (Groq) | Active | [FreeFlow](https://github.com/zachlatta/freeflow) |
| nerd-dictation | 2.0k | no tags, last commit 10 Oct 2025 | GPL-3.0 | Python, Linux | Small and stable | [nerd-dictation](https://github.com/ideasman42/nerd-dictation) |
| Amical | 1.8k | v1.15.0, 26 Dec 2026 | MIT | Electron, TypeScript, Swift and C# helpers; Mac, Windows | Active, v2 beta | [Amical](https://github.com/amicalhq/amical) |
| whisper-writer | 1.1k | v1.0.1, 28 Jan 2024 | GPL-3.0 | Python | Dormant since Aug 2024 | [whisper-writer](https://github.com/savbell/whisper-writer) |
| VoiceTypr | 746 | v2.1.0, 15 Dec 2026 | AGPL-3.0 | Tauri 2, Rust, React, Swift sidecar; Mac, Windows | Active, paid app | [VoiceTypr](https://github.com/moinulmoin/voicetypr) |
| Tambourine | 399 | v0.1.0-alpha, 25 Jan 2026 | AGPL-3.0 | Tauri client, Python Pipecat server | Self-described as in progress | [Tambourine](https://github.com/kstonekuan/tambourine-voice) |
| VocaPhone | 66 | iOS 1.0.48, 29 Dec 2026 | AGPL-3.0 | Swift, Kotlin, optional self-hosted gateway | Small, but best documented mobile design | [VocaPhone](https://github.com/VocaHQ/vocaphone) |

- FluidVoice was Apache 2.0 until 23 February 2026, then became GPL-3.0. Its Fluid Speech Pro weights are separately CC BY 4.0. [FluidVoice: README.md](https://github.com/altic-dev/FluidVoice/blob/main/README.md)
- Smaller mobile projects: [openWispr](https://github.com/RohitAg13/openWispr) (MIT, Android and Mac), [aidictation](https://github.com/writingmate/aidictation) (MIT, Mac, iOS, Windows, Android), [phone-whisper](https://github.com/kafkasl/phone-whisper) (Apache-2.0, Android), and [Diction](https://github.com/DictionLabs/Diction) (MIT gateway; the iOS keyboard app itself is closed).
- **Conflict:** listicles give different star counts (for example Handy 34,882 on 27 October 2026) and one calls Handy GPL. The repository LICENSE says MIT. Repository values are used here. [stackpicks](https://stackpicks.dev/blog/open-source-wispr-flow-alternative-2026) [Search summary, page not read]

### Inferences
- Read the MIT projects first. They give almost every lesson here with the least licence exposure.
- Swift (VoiceInk, FluidVoice, FreeFlow) and Rust or Electron with native helpers all work. In every cross-platform project the hard parts (hotkey, paste, focus) still ended up in native code, so a cross-platform shell does not avoid that work.

### Gaps
- Stars for the four smaller mobile projects were not checked.
- nerd-dictation and whisper-writer were checked for metadata only.

## How do the strongest projects work?

### Takeaway
They have converged on one shape: native key listener on its own thread, capture that starts before the interface, local or cloud recognition, guarded cleanup that falls back to raw text, clipboard paste confirmed by a read receipt, and history kept locally. They differ most on context capture and on what to do when a paste cannot be confirmed.

### Cited Findings

**Hotkeys and the Fn key**
- Handy uses one coordinator for all triggers, with a 30 ms debounce, 50 ms release grace and a 300 ms threshold separating hold from toggle. [Handy: transcription_coordinator.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/transcription_coordinator.rs)
- When a password field turns on Secure Input, Handy's tap stops receiving ordinary keys but still gets modifier changes. It detects this and re-registers keyed shortcuts through Carbon. [Handy: secure_input.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/secure_input.rs)
- VoiceInk runs its event tap on a dedicated thread, recovers when macOS disables it, drops to listen-only if slow, and repairs missed key releases. [VoiceInk: ShortcutEventTap.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Features/Shortcuts/Coordination/ShortcutEventTap.swift) [VoiceInk: ShortcutMonitor.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Features/Shortcuts/Coordination/ShortcutMonitor.swift)
- FluidVoice also uses a dedicated thread, so its own synthetic paste is not held up, and keeps its mouse tap listen-only unless a mouse button is a shortcut. [FluidVoice: GlobalHotkeyManager.swift](https://github.com/altic-dev/FluidVoice/blob/main/Sources/Fluid/Services/GlobalHotkeyManager.swift)
- OpenWhispr's source says the system Globe action runs ahead of event taps and cannot be swallowed. It temporarily sets the macOS Fn preference to "Do Nothing", with a crash marker so the user's setting is restored. Fn plus another key cancels. [OpenWhispr: macos-globe-listener.swift](https://github.com/OpenWhispr/openwhispr/blob/main/resources/macos-globe-listener.swift)
- Handy's README says Fn works only on Apple keyboards. [Handy: README.md](https://github.com/cjpais/Handy/blob/main/README.md)
- FreeFlow and Hex both use 0.3 s double-tap windows for hands-free lock. [FreeFlow: DictationShortcutSessionController.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/ShortcutCore/DictationShortcutSessionController.swift) [Hex: dictation.rs](https://github.com/anomalyco/hex/blob/dev/src/dictation.rs)

**Audio capture**
- Hex keeps 450 ms of pre-roll, a 200 ms tail after release that can grow to 600 ms, and a 30 minute cap. Pre-roll is zero when it mutes or ducks media, because the buffer would hold playback. [Hex: dictation.rs](https://github.com/anomalyco/hex/blob/dev/src/dictation.rs)
- Handy shows "ready" and plays its chime only after the first real sample, and detects all-zero audio. Always-on microphone is off by default. [Handy: audio.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/managers/audio.rs) [Handy: settings.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/settings.rs)
- VoiceInk records through Core Audio without changing the system default device, uses pre-allocated buffers, and handles a device change mid-recording. [VoiceInk: CoreAudioRecorder.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Infrastructure/Audio/CoreAudioRecorder.swift)
- FluidVoice deliberately skips idle prewarming on its older audio path, because an idle engine can leave Bluetooth headsets in low-quality call mode. [FluidVoice: ASRService.swift](https://github.com/altic-dev/FluidVoice/blob/main/Sources/Fluid/Services/ASRService.swift)
- FreeFlow has a dedicated Bluetooth microphone warm-up. [FreeFlow: BluetoothMicWarmup.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/BluetoothMicWarmup.swift)

**Speech recognition**
- Handy runs all native recognition in a child process with deadlines. A GPU crash or hang kills only the worker, which then retries on CPU. [Handy: mod.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/engine_supervisor/mod.rs)
- Tambourine sends audio from a thin client to a Python server over WebRTC. [Tambourine](https://github.com/kstonekuan/tambourine-voice)
- FreeFlow streams in real time and falls back to file upload if finalising takes over 10 s. [FreeFlow: RealtimeTranscriptionService.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/RealtimeTranscriptionService.swift)

**Cleanup**
- FreeFlow's prompt defines a literal cleanup layer that must not answer or act on the dictation. Code then rejects prompt echoes and suspected instruction-following, and falls back to raw text. [FreeFlow: PostProcessingService.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/PostProcessingService.swift)
- VoiceInk runs transcribe, filter, vocabulary, format, replace, AI enhance, deliver, save. It skips AI for very short text (three words by default) and uses the pre-AI text if AI fails. [VoiceInk: TranscriptionPipeline.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Features/Recording/Workflows/TranscriptionPipeline.swift)
- VoiceTypr 2.1.0 checks cleaned output for changed numbers, flipped negation and language switches, and keeps the original if it finds one. [VoiceTypr: CHANGELOG.md](https://github.com/moinulmoin/voicetypr/blob/main/CHANGELOG.md)
- Hex uses a small tagging model that marks edits rather than generating prose, and keeps the whole raw transcript if any line fails. [Hex: cleanup-v3-runtime.md](https://github.com/anomalyco/hex/blob/dev/docs/cleanup-v3-runtime.md)
- OpenWhispr sets tone by app or site. [OpenWhispr: prompts.ts](https://github.com/OpenWhispr/openwhispr/blob/main/src/config/prompts.ts)

**Context**
- VoiceInk snapshots context at recording start: selected text, clipboard, and text read from a window screenshot if screen permission exists. [VoiceInk: RecordingContextSnapshot.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Features/Recording/Context/RecordingContextSnapshot.swift)
- FreeFlow sends app metadata and, optionally, a screenshot to a vision model for a short activity summary. [FreeFlow: AppContextService.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/AppContextService.swift)
- Chromium and Electron apps need an accessibility opt-in before text can be read. FreeFlow does this lazily, because one of the flags disturbs window managers. [FreeFlow: LazyAccessibilityActivation.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/LazyAccessibilityActivation.swift)

**Insertion and clipboard**
- Five projects publish the transcript as a lazy clipboard promise and wait until something reads it before restoring: [Handy: mod.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/paste_tx/mod.rs), [VoiceInk: PasteReadWatcher.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Infrastructure/SystemIntegration/Paste/PasteReadWatcher.swift), [FluidVoice: PasteDeliveryCoordinator.swift](https://github.com/altic-dev/FluidVoice/blob/main/Sources/Fluid/Services/PasteDeliveryCoordinator.swift), [OpenWhispr: macos-fast-paste.swift](https://github.com/OpenWhispr/openwhispr/blob/main/resources/macos-fast-paste.swift), [Amical: AccessibilityService.swift](https://github.com/amicalhq/amical/blob/main/packages/native-helpers/swift-helper/Sources/SwiftHelper/AccessibilityService.swift). Hex now does the same on macOS. [Hex: clipboard_restore.rs](https://github.com/anomalyco/hex/blob/dev/src/paste/clipboard_restore.rs)
- In Handy this "reliable paste" is still off by default. [Handy: settings.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/settings.rs)
- A receipt is weak evidence. FluidVoice's source warns it means somebody asked for the data, not that the editor inserted it, and must never trigger a retry. [FluidVoice: PasteDeliveryCoordinator.swift](https://github.com/altic-dev/FluidVoice/blob/main/Sources/Fluid/Services/PasteDeliveryCoordinator.swift)
- Restore only happens if the app still owns the clipboard. Hex's guard also handles rapid back-to-back pastes, so the user's original clipboard survives both. [Hex: clipboard_restore.rs](https://github.com/anomalyco/hex/blob/dev/src/paste/clipboard_restore.rs)
- If nothing reads the text, VoiceInk leaves it on the clipboard and says so. [VoiceInk: CursorPaster.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Infrastructure/SystemIntegration/Paste/CursorPaster.swift)
- OpenWhispr types short single lines directly into Chromium browsers instead of pasting, because synthetic paste was dropped at random. [OpenWhispr: macos-fast-paste.swift](https://github.com/OpenWhispr/openwhispr/blob/main/resources/macos-fast-paste.swift)
- Whispering takes the opposite view: it always writes the clipboard and never restores it, so a failed paste costs the user one manual paste. [Epicenter: paste.rs](https://github.com/EpicenterHQ/epicenter/blob/main/apps/whispering/src-tauri/src/paste.rs)

**Overlay**
- Handy, VoiceInk, FluidVoice and FreeFlow all use a borderless or non-activating panel on Mac. [Handy: overlay.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/overlay.rs) [VoiceInk: MiniRecorderPanel.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Features/Recording/Presentation/MiniRecorderPanel.swift) [FluidVoice: BottomOverlayView.swift](https://github.com/altic-dev/FluidVoice/blob/main/Sources/Fluid/Views/BottomOverlayView.swift) [FreeFlow: RecordingOverlay.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/RecordingOverlay.swift)
- OpenWhispr uses a non-focusable, fixed-size window so recording never triggers a resize. [OpenWhispr: windowConfig.js](https://github.com/OpenWhispr/openwhispr/blob/main/src/helpers/windowConfig.js)
- Handy turns the overlay off by default on Linux. [Handy: settings.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/settings.rs)

**History and failure handling**
- Handy uses SQLite with migrations and stores raw text, processed text and the prompt. [Handy: history.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/managers/history.rs)
- FreeFlow's Run Log stores raw and processed text, prompts, context, screenshot and status. [FreeFlow: PipelineHistoryItem.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/PipelineHistoryItem.swift)
- VoiceTypr keeps audio of failed dictations for 7 days and can queue up to five dictations. [VoiceTypr: CHANGELOG.md](https://github.com/moinulmoin/voicetypr/blob/main/CHANGELOG.md)
- VocaPhone deletes audio on success and keeps failures for 24 hours. [VocaPhone: architecture.md](https://github.com/VocaHQ/vocaphone/blob/main/docs/architecture.md)

**Mobile**
- An iOS keyboard extension cannot open the microphone natively. VocaPhone hands off to its main app, and the user returns manually; a "Quick Dictation" window keeps the app's microphone ready (10 minutes by default). [VocaPhone: architecture.md](https://github.com/VocaHQ/vocaphone/blob/main/docs/architecture.md)
- Its second route captures through a web view inside the keyboard and falls back to the app after 4 s of silence. [VocaPhone: architecture.md](https://github.com/VocaHQ/vocaphone/blob/main/docs/architecture.md)

### Inferences
- Treat the clipboard as a borrowed resource with four outcomes: read, not read, blocked, unknown. Only "read" justifies restoring.
- A tagging model that can only delete, punctuate or re-case cannot answer the user's question or invent text. It is the strongest structural answer to cleanup overreach, but needs training data; a guarded LLM is the practical first version.
- FreeFlow's Run Log is the best debugging idea in the set, but storing screenshots by default would be a privacy liability.

### Gaps
- No runtime checks were made. The web view microphone route on iOS may carry App Review risk; no evidence was found either way.

## What do the issue trackers complain about?

### Takeaway
Paste and insertion failures are among the biggest groups, alongside hotkeys. Bluetooth and lost first words come next, and macOS 27.3 permissions are a new and live problem.

### Cited Findings
Counts are GitHub search totals, open and closed. They are keyword matches, overlap, and include feature requests, so treat them as rough weight only.

| Theme | Handy | OpenWhispr | FluidVoice | VoiceInk | Hex |
|---|---|---|---|---|---|
| "paste" in title | [50](https://github.com/cjpais/Handy/issues?q=is%3Aissue%20paste%20in%3Atitle) | [72](https://github.com/OpenWhispr/openwhispr/issues?q=is%3Aissue%20paste%20in%3Atitle) | [23](https://github.com/altic-dev/FluidVoice/issues?q=is%3Aissue%20paste%20in%3Atitle) | [32](https://github.com/Beingpax/VoiceInk/issues?q=is%3Aissue%20paste%20in%3Atitle) | [86](https://github.com/anomalyco/hex/issues?q=is%3Aissue%20paste%20in%3Atitle) |
| "hotkey" or "shortcut" in title | [56 (shortcut)](https://github.com/cjpais/Handy/issues?q=is%3Aissue%20shortcut%20in%3Atitle) | [77 (hotkey)](https://github.com/OpenWhispr/openwhispr/issues?q=is%3Aissue%20hotkey%20in%3Atitle) | [27 (hotkey)](https://github.com/altic-dev/FluidVoice/issues?q=is%3Aissue%20hotkey%20in%3Atitle) | [25 (shortcut)](https://github.com/Beingpax/VoiceInk/issues?q=is%3Aissue%20shortcut%20in%3Atitle) | not counted |
| "bluetooth" anywhere | [31](https://github.com/cjpais/Handy/issues?q=is%3Aissue%20bluetooth) | [23](https://github.com/OpenWhispr/openwhispr/issues?q=is%3Aissue%20bluetooth) | [47](https://github.com/altic-dev/FluidVoice/issues?q=is%3Aissue%20bluetooth) | [12](https://github.com/Beingpax/VoiceInk/issues?q=is%3Aissue%20bluetooth) | not counted |
| "accessibility permission" anywhere | [18](https://github.com/cjpais/Handy/issues?q=is%3Aissue%20accessibility%20permission) | not counted | [21](https://github.com/altic-dev/FluidVoice/issues?q=is%3Aissue%20accessibility%20permission) | not counted | not counted |
| "hallucination" anywhere | [9](https://github.com/cjpais/Handy/issues?q=is%3Aissue%20hallucination) | [13](https://github.com/OpenWhispr/openwhispr/issues?q=is%3Aissue%20hallucination) | [3](https://github.com/altic-dev/FluidVoice/issues?q=is%3Aissue%20hallucination) | [7](https://github.com/Beingpax/VoiceInk/issues?q=is%3Aissue%20hallucination) | not counted |

**Paste**
- Old clipboard pasted instead of the transcript: in one Handy trace a clipboard tool read the text at 116 ms, the app restored at 322 ms, and the terminal then pasted the old value. Still open. [Handy #502](https://github.com/cjpais/Handy/issues/502)
- Chromium paste fails intermittently. One commenter reports from Wispr Flow's own local records that 64 of 503 dictations were missed on Chrome 155, against 1 of 239 on Chrome 154. They attribute it to a new Chrome check that cancels a paste if the clipboard seems to change mid-paste, with a fix due in Chrome 157. [VoiceInk #1000](https://github.com/Beingpax/VoiceInk/issues/1000)
- Held modifier keys corrupt the paste chord. [FluidVoice #1212](https://github.com/altic-dev/FluidVoice/issues/1212) [OpenWhispr #2113](https://github.com/OpenWhispr/openwhispr/issues/2113)
- Users disagree on whether text should go to the window where dictation started or the current one. [VoiceInk #803](https://github.com/Beingpax/VoiceInk/issues/803) [VoiceInk #785](https://github.com/Beingpax/VoiceInk/issues/785)

**Hotkeys**
- Revoking Accessibility while Handy runs can freeze system input. The suspected cause is an event tap never torn down; unconfirmed and open. [Handy #1281](https://github.com/cjpais/Handy/issues/1281)
- A filtering mouse tap in FluidVoice blocked clicks system-wide; the reporter later found another contributing cause. [FluidVoice #921](https://github.com/altic-dev/FluidVoice/issues/921)
- Hotkeys die after sleep, or Fn sticks after a missed release. [OpenWhispr #4041](https://github.com/OpenWhispr/openwhispr/issues/4041) [VoiceInk #1016](https://github.com/Beingpax/VoiceInk/issues/1016)

**Audio**
- Handy lost the first 0.5 to 3 s on Windows 11; logs show first audio arriving 0.6 s and 1.46 s after start. The fix was to grey out the overlay until audio arrives. A later report says it still happens. [Handy #1879](https://github.com/cjpais/Handy/issues/1879)
- AirPods restarted 2.3 to 4.1 s after a stop stalled for 1,058 to 1,796 ms, against 2 to 6 ms otherwise. [FluidVoice #1718](https://github.com/altic-dev/FluidVoice/issues/1718)
- VoiceInk shows about 0.5 to 1 s capture delay after seconds of idle on a Bluetooth headset. [VoiceInk #996](https://github.com/Beingpax/VoiceInk/issues/996)

**Recognition and cleanup**
- Silence produces invented text, including echoed custom words. [Handy #2498](https://github.com/cjpais/Handy/issues/2498) [Handy #11](https://github.com/cjpais/Handy/issues/11)
- The cleanup model answers the dictation instead of cleaning it. [OpenWhispr #833](https://github.com/OpenWhispr/openwhispr/issues/833)
- Prompt or context text is pasted into the document. [FreeFlow #343](https://github.com/zachlatta/freeflow/issues/343) [FluidVoice #910](https://github.com/altic-dev/FluidVoice/issues/910)
- Cleanup can hold up a paste for up to 30 s on a slow network. [Hex #3795](https://github.com/anomalyco/hex/issues/3795)

**Permissions**
- macOS 27.3 adds a "Choose Apps" limited grant. FreeFlow's user reports the warning clears and paste works, but the global shortcut never fires. [FreeFlow #380](https://github.com/zachlatta/freeflow/issues/380)
- VoiceInk's source says this limited grant still passes the normal trust check while the tap receives nothing. [VoiceInk: ControlPermission.swift](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Infrastructure/SystemIntegration/Accessibility/ControlPermission.swift) See also [Handy #2803](https://github.com/cjpais/Handy/issues/2803).
- Stale Accessibility entries after upgrades also break things. [Handy #1618](https://github.com/cjpais/Handy/issues/1618)

### Inferences
- The Chrome finding matters directly: the clipboard-restore trick that makes dictation polite is what a browser can now read as tampering. Per-app insertion rules are needed from the start.
- macOS 27.3 breaks the common onboarding test. The app must prove that a key event arrives, not just ask whether permission is granted.

### Gaps
- Only the first page of each search was read, so themes are sampled, not fully classified.
- The Chrome cause was not independently confirmed; both Chromium review pages were blocked.

## What latency do they report?

### Takeaway
With fast local models, app plumbing matters as much as recognition. No project publishes a comparable end-to-end benchmark.

### Cited Findings
- VoiceTypr's internal audit put its fixed tail at about 950 ms, then cut it to an estimated 120 to 170 ms, mostly by making the clipboard restore non-blocking and shortening sleeps. It estimates 150 to 220 ms from stop to text with Parakeet; several components are marked as needing measurement. [VoiceTypr: 01-hotpath-latency.md](https://github.com/moinulmoin/voicetypr/blob/main/docs/voicetypr-perf/01-hotpath-latency.md)
- Its synthetic Parakeet test shows median 67 ms recognition for 2 s clips and 87 ms for 15 s clips once loaded. The sample is small (17 runs each, debug build), and first loads ran to tens of seconds or more. [VoiceTypr: 2026-07-02-parakeet-v3.md](https://github.com/moinulmoin/voicetypr/blob/main/docs/perf-reports/2026-07-02-parakeet-v3.md)
- Polling a cloud speech service once a second adds about 500 ms on average; connection warm-up saves roughly 100 to 300 ms. [VoiceTypr: 05-cloud-and-shell.md](https://github.com/moinulmoin/voicetypr/blob/main/docs/voicetypr-perf/05-cloud-and-shell.md)
- One OpenWhispr user measured about 345 ms from key press to recording, of which about 250 ms was microphone start. Prepared capture and pre-roll shipped in v1.8.2. [OpenWhispr #742](https://github.com/OpenWhispr/openwhispr/issues/742)
- OpenWhispr later saved up to 0.5 s at each end by not waiting for the pill to draw. [OpenWhispr: CHANGELOG.md](https://github.com/OpenWhispr/openwhispr/blob/main/CHANGELOG.md)
- Hex 3.6.0 claims about 136 ms faster paste. [Hex releases](https://github.com/anomalyco/hex/releases)
- FluidVoice's first dictation stalled for about 8.5 s in one report. [FluidVoice #705](https://github.com/altic-dev/FluidVoice/issues/705)
- VoiceTypr's competitor notes list Wispr Flow at under 700 ms p99 (claimed) and 1 to 2 s in user reports. This is second-hand. [VoiceTypr: 07-competitive-sota.md](https://github.com/moinulmoin/voicetypr/blob/main/docs/voicetypr-perf/07-competitive-sota.md)

### Inferences
- Suggested budget for our build, to be tested: capture live within 50 ms on the built-in microphone, app overhead under 150 ms after release, and a hard cleanup deadline of about 1.5 s before raw text is used.
- Report Bluetooth and first-run figures separately, because averages hide them.

### Gaps
- No like-for-like comparison exists, and nothing was measured here.

## What recurs, what was reversed, and what should we do from day one?

### Takeaway
The convergence is strong enough to adopt as defaults. The reversals are more valuable: nearly all came from trusting a timer, a permission flag or a window paint instead of checking the real event.

### Cited Findings

| First approach | Changed to | Source |
|---|---|---|
| Restore clipboard after a fixed delay | Wait for a read receipt, with ownership check | [OpenWhispr: CHANGELOG.md](https://github.com/OpenWhispr/openwhispr/blob/main/CHANGELOG.md), [Handy #502](https://github.com/cjpais/Handy/issues/502) |
| Paste into every app the same way | Type directly into Chromium | [OpenWhispr: macos-fast-paste.swift](https://github.com/OpenWhispr/openwhispr/blob/main/resources/macos-fast-paste.swift) |
| Draw the pill, then open the microphone | Open the microphone first | [OpenWhispr: CHANGELOG.md](https://github.com/OpenWhispr/openwhispr/blob/main/CHANGELOG.md) |
| Show "listening" at once | Show it when audio actually arrives | [Handy #1879](https://github.com/cjpais/Handy/issues/1879) |
| Recognition inside the app process | Isolated worker with deadlines | [Handy: mod.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/engine_supervisor/mod.rs) |
| Prewarm the microphone while idle | Skip it where it degrades Bluetooth playback | [FluidVoice: ASRService.swift](https://github.com/altic-dev/FluidVoice/blob/main/Sources/Fluid/Services/ASRService.swift) |
| Screenshot context always on | Optional | [FreeFlow: CHANGELOG.md](https://github.com/zachlatta/freeflow/blob/main/CHANGELOG.md) |
| Swift, Mac only | Rust core, several platforms | [Hex original](https://github.com/kitlangton/Hex), [Hex](https://github.com/anomalyco/hex) |
| No analytics at all | Opt-in, self-hosted counters | [VocaPhone: decisions.md](https://github.com/VocaHQ/vocaphone/blob/main/docs/decisions.md) |

- Large single files are common: FluidVoice's ASRService is 8,590 lines and OpenWhispr's audioManager.js is 9,013. [FluidVoice: ASRService.swift](https://github.com/altic-dev/FluidVoice/blob/main/Sources/Fluid/Services/ASRService.swift) [OpenWhispr: audioManager.js](https://github.com/OpenWhispr/openwhispr/blob/main/src/helpers/audioManager.js)
- Hex's move to a new Mac app identity meant users had to grant permissions again. [Hex](https://github.com/anomalyco/hex)

### Inferences
Recommended from day one, in priority order:
1. **Never lose words.** Save the raw transcript to history before any paste. Keep audio only when a dictation fails, for a short period.
2. **Make paste a transaction.** Use a promise, a read receipt and an ownership check. Never retry automatically. If unconfirmed, leave the text on the clipboard and say so.
3. **Keep a per-app insertion table**, with direct typing for Chromium, and wait for held modifiers to be released.
4. **Capture first, interface second.** Use about 450 ms of pre-roll and a 200 ms tail. Show "listening" only on real audio.
5. **Prefer the built-in microphone** when the default input is a Bluetooth headset, and explain why.
6. **Make hotkeys self-healing.** Use a dedicated thread, listen-only where possible, rebuild after sleep, and tear down cleanly if permission goes.
7. **Prove permissions work** with a live key test in onboarding, including the macOS 27.3 "Choose Apps" case.
8. **Offer Fn plus a fallback key.** Fn is unreliable on non-Apple keyboards. If the system Fn setting is changed, ask first and restore it.
9. **Guard cleanup.** Check for answering, echoes, and changed numbers or negation. Use a short deadline and fall back to raw text.
10. **Instrument each stage** from the first build, without logging transcript content.
11. **Fix the bundle ID and signing identity early**, so updates do not reset permissions.
12. **Start Mac only.** Leave Linux out, and treat iOS as a separate product design.

### Gaps
- The exact pre-roll, tail and deadline values are starting points taken from other projects or judgement, not tested on our build.

## How do we keep our implementation clean?

### Takeaway
Ideas and observed behaviour are generally usable; copied code, prompts, word lists and assets are the risk. The sensible rule is that whoever, or whichever AI session, writes our code should not have GPL or AGPL source in front of them. This is practical guidance, not legal advice.

### Cited Findings
- GPL-3.0: [VoiceInk: LICENSE](https://github.com/Beingpax/VoiceInk/blob/main/LICENSE), [FluidVoice: LICENSE](https://github.com/altic-dev/FluidVoice/blob/main/LICENSE), [nerd-dictation: LICENSE](https://github.com/ideasman42/nerd-dictation/blob/main/LICENSE), [whisper-writer: LICENSE](https://github.com/savbell/whisper-writer/blob/main/LICENSE). AGPL-3.0: [Epicenter: LICENSE](https://github.com/EpicenterHQ/epicenter/blob/main/LICENSE), [VoiceTypr: LICENSE](https://github.com/moinulmoin/voicetypr/blob/main/LICENSE), [Tambourine: LICENSE](https://github.com/kstonekuan/tambourine-voice/blob/main/LICENSE), [VocaPhone: LICENSE](https://github.com/VocaHQ/vocaphone/blob/main/LICENSE).
- MIT: [Handy: LICENSE](https://github.com/cjpais/Handy/blob/main/LICENSE), [OpenWhispr: LICENSE](https://github.com/OpenWhispr/openwhispr/blob/main/LICENSE), [Hex: LICENSE](https://github.com/anomalyco/hex/blob/dev/LICENSE), [FreeFlow: LICENSE](https://github.com/zachlatta/freeflow/blob/main/LICENSE), [Amical: LICENSE](https://github.com/amicalhq/amical/blob/main/LICENSE). MIT still requires the copyright and licence notice to travel with copied portions.
- A 2025 LWN commentary describes clean-room work as a process courts recognise rather than a codified rule; without it, each similar piece may need defending as unprotected. [LWN](https://lwn.net/Articles/1040673) [Search summary, page not read]

### Inferences
- Write our specification as behaviours and constraints in our own words. These notes are intended to serve that purpose.
- Do not open the GPL or AGPL clones, or paste from them, in any implementation session. Delete the scratch clones before coding starts.
- Write our own prompts, filler lists and hallucination lists from our own test recordings.
- Choose our own constants by testing, even where projects agree on similar values.
- Keep a short provenance log, and scan dependencies and model-weight licences separately from app code.
- Avoid deriving any server from the AGPL projects, since that licence extends source obligations to network use.
- Get a solicitor's view before commercial launch. This research session did read GPL and AGPL source, so record that and keep implementation separate.

### Gaps
- The GNU licence FAQ could not be read, and the network-use point is general knowledge not checked against the licence text.

## Blocked pages worth reading

Could not read (host not allowed from this session):
1. https://chromium-review.googlesource.com/c/chromium/src/+/8217390 (the Chrome 155 change said to cancel pastes)
2. https://chromium-review.googlesource.com/c/chromium/src/+/8503629 (the fix said to ship in Chrome 157)
3. https://www.gnu.org/licenses/gpl-faq.html
4. https://stackpicks.dev/blog/open-source-wispr-flow-alternative-2026
5. https://www.getvoibe.com/resources/best-open-source-wispr-flow-alternatives/
