# Wispr Flow mobile experience and mobile dictation platform engineering

Research date: 1 January 2027. Labels: **[Official]** Wispr statement; **[Platform docs]** Apple or Google documentation; **[Review observation]** third-party review, user or developer measurement; **[Inference]** my reasoning. **[read 1 Jan 2027]** means the page itself was opened. **[SS]** means only a search summary was seen, so check wording before relying on it.

## Corrections after direct reading

Second pass, 1 January 2027: Wispr help articles, the Wispr changelog, Apple's guidelines and API pages, the main Android developer pages, and the KeyboardKit post were opened directly.

| First version said | Now established | Source |
|---|---|---|
| After iOS 26.4 the app route needs a manual swipe back | Manual only from v1.52. v1.63 (July 2026) announced automatic return on every supported iOS version, including the iOS 27 beta. Current docs say it returns once it knows the source app, otherwise shows swipe instructions | [What's new](https://wisprflow.ai/whats-new), [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4) |
| In-keyboard capture ends when the keyboard goes | In Wispr, hiding the keyboard does not stop recording. Return in the same app and tap the tick to keep everything. Two other Wispr articles contradict this (see iOS recovery) | [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios), [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free) |
| A three-second return window applies to hidden keyboards generally | The deadline applies once recording has stopped or processing has begun, not while recording | [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios) |
| Per-app styles are lost on iOS | Partly. Email apps still use the Email style and AI assistants a chat style; elsewhere the default or keyboard pick applies | [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4) |
| Six App Shortcuts | Two current actions: Quick Dictation to Clipboard, and Start or stop recording. Older ones run but are hidden | [Shortcuts](https://docs.wisprflow.ai/articles/1986921789-how-to-set-up-flow-shortcuts-for-iphone) |
| Action Button dictation records while locked | The Action Button article says this of the Notetaker shortcut. Do not assume it for dictation | [Action Button](https://docs.wisprflow.ai/articles/4500510662-set-up-the-action-button-for-flow-on-iphone) |
| The live timer arrived in v2.0.3 | It arrived in v1.62 (June 2026) | [What's new](https://wisprflow.ai/whats-new) |
| The keyboard yields to the system keyboard in email, phone and number fields | The dedicated article says Flow stays and opens 123 for number fields. The hands-free article still says it switches: unresolved | [123/ABC](https://docs.wisprflow.ai/articles/3963749774-switch-between-the-123-and-abc-layouts-in-the-wispr-ios-keyboard), [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free) |
| Android bubble shrinks after 5 s by default | All shrink options are off by default. Default size is 0.85x | [Bubble size](https://docs.wisprflow.ai/articles/2807859589-customize-flow-bubble-size-and-shrink-behavior-on-android) |
| The Android bubble detects 100+ banking apps | The current article gives no count | [Banking apps](https://docs.wisprflow.ai/articles/4909908692-banking-app-detection-support-in-wispr-flow) |
| Older iPhone versions used 40% battery an hour, newer 5% | Not in the current setup article. Treat as unverified | [Keyboard setup](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone) |
| Guideline 4.4.1 was the main review constraint | 4.4 also bans marketing, advertising and in-app purchases inside extensions; 2.5.14 requires consent and a clear recording indication | [Guidelines](https://developer.apple.com/app-store/review/guidelines/) |
| Android 17 audio hardening governs microphone capture | It governs playback, focus and volume. Microphone access is governed by the while-in-use rules, whose exemption list does not name overlay taps | [Audio hardening](https://developer.android.com/about/versions/17/changes/bg-audio), [Background starts](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start) |

**Wispr's own documents conflict** on hidden-keyboard recording, signed-out typing, number fields, and the Android persistent notification. Test these on devices rather than copying one version.

**Access caveat.** Play policy pages (support.google.com is blocked), news sites, app store reviews and Superwhisper's docs were not opened and remain [SS]. Untagged items were read on GitHub, where issue and PR pages came through a summarising fetch tool.

**The one finding that changes the design.** Since 19 to 20 November 2026 the best iOS dictation keyboards, Wispr Flow included, normally do not bounce to the app. They record *inside the keyboard*. Competitors do this with a hidden `WKWebView` calling `getUserMedia`; Wispr has not said how it does it. Much older material describes the superseded "Start Flow, open app, swipe back" flow. Build in-keyboard capture first, with the app round trip as the fallback.

## Wispr Flow on iOS: what is the experience?

### Takeaway
Wispr on iPhone is a custom keyboard with an optional full QWERTY (on by default), a mic key that now records in place, and the older app-hosted "Flow session" as the fallback for Lockdown Mode, an already-running session, or when the user turns in-keyboard dictation off. Action Button, Control Centre, Siri/Shortcuts and Live Activities are secondary entry points.

### Cited Findings

**Setup and permissions**
- [Official][read 1 Jan 2027] Path: Settings > General > Keyboard > Keyboards > Add New Keyboard > Wispr Flow, then Allow Full Access. Microphone is separate and must be requested by the containing app because a keyboard cannot show iOS permission dialogs - [Set up the Flow keyboard](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone)
- [Official][read 1 Jan 2027] An "Almost there!" card stays in the app, and dictation and a "try dictation" drawer stay locked, until the keyboard is installed and Full Access is on - [Set up the Flow keyboard](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone), [Try Flow in your apps](https://docs.wisprflow.ai/articles/7523910584-try-flow-in-your-apps-ios-post-onboarding-experience)
- [Official][SS] Requires iOS 18.3 or later - [App Store](https://apps.apple.com/us/app/wispr-flow-ai-voice-keyboard/id6497229487)
- [Official][read 1 Jan 2027] Sign-in is required. When something is missing the mic becomes **Start**: signed out opens sign-in, no mic permission opens the app's prompt, Full Access off opens an "Almost there!" prompt - [First dictation](https://docs.wisprflow.ai/articles/6409258247-starting-your-first-dictation)
- [Official][read 1 Jan 2027] After setup, a "try it" drawer offers up to three installed apps with sample tasks (to-dos, quick message, email); choosing one starts recording, with a Picture-in-Picture tutorial - [Try Flow in your apps](https://docs.wisprflow.ai/articles/7523910584-try-flow-in-your-apps-ios-post-onboarding-experience)
- [Official][read 1 Jan 2027] Dictation is cloud only. Offline, the keyboard shows an orange crossed-out Wi-Fi icon and blocks dictation - [Keyboard setup](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone)

**Current recording flow (late 2026)**
- [Official][read 1 Jan 2027] "The Flow keyboard records in place", so dictation normally stays in the host app. Tapping the mic opens Wispr Flow to record only if in-keyboard dictation is turned off, Flow is already running in the background, or Lockdown Mode is on. It then "sends you back once it knows which app you came from"; if it cannot, it shows manual return instructions - [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4)
- [Official][read 1 Jan 2027] In Lockdown Mode the mic is replaced by **Start** and recording happens in the app; the first-dictation article tells the user to swipe back for the text - [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4), [First dictation](https://docs.wisprflow.ai/articles/6409258247-starting-your-first-dictation)
- [Official][read 1 Jan 2027] Automatic start can expire or be skipped while another dictation is starting, recording, processing or cancelling; the advice is to tap the mic again - [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4)
- [Review observation] Wispr's email of 20 Nov 2026 was titled "New: Voice type without switching apps" and warned that Apple "may change how third-party keyboards can start recording" (quoted by a developer, email itself not seen) - [voice2text #226](https://github.com/lucharo/voice2text/issues/226)
- [Review observation][SS] Raycast iOS 1.5.5 shipped it first, on 19 Nov 2026. Function, Aqua Voice, Superwhisper, Granola and Wispr followed - [Yahoo Tech](https://tech.yahoo.com/phones/articles/third-party-voice-typing-iphone-060911399.html)

**Legacy "Flow session" flow (still the fallback)**
- [Review observation] A Start button opened the app, the app started a background-audio mic session and returned the user; while the session lived, the keyboard mic started and stopped dictation in place - [verborra #20](https://github.com/dbknv/verborra/issues/20)
- [Official][read 1 Jan 2027] v1.52 introduced manual swipe back for iOS 26.4. v1.63 (July 2026) then announced "auto-switchback" as soon as dictation finishes, on every supported version including the iOS 27 beta, with native support for many more apps such as Claude, ChatGPT, Gemini, LinkedIn and Perplexity - [What's new](https://wisprflow.ai/whats-new)
- [Review observation] The manual screen was titled "Swipe back to your app" - [Field guide ch. 5](https://github.com/vkorost/wispr-flow-field-guide/blob/main/book/chapters/05-iphone.md). [Official][read 1 Jan 2027] A one-time alert also explains automatic return - [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4)
- [Official][read 1 Jan 2027] "Disable Flow after": Never, 1 hour, 15 minutes, 5 minutes (default), Immediately. Device-specific. Auto-stop applies only while Flow is backgrounded and the keyboard is inactive - [Orange dot article](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios)
- [Official][read 1 Jan 2027] Separate hard cap: one iPhone dictation auto-submits at 5 minutes - [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios)
- [Official][read 1 Jan 2027] **Continuous Dictation** (iOS 2.0.9+, Settings > General, off by default): the mic opens Flow, the user swipes back and can keep talking while switching apps. Closing Flow ends it - [What's new](https://wisprflow.ai/whats-new)

**Keyboard layout and controls**
- [Official][read 1 Jan 2027] "Show full QWERTY keyboard" is on by default (Settings > General). With it off the keyboard shows numbers only and ABC hands off to the user's default keyboard - [123/ABC article](https://docs.wisprflow.ai/articles/3963749774-switch-between-the-123-and-abc-layouts-in-the-wispr-ios-keyboard)
- [Official][read 1 Jan 2027] 123 and #+= switch layouts; after tapping 123 from letters, the next space or Return goes back to letters. Swipe typing and autocorrect need the full QWERTY - [123/ABC](https://docs.wisprflow.ai/articles/3963749774-switch-between-the-123-and-abc-layouts-in-the-wispr-ios-keyboard)
- [Official][read 1 Jan 2027] Swipe typing: English only, recognised on-device, on by default, up to three alternatives, whole-word delete with backspace, off under VoiceOver and Switch Control - [Swipe typing](https://docs.wisprflow.ai/articles/5704286361-use-swipe-typing-on-the-wispr-flow-ios-keyboard)
- [Official][read 1 Jan 2027] Keys hide while dictation starts, runs or processes. X cancels; tapping the progress indicator during processing also cancels; a check button finishes - [123/ABC article](https://docs.wisprflow.ai/articles/3963749774-switch-between-the-123-and-abc-layouts-in-the-wispr-ios-keyboard), [Orange dot article](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios)
- [Official][read 1 Jan 2027] VoiceOver-labelled controls: Cancel transcription, Settings, Undo/Redo, Edit last dictation, Add to dictionary, Start Flow - [Accessibility article](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)
- [Official][read 1 Jan 2027] Four styles: Formal, Casual, Very casual, Excited. The style name on the keyboard opens the picker; the pick applies everywhere and persists, but is not saved as the account default. Email apps (Mail, Gmail, Outlook, Spark, Superhuman, Proton Mail, Yahoo, Airmail) still use the Email style, and AI assistants get chat formatting - [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4)
- [Official][read 1 Jan 2027] v1.52 announced that styles no longer adjust by app on iOS after 26.4, so the email and AI-assistant behaviour above is a partial return - [What's new](https://wisprflow.ai/whats-new)
- [Official][read 1 Jan 2027] Backspace (v1.62): one tap deletes on release; holding speeds up to whole words after about 2 s and pauses at punctuation. Start/stop sounds and iPhone text replacements came in 2.0.5 - [What's new](https://wisprflow.ai/whats-new)
- [Official][read 1 Jan 2027] Status text: "Starting…", "Listening…", "Processing…", then "Taking longer than usual…" after about 3 s. Recording start is confirmed by a brighter mic button and a short buzz - [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios), [Keyboard setup](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone)
- [Official][read 1 Jan 2027] The mic name is shown next to "Listening" and changes if the route changes. There is no picker, only a Built-in mic switch, on by default even with a headset connected - [External audio](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices)
- [Official][read 1 Jan 2027] Flow neither pauses nor lowers other audio - [Background audio](https://docs.wisprflow.ai/articles/8415579688-why-wispr-flow-doesn-t-pause-background-audio-on-iphone-ios). VoiceOver labels keys as words, and Reduce Motion makes the status text static - [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)
- [Official][read 1 Jan 2027] In email, phone, number and decimal fields Flow stays in place and opens 123 on number fields - [123/ABC](https://docs.wisprflow.ai/articles/3963749774-switch-between-the-123-and-abc-layouts-in-the-wispr-ios-keyboard). The hands-free article instead says it switches to another keyboard - [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free). Conflict unresolved.

**Insertion and recovery**
- [Official][read 1 Jan 2027] **Keyboard hidden while recording:** recording continues until the tick, the 5 minute cap or an interruption. Reopening in the same app keeps all speech; reopening in a different app stops it and saves to History only - [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios), [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free). Conflicts: the setup article says recording continues only 3 s after hiding - [Keyboard setup](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone); the first-dictation article says leaving the keyboard ends the session - [First dictation](https://docs.wisprflow.ai/articles/6409258247-starting-your-first-dictation)
- [Official][read 1 Jan 2027] **Keyboard hidden after stopping:** text inserts only if the user returns to the same app within about 3 s; otherwise it stays in History - [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios)
- [Official][read 1 Jan 2027] X during recording discards the audio; cancelling during processing keeps it for Retry. Processing gives up after 60 s, with audio kept - [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios), [Keyboard setup](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone)
- [Official][read 1 Jan 2027] An empty result is kept for retry if it ran at least 3 s with audible sound; under 0.5 s is discarded. Low memory cancels and discards; if iOS closes the keyboard, the audio appears as a failed item - [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios), [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation)
- [Official][read 1 Jan 2027] If streaming drops mid-dictation, recording continues and the full saved audio is re-transcribed on stop. Retries are unlimited while audio exists - [Missing audio](https://docs.wisprflow.ai/articles/9620169737-ios-missing-audio-chunks-during-unstable-internet)
- [Official][read 1 Jan 2027] Calls, Siri and connecting or disconnecting audio devices end dictation, with no automatic resume - [Keyboard setup](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone), [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios)
- [Official][read 1 Jan 2027] Flow's Undo removes only the inserted transcript and then becomes Redo. Typing or deleting clears it; moving the cursor clears it only where the host supplies cursor information - [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation)
- [Official][read 1 Jan 2027] If another app holds the microphone the keyboard cannot record - [Set up the Flow keyboard](https://docs.wisprflow.ai/articles/7453988911-set-up-the-flow-keyboard-on-iphone)
- [Official][read 1 Jan 2027] History offers Play, Retry and Report, at 1x, 1.5x and 2x. Keyboard dictations appear when the app is next opened - [History playback](https://docs.wisprflow.ai/articles/7143508770-play-back-your-recordings-from-history-on-ios)
- [Official][read 1 Jan 2027] Failed rows are orange with a "Retry your X:XX transcript" label. Interrupted dictations outside the keyboard trigger a notification that opens the transcript already copied, or starts a retry (v1.62) - [What's new](https://wisprflow.ai/whats-new)

**Live Activity, Action Button, shortcuts**
- [Official][read 1 Jan 2027] Every dictation shows a live timer in the Dynamic Island and on the Lock Screen (v1.62) - [What's new](https://wisprflow.ai/whats-new)
- [Official][read 1 Jan 2027] The expanded Dynamic Island has a stop button; the compact one does not. New sessions from the Action Button, Shortcuts, Control Centre or widgets are refused if Live Activities are off - [Orange dot](https://docs.wisprflow.ai/articles/3634682593-why-the-orange-dot-or-mic-indicator-stays-on-after-dictating-ios)
- [Official][read 1 Jan 2027] Action Button setup offers Notetaker or Dictation. Dictation uses a "Quick Dictation to Clipboard" shortcut: press and hold to start, again to stop. Recording while locked without opening Flow is stated for the Notetaker shortcut, after one unlock since restart - [Action Button](https://docs.wisprflow.ai/articles/4500510662-set-up-the-action-button-for-flow-on-iphone)
- [Official][read 1 Jan 2027] The Toggle Flow control (Control Centre) and circular Lock Screen widget start and stop without unlocking. Both shortcuts can be mapped to Back Tap - [Shortcuts](https://docs.wisprflow.ai/articles/1986921789-how-to-set-up-flow-shortcuts-for-iphone)
- [Official][read 1 Jan 2027] Current Shortcuts actions are Quick Dictation to Clipboard and Start or stop recording, plus separate start and stop recording actions. Earlier actions still run but are hidden - [Shortcuts](https://docs.wisprflow.ai/articles/1986921789-how-to-set-up-flow-shortcuts-for-iphone)

**Sync**
- [Official][read 1 Jan 2027] Dictionary, snippets, languages and writing styles sync. Shortcuts, microphone and sound settings do not, and dictation history stays per device - [Sync](https://docs.wisprflow.ai/articles/5284722493-sync-flow-across-your-devices)

**User complaints**
- [Review observation][SS] App reopening and repeated swiping back; having to change keyboard to fix a word; conflicts with external keyboards; long dictations lost, especially with AirPods; crashes; slow support; price - [App Store reviews](https://apps.apple.com/us/app/wispr-flow-ai-voice-keyboard/id6497229487?see-all=reviews), [Trustpilot](https://es.trustpilot.com/review/wisprflow.ai)
- [Review observation] Battery: the field guide claims about 40% per hour on older versions and 5% later, citing Wispr's setup article. The current article contains neither figure, so treat as unverified - [Field guide ch. 5](https://github.com/vkorost/wispr-flow-field-guide/blob/main/book/chapters/05-iphone.md)

### Inferences
- [Inference] Wispr's in-keyboard mode probably uses the hidden web view: no other working mechanism is known, it shipped one day after Raycast's, and both fail in Lockdown Mode. Against this, Wispr documents recording that outlives a hidden keyboard, which open-source web-view projects do not report. Wispr has not stated its method.
- [Inference] v1.63's list of "natively supported" apps and the phrase "once it knows which app you came from" imply restored host detection plus a per-app catalogue. All known methods are private API (see below).
- [Inference] Many App Store complaints predate 20 Nov 2026, so they describe the old round trip. The lasting lesson is the edit path: include real letter keys, undo, and recoverable audio.

### Gaps
- Exact keyboard geometry, colours, waveform and haptics: no readable page or screenshot. Needs hands-on capture.
- App Store star rating and Reddit threads were not found. Notetaker widgets for the Home and Lock Screen exist (iOS 2.0.6) but the iPhone Notetaker articles were not read.
- None of the pages read says whether partial text appears live in the keyboard.

## iOS spec: recommended interaction and states

### Takeaway
Ship a proper typing keyboard whose mic records in place, with two explicit fallbacks. This entire section is a design proposal [Inference], built on the cited facts above and below.

### Cited Findings
- [Review observation] A working reference state machine: Ready, Starting, Recording, Stopping, Processing, Review, Error; insert final text exactly once; snapshot document identifier plus hashes of text around the cursor before recording and validate before insert - [voice-mode architecture](https://github.com/bawanyadam/voice-mode/blob/main/docs/architecture.md)
- [Review observation] OpenWhispr pre-warms the mic on touch-down and cancels if the touch leaves the key; its failure labels include "Tap to open app", "No speech", "Try again" - [DirectDictation.swift](https://github.com/OpenWhispr/openwhispr/blob/main/openwhispr-mobile/plugins/keyboard-extension/ios/DirectDictation.swift)
- [Review observation] Pulpo falls back to the app if in-keyboard capture has not started within five seconds, and skips automatic insertion if the host reported an edit or caret move - [Pulpo keyboard README](https://github.com/IsaacThoman/pulpo/blob/main/apps/keyboard-ios/README.md)
- [Review observation] KeyboardKit 11.3 added a distinct `starting` state because the in-keyboard engine launches slowly - [KeyboardKit 11.3.0](https://github.com/KeyboardKit/KeyboardKit/releases/tag/11.3.0)

### Inferences (proposed spec)
| State | Keyboard UI | Transition |
|---|---|---|
| Ready | QWERTY, mic key, style pill, undo, settings | Touch-down pre-warms; tap or hold begins |
| Starting | Keys collapse, "Starting", no waveform yet | First PCM buffer begins recording; 5 s timeout offers app route |
| Recording | X, live level, timer, tick | Tick or hold-release finishes; X discards; 5 min cap with warning at 4 min |
| Processing | Spinner, "Taking longer" after 3 s; tap cancels but keeps audio | Insert once, if same field and caret; give up at 60 s with Retry |
| Hidden while recording | Live Activity remains | Try to continue; if the same app returns, show tick and X; if another app, stop and save |
| Recoverable | "Insert" chip with saved text, or Retry if transcription failed | Shown if the field changed or the keyboard returned too late |
| Fallback | "Start" opens app | App records, Live Activity, "swipe back" card |

Further rules:
- Persist audio or streamed chunks in the App Group until text is committed. Delete after success.
- Offer a "Keep dictating while I switch apps" option that deliberately uses the app session. Wispr does the same with Continuous Dictation. Treat survival of in-keyboard capture after hiding as something to prove on devices.
- Keep upgrade prompts, referral cards and purchases in the containing app. Guideline 4.4 bars marketing, advertising and in-app purchases in extensions, although Wispr's keyboard does show referral and word-limit cards.
- Keep the QWERTY working without Full Access. This is a review requirement, not a nicety.
- Onboarding order: value demo, mic permission in the app, Add Keyboard, Full Access with plain privacy text, practise field, first dictation.

### Gaps
- Wispr documents the 5 minute cap, 3 s "taking longer" message, 3 s insertion window, 60 s processing limit, and X/tick behaviour. The other thresholds (5 s start timeout, 4 min warning) are proposals.

## iOS limits: what can a keyboard extension do, and what changed?

### Takeaway
Officially a keyboard has no microphone. In practice WebKit can capture on its behalf, which is public API but undocumented for keyboards. Measured memory ceiling on iOS 27 is about 177 MB, so Apple `SpeechTranscriber` or a small model fits, while 0.6B-class models do not.

### Cited Findings

**Microphone**
- [Platform docs][read 1 Jan 2027] Apple lists "No access to microphone and speaker" among the limits without open access, and microphone is not among the capabilities that open access adds. Without it, the shared container is readable but not writable. The archived 2017 guide says keyboards "have no access to the device microphone" - [Open access](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard), [Archived guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html)
- [Review observation] `audiomxd` logs that the process "is an extension and doesn't have entitlements to record audio" - [FluidAudio #1179](https://github.com/FluidInference/FluidAudio/issues/1179)
- [Review observation] The iOS 26.4 to 27.2 release notes say nothing about keyboards and the microphone - [voice2text #226](https://github.com/lucharo/voice2text/issues/226)

**The web-view technique**
- [Review observation] Recipe, all public API: 1x1 pt, alpha 0.01 `WKWebView` kept in the view hierarchy (a detached one is throttled); inline HTML with an `https://` base URL for a secure context; the `requestMediaCapturePermissionFor` delegate returns `.grant`; `navigator.audioSession.type = 'play-and-record'`; JS down-samples to 16 kHz Int16 and posts base64 to Swift; 1 s heartbeat with a 3 s dead-man's switch. Needs Full Access, mic permission already granted in the app, and `NSMicrophoneUsageDescription` in both Info.plists - [ios-keyboard-dictation (MIT)](https://github.com/stephancill/ios-keyboard-dictation)
- [Review observation] Create the `AudioContext` only at capture start, because creating it can take audio focus or change the Bluetooth route - [ios-keyboard-dictation](https://github.com/stephancill/ios-keyboard-dictation)
- [Review observation] Latency on a real iPhone 17: 735 ms from first tap to first buffer (623 ms of it `getUserMedia`), then 433 to 571 ms - [InkFlow #355](https://github.com/nervouna/InkFlow/issues/355)
- [Review observation] One project reports capture is lost when the screen locks or the host app backgrounds, since a keyboard has no background audio, and so made in-keyboard capture opt-in - [voice2text iOS README](https://github.com/lucharo/voice2text/blob/main/ios/README.md). This is a different event from hiding the keyboard inside the same app, which Wispr says recording survives.
- [Review observation] Fails in Lockdown Mode - [InkFlow #355](https://github.com/nervouna/InkFlow/issues/355). Consistent with Wispr's documented Lockdown fallback above.
- [Review observation] Version support is disputed in practice: LocalWhisper states iOS 17+, Pulpo enables it only on iOS 26+, Voice Mode asks for iOS 27 - [LocalWhisper](https://github.com/barronlroth/localwhisper), [Pulpo](https://github.com/IsaacThoman/pulpo/blob/main/apps/keyboard-ios/README.md), [Voice Mode](https://github.com/bawanyadam/voice-mode)

**Memory**
- [Review observation] Cap about 177 MB (footprint plus `os_proc_available_memory`) on iPhone 16/iOS 27 and iPhone 17; about 176 MB on iPhone 17 Pro/iOS 27.2 - [FluidAudio #1179](https://github.com/FluidInference/FluidAudio/issues/1179), [InkFlow #355](https://github.com/nervouna/InkFlow/issues/355). Contradicted by older folklore of about 50 to 60 MB - [Dictus README](https://github.com/getdictus/dictus-ios), [voice2text README](https://github.com/lucharo/voice2text/blob/main/ios/README.md). Apple publishes no number.
- [Review observation] Apple `SpeechTranscriber` ran in a keyboard at 15 to 20 MB peak, with 129 to 149 ms from release to final, but about 3 s to the first volatile result (zh-CN test) - [InkFlow #355](https://github.com/nervouna/InkFlow/issues/355)
- [Review observation] Parakeet TDT-CTC 110M: 23 to 25 MB peak; first load 6.2 s on ANE (about 30 s CPU), then 0.6 s. Qwen3-ASR-0.6B and SenseVoiceSmall were killed while loading - [FluidAudio #1179](https://github.com/FluidInference/FluidAudio/issues/1179), [InkFlow #355](https://github.com/nervouna/InkFlow/issues/355)

**App-hosted session (fallback)**
- [Review observation][SS] `cannotStartRecording` (561145187) is returned when a backgrounded app starts recording, but recording started in the foreground continues after backgrounding - [Apple forum 120038](https://developer.apple.com/forums/thread/120038)
- [Review observation] Common pattern: app owns a warm `AVAudioSession` with `UIBackgroundModes: audio`; the keyboard checks an App Group heartbeat (under 3 s old in voice2text) and posts Darwin notifications for start/stop; results return through the App Group; a URL scheme opens the app when no session is alive. Darwin notifications do not launch an app - [voice2text #226](https://github.com/lucharo/voice2text/issues/226), [openioswhisper](https://github.com/Jack-dev-tech/openioswhisper)
- [Review observation] On iOS 26, opening a URL from a keyboard without Full Access returns a sandbox error - [verborra #20](https://github.com/dbknv/verborra/issues/20)

**What changed by release**
- iOS 18: [Platform docs][read 1 Jan 2027] `AudioRecordingIntent` (iOS 18.0+) must start a Live Activity when recording begins and keep it active, or the recording stops - [AudioRecordingIntent](https://developer.apple.com/documentation/appintents/audiorecordingintent). It is not available from a keyboard - [voice2text #226](https://github.com/lucharo/voice2text/issues/226)
- iOS 26: [Platform docs][read 1 Jan 2027] `SpeechTranscriber` (iOS 26.0+): check `isAvailable` and `supportedLocales`, else use `DictationTranscriber`. The June 2026 updates list only audio input helpers - [SpeechTranscriber](https://developer.apple.com/documentation/speech/speechtranscriber)
- iOS 26.4: [Review observation] `_hostBundleID` from the extension became null, ending the usual automatic return - [HostAppObserver.swift, PR 2365](https://github.com/OpenWhispr/openwhispr/pull/2365)
- iOS 27: [Review observation] system "Advanced Dictation" runs on a new Apple model, English only on iPhone 17 Pro, Pro Max, Air or later; third-party developers cannot call it. June 2026 Speech updates only added audio input providers, and there is no dictation-provider extension point - [voice2text #250](https://github.com/lucharo/voice2text/issues/250)
- iOS 27: [Review observation] Neural Engine memory is now attributed to the app process (iOS 27.0 notes, quoted second-hand) - [FluidAudio #1179](https://github.com/FluidInference/FluidAudio/issues/1179)

**App Review**
- [Platform docs][read 1 Jan 2027] Guidelines last updated 16 October 2026 - [Guidelines](https://developer.apple.com/app-store/review/guidelines/):
  - **4.4.1 must:** provide keyboard input, provide a way to move to the next keyboard, "Remain functional without full network access and without requiring full access", and "Collect user activity only to enhance the functionality of the user's keyboard extension on the iOS device".
  - **4.4.1 must not:** "Launch other apps besides Settings", or repurpose keyboard buttons for other behaviours.
  - **4.4:** extensions may not include marketing, advertising or in-app purchases, and should offer help and settings where possible.
  - **2.5.4:** "Multitasking apps may only use background services for their intended purposes: VoIP, audio playback, location, task completion, local notifications, etc." Recording is not named.
  - **2.5.1** public APIs only, used as intended. **2.5.14** explicit consent and a clear visual or audible indication when recording. **2.3.1(a)** new features must be described specifically in the review notes.
- [Review observation] No rejection for in-keyboard web-view capture is known to the Ezra authors, and several keyboards ship it; they still rate reviewer objection as possible and keep a feature flag for the old route - [Ezra review notes](https://github.com/DelwoA/ezra/blob/main/docs/APP_REVIEW_NOTES.md)
- [Review observation] One dictation app's build 116 was rejected under 2.5.4 for declaring background `audio` while playing nothing in the background. Its author removed the warm-mic mode and went keyboard-only (10 Dec 2026); outcome unknown - [tapeze PR 132](https://github.com/gm2211/tapeze/pull/132)
- [Review observation][read 1 Jan 2027] KeyboardKit (20 Nov 2026) verified that the technique works, credits Raycast, and ships its engine as experimental. It fears Apple may disable it or reject keyboards that add mic permission. Its older app round trip already needed extra App Store explanation - [KeyboardKit blog](https://keyboardkit.com/blog/2026/11/20/raycast-has-solved-keyboard-dictation-without-main-app-round-trip)

### Inferences
- [Inference] Recommended engine choice: stream PCM from the keyboard to your backend for quality and cleanup, with `SpeechTranscriber` for offline use and optional live preview. Larger local models belong in the app session.
- [Inference] Both routes carry review risk: the web view because it is undocumented for keyboards, the app route because 4.4.1 forbids launching apps. Put the choice behind a remotely controlled flag.
- [Inference] If the background session ships, disclose it in review notes as user-controlled "Continuous Dictation" with a visible Live Activity and a default timeout of 5 minutes, which addresses 2.5.4.
- [Inference] The roughly 0.5 s start delay is the main perceptible gap. Pre-warm on touch-down, and never show "listening" before the first buffer, or first words will be clipped.

### Gaps
- No Apple statement on web-view capture was found. Forum thread 843118 needs JavaScript, so it could not be read; second-hand it has no Apple reply.
- Battery use of web-view capture: no measurements found.
- I did not find evidence that an iOS 27.x release blocks or blesses the technique.

## Returning to the host app: public, private or broken?

### Takeaway
There is no public API. The dependable public answers are (a) do not leave, via in-keyboard capture, or (b) let the user swipe back. Wispr nevertheless claims automatic return on every supported iOS version. The only documented ways others achieve it use private UIKit state plus a per-app URL catalogue.

### Cited Findings
| Technique | Status | Evidence |
|---|---|---|
| In-keyboard `WKWebView` capture (no switch) | Public API; undocumented use; works to iOS 27.2 | [ios-keyboard-dictation](https://github.com/stephancill/ios-keyboard-dictation), [FluidAudio #1179](https://github.com/FluidInference/FluidAudio/issues/1179) |
| User swipes back, or taps the system back breadcrumb | Public, manual, reliable | [read 1 Jan 2027] [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4) |
| Wispr "auto-switchback" | Claimed on all supported versions including the iOS 27 beta; method undisclosed; manual fallback remains | [read 1 Jan 2027] [What's new](https://wisprflow.ai/whats-new), [Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4) |
| Extension reads `_hostBundleID` / PKService | Private; broken since 26.4 | [OpenWhispr PR 2365](https://github.com/OpenWhispr/openwhispr/pull/2365) |
| Containing app observes `_UIRemoteKeyboards.currentState.sourceBundleIdentifier` | Private; worked on iPhone 16 Pro, 26.6.2, about 650 ms after cold launch | [OpenWhispr PR 2365](https://github.com/OpenWhispr/openwhispr/pull/2365) |
| Keyboard swizzles `_UIKeyboardArbiterClient +enabled`, maps `_hostProcessIdentifier` to bundle ID | Private and fragile; on 26.6.1, 12 hand-offs gave 9 returns, 1 correct refusal, 2 misses, 0 wrong apps | [Dictus PR 538](https://github.com/getdictus/dictus-ios/pull/538) |
| Reading the arbiter's bundle ID directly | Unsafe: stale host in 7 of 16 appearances | [Dictus PR 538](https://github.com/getdictus/dictus-ios/pull/538) |
| `LSApplicationWorkspace` to open by bundle ID | Private; one author says such an app "can never ship on the App Store" | [voice-dictate-ios](https://github.com/chernov-anton/voice-dictate-ios) |
| Host's own URL scheme once host is known | Public call, but some schemes lose context: `sms://` opens a new message, Safari's discard the page | [Dictus PR 538](https://github.com/getdictus/dictus-ios/pull/538) |
| `UIOpenURLContext.sourceApplication`, or suspending the container | Does not work: reports your own container; suspend goes to Home Screen | [SS] [Apple forum 826851](https://developer.apple.com/forums/thread/826851) |

- [Review observation][SS] Developers asked Apple for a public return API in FB22247647; none exists - [Apple forum 826851](https://developer.apple.com/forums/thread/826851)
- [Review observation][SS] Superwhisper's docs confirm automatic return stopped for third-party keyboards on 26.4 - [Superwhisper](https://superwhisper.com/docs/common-issues/ios-26-keyboard-changes)

### Inferences
- [Inference] Do not ship private host detection in v1. In-keyboard capture makes the return rare, and a swizzle inside a keyboard risks crashing it on an iOS update.
- [Inference] Automatic per-app tone is unreliable on iOS. Wispr keeps it for email and AI apps only. Use a keyboard style pill, plus hints from public `textDocumentProxy` traits such as keyboard and return key type.

### Gaps
- Dictus says two App Store apps ship the arbiter technique; they are unnamed in what I read, and review consequences are unknown.
- No independent iOS 27 test of the private return methods was found. Wispr's claim covers the beta, not a named release.

## Wispr Flow on Android: what is the experience?

### Takeaway
Android Flow is a floating bubble beside the user's existing keyboard, launched 23 February 2026. It uses overlay, accessibility and microphone permissions, needs Android 13 or later, and has detailed rules for hiding, snoozing, retrying and falling back to the clipboard.

### Cited Findings
- [Review observation][SS] Launch reported 23 Feb 2026; hold to dictate or tap to start and stop - [TechCrunch](https://techcrunch.com/2026/02/23/wispr-flow-launches-an-android-app-for-ai-powered-dictation/). Snippets and custom dictionary were missing at launch - [Technobezz](https://www.technobezz.com/news/wispr-flow-launches-its-ai-dictation-app-on-android-with-a-floating-bubble-interface)
- [Official][read 1 Jan 2027] Needs Microphone, Display over other apps and Accessibility. The last two cannot be skipped; battery exemption and notifications can - [Android setup](https://docs.wisprflow.ai/articles/8858845757-setup-wispr-flow-on-android-android-settings)
- [Official][read 1 Jan 2027] Android 13+, 6 GB RAM recommended, 500 MB free. Tablets and foldables may work but are not optimised; Chromebooks and Android Go are not officially supported - [Android requirements](https://docs.wisprflow.ai/articles/6344532666-android-system-requirements)
- [Official][read 1 Jan 2027] Practice comes before permissions: an in-app bubble, sample exercises, then overlay, accessibility, privacy, battery, notifications - [Android install](https://docs.wisprflow.ai/articles/2809924024-android-download-installation-guide)
- [Official][read 1 Jan 2027] On some partner phones with built-in dictation (Nothing's voice button is named), setup is shorter and skips the overlay and battery steps - [Android setup](https://docs.wisprflow.ai/articles/8858845757-setup-wispr-flow-on-android-android-settings). Dictation started there shows no bubble - [Bubble troubleshooting](https://docs.wisprflow.ai/articles/5002934560-why-is-the-wispr-bar-is-not-appearing-or-disappearing)
- [Official][read 1 Jan 2027] An Agree / Not now disclosure precedes the accessibility grant. Turning on the accessibility *shortcut* by mistake blocks setup until it is off. Flow ignores consent taps while another app's overlay covers the screen - [Android install](https://docs.wisprflow.ai/articles/2809924024-android-download-installation-guide)
- [Official][read 1 Jan 2027] Accessibility reads on-screen text, field layout, app names and site URLs; Wispr says it does not control gestures or read key presses - [Android install](https://docs.wisprflow.ai/articles/2809924024-android-download-installation-guide)
- [Official][read 1 Jan 2027] Tap mode: tap, speak, tap the tick. Hold mode: release to submit, with an X about 3 s into transcription. Offline it will not start - [First dictation on Android](https://docs.wisprflow.ai/articles/5906198129-starting-your-first-dictation-on-android)
- [Official][read 1 Jan 2027] Fixed cap: warning with one vibration at 3:59, auto-submit at 4:59, no countdown - [Android time limits](https://docs.wisprflow.ai/articles/2312866822-dictation-session-time-limits-on-android)
- [Official][read 1 Jan 2027] The bubble needs a focused field and visible keyboard; a setting allows it without the keyboard. It is hidden in password, numeric and phone fields, and in an exact-match, non-editable banking list that does not cover websites - [Bubble troubleshooting](https://docs.wisprflow.ai/articles/5002934560-why-is-the-wispr-bar-is-not-appearing-or-disappearing), [Banking apps](https://docs.wisprflow.ai/articles/4909908692-banking-app-detection-support-in-wispr-flow)
- [Official][read 1 Jan 2027] In browsers it also avoids plain-text fields named for passwords, PINs, one-time codes or card details - [Bubble troubleshooting](https://docs.wisprflow.ai/articles/5002934560-why-is-the-wispr-bar-is-not-appearing-or-disappearing)
- [Official][read 1 Jan 2027] Works in notification replies and browser address bars, where the sensitive-field protection can be overridden; users are warned not to dictate passwords or codes there - [Notification replies](https://docs.wisprflow.ai/articles/5090227041-dictating-in-notification-reply-boxes-and-browser-address-bars)
- [Official][read 1 Jan 2027] Insertion never targets an app that is neither the origin nor in front, and will not replace a non-empty field. On failure, text is copied to the clipboard and a Copy button shows for 5 s - [Messaging insertion](https://docs.wisprflow.ai/articles/2354103297-reliable-text-insertion-in-messaging-apps-on-android-whatsapp-telegram-messenger-signal-slack)
- [Official][read 1 Jan 2027] The paste-error bubble offers Paste. Failed transcription offers Retry and is saved in the app. Text refused by a sensitive field is copied but hidden from clipboard previews - [Bubble troubleshooting](https://docs.wisprflow.ai/articles/5002934560-why-is-the-wispr-bar-is-not-appearing-or-disappearing)
- [Official][read 1 Jan 2027] Snooze: drag the bubble to a bottom target, hidden for a fixed 10 minutes; shake twice within 1.2 s or tap "End snooze now" to restore - [Snooze](https://docs.wisprflow.ai/articles/3400534884-snooze-the-dictation-bubble), [Bubble troubleshooting](https://docs.wisprflow.ai/articles/5002934560-why-is-the-wispr-bar-is-not-appearing-or-disappearing)
- [Official][read 1 Jan 2027] Size stops 0.7x, **0.85x (default)**, 1.0x and 1.15x. At 1.0x the bubble is 56 dp, the icon 36 dp and the dot 16 dp. Shrink after 5 s, shrink to dot and shrink in search fields are all off by default. Repeat taps within 500 ms are ignored - [Bubble size](https://docs.wisprflow.ai/articles/2807859589-customize-flow-bubble-size-and-shrink-behavior-on-android)
- [Official][read 1 Jan 2027] Opacity is adjustable from 20 to 100% - [What's new](https://wisprflow.ai/whats-new)
- [Official][read 1 Jan 2027] Per-app styles work on Android, in English only, across Personal, Work, Email and Other - [Android smart formatting](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting)
- [Official][read 1 Jan 2027] Recovery: a stuck service shows a repair bubble after about 60 s (about 15 s after an update), a Home card and a notification. Some Xiaomi, Huawei and Transsion phones also need autostart permission - [Bubble troubleshooting](https://docs.wisprflow.ai/articles/5002934560-why-is-the-wispr-bar-is-not-appearing-or-disappearing)
- [Official][read 1 Jan 2027] The accessibility service cannot be enabled from a work-profile install; Wispr tells users to install in the personal profile - [Work profiles](https://docs.wisprflow.ai/articles/1522331174-using-wispr-flow-on-android-work-profiles)
- [Official][read 1 Jan 2027] On some Indian phones Google Pay blocks UPI payments while Flow's accessibility service is on - [Google Pay UPI](https://docs.wisprflow.ai/articles/4856480115-google-pay-blocks-a-upi-payment-while-wispr-flow-is-enabled-on-android)
- [Official][read 1 Jan 2027] Free plan defaults: warning at 800 words, soft limit 1,000, hard stop 1,500 a week, shared with iOS. Pro is sold through Google Play - [Android plans](https://docs.wisprflow.ai/articles/4877130308-plans-upgrades-and-word-limits-on-android)

### Inferences
- [Inference] The Android 13 floor matches API 33, where accessibility services gained a real `commitText` connection, and is probably why Wispr chose it.
- [Inference] The field guide is a secondary compilation from about Q2 2026 and several of its Android and iOS details are now outdated. Prefer the help articles.

### Gaps
- Play Store rating and install count were not obtained.
- Persistent notification: the June 2026 changelog says it was removed - [What's new](https://wisprflow.ai/whats-new); the current setup article says a silent ongoing one exists - [Android setup](https://docs.wisprflow.ai/articles/8858845757-setup-wispr-flow-on-android-android-settings). Unresolved.
- Default opacity: the field guide says 80%; not confirmed in the articles read.

## Android engineering: which mechanism, and what are the limits?

### Takeaway
Bubble plus accessibility insertion gives the Wispr experience; an IME and a `RecognitionService` are safer supplements. Main risks are Play's accessibility policy, Android 17 Advanced Protection, and starting a microphone foreground service while backgrounded.

### Cited Findings

| Option | Strength | Weakness |
|---|---|---|
| Overlay plus AccessibilityService | Works beside Gboard; closest to Wispr | Sensitive permission, Play declaration, OEM process killing |
| `InputMethodService` voice keyboard | Official text insertion, no accessibility | User switches keyboard |
| `RecognitionService` | Mic key in some keyboards and apps can call it | Gboard and Samsung mic keys only use their own engines |

- [Review observation] Gboard and Samsung limitation, and support in HeliBoard, FlorisBoard, AnySoftKeyboard and SwiftKey - [Offline Voice Input README](https://github.com/notune/android_transcribe_app)
- [Platform docs][read 1 Jan 2027] `RecognitionService` should open the mic in `onStartListening` under the caller's attribution context and close it before returning results - [RecognitionService](https://developer.android.com/reference/android/speech/RecognitionService)
- [Platform docs][read 1 Jan 2027] `AccessibilityInputConnection.commitText` was added in API 33 - [AccessibilityInputConnection](https://developer.android.com/reference/android/accessibilityservice/InputMethod.AccessibilityInputConnection). `FLAG_INPUT_METHOD_EDITOR` gives the service a subset of input-method abilities, including the input connection - [AccessibilityServiceInfo](https://developer.android.com/reference/android/accessibilityservice/AccessibilityServiceInfo)
- [Review observation] EnviousWispr chooses exactly one route per dictation, `commitText` when the input session provably belongs to the target field, else `ACTION_PASTE`, never both, to prevent duplicates - [InsertionRoutePolicy.kt](https://github.com/Envious-Labs-LLC/EnviousWispr-Android/blob/main/app/src/main/java/com/envi/wispr/paste/InsertionRoutePolicy.kt)
- [Review observation] `ACTION_SET_TEXT` is troublesome: Telegram and Signal expose placeholder text such as "Message" as content, which then gets glued to the dictation; the PR went through about 30 revisions and was not merged - [PR 127](https://github.com/notune/android_transcribe_app/pull/127)

**Play policy and Android 17**
- [Platform docs][SS] A dictation app not built primarily for disabled users must not claim `isAccessibilityTool=true`. It needs an in-app prominent disclosure with affirmative consent, and a Play declaration. Autonomous actions are prohibited, and narrower APIs should be used where possible - [Play accessibility policy](https://support.google.com/googleplay/android-developer/answer/10964491?hl=en)
- [Review observation] EnviousWispr is on Google Play with `isAccessibilityTool="false"`, an Agree / Not now screen and a declaration video in its launch checklist - [launch readiness](https://github.com/Envious-Labs-LLC/EnviousWispr-Android/blob/main/docs/launch-readiness-2026-09-15.md)
- [Review observation][SS] With Android 17's Advanced Protection on, only accessibility tools may use the API and existing grants are revoked; it is opt-in - [The Hacker News](https://thehackernews.com/2026/10/android-17-advanced-protection-locks.html). Coverage says "voice input tools" can qualify, but whether the flag alone suffices is unresolved - [PK Sharma briefing](https://www.pk-sharma.com/briefing/android-17-accessibility-lock-only-if-advanced-protection-is-on)
- [Platform docs][read 1 Jan 2027] Google's Advanced Protection developer page does not mention the accessibility restriction, so that claim still rests on press coverage. It does provide `AdvancedProtectionManager` to detect the mode - [Advanced Protection](https://developer.android.com/privacy-and-security/advanced-protection-mode)

**Microphone foreground service**
- [Platform docs][read 1 Jan 2027] Android 14+ requires a declared type and matching permission; a `microphone` service cannot be created while the app is in the background, with few exceptions - [Types required](https://developer.android.com/about/versions/14/changes/fgs-types-required)
- [Platform docs][read 1 Jan 2027] Two separate tests apply. An overlay permission, a bubble tap or being the current input method can allow a *background start*. The shorter list that also grants *microphone* access names widget and notification interaction, a `PendingIntent` from a visible app, system starts and `VoiceInteractionService`. It does not name an overlay or bubble tap - [Background start restrictions](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start)
- [Platform docs][read 1 Jan 2027] Targeting Android 15, the `SYSTEM_ALERT_WINDOW` exemption needs an already-visible `TYPE_APPLICATION_OVERLAY` window - [Android 15 changes](https://developer.android.com/about/versions/15/behavior-changes-15)
- [Platform docs][read 1 Jan 2027] Android 17 background audio hardening covers playback, audio focus and volume, not recording itself. In the background all apps need a foreground service, and apps targeting API 37 need one with while-in-use capability. Playback and volume calls otherwise fail silently, so start/stop sounds and ducking are at risk - [Background audio hardening](https://developer.android.com/about/versions/17/changes/bg-audio)
- [Review observation] EnviousWispr draws with `TYPE_ACCESSIBILITY_OVERLAY` (so no "display over other apps" permission), runs a `microphone|dataSync` service only during a session, and keeps a transparent activity trampoline as the start fallback - [manifest](https://github.com/Envious-Labs-LLC/EnviousWispr-Android/blob/main/app/src/main/AndroidManifest.xml), [architecture](https://github.com/Envious-Labs-LLC/EnviousWispr-Android/blob/main/docs/enviouswispr-android-architecture.md)

### Inferences (proposed Android spec)
- [Inference] v1: accessibility-overlay bubble, `commitText` first, `ACTION_PASTE` or clipboard fallback, mic service started directly by the bubble tap with a transparent activity as fallback. This removes one of Wispr's three permission steps.
- [Inference] Also ship a small voice IME. It serves Advanced Protection users, people who refuse accessibility, and is insurance against a Play policy change.
- [Inference] Do not set `isAccessibilityTool=true` to escape Advanced Protection unless the product is genuinely positioned as an accessibility tool.
- [Inference] Copy Wispr's suppression rules (passwords, PINs, banking apps, no soft keyboard) and snooze gesture: they build trust and reduce annoyance. Make accessibility easy to pause, because some payment apps refuse to work beside it.

### Gaps
- Whether a tap on an accessibility overlay grants microphone access on Android 15 to 17 is not confirmed, and Google's published exemption list does not include it. This is the first Android device test to run; keep the transparent-activity fallback.
- `InputMethodService` documentation was not obtained.

## Open source references (insight only, check licences before any reuse)

### Takeaway
The pattern is well demonstrated under MIT. Avoid copying from GPL, non-commercial, closed or unlicensed repositories.

### Cited Findings
| Repo | Shows | Licence (file checked) |
|---|---|---|
| [stephancill/ios-keyboard-dictation](https://github.com/stephancill/ios-keyboard-dictation) | Minimal web-view mic, about 200 lines | MIT |
| [barronlroth/localwhisper](https://github.com/barronlroth/localwhisper) | Web-view mic, WebSocket streaming, app fallback | MIT |
| [bawanyadam/voice-mode](https://github.com/bawanyadam/voice-mode) | Web-view mic plus SpeechAnalyzer, strong state machine | MIT |
| [DelwoA/ezra](https://github.com/DelwoA/ezra) | On-device Whisper, model App Review notes | MIT |
| [OpenWhispr/openwhispr](https://github.com/OpenWhispr/openwhispr) | Production keyboard, prewarm, both routes, private host observer | MIT |
| [getdictus/dictus-ios](https://github.com/getdictus/dictus-ios) | App-hosted session, cold start, private arbiter research | MIT |
| [n0an/VivaDicta](https://github.com/n0an/VivaDicta) | iOS and watchOS voice keyboard, host URL catalogue | MIT |
| [dbknv/verborra](https://github.com/dbknv/verborra) | Session design research | MIT |
| [crmitchelmore/justspeaktoit](https://github.com/crmitchelmore/justspeaktoit) | App-owned mic session and web capture | MIT |
| [chernov-anton/voice-dictate-ios](https://github.com/chernov-anton/voice-dictate-ios) | Hold-to-talk, private APIs, sideload only | MIT |
| [nervouna/InkFlow](https://github.com/nervouna/InkFlow) | Keyboard latency and memory measurements | Apache 2.0 |
| [lucharo/voice2text](https://github.com/lucharo/voice2text) | Warm session plus opt-in in-keyboard, full typing keyboard | GPL v2 |
| [rabeea242/voice-keyboard](https://github.com/rabeea242/voice-keyboard) | Background session, web capture | GPL v3 |
| [IsaacThoman/pulpo](https://github.com/IsaacThoman/pulpo) | In-keyboard capture with server upload | Noncommercial |
| [KeyboardKit](https://github.com/KeyboardKit/KeyboardKit) | Commercial keyboard SDK with in-keyboard engine | Closed source |
| [openioswhisper](https://github.com/Jack-dev-tech/openioswhisper) | App Group and Darwin IPC | No licence file found |
| [notune/android_transcribe_app](https://github.com/notune/android_transcribe_app) | Android IME, RecognitionService, offline | Apache 2.0 |
| [EnviousWispr-Android](https://github.com/Envious-Labs-LLC/EnviousWispr-Android) | Closest open Wispr-style Android bubble | GPL v3 |

### Inferences
- [Inference] KeyboardKit could shorten building the typing keyboard, but adds a commercial dependency. Evaluate its autocorrect and price before writing your own.

### Gaps
- Code was inspected, not compiled or run. MIT repositories may still contain third-party code or model weights under other terms.

## What was read, and what remains unread

### Takeaway
Wispr's mobile behaviour and Apple's rules are now mostly first-hand. Google Play's policy and all visual detail are not.

### Cited Findings
- Read in full or for every mobile section on 1 January 2027: the iOS and Android help articles cited above, Wispr's changelog, App Review Guidelines 2.3, 2.5 and 4.4, and the KeyboardKit post. Apple and Android reference pages were read for the cited points only.
- Only skimmed: iOS Notes, Android account switching, fake-app warning, review prompt, desktop-oriented shared articles.
- Not read: the iPhone Notetaker articles (meeting feature).
- Needs JavaScript, so unreadable with curl: [Apple forum 843118](https://developer.apple.com/forums/thread/843118).
- Still [SS]: [Play accessibility policy](https://support.google.com/googleplay/android-developer/answer/10964491?hl=en), Apple forum threads 120038 and 826851, TechCrunch, Yahoo Tech, App Store reviews, Trustpilot, Superwhisper.

### Inferences
- [Inference] The Play accessibility policy is now the most valuable unread page, because it decides whether the Android design can ship.

### Gaps
- Hands-on testing on a real iPhone (iOS 27.2) and an Android 17 device is still needed for visual detail, latency, hidden-keyboard recording and mic-start behaviour.
