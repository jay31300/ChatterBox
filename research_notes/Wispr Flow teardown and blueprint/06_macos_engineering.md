# macOS engineering for a system-wide push-to-talk dictation app

Research date: 1 January 2027. Targets macOS 15 (Sequoia), 26 (Tahoe), 27 (Golden Gate, release 27.3.1, beta 27.4).

**How to read the evidence tags.** Untagged Apple documentation and open source citations were read directly. `[Issue/forum page summary]` means the page was fetched but returned as a model-written summary. `[read 1 Jan 2027]` means the full page text was read directly in the second pass. `[Search summary, page not read]` means the fact came only from a search result summary. Forum behaviour reports are developer observations, not Apple guarantees. No code was run and nothing was tested on a Mac.

**Licences of code consulted (insight only).** VoiceInk GPLv3, FluidVoice GPLv3, Handy MIT, Hex MIT, FluidAudio Apache 2.0, Maccy MIT. Do not copy from the two GPL projects unless our app is also GPL. Read at the 14 October to 31 December 2026 default-branch commits linked below.

## Corrections after direct reading

Second pass, 1 January 2027. Pages marked `[read 1 Jan 2027]` were fetched and read as full text.

**Confirmed**
- The 27.3 split is real and documented by Apple. A dictation app using event taps and synthetic paste needs the full override. Wispr Flow says plainly that "only Override System Protections works" for it. Source: [Wispr Flow help, macOS 27.3](https://docs.wisprflow.ai/articles/5675575363-set-up-wispr-flow-on-macos-27-3), [Apple support 149699](https://support.apple.com/en-us/149699) [read 1 Jan 2027]
- Existing grants survive the update, so the problem falls on new installs and re-grants. Source: [macOS 27.3 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes) [read 1 Jan 2027]

**Corrected**
1. **Entitlement: unlikely for us.** The first draft called a dictation app a "credible case". Apple limits the route to apps that "provide assistive technologies" and has published no entitlement name or form, and Wispr Flow itself has to use the override. Plan as if we will not get it.
2. **Wispr Flow uses the permission to suppress its shortcut key as well as detect it.** Its tap was an active filter in version 1.4.752. Our listen-only design asks for less, so Wispr's statement does not prove that ours would fail.
3. **"Quit and reopen" in Wispr's 27.3 setup article refers to System Settings**, when the app is missing from "Recently Requested". Restarting Flow is a separate step in its paste troubleshooting article. The reported paste "time limit" is not in either article.
4. **Choose Apps starts as a 24-hour grant** in Recall.ai's testing, and each app must then be changed to "At Any Time". Helper apps nested inside an app can need their own grant.
5. **The override button has two names in print.** Apple's support page and Recall.ai say "Bypass System Protections"; Wispr Flow and TidBITS say "Override System Protections". Check the live label before writing onboarding copy.
6. **Vocabulary biasing on SpeechAnalyzer is capped.** Apple advises no more than 100 phrases in total, one or two words each, and documents it for `DictationTranscriber` only.

**Still unknown**
- Whether Input Monitoring plus Choose Apps works for a listen-only hotkey. Apple's documents point to yes; no published test was found.
- Apple's forum pages returned a browser security check to curl, so forum evidence stays at summary level.

**The short version: recommended stack**

| Layer | Recommendation |
|---|---|
| App | Native Swift 6, AppKit shell with SwiftUI views, menu bar agent, minimum macOS 15 |
| Distribution | Non-sandboxed, Hardened Runtime, Developer ID, notarised, Sparkle 2. Not the Mac App Store |
| Hotkey | Listen-only session `CGEventTap` on its own thread for Fn and modifiers; short-lived active tap only when a key must be swallowed (Esc while recording, non-modifier hotkeys); Carbon hotkey as Secure Input and limited-permission fallback |
| Pill | One reusable borderless non-activating `NSPanel`; Core Animation bars driven by `CADisplayLink` |
| Audio | Prepared but stopped Core Audio input (AUHAL or IOProc), default to built-in mic when output is Bluetooth; warm pre-roll as opt-in |
| Insertion | Lazy pasteboard promise plus synthetic Cmd+V, restore only after a read receipt; typed Unicode as per-app override |
| Permission (27.3+) | Design onboarding around "System & App Protection Override" with "Override System Protections" |
| Speech | Parakeet via FluidAudio behind a protocol, Apple SpeechAnalyzer as zero-download fallback |
| Cleanup | Foundation Models on-device as the free local option, prewarmed at key-down, with a faster cloud model selectable |

## 0. The macOS 27.3 permission change (read this first)

### Takeaway
macOS 27.3 is the largest platform risk to this product. Dictation apps now need a permission with an alarming name, no prompt appears, and the limited "Choose Apps" option breaks the modifier hotkey and Cmd+V while `AXIsProcessTrusted()` still returns true. Wispr Flow has the same problem, so this is a shared industry constraint, not a flaw in our design.

### Cited Findings
- Apple announced on 16 November 2026 that "Device Control and Data Access" is split into (1) System & App Protection Override and (2) Accessibility, with app-by-app grants, an "ask every time" option and a transparency indicator when one app controls another. Existing grants remain in effect. Source: [Apple Developer News](https://developer.apple.com/news/?id=oqng0zjk), [macOS 27.3 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes) [read 1 Jan 2027]
- **What each route grants**

| Route | What it grants | Effect on a dictation app |
|---|---|---|
| Accessibility (entitled apps only) | The simple allow or not allow prompt, for screen readers, voice control and similar. Apps cannot be added by hand | Ideal, but not open to us today |
| Override, full ("Bypass" or "Override System Protections") | Control of the Mac and all apps, and the ability to "capture every keystroke". The user acknowledges five categories, then enters a password | Everything works |
| Override, Choose Apps, At Any Time | Accessibility API access to the chosen apps only, no repeated prompt | AX reading and insertion in those apps; no active hotkey tap, no synthetic Cmd+V |
| Override, Choose Apps, Ask First | As above, with a prompt before control | Too disruptive for dictation |
| Input Monitoring (separate pane, still present) | Listening to key events, never posting | Hotkey detection only |

  Source: [Apple support 149699](https://support.apple.com/en-us/149699), [Wispr Flow help, macOS 27.3](https://docs.wisprflow.ai/articles/5675575363-set-up-wispr-flow-on-macos-27-3), [TidBITS](https://tidbits.com/2026/12/08/macos-27-3-makes-powerful-app-permissions-scarier-and-more-confusing/), [Recall.ai](https://www.recall.ai/blog/ax-app-access) [read 1 Jan 2027]; the synthetic event and tap failures are from the developer reports below.
- **Entitlement route.** Apps using the new Accessibility settings "to provide assistive technologies" can "request entitlements". "Currently, known apps aren't affected"; "additional entitlement details will be available soon". Source: [macOS 27.3 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes) [read 1 Jan 2027]. Apple's enterprise notes confirm that the entitlement decides which pane an app appears in: access is renamed Override "for apps that do not have an entitlement to provide assistive technologies". Source: [Apple enterprise notes](https://support.apple.com/en-us/148830) [read 1 Jan 2027]. Apple's public [entitlements index](https://developer.apple.com/documentation/bundleresources/entitlements) lists no such entitlement [read 1 Jan 2027]. Recall.ai reports that Apple support discouraged a developer whose app was not assistive technology from filing for the known-apps list. Source: [Recall.ai](https://www.recall.ai/blog/ax-app-access) [read 1 Jan 2027]
- There is no read-only Accessibility option, and access is per app, not per window or field. Granting Microsoft Teams did not cover its nested WebView helper, which had to be added by path. Source: [Recall.ai](https://www.recall.ai/blog/ax-app-access) [read 1 Jan 2027]
- A persistent menu bar indicator shows apps actively using the override, including centrally managed ones. Source: [Apple enterprise notes](https://support.apple.com/en-us/148830) [read 1 Jan 2027]. TidBITS found it visible most of the time. Source: [TidBITS](https://tidbits.com/2026/12/08/macos-27-3-makes-powerful-app-permissions-scarier-and-more-confusing/) [read 1 Jan 2027]
- **Managed Macs.** An administrator can still grant the control permission by profile, and from 27.3 the setting is locked in System Settings, with a one-time notice. The key is deprecated in favour of declarative app settings. A profile can only deny input listening, never grant it. Source: [Apple enterprise notes](https://support.apple.com/en-us/148830), [Apple PPPC services](https://developer.apple.com/documentation/devicemanagement/privacypreferencespolicycontrol/services-data.dictionary) [read 1 Jan 2027]
- Names by version: "Accessibility" up to macOS 26, "Device Control and Data Access" on 27.0 to 27.2, "System & App Protection Override" on 27.3+. Source: [VoiceInk ControlPermission.swift](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Accessibility/ControlPermission.swift)
- Under "Choose Apps", `AXIsProcessTrusted()` is true but posted keyboard events are dropped and the shortcut tap receives nothing. VoiceInk therefore treats only full override as granted. Source: [VoiceInk ControlPermission.swift](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Accessibility/ControlPermission.swift); independently reported in [Apple forum 860768](https://developer.apple.com/forums/thread/860768) and [VoiceInk #1089](https://github.com/Beingpax/VoiceInk/issues/1089) [Issue/forum page summary]
- A controlled probe on 27.3 build 26C5047e: with Choose Apps, a bare modifier key was dead but **Carbon key-combination hotkeys still fired**; with full override everything worked. Switching between the two requires removing and re-adding the app. Source: [EnviousWispr #4923](https://github.com/saurabhav88/EnviousWispr/issues/4923) [Issue/forum page summary; one run per grant]
- **Detecting state.** `AXIsProcessTrustedWithOptions` with `kAXTrustedCheckOptionTargetBundleIdentifier` set to `kAXTrustedCheckTargetAllApplications` is false under Choose Apps, true under full override, and updates live. Source: [Apple forum 860768](https://developer.apple.com/forums/thread/860768) [Issue/forum page summary]. Passing one app's bundle identifier checks that app alone. Source: [Recall.ai](https://www.recall.ai/blog/ax-app-access) [read 1 Jan 2027]. Apple's [reference page](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions) still documents only the prompt option [read 1 Jan 2027], so treat the new keys as thinly documented. VoiceInk uses the literal strings `"AXTrustedCheckOptionTargetBundleIdentifier"` and `"*"` for older SDKs, and avoids `CGPreflightPostEventAccess()` because it caches its first answer. Source: [VoiceInk source](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Accessibility/ControlPermission.swift). Check Input Monitoring separately with [`CGPreflightListenEventAccess()`](https://developer.apple.com/documentation/coregraphics/cgpreflightlisteneventaccess()).
- No prompt is shown by `AXIsProcessTrustedWithOptions`, `CGRequestPostEventAccess` or a tap attempt. `CGRequestPostEventAccess` (or a tap attempt) does add the app to "Recently Requested" in the + menu from beta 3 onwards. The user must then accept every listed data category before Allow is enabled. Source: [Apple forum 860768](https://developer.apple.com/forums/thread/860768) [Issue/forum page summary]
- Workaround for limited grants: press the target app's own Paste menu item through the Accessibility API (found by its Cmd+V shortcut, so locale independent). Confirmed for one app only (Claude) on 27.3.1. Setting each app to "At Any Time" avoids a daily re-prompt. Source: [fnspeak PR #6](https://github.com/nuno-gouveia/fnspeak/pull/6) [Issue/forum page summary]
- Wispr Flow's own help page says Choose Apps and Ask First give "per-app access only, which does not pass your key presses to Flow". It uses the permission to detect and **suppress** the shortcut, paste, read context near the cursor and recognise meeting windows. Switching from a limited grant means removing the entry with minus, then adding it again from "Recently Requested". Source: [Wispr Flow help, macOS 27.3](https://docs.wisprflow.ai/articles/5675575363-set-up-wispr-flow-on-macos-27-3) [read 1 Jan 2027]
- A sandboxed app with a Choose Apps grant was still denied `com.apple.axserver`, and AX reads failed with `kAXErrorCannotComplete`. No Apple answer. Source: [Apple forum 866283](https://developer.apple.com/forums/thread/866283) [Issue/forum page summary]
- Apple DTS (Quinn) declined to say whether a narrower grant for input-only apps is planned. Source: [Apple forum 860768](https://developer.apple.com/forums/thread/860768)
- The 27.4 beta release notes list no change in this area. Source: [macOS 27.4 beta release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_4-release-notes)

```swift
// Illustrative. 27.3+: distinguish full override from "Choose Apps".
func hasFullControl() -> Bool {
    guard AXIsProcessTrusted() else { return false }
    guard #available(macOS 27.3, *) else { return true }
    let opts = ["AXTrustedCheckOptionTargetBundleIdentifier": "*"] as CFDictionary
    return AXIsProcessTrustedWithOptions(opts)
}
```

### Inferences
- Build three explicit permission states: none, chosen apps only, full. Offer a degraded mode for the middle state: a Carbon combination hotkey, AX insertion or Paste-menu press, and "text copied, press Cmd+V" as the final fallback.
- Do not plan around the assistive technology entitlement. General dictation is not clearly assistive technology in Apple's terms, and the market leader has not obtained the exemption for new installs. Apply if Apple opens a form and our accessibility use is genuine, but treat approval as a bonus.
- **Input Monitoring plus Choose Apps: plausible, unproven.** Apple lists Accessibility, listening to events and posting events as three separate services ([Apple PPPC services](https://developer.apple.com/documentation/devicemanagement/privacypreferencespolicycontrol/services-data.dictionary) [read 1 Jan 2027]), Apple DTS ties Input Monitoring to listen-only taps (forum 857997), and the Input Monitoring pane still exists on 27.3 ([TidBITS](https://tidbits.com/2026/12/08/macos-27-3-makes-powerful-app-permissions-scarier-and-more-confusing/) [read 1 Jan 2027]). So a listen-only tap should see Fn in every app. The published Choose Apps failures involved active taps, or did not show a separate Input Monitoring grant. Insertion would then need AX calls or the Paste menu item in each chosen app, not Cmd+V.
- Even if it works, it is a privacy-minded second option, not the default: two permissions, one grant per app, a 24-hour first grant and no cover for new apps. Lead onboarding with the full override, and say in our own screen exactly what we read and when.

### Gaps
- Entitlement name, criteria and request form are unpublished as of 1 January 2027.
- Whether Choose Apps plus Input Monitoring lets a listen-only tap see events globally. Only a test on a fresh 27.3 user account, with no earlier grant, will settle it.

## 1. Global hotkeys

### Takeaway
Use a listen-only session-level `CGEventTap` on a dedicated high-priority thread, tracking `flagsChanged`. Taps are the only mainstream route that handles Fn/Globe, modifier-only push to talk and side-specific modifiers. Listen-only is enough because a tap cannot stop the Globe action anyway, and it cannot freeze the keyboard. Use an active tap only while something must be swallowed. Have the user set "Press Globe key to" to "Do Nothing".

### Cited Findings

| API | Fn / modifier-only | Can swallow | Permission | Use here |
|---|---|---|---|---|
| `CGEventTap`, `.defaultTap` | Yes | Yes | PostEvent, shown as Accessibility / Override | Only when swallowing a key |
| `CGEventTap`, `.listenOnly` | Yes | No | Input Monitoring (Accessibility trust also works in practice) | Primary |
| `NSEvent` global monitor | Fn reported missing on Apple Silicon | No | Accessibility for key events | Avoid |
| Carbon `RegisterEventHotKey` | No, needs a non-modifier key | Yes | None | Fallback combination |
| IOHID | Raw device events | No (without seizing) | Input Monitoring | Avoid |

- Quinn (Apple DTS): Input Monitoring "lets you see events but not post them. This corresponds to CG's `.listenOnly` option." Active taps use a separate TCC service, `PostEvent`, historically shown under Accessibility. Source: [Apple forum 857997](https://developer.apple.com/forums/thread/857997)
- `RegisterEventHotKey` requires a non-modifier key. NSEvent global monitors did not see Fn on Apple Silicon. `.function` is also set by arrow and F-keys, so testing that flag alone misfires. Tap callbacks must be processed in order, not as one `Task` each. Source: [Speak README](https://github.com/mugoosse/speak#the-shortcut)
- Fn is keycode 63 (`kVK_Function`) with `maskSecondaryFn`. Globe keyboards also send keyDown/keyUp with code **179** right after a short Fn tap; ignore it or it reads as a chord and cancels the press. Source: [VoiceInk Shortcut.swift](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Shortcuts/Models/Shortcut.swift), [ShortcutMonitor.swift](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Shortcuts/Coordination/ShortcutMonitor.swift)
- Fn works only on Apple keyboards. Third-party keyboards handle Fn in firmware and send nothing. Source: [Handy README](https://github.com/cjpais/Handy/blob/cbde284ecdd9c157a9fea81ee7459b4967f9d840/README.md)
- System Globe action: set System Settings > Keyboard > "Press Globe key to" > Do Nothing, or `defaults write com.apple.HIToolbox AppleFnUsageType -int 0`, which needs log out and in. Source: [Speak README](https://github.com/mugoosse/speak#the-fn-key-does-nothing-or-opens-the-emoji-picker). Several projects independently report that the Globe action fires below the event tap, so returning NULL does not stop it. Source: [Blurt ARCHITECTURE.md](https://github.com/AssemblyAI/blurt/blob/main/ARCHITECTURE.md) [Issue/forum page summary]. Swallowing Fn would also break Fn+arrow and Fn+F-key combinations [Search summary, page not read].
- Apps can write that preference while Fn is bound and restore it later. One project says it takes effect only at next log-in ([Blurt ARCHITECTURE.md](https://github.com/AssemblyAI/blurt/blob/main/ARCHITECTURE.md)); another says calling the private `TISUpdateFnUsageType` applies it live and stores a crash-safe backup of the original value ([inputalk PR #10](https://github.com/sebi75/inputalk/pull/10)) [Issue/forum page summary]. The private call is unsuitable for the App Store and may break.
- Blurt, a shipping dictation app, uses a **listen-only** tap and rejected an active one because it would sit in the path of every system keystroke. A hold of 1 s or more is push to talk; a shorter tap latches. Source: [Blurt ARCHITECTURE.md](https://github.com/AssemblyAI/blurt/blob/main/ARCHITECTURE.md) [Issue/forum page summary]
- Apple's reference defines a passive listener as one that "receives events but cannot modify or divert them"; an active filter may pass, modify or discard. A tap asking for event types it may not monitor has those bits cleared, and creation returns `NULL` only if none remain. So a non-null tap does not prove that it sees keys. Source: [CGEventTapOptions](https://developer.apple.com/documentation/coregraphics/cgeventtapoptions), [tapCreate](https://developer.apple.com/documentation/coregraphics/cgevent/tapcreate(tap:place:options:eventsofinterest:callback:userinfo:)) [read 1 Jan 2027]
- **A real Wispr Flow failure to avoid.** In version 1.4.752 its active tap lost a Right Option key-up, so the app treated every spacebar press as its shortcut and swallowed 145 presses in under 10 minutes. Stale-key recovery never cleared the stuck key. The author blames a race between tap, queue and the pipe to Electron; that cause is his inference from logs. Source: [Wensen Wu's investigation](https://www.wensenwu.com/thoughts/wispr-flow-investigation) [read 1 Jan 2027], unofficial
- Wispr Flow sets the Globe key action to "Do Nothing" itself when one of its shortcuts uses Fn, and respects the user's choice if they change it back. Source: [Wispr Flow help, macOS 27.3](https://docs.wisprflow.ai/articles/5675575363-set-up-wispr-flow-on-macos-27-3) [read 1 Jan 2027]
- **Timeouts.** macOS disables slow taps and sends `tapDisabledByTimeout` or `tapDisabledByUserInput`. Source: [Apple docs](https://developer.apple.com/documentation/coregraphics/cgeventtype/tapdisabledbytimeout). Re-enable at once in the callback, and recreate if that fails. Source: [FluidVoice GlobalHotkeyManager](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/GlobalHotkeyManager.swift)
- Taps can also be disabled silently, seen after sleep, so a watchdog must call `CGEvent.tapIsEnabled`. Source: [Hex KeyEventMonitorClient](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/Hex/Clients/KeyEventMonitorClient.swift)
- Run the tap on its own `.userInteractive` thread with its own run loop. FluidVoice does this so main-thread work never holds keystrokes. Source: [VoiceInk ShortcutEventTapThread](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Shortcuts/Coordination/ShortcutEventTapThread.swift), [FluidVoice](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/GlobalHotkeyManager.swift)
- VoiceInk drops to listen-only for 30 s (doubling to 300 s) after 3 timeouts in 120 s, so a stalled app never freezes the keyboard. Source: [ShortcutTapHealth](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Shortcuts/Coordination/ShortcutTapHealth.swift)
- Revoking Accessibility while an active tap is running can hang system-wide input; reproduced on Sequoia, Tahoe and Golden Gate. Source: [Apple forum 844416](https://developer.apple.com/forums/thread/844416) [Search summary, page not read]
- **Missed key-up.** After any tap gap, compare against physical state with `CGEventSource.keyState(.hidSystemState, key:)`. A fresh key-down proves the previous release was missed. Clear uncertain presses without firing release actions. Source: [VoiceInk ShortcutMonitor](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Shortcuts/Coordination/ShortcutMonitor.swift), [FluidVoice](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/GlobalHotkeyManager.swift)
- **Gesture timings in Hex:** double-tap window 0.3 s (release to next press), modifier-only minimum hold 0.3 s, and other-key cancel window 1.0 s for key combinations. After a cancel, ignore input until every key is released. Esc cancels. Source: [Hex Constants](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/HexCore/Sources/HexCore/Constants.swift), [HotKeyProcessor](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/HexCore/Sources/HexCore/Logic/HotKeyProcessor.swift)
- **Secure Input** (password fields, Terminal's Secure Keyboard Entry, stuck `loginwindow`): taps lose keyDown/keyUp but `flagsChanged` still flows, so modifier-only push to talk survives. Carbon hotkeys are unaffected. There is no notification, so poll `IsSecureEventInputEnabled()`. Finding the culprit process is best effort. Source: [Handy secure_input.rs](https://github.com/cjpais/Handy/blob/cbde284ecdd9c157a9fea81ee7459b4967f9d840/src-tauri/src/secure_input.rs), [FluidVoice SecureInputMonitor](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/SecureInputMonitor.swift)
- Ask only for the event types you need: a Handy user reported mouse buttons 4 and 5 being swallowed system-wide. Source: [Handy #1758](https://github.com/cjpais/Handy/issues/1758) [title only]

```swift
// Illustrative callback. Must return in well under a millisecond.
if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
    CGEvent.tapEnable(tap: port, enable: true)
    reconcileWithPhysicalKeys()          // never assume key-up arrived
    return Unmanaged.passUnretained(event)
}
if type == .flagsChanged,
   event.getIntegerValueField(.keyboardEventKeycode) == 63 {     // Fn/Globe
    machine.fn(isDown: event.flags.contains(.maskSecondaryFn), at: event.timestamp)
}
```

### Inferences
- Start the microphone and show the pill on key-down, then silently discard if released before about 0.3 s or if another key joins the chord. This gives instant feel without false triggers.
- Keep the active-tap option narrow: install it at record start to swallow Esc, and remove it at stop.
- Default to Fn when an Apple keyboard is present, and offer Right Option or Right Command for other keyboards. Detect the Globe setting during onboarding and deep-link the user to Keyboard settings. Wispr Flow changes it automatically; we can match that, but tell the user and restore the old value when Fn is unbound.
- Add a hard recording limit and a visible stop button as protection against a stuck key.
- Before quitting or when trust is lost, remove the tap first.

### Gaps
- No Apple documentation of the tap timeout value or of `AppleFnUsageType`. Sources disagree on its unset default.

## 2. Floating pill overlay

### Takeaway
Use one borderless, non-activating `NSPanel` kept alive between sessions, at status-bar level, joining all Spaces and full screen. Drive the waveform with Core Animation and a display link that stops when idle. Window server round trips cost more than drawing.

### Cited Findings
- Common configuration across three projects: `.nonactivatingPanel` and borderless; `isOpaque = false`; clear background; `hasShadow = false`; `hidesOnDeactivate = false`; `canHide = false`; behaviour `.canJoinAllSpaces, .fullScreenAuxiliary`, plus `.stationary, .ignoresCycle` for fixed overlays. Show with `orderFrontRegardless()`. Source: [VoiceInk MiniRecorderPanel](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Recording/Presentation/MiniRecorderPanel.swift), [NotchRecorderPanel](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Recording/Presentation/NotchRecorderPanel.swift), [Hex InvisibleWindow](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/Hex/Views/InvisibleWindow.swift)
- Apple's reference confirms the pieces: `nonactivatingPanel` "does not activate the owning app"; `fullScreenAuxiliary` shows on the same Space as a full-screen window; `canJoinAllSpaces` appears in all Spaces, like the menu bar. A non-activating panel becomes key only if the clicked view asks for it through `needsPanelToBecomeKey` when `becomesKeyOnlyIfNeeded` is set. Source: [nonactivatingPanel](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel), [fullScreenAuxiliary](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/fullscreenauxiliary), [canJoinAllSpaces](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallspaces), [becomesKeyOnlyIfNeeded](https://developer.apple.com/documentation/appkit/nspanel/becomeskeyonlyifneeded) [read 1 Jan 2027]
- Levels in use: `.floating` (VoiceInk mini), `.statusBar` (Hex, Handy), `.statusBar + 3` (VoiceInk notch). - same sources and [Handy overlay.rs](https://github.com/cjpais/Handy/blob/cbde284ecdd9c157a9fea81ee7459b4967f9d840/src-tauri/src/overlay.rs)
- Notch width = `screen.frame.width - auxiliaryTopLeftArea.width - auxiliaryTopRightArea.width`; height = `safeAreaInsets.top`. Source: [NotchRecorderPanel](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Recording/Presentation/NotchRecorderPanel.swift)
- **Show/hide cost.** FluidVoice reports `orderOut`, `setFrameOrigin` and explicit `CATransaction.flush` each block the main thread 70 to 300 ms on a busy machine, and `ignoresMouseEvents` changes 40 to 90 ms. Its solution: keep the panel ordered in, set alpha to 0, and defer the mouse-events change to the next pass. Parked panels must stay at alpha 0, as macOS drags off-screen windows back after display changes. Source: [FluidVoice BottomOverlayView](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Views/BottomOverlayView.swift)
- Do not use the hosting view as the window's own sizing source; it can resize the window during SwiftUI updates even with `sizingOptions` disabled. Isolate audio level state so roughly 94 Hz updates redraw only the waveform. - same source
- Waveform: VoiceInk uses `CALayer` bars updated from a view-bound `CADisplayLink` with actions disabled, invalidated when inactive or detached. Source: [AudioVisualizerView](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Recording/Components/AudioVisualizerView.swift). FluidVoice uses `TimelineView` at 50 fps with `Canvas`. Source: [BottomWaveformView](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Views/BottomWaveformView.swift)
- Real cost of a leaked animation: a user reported about 25 to 30% CPU while idle because a closed window kept animating. Source: [VoiceInk #1138](https://github.com/Beingpax/VoiceInk/issues/1138) [title only]
- Main-thread stalls make the pill lag: one profile found hidden SwiftData queries (55 to 285 ms each) and 134 to 185 Keychain lookups per dictation; fixing them cut start-to-recording from 118 to 216 ms down to 83 to 123 ms. Source: [VoiceInk #1066](https://github.com/Beingpax/VoiceInk/issues/1066) [Issue/forum page summary]
- Liquid Glass: `NSGlassEffectView` is macOS 26+ with `contentView`, `cornerRadius`, `style`, `tintColor`, `effectIsInteractive`. Source: [Apple docs](https://developer.apple.com/documentation/appkit/nsglasseffectview). SwiftUI equivalent `glassEffect(_:in:)` is used for FluidVoice's overlay surface. Source: [BottomOverlaySurface](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Theme/Components/BottomOverlaySurface.swift)

### Inferences
- Use `canBecomeKey = false` for the pill, so focus never leaves the text field. Only make a panel keyable if it contains editable text.
- Pick the screen from the focused element's or frontmost window's frame, falling back to the mouse screen. Listen for `didChangeScreenParametersNotification`.
- Keep the window barely larger than the pill and leave `ignoresMouseEvents` off only for its visible buttons. A full-screen invisible window (Hex's approach) is simpler but costs more compositing surface.
- Cap the waveform at 60 fps. At pill size 120 fps is hard to notice and doubles the work. Use `CADisplayLink` from `NSView.displayLink` (macOS 14+) and compute levels off the main thread.
- Put glass on the static container only and animate plain layers on top. On macOS 15 fall back to `NSVisualEffectView`. Respect Reduce Motion and Reduce Transparency.

### Gaps
- No published measurement of Liquid Glass GPU cost in a small floating panel. Measure with Instruments.

## 3. Audio capture

### Takeaway
Use Core Audio (AUHAL or an IOProc) prepared in advance but stopped while idle. This starts quickly without showing the microphone indicator or dropping Bluetooth headphones to call quality. Prefer the built-in microphone when the user is listening on AirPods. Make always-warm capture with pre-roll an explicit opt-in.

### Cited Findings
- FluidVoice: merely constructing `AVAudioEngine` while idle can instantiate audio units and hold Bluetooth headsets in low-bandwidth HFP. A prepared direct IOProc "does not run hardware, show the mic indicator, or hold Bluetooth in headset mode". Source: [ASRService.swift](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/ASRService.swift)
- VoiceInk uses AUHAL so it can choose a device without changing the system default input, outputs 16 kHz mono Int16, and stores meter values in atomics so the render callback never locks. Source: [CoreAudioRecorder](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/Audio/CoreAudioRecorder.swift)
- Cold start: Hex reported about 500 ms saved by keeping a recorder primed, and 200 to 700 ms saved by playing start sounds immediately and moving media pausing off the main path. Source: [Hex changelog](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/CHANGELOG.md)
- Pre-roll: Hex's "super fast" mode keeps a 1.0 s ring buffer at 16 kHz, prepends 0.45 s, and waits 20 to 80 ms after release to catch the tail. Source: [SuperFastCaptureController](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/Hex/Clients/SuperFastCaptureController.swift). It tears the warm engine down on lock and sleep. Source: [RecordingClient](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/Hex/Clients/RecordingClient.swift)
- AirPods: one detailed report shows a dictation started about 2.3 to 3.5 s after the previous stop stalling 1.1 to 1.8 s, because Core Audio holds locks during the HFP to A2DP teardown and device enumeration blocks. Using the built-in mic cut startup to 2 to 4 ms. Source: [FluidVoice #1718](https://github.com/altic-dev/FluidVoice/issues/1718) [Issue/forum page summary; single reporter]
- Apple acknowledges that playback quality falls while a Bluetooth headset's microphone is in use. Source: [Apple Community / MacRumors threads](https://discussions.apple.com/thread/256182176) [Search summary, page not read]
- Blurt uses `AVCaptureSession` at 16 kHz mono, never keeps the mic warm, and refuses to report "started" until real audio arrives. Its time limits are 2.5 s on Bluetooth, 300 ms on known local devices and 1 s otherwise, with an extra 220 ms of tail capture on Bluetooth. The start chime plays when recording truly begins. Source: [Blurt ARCHITECTURE.md](https://github.com/AssemblyAI/blurt/blob/main/ARCHITECTURE.md) [Issue/forum page summary]
- Device changes: events arrive in bursts over 1 to 2 s on Bluetooth connect, so debounce, and rebuild only if the input device or engine is affected. A stale engine silently records nothing. Source: [Hex RecordingClient](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/Hex/Clients/RecordingClient.swift). FluidVoice runs a watchdog for near-zero samples. Source: [AudioCaptureIdlePolicy](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/AudioCaptureIdlePolicy.swift)
- Voice processing can duck other audio, configurable through `AVAudioVoiceProcessingOtherAudioDuckingConfiguration` (macOS 14+). Source: [Apple docs](https://developer.apple.com/documentation/avfaudio/avaudiovoiceprocessingotheraudioduckingconfiguration)
- On macOS 27, `CaptureInputSequenceProvider` can feed microphone audio straight to SpeechAnalyzer and `AnalyzerInputConverter` handles format conversion. Source: [Speech updates, June 2026](https://developer.apple.com/documentation/updates/speech)

| Option | Verdict |
|---|---|
| `AVAudioEngine` | Fastest to build, fine for a prototype; poor device selection and Bluetooth behaviour |
| `AVCaptureSession` | Simple per-device selection, used by Blurt with a launch warm-up; good middle option |
| AUHAL / `AudioDeviceIOProc` | Best control. Recommended for release |

### Inferences
- Recommended start sequence: key-down, show pill in a "starting" state, start IOProc, switch to "listening" on the first real buffer, then play the cue. Never imply listening before audio is flowing.
- Cache the device list and refresh it on notifications, so key-down never enumerates devices.
- Convert off the real-time thread using `AVAudioConverter`, and retain the original-rate audio until transcription succeeds.
- Leave voice processing off by default: it alters audio, may add start latency and ducks playback. Modern speech models tolerate moderate noise.
- For quietening other audio, prefer lowering or muting output volume with reliable restoration after crashes. Pausing media relies on private MediaRemote or scripting and can resume the wrong app.
- Warm mode means the orange indicator stays lit. Explain this in the setting, and release the mic on lock, sleep and Bluetooth output.

### Gaps
- No controlled published comparison of AVAudioEngine, AVCaptureSession and HAL cold start on macOS 27.
- No evidence that the iOS high-quality Bluetooth recording option is available on macOS.

## 4. Text insertion

### Takeaway
Paste is the reliable default. Put the text on the clipboard as a lazy promise, post Cmd+V, and restore the old clipboard only after something has read the text. Fixed-delay restoration is the source of the well-known "my old clipboard was pasted" bug. Direct typing and AX insertion are per-app alternatives.

### Cited Findings

| Method | Strength | Where it breaks |
|---|---|---|
| Pasteboard + Cmd+V | Widest support, one undo step, keeps newlines | Dropped under Choose Apps on 27.3; clipboard races; unusual layouts; some remote desktops |
| CGEvent Unicode typing | No clipboard use; good in many terminals and Electron apps | Chromium rich editors with newlines; receivers that truncate; remote desktops that ignore Unicode payloads |
| AX `kAXSelectedTextAttribute` | Instant; no synthetic keys | Plain text only; fails in browsers, Electron and web editors |
| Edit > Paste through AX | Works under Choose Apps (one app tested) | Apps without a standard Paste item |
| Physical key codes | Remote desktops | Both layouts must match; limited characters |

- AX limits: a text expander developer found the AX route "handles only plain text and fails in browsers, Electron apps and web editors". Source: [Apple forum 859368](https://developer.apple.com/forums/thread/859368)
- Unicode typing: VoiceInk uses 20 UTF-16 units per event, 10 ms apart, never splits surrogate pairs, and sends newline and tab separately, as a multi-character payload starting with LF or Tab can be dropped. Source: [DirectTextTyper](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Paste/DirectTextTyper.swift)
- Newlines typed into ProseMirror or Tiptap editors in Chromium leave the caret wrong and can scramble text; clipboard paste avoids it. Source: [FluidVoice #1717](https://github.com/altic-dev/FluidVoice/issues/1717) [Issue/forum page summary]
- **Race and receipt.** The paste keystroke is only queued; the app reads the clipboard whenever its event loop gets there, "so any fixed delay can lose the race". Handy publishes a promise, counts only reads after Cmd+V, waits 200 ms after the last read because Chromium probes then reads, and caps at 8 s. It restores only if the change count is unchanged. Source: [Handy paste_tx](https://github.com/cjpais/Handy/blob/cbde284ecdd9c157a9fea81ee7459b4967f9d840/src-tauri/src/paste_tx/mod.rs)
- A read receipt is not proof of insertion. Never use it to retry automatically, or text may be duplicated. Source: [FluidVoice PasteDeliveryCoordinator](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/PasteDeliveryCoordinator.swift)
- Do not read your own promised string back: that counts as a read. VoiceInk decides "not read" only after 1 s and 0.5 s of the app being responsive, or 3 s maximum. Source: [PasteReadWatcher](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Paste/PasteReadWatcher.swift)
- Markers: `org.nspasteboard.TransientType`, `ConcealedType`, `AutoGeneratedType`, `org.nspasteboard.source`, plus `prepareForNewContents(with: .currentHostOnly)` to keep dictated text off Universal Clipboard. Source: [ClipboardManager](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Paste/ClipboardManager.swift)
- Cmd+V details: find the key code for "v" in the current layout; post at session level, since HID level left Command stuck; set the left-Command device bits for Flutter; tag the event so your own tap ignores it. Source: [FluidVoice PasteDeliveryCoordinator](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/PasteDeliveryCoordinator.swift)
- Verification: compare the focused element's value, character count and caret before and after. Report "not landed" only if all are unchanged in the same element; otherwise "unknown". Source: [FluidVoice PasteVerifier](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/PasteVerifier.swift)
- Wispr Flow confirms the same pattern: it uses the clipboard briefly, restores supported contents after a successful insertion and keeps anything copied meanwhile. On Mac it does not preserve files, PDF, RTFD or sound. A failed insertion can leave the dictation on the clipboard. Finder without a focused field inserts nothing. Recovery is Ctrl+Cmd+V to paste the last transcript. Source: [Wispr Flow help, text not pasting](https://docs.wisprflow.ai/articles/7971211038) [read 1 Jan 2027]. In an Electron app with no accessibility tree it left the transcript on the clipboard; forcing accessibility fixed it. Source: [bb PR #10360](https://github.com/get-bb/bb/pull/10360) [Issue/forum page summary; third-party observation]
- **Pasteboard privacy.** `NSPasteboard.accessBehavior` exists from macOS 15.4. The general pasteboard's documented default is to ask upon programmatic access; access that is both user originated and paste related is always allowed. An app reports `.default` until its first alert, then `.ask`, and only then appears in System Settings. So `.default` does not mean safe to read. Source: [default](https://developer.apple.com/documentation/appkit/nspasteboard/accessbehavior-swift.enum/default), [ask](https://developer.apple.com/documentation/appkit/nspasteboard/accessbehavior-swift.enum/ask) [read 1 Jan 2027]. Reports conflict on whether the alert is active by default on macOS 26; it is switched on for testing with `defaults write <bundle id> EnablePasteboardPrivacyDeveloperPreview -bool yes`. Source: [Michael Tsai](https://mjtsai.com/blog/2025/05/12/pasteboard-privacy-preview-in-macos-15-4/), [Quoth #43](https://github.com/ryan-stoffel/quoth/issues/43) [Search summary, page not read]. The macOS 27 and 27.3 release notes do not mention pasteboard enforcement. Source: [27 notes](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes)
- Google Docs: no direct confirmation found. Indirect reports say native text input does not hook into its custom editor. Source: [Keyboard Maestro forum](https://forum.keyboardmaestro.com/t/dictating-in-google-docs-using-macos-dictation/22734) [Search summary, page not read]

**Recommended decision flow**
1. Record the focused app and element at key-down; re-check at delivery. If the target changed, do not paste blindly.
2. Refuse secure fields. Wait for physical modifiers to be released.
3. Full control: promise plus Cmd+V. Choose Apps: AX insertion for native fields, otherwise press the Paste menu item.
4. Await receipt, then verify by AX where readable.
5. If not read, leave the text on the clipboard and show "Press Cmd+V to paste", with the transcript in history.

### Inferences
- The clipboard *snapshot* is the step at risk from pasteboard privacy, because it reads other apps' data. Writing text and pasting into another app should not be. Check `accessBehavior` first, and snapshot without warning only when it is `.alwaysAllow`; otherwise test on the shipping OS, as `.default` may still prompt. Cap snapshot size.
- Keep a small per-bundle override table (terminals, remote desktops, problem editors) and let users change it.

### Gaps
- A tested matrix for Google Docs, Citrix, Microsoft Remote Desktop, Ghostty, iTerm2 and Warp was not found. Create one on a real Mac.

## 5. Context reading

### Takeaway
Read the focused element, selection and a short window before the cursor with tight timeouts and off the main thread. Use `AXManualAccessibility` for Electron. Avoid `AXEnhancedUserInterface`.

### Cited Findings
- FluidVoice sets `AXManualAccessibility` once per Electron process when the app becomes active, detected by the presence of `Electron Framework.framework`, with a 0.15 s messaging timeout, and never during recording. Source: [DictationAccessibilityPreparation](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/DictationAccessibilityPreparation.swift)
- The accessibility tree may still be building on the first dictation in such an app. Source: [DictationContextCapture](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/DictationContextCapture.swift)
- VoiceInk uses a 0.10 s timeout and restores the previous attribute value afterwards. For WebKit and Chromium it uses text marker attributes such as `AXSelectedTextMarkerRange` and `AXStringForTextMarkerRange`. It excludes `kAXSecureTextFieldSubrole` and `AXProtectedContent`. Source: [AccessibilityTextReader](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Accessibility/AccessibilityTextReader.swift)
- `AXEnhancedUserInterface` is described as undocumented and breaking window positioning and animation; Electron keeps accessibility off by default for performance. Source: [Electron accessibility docs](https://www.electronjs.org/docs/latest/tutorial/accessibility), [accessibility-dev list](https://lists.apple.com/archives/accessibility-dev/2020/Sep/msg00007.html) [Search summary, page not read]
- Browser URLs: VoiceInk ships one AppleScript per browser for 15 browsers. Source: [BrowserURLService](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Context/BrowserURLService.swift). This requires the Apple Events entitlement and a per-browser Automation prompt.
- FluidVoice skips context when Secure Input is on or the app looks like a password manager. Source: [DictationContextCapture](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/DictationContextCapture.swift)

### Inferences
- Capture in this order, each independently optional: bundle id, window title, focused role, selected text, up to about 1,000 characters before the caret, URL host. Total budget about 150 ms, in parallel with recording, so it never delays the user.
- Try `AXDocument` or `AXURL` on the web area before AppleScript, to avoid another prompt. Send only the host or a category to any cloud model.
- Make context a clear per-app setting, off for password managers, banking and private windows. Skip screenshots: they need a further permission.

### Gaps
- No measured cost for enabling the Electron tree in large apps such as VS Code or Slack.

## 6. Learning from corrections

### Takeaway
It is achievable. After a paste, observe the same field briefly, compare the dictated region, and suggest short word substitutions. Ask before saving and expect no data from apps that hide their text.

### Cited Findings
- VoiceInk runs an `AXObserver` on `kAXValueChangedNotification`, focused element, focused window and app deactivation, plus a listen-only tap for Return and Enter to catch "sent". It observes for up to 60 s, with at most 3 suggestions, 64-character candidates and a 12,000-character paste limit. Source: [AutoLearnFocusObserver](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Dictionary/AutoLearn/AutoLearnFocusObserver.swift), [AutoLearnTypes](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Dictionary/AutoLearn/AutoLearnTypes.swift)
- It finds the dictated region by the text around it, and treats one change that removes most words as "sent or replaced", not a correction. Source: [FinalSnapshotDiffEngine](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Dictionary/AutoLearn/FinalSnapshotDiffEngine.swift)
- FluidVoice suggests only after 2 occurrences in 7 days, with a 7-day cooldown on dismissal and 30-day retention. Source: [AutomaticDictionaryCorrectionTracker](https://github.com/altic-dev/FluidVoice/blob/063d7ba7d3a26d5647e8655eaa1dc942dc845f94/Sources/Fluid/Services/AutomaticDictionaryCorrectionTracker.swift)
- Web editors may move the caret without a value-changed notification, and may alter whitespace at the edges. - same source and [FinalSnapshotDiffEngine](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Features/Dictionary/AutoLearn/FinalSnapshotDiffEngine.swift)

### Inferences
- Word-level diff, then keep only one-to-three word substitutions that look or sound similar. Proper nouns can be suggested on first sight; ordinary words should need two.
- Store only the word pair, never the surrounding field text.

### Gaps
- No published precision figures for this kind of auto-learning.

## 7. Permissions, signing and distribution

### Takeaway
Ship outside the App Store with a Developer ID. For personal use, a free Apple account or a stable self-made certificate works; ad-hoc signing will keep losing permissions.

### Cited Findings
- Sandbox: Input Monitoring is usable by sandboxed apps, as Apple's guidance steers such apps to it instead of Accessibility. Source: [Apple forum 707680](https://developer.apple.com/forums/thread/707680) [Search summary, page not read]. However, on 27.3.1 a sandboxed app with a Choose Apps grant could not use AX on its chosen app. Source: [Apple forum 866283](https://developer.apple.com/forums/thread/866283)
- VoiceInk ships with the sandbox off; Hex ships sandboxed with audio, Apple Events and exception entitlements. Source: [VoiceInk entitlements](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/VoiceInk.entitlements), [Hex entitlements](https://github.com/kitlangton/Hex/blob/3e300721b8784ea19ede0359d8fbcca94cfb6a04/Hex/Hex.entitlements)
- Ad-hoc signing changes identity on each build, so grants are lost. A stable Apple Development or Developer ID certificate fixes it. Source: [Apple forum 819406](https://developer.apple.com/forums/thread/819406), [795739](https://developer.apple.com/forums/thread/795739) [Search summary, page not read]
- Free account: provisioning profiles expire after 7 days; up to 10 App IDs and 3 devices. Notarisation is listed under the paid programme. Source: [Apple membership comparison](https://developer.apple.com/support/compare-memberships/)
- Gatekeeper checks only quarantined apps, so a locally built app needs no notarisation. Developer ID requires paid membership, typically US$99 a year. Source: [Apple forum answers](https://developer.apple.com/forums/thread/705932) [Search summary, page not read]
- Sparkle 2 supports sandboxed apps and verifies updates with EdDSA plus code signing. Current 2.x needs macOS 12+. Source: [Sparkle README](https://github.com/sparkle-project/Sparkle)
- MDM: the PPPC Accessibility key is deprecated from macOS 27, and posting events is a separate PostEvent key. Source: [Apple PPPC services](https://developer.apple.com/documentation/devicemanagement/privacypreferencespolicycontrol/services-data.dictionary) [read 1 Jan 2027]; [Apple forum 858535](https://developer.apple.com/forums/thread/858535) [Issue/forum page summary]
- The Full Disk Access deep link no longer works on 27.3. Source: [27.3 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes)
- Apps can no longer read the local TCC database directly on macOS 27. Managed Macs gain `tccutil list` for reporting. Source: [Apple enterprise notes](https://support.apple.com/en-us/148830) [read 1 Jan 2027]
- Intel-only apps will not run on macOS 28. Source: [27 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes)

**Onboarding order:** microphone (real prompt) > try a dictation inside our own window > control permission with a version-specific guide and live status polling > Globe key setting > first dictation in a real app. Ask for browser Automation and anything else only on first use.

**Three signing routes**

| Use | Route |
|---|---|
| Just me | Apple Development certificate, or a self-signed certificate reused for every build; fixed bundle id and `/Applications` path |
| Friends | Developer ID plus notarisation. Without it they must bypass Gatekeeper by hand |
| Public | Developer ID, notarisation, Sparkle |

### Inferences
- Keep the personal build free of capabilities that need a provisioning profile, so the 7-day expiry does not apply. Confirm this on a real machine.
- Reset a broken state with `tccutil reset Accessibility <bundle id>`; expect to relaunch.
- The Mac App Store is not realistic for the full Flow-like experience on 27.3.

### Gaps
- Current Australian price for the developer programme was not confirmed.
- No source confirmed how TCC treats a self-signed certificate on 27.3.

## 8. Native Swift, Electron or Tauri

### Takeaway
Choose native Swift. The hard parts are all native anyway, and Wispr Flow itself needs a Swift helper beside Electron. Tauri is reasonable only if Windows must ship at the same time.

### Cited Findings
- Wispr Flow's Mac app was Electron plus a Swift helper exchanging JSON over stdin/stdout in version 1.4.752 (April 2026). The helper owned the event tap, text insertion and accessibility reading, and sent key events to Electron. The author ran 10 or more processes, and the app was not sandboxed. Source: [Wensen Wu's investigation](https://www.wensenwu.com/thoughts/wispr-flow-investigation) [read 1 Jan 2027], unofficial, based on the app's own logs and binary strings
- Memory, conflicting: a competitor measured Wispr Flow at 1,698 to 1,761 MB across 12 processes, passing 2.02 GB, against 216 to 228 MB for native superwhisper. Mean latency was 693 ms against 450 ms, six samples each, both using cloud speech. Source: [OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow) [Search summary, page not read; **vendor test**]. A reviewer measured about 166 MB and 1.8% CPU on an M4 MacBook Air, which may reflect one process rather than the whole app. Source: [Technovice](https://www.technovice.net/post/wispr-flow-review) [Search summary, page not read]. The widely repeated "800 MB, 8% idle" is second-hand and often refers to Windows.
- Generic framework tests: six windows used about 172 MB in Tauri and 409 MB in Electron. Source: [Hopp](https://dev.to/gethopp/tauri-vs-electron-performance-bundle-size-and-the-real-trade-offs-1el4). Other tests show small gaps, such as 109 against 128 MB. Source: [Better Stack](https://betterstack.com/community/guides/scaling-nodejs/tauri-vs-electron-vs-deno-vs-electrobun/) [Search summary, page not read]
- Handy proves Tauri is viable, but needs `tauri-nspanel`, a custom key library, platform-specific paste code, and throttles overlay updates to about 30 fps. Source: [Handy Cargo.toml](https://github.com/cjpais/Handy/blob/cbde284ecdd9c157a9fea81ee7459b4967f9d840/src-tauri/Cargo.toml), [overlay.rs](https://github.com/cjpais/Handy/blob/cbde284ecdd9c157a9fea81ee7459b4967f9d840/src-tauri/src/overlay.rs)

### Inferences
- Design for later portability by keeping three things platform-neutral: the session state machine, the cleanup prompt and dictionary format, and the provider protocol. Rewrite the shell natively on Windows.
- Suggested budgets to hold ourselves to (targets, not findings): idle CPU under 0.5%, idle memory under 150 MB without a local model, pill visible within 50 ms of key-down, and insertion within 100 ms of final text.

### Gaps
- No independent benchmark of identical dictation apps across frameworks.

## 9. On-device speech and cleanup

### Takeaway
Start with Parakeet through FluidAudio for speed and accuracy, and keep Apple's SpeechAnalyzer as the no-download option on macOS 26+. Use Apple's on-device model for cleanup only if it passes our own tests, as no latency data was found.

### Cited Findings
- FluidAudio on M5 Pro, macOS 27 (project's own figures): Parakeet v3, 2.27% WER on LibriSpeech test-clean, about 150x real time, 480 MB download; Ultra 2.13%; Phonon-2 2.47%, English only, 360 MB. On an hour of earnings calls, WER rises to 13.5 to 17.2%. Source: [FluidAudio benchmarks](https://github.com/FluidInference/FluidAudio/blob/07346bf506b60968f88054d58d21e2e0fd66417a/Documentation/Benchmarks.md)
- Parakeet Unified (English) includes punctuation and capitals: 1.68% aggregate WER in batch, 1.79% streaming. - same source
- First Core ML load is slow: the encoder took 3.4 s cold and 0.16 s warm on an iPhone 16 Pro Max. - same source
- Parakeet degrades on very short clips; Speak pads anything under 1 s with silence. Source: [Speak README](https://github.com/mugoosse/speak)
- SpeechAnalyzer: `SpeechTranscriber` (26+) for general speech, subject to an `isAvailable` hardware check; `DictationTranscriber` for older devices, with `contextualStrings` and custom vocabulary. Limit: no more than 100 phrases across all tags, ideally one or two words each. For live text, the `progressiveTranscription` preset turns on volatile and fast results. Source: [contextualStrings](https://developer.apple.com/documentation/speech/analysiscontext/contextualstrings), [presets](https://developer.apple.com/documentation/speech/speechtranscriber/preset), [SpeechTranscriber](https://developer.apple.com/documentation/speech/speechtranscriber), [DictationTranscriber](https://developer.apple.com/documentation/speech/dictationtranscriber) [read 1 Jan 2027]
- Call `prepareToAnalyze(in:)` and set a `ModelRetention` option to cut start-up delay. Source: [SpeechAnalyzer](https://developer.apple.com/documentation/speech/speechanalyzer)
- Benchmark by Inscribe: SpeechAnalyzer 2.12% against Whisper Small 3.74% on test-clean, about 3x faster on an M2 Pro. Source: [Gigazine](https://www.gigazine.net/gsc_news/en/20260714-apple-speech-analyzer-benchmark/). Argmax, on a macOS 26 beta and different audio, had Whisper small.en slightly more accurate (12.8 against 14.0). Source: [Argmax](https://www.argmaxinc.com/blog/apple-and-argmax) [Search summary, page not read]
- Foundation Models: on-device model improved with macOS 27; prompts must be re-tested per OS version; `contextSize` and `tokenCount(for:)` report limits. MLX and Core AI models can sit behind the same `LanguageModel` protocol. Source: [Apple updates](https://developer.apple.com/documentation/updates/foundationmodels)
- Context size: Apple's February 2026 notes use 4,096 tokens; a WWDC26 sample printed 8,192. Read it at run time. Source: [Apple updates](https://developer.apple.com/documentation/updates/foundationmodels), [WWDC26 session 241](https://developer.apple.com/videos/play/wwdc2026/241/) [read 1 Jan 2027]
- `prewarm(promptPrefix:)` helps when there is at least 1 s before the request. Source: [Apple docs](https://developer.apple.com/documentation/foundationmodels/languagemodelsession/prewarm(promptprefix:))

| Engine | Min OS | Best for | Caution |
|---|---|---|---|
| Parakeet / FluidAudio | 14+ typical | Default local engine | 360 to 630 MB download, ANE compile on first run |
| SpeechAnalyzer | 26 | No download, low upkeep | Fewer locales, hardware gate, vocabulary biasing documented for DictationTranscriber |
| WhisperKit | 14+ | Many languages | Slower |
| MLX | 14+ | Custom models and cleanup LLMs | GPU memory and power |

### Inferences
- Key-down is the ideal prewarm moment: a typical dictation exceeds the 1 s Apple asks for.
- Clean LibriSpeech scores overstate real dictation accuracy. Build a private test set of our own speech, names and jargon before choosing.
- Always keep and offer the raw transcript. If cleanup fails or exceeds its time budget, insert the raw text.

### Gaps
- No like-for-like test of SpeechAnalyzer and Parakeet on macOS 27, nor Foundation Models latency figures.
- Parakeet and Phonon model weight licences were not checked; confirm before commercial use.

## 10. Windows equivalent, in brief

### Takeaway
The same architecture maps cleanly: low-level hook, WASAPI, UI Automation for context and a delayed-render clipboard paste.

### Cited Findings
- `WH_KEYBOARD_LL`: if the callback is too slow, Windows 7+ silently removes the hook and the app cannot tell. The timeout is capped at 1,000 ms from Windows 10 1709. The installing thread needs a message loop. Source: [Microsoft](https://learn.microsoft.com/en-us/windows/win32/winmsg/lowlevelkeyboardproc) [Search summary, page not read]
- `SendInput` with `KEYEVENTF_UNICODE` sends Unicode as `VK_PACKET`. Source: [Microsoft](https://learn.microsoft.com/en-us/windows/win32/api/winuser/ns-winuser-keybdinput) [Search summary, page not read]
- UI Automation's TextPattern is read-only; `ValuePattern` can set simple fields only. UI Automation cannot drive elevated apps without UIAccess. Source: [Microsoft](https://learn.microsoft.com/en-us/dotnet/framework/ui-automation/add-content-to-a-text-box-using-ui-automation) [Search summary, page not read]
- WASAPI shared mode with `IAudioClient3` gives low latency without exclusive access. Source: [Microsoft](https://learn.microsoft.com/en-us/windows-hardware/drivers/audio/low-latency-audio) [Search summary, page not read]
- Paste receipt: Handy uses `SetClipboardData(CF_UNICODETEXT, NULL)` and treats `WM_RENDERFORMAT` as the read signal, with clipboard history opt-out formats, all on a dedicated thread with a message pump. Source: [Handy windows.rs](https://github.com/cjpais/Handy/blob/cbde284ecdd9c157a9fea81ee7459b4967f9d840/src-tauri/src/paste_tx/windows.rs)

### Inferences
- Fn is generally unavailable on Windows, so default to Ctrl+Win or Right Alt style chords.
- Use `WS_EX_NOACTIVATE | WS_EX_TOPMOST | WS_EX_TOOLWINDOW` for the pill. Re-install the hook periodically, as removal cannot be detected.

### Gaps
- Elevated-target behaviour of `SendInput` needs testing; no clear Microsoft page was found.

## 11. Suggested prototype order

### Takeaway
Retire the platform risks before building features.

### Inferences
1. Permission probe on 27.3.1, in a fresh user account with no earlier grant: none, Input Monitoring only, Choose Apps (with and without Input Monitoring), full. Record which of tap, Carbon, AX and paste work.
2. Fn push to talk with sleep, lock, Secure Input and forced-timeout tests.
3. Paste transaction against a 15-app matrix.
4. Audio start timing on built-in, USB and AirPods, including back-to-back dictations.
5. Pill show/hide and waveform profiling in Instruments.
6. Speech and cleanup comparison on our own recordings.

### Cited Findings
- None; this is a synthesis of the sections above.

### Gaps
- All of it requires a physical Mac. This research environment is Linux.

## Could not read
- developer.apple.com/forums: curl received a browser security check. Forum facts come from first-pass page summaries.
- mjtsai.com: blocked by this environment's network rules.
- huntress.com, electronjs.org, getontype.app and argmaxinc.com: not read in either pass.
- Repository issue data could not be read through the GitHub API in this session; public issue pages were read through WebFetch instead.

## Blocked pages worth reading
1. https://developer.apple.com/forums/thread/860768
2. https://developer.apple.com/forums/thread/857997
3. https://developer.apple.com/forums/thread/844416
4. https://mjtsai.com/blog/2025/05/12/pasteboard-privacy-preview-in-macos-15-4/
5. https://getontype.app/blog/superwhisper-vs-wispr-flow
6. https://www.argmaxinc.com/blog/apple-and-argmax
7. https://www.electronjs.org/docs/latest/tutorial/accessibility
