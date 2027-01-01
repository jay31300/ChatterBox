# Wispr Flow desktop user experience: interaction specification (Mac and Windows)

Researched 1 January 2027, second pass. About 50 help-centre articles, the what's-new page and seven wisprflow.ai pages were read directly.

Labels: [Official docs, read 1 Jan 2027] = help centre article read in full or nearly so. [Official site, read 1 Jan 2027] = wisprflow.ai page read. [Review/video observation] = third party. [Page read] = I read that third-party source. [Search summary, page not read] = seen only through a search engine. [Inference] = mine. In tables, every row is [Official docs, read 1 Jan 2027] unless its source column says otherwise. Messages in quotation marks are the documented wording; write your own for an independent product.

**Clean-room caution:** pill measurements come from issue and pull-request prose in an unofficial Linux port that patches Wispr's own build. Use only those observed dimensions. Do not open its code. Since 16 December 2026 there is also an official Linux app, which is a separate thing.

## Corrections after direct reading

**Errors in the first pass, now fixed**

| First pass said | The pages say | Source |
|---|---|---|
| Windows push to talk: conflict between Caps Lock and Ctrl+Win | New Windows users get Caps Lock. Ctrl+Win is offered as the alternative. A few articles still show only Ctrl+Win | [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free), [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows), [What is Flow](https://docs.wisprflow.ai/articles/2772472373-what-is-flow), [IDEs](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides) |
| The bar has X and check mark during any dictation | Plain push to talk has no stop or cancel button on the bar. Only hands-free does | [First dictation](https://docs.wisprflow.ai/articles/6409258247-starting-your-first-dictation) |
| No stop sound documented | There are start, stop, paste, hands-free lock, success, achievement, alert and error sounds, under one switch | [Discreet use](https://docs.wisprflow.ai/articles/9192039587-using-wispr-flow-discreetly-microphone-guide), [Notifications](https://docs.wisprflow.ai/articles/2250194357-customize-notification-preferences-by-category) |
| The globe button was unexplained; no quick language switch | The bar has had a language picker on hover since 31 March 2026, which is almost certainly the globe ([Inference]) | [What's new](https://wisprflow.ai/whats-new), [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop) |
| Switching apps can split one dictation across fields | That warning is in the Android section only. On desktop, text goes to whichever field is focused at insertion | [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation), [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts) |
| Orange failed rows with one-tap Retry, June 2026 | That was iOS v1.62, not desktop | [What's new](https://wisprflow.ai/whats-new) |
| v1.6.675 brought the live double-tap hint | It was v1.6.580 on 21 August 2026 | [What's new](https://wisprflow.ai/whats-new) |
| Notetaker on Windows: three possible dates | 15 September 2026 | [Notetaker on Windows](https://wisprflow.ai/post/notetaker-on-windows), [What's new](https://wisprflow.ai/whats-new) |
| Scratchpad sync separated on 2 October | 28 September 2026 | [What's new](https://wisprflow.ai/whats-new) |
| Previous session cap about 6 minutes | Official wording is four times the previous limit, so about 5 minutes | [What's new](https://wisprflow.ai/whats-new) |
| Transform length limit 1,000 or 3,000 words | 1 to 3,000 words | [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) |
| Copy last transcript may have no default | Ctrl+Cmd+C and Alt+Shift+X are defaults | [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts), [Terminals](https://docs.wisprflow.ai/articles/6478598909-using-flow-with-linux-wsl-and-terminal-applications) |
| Undo of an insertion with Cmd/Ctrl+Z as a Flow feature | Not in the current desktop article. Presumably the target app's own undo ([Inference]) | [Smart Formatting](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack) |

**Conflicts that remain inside the official pages**
- Dictating while the last one is processing: one page says the new recording waits its turn and then pastes ([Accuracy and limits](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations)); two others say new attempts are rejected, not queued ([No Model Available](https://docs.wisprflow.ai/articles/3155947051-troubleshooting-guide-for-no-model-available-error), [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation)). Test it.
- Mixing languages in one sentence: the set-up guide invites it ([Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide)); the accuracy page says one language is recorded per dictation and mixed speech is less reliable ([Accuracy and limits](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations)).
- Formatting controls: one page names None, Light and Medium ([Auto Cleanup](https://docs.wisprflow.ai/articles/4283510616-auto-cleanup-control-how-much-flow-edits-your-dictation-beta)); another still describes "Apply AI formatting", "Casual messaging" and "All lowercase" ([Smart Formatting](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack)).
- Mac clipboard restoration: pages agree on text, rich text, links and one image. File references are restored, file contents are not ([Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts)).

## Hotkeys: defaults, gestures, customisation rules and limits

### Takeaway
Hold to talk, double-tap within 0.5 s to lock hands-free, Esc to cancel, and a paste-last key as the safety net. Mac default is Fn. New Windows installs use Caps Lock, with Ctrl+Win offered. Most of the polish is in the edge cases: accidental taps, extra keys, stuck keys and clear rejection messages.

### Cited Findings

**Default bindings**

| Action | Mac | Windows | Notes | Source |
|---|---|---|---|---|
| Push to talk | Fn; Ctrl+Opt without an Apple Fn key | Caps Lock (Ctrl+Win offered) | Must keep a binding | [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free), [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows), [What is Flow](https://docs.wisprflow.ai/articles/2772472373-what-is-flow) |
| Hands-free toggle | Fn+Space; Ctrl+Opt+Space without Fn | Ctrl+Win+Space | May be deleted and stays deleted; double-tap still works | [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free), [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts) |
| Command Mode | Fn+Ctrl; Cmd+Ctrl+Opt without Fn | Ctrl+Win+Alt | Off by default | [Command Mode](https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode) |
| Paste last transcript | Cmd+Ctrl+V | Shift+Alt+Z | Fires when all keys are released | [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts), [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi) |
| Copy last transcript | Cmd+Ctrl+C | Shift+Alt+X | Fires on press; plain text | [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts), [Terminals](https://docs.wisprflow.ai/articles/6478598909-using-flow-with-linux-wsl-and-terminal-applications) |
| Cancel | Esc | Esc | One binding, replaceable | [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts) |
| Open Scratchpad | Opt+S | Win+Alt+S | Only if enabled and the keys are free | [Scratchpad](https://docs.wisprflow.ai/articles/9618237082-using-the-scratchpad-to-save-and-edit-notes) |
| Transforms: Polish, Prompt Engineer, view changes | Opt+1, Opt+2, Opt+O | Win+Alt+1, +2, +O | Assigned on first opening the Transforms page | [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) |
| Start or join Notetaker | Opt+M | Win+Alt+M | Three quick presses of the dictation key also do this (on by default) | [Notetaker settings](https://docs.wisprflow.ai/articles/9319084321-notetaker-settings-explained-beta) |
| Press Enter (remaps Enter) | none | none | | [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts) |

**Gestures and timings**
- [Official docs, read 1 Jan 2027] Hold, speak, release to insert. Recording starts on press. [First dictation](https://docs.wisprflow.ai/articles/6409258247-starting-your-first-dictation), [Logitech buttons](https://docs.wisprflow.ai/articles/1078330210-fix-logitech-mx-master-logi-options-mouse-buttons-not-working-as-a-flow-shortcut)
- [Official docs, read 1 Jan 2027] A hold under 0.5 s pastes nothing. Flow keeps the session alive for a further 0.5 s in case a second press arrives, then cancels. A second press in that window locks hands-free; a third cancels silently. [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts), [Logitech buttons](https://docs.wisprflow.ai/articles/1078330210-fix-logitech-mx-master-logi-options-mouse-buttons-not-working-as-a-flow-shortcut), [Secure Input](https://docs.wisprflow.ai/articles/8841649969-Fix-Flow-shortcuts-blocked-by-macOS-Secure-Keyboard-Entry-/-Secure-Event-Input)
- [Official docs, read 1 Jan 2027] Stop hands-free with one press of either shortcut, or the stop control. Stopping within 0.5 s of starting cancels. [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free)
- [Official docs, read 1 Jan 2027] Clicking the resting bar starts hands-free. [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows)
- [Official docs, read 1 Jan 2027] Releasing before the microphone is live cancels even after a longer hold. The start sound plays only once the microphone is really recording, so sound plus moving waveform means "speak now". [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts), [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows)
- [Official docs, read 1 Jan 2027] Extra keys cancel only during the first second, and only when the held keys include a whole recognised shortcut but match no Flow action. If they match another Flow shortcut, that action runs instead. Volume and mute keys never cancel. On Mac, Fn with arrows, Home, End, Page Up/Down, Delete or F1 to F12 cancels silently. [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts)
- [Official docs, read 1 Jan 2027] On Mac, Esc is withheld from other apps only during dictation. On Windows, Esc still reaches the focused app. Ctrl+Win suppresses Start while held. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts)
- [Official docs, read 1 Jan 2027] Keys that appear stuck are released automatically after about 10 to 15 s. Held modifier shortcuts are exempt during dictation. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts)
- [Official docs, read 1 Jan 2027] Pressing the shortcut three times quickly dismisses a transcript still being processed. [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation)
- [Official docs, read 1 Jan 2027] With macOS Secure Input active, key-based shortcuts such as Fn+Space and Esc fail, but modifier-only holds and double-taps still work. [Secure Input](https://docs.wisprflow.ai/articles/8841649969-Fix-Flow-shortcuts-blocked-by-macOS-Secure-Keyboard-Entry-/-Secure-Event-Input)
- [Official docs, read 1 Jan 2027] Until set-up finishes, the shortcut works only on its practice screens. [Flow hit a snag](https://docs.wisprflow.ai/articles/4064529186-flow-hit-a-snag-before-setup-finishes)

**Teaching messages** (beside the bar, 6 s; they belong to the Suggestions category, so users can turn them off)
- [Official docs, read 1 Jan 2027] "Dictation cancelled" with "Another key was pressed while starting. Hold only {shortcut} to dictate." No buttons, no sound, at most once a minute. [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts)
- [Official docs, read 1 Jan 2027] "Don't tap. Hold down {shortcut}." or "Hold down {shortcut} while speaking, release to see text." At most twice a day, and never again after 50,000 lifetime words. [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows), [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts)
- [Official docs, read 1 Jan 2027] After Esc or X: "Transcript cancelled" with Undo for about 3 s, or a larger card with Undo and Open History for about 8 s (three times ever, once a day). Undo re-transcribes the saved audio and pastes it. [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts), [20-minute sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes)

**Customisation rules**
- [Official docs, read 1 Jan 2027] Open from menu bar or tray > Shortcuts, Settings > General > Shortcuts > Change, or Help > Shortcuts. Bindings are per device and do not sync. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts), [Sync](https://docs.wisprflow.ai/articles/5284722493-sync-flow-across-your-devices)
- [Official docs, read 1 Jan 2027] Changes apply at once, with no Save. Keyboard bindings save on release, mouse bindings on press. Capture ends at the first key release, so a modifier released early can be saved alone. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts)
- [Official docs, read 1 Jan 2027] Up to four bindings per action, one for Cancel. Three keys at most. A modifier or supported mouse button is required. Caps Lock is the only other key accepted alone, for Push to talk and Hands-free. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts)
- [Official docs, read 1 Jan 2027] Rejections are checked in a fixed order and only the first is shown: not allowed, already in use, needs a modifier or mouse button, more than three keys, both sides of one modifier. The old binding is kept. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts)
- [Official docs, read 1 Jan 2027] Mac reserves common Cmd editing and app shortcuts, Cmd+Shift screenshots, Ctrl+A/E/K, Ctrl+arrows and Fn+F11/F12. Windows reserves standalone Ctrl, main Win+letter shortcuts, Ctrl editing shortcuts, Alt+Tab/F4, F5, F11, Home, End and Print Screen. The full lists are on the page. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts)
- [Official docs, read 1 Jan 2027] Mouse: middle click and buttons 4 and 5 on Windows; buttons 4 to 10 on Mac. Left and right click, Magic Mouse and trackpads are excluded. A bound button no longer reaches other apps. Logitech MX buttons need remapping in Logi Options+, and Flow can show a walkthrough. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts), [Logitech buttons](https://docs.wisprflow.ai/articles/1078330210-fix-logitech-mx-master-logi-options-mouse-buttons-not-working-as-a-flow-shortcut)
- [Official docs, read 1 Jan 2027] Push to talk, Command Mode, Paste last, Copy last and Cancel must keep one binding. Reset restores everything with no confirmation or undo. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts)
- [Official site, read 1 Jan 2027] The shortcut editor has shown a live double-tap hint built from the user's own keys, and a Done button, since v1.6.580. [What's new](https://wisprflow.ai/whats-new)

**Changed since May 2026**
- Caps Lock was listed as unsupported in May and is now the Windows default. [May 2026 snapshot](https://cdn.jsdelivr.net/npm/@agent-native/core@0.124.6/corpus/templates/clips/desktop/design-refs/wispr-ux.md) [Page read], [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts)
- Transform shortcuts moved from Fn+P and Fn+D to Opt+1 and Opt+O. [May 2026 snapshot](https://cdn.jsdelivr.net/npm/@agent-native/core@0.124.6/corpus/templates/clips/desktop/design-refs/wispr-ux.md) [Page read], [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta)

### Inferences
- [Inference] Start capture on key-down, then classify the gesture: a 500 ms hold threshold plus a 500 ms grace window. Otherwise the first words are lost.
- [Inference] Copy the first-second rule and the "wait for the start sound" contract. They are what make modifier-only keys feel safe.
- [Inference] Recommended defaults: Fn on Mac; Caps Lock on Windows with Ctrl+Win offered, since that is where Wispr has ended up. It must swallow the Caps Lock toggle.

### Gaps
- How Windows users get capitals lock back once Caps Lock is bound: no alternative is described.

## The Flow Bar: position, size, states, waveform, sounds and hiding

### Takeaway
A tiny, persistent dark pill, bottom centre by default, dockable to the left or right edge, following the cursor's display. It shows level bars, a language picker on hover, cancel and stop in hands-free, and one notification card at a time. It measures about 48x14 at rest in the Linux port. Wispr does not publish sizes, colours or animation.

### Cited Findings

**Placement**
- [Official docs, read 1 Jan 2027] Drag any part of it, including buttons. An overlay shows bottom, left and right zones; there is no top zone and no free placement. It snaps to the nearest zone even if released outside one. Esc cancels. The edge is remembered. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop)
- [Official docs, read 1 Jan 2027] At the bottom it is centred horizontally; at the sides it is centred vertically. On Mac it lands clear of the Dock; on Windows it avoids the taskbar. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop)
- [Official docs, read 1 Jan 2027] It follows the cursor's display, not the focused window. A full-screen app moves it to the bottom whatever edge is set. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop)
- [Official docs, read 1 Jan 2027] It can expand over the lock screen for dictation and notices. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop)
- [Official docs, read 1 Jan 2027] On Mac it hides briefly during Spaces or Dock transitions. A clipped or undersized bar corrects itself. Windows recovery after sleep can take up to a minute. [Flow Bar troubleshooting](https://docs.wisprflow.ai/articles/5002934560-why-is-the-wispr-bar-is-not-appearing-or-disappearing)
- [Official site, read 1 Jan 2027] Edge docking arrived 9 July 2026. [What's new](https://wisprflow.ai/whats-new) Before that, users complained it covered Gmail's send button and the Dock. [Digital Trends](https://www.digitaltrends.com/computing/wispr-flow-asked-its-haters-what-was-wrong-and-more-than-700-people-answered/) [Search summary, page not read]

**Measured sizes** (Linux port, logical pixels as far as stated; Mac and Windows may differ)
- [Review/video observation] [Page read] About 48x14 at rest. [Linux helper PR 34](https://github.com/wispr-flow-linux/helper/pull/34) Largest indicator state 98x30; the hover globe and "Dictate" tooltip fit in a 200x110 box. [Linux port PR 67](https://github.com/wispr-flow-linux/wispr-flow-linux/pull/67) Active area in one recording case 123x42. [Linux port issue 177](https://github.com/wispr-flow-linux/wispr-flow-linux/issues/177)
- [Review/video observation] [Page read] The transparent host window is far larger: 440x320 in earlier builds, 512x614 in 1.6.1209 and 1.6.1264. [Linux port PR 67](https://github.com/wispr-flow-linux/wispr-flow-linux/pull/67), [Linux helper PR 34](https://github.com/wispr-flow-linux/helper/pull/34) Click-through depends on a 400 ms poll of the pixel under the cursor on non-Windows builds; Windows gets a shaped region. [Linux port issue 144](https://github.com/wispr-flow-linux/wispr-flow-linux/issues/144)

**States**

| State | What is documented | Source |
|---|---|---|
| Resting | Small pill. Click starts hands-free; drag; right-click menu while hovering | [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop), [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows) |
| Hover | Language picker with the selected languages; wand icon for Transforms; optional Scratchpad button; Notetaker record button; tooltips | [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop), [What's new](https://wisprflow.ai/whats-new), [Scratchpad](https://docs.wisprflow.ai/articles/9618237082-using-the-scratchpad-to-save-and-edit-notes), [Notetaker settings](https://docs.wisprflow.ai/articles/9319084321-notetaker-settings-explained-beta) |
| Opening microphone | Short wait, then start sound and live waveform. After 8 s: "Unable to access mic" with Restart App | [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows), [Mic troubleshooting](https://docs.wisprflow.ai/articles/4351452717-troubleshooting-mic-issues) |
| Recording, held | Live waveform, no buttons. Clicking the bar stops it | [First dictation](https://docs.wisprflow.ai/articles/6409258247-starting-your-first-dictation), [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts) |
| Recording, hands-free | Live waveform with cancel and stop. White bars, low in silence, higher with speech [Page read] | [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free); [Linux port issue 41](https://github.com/wispr-flow-linux/wispr-flow-linux/issues/41) |
| Processing | A separate state; its look on desktop is not documented (the spinner mentioned in the docs is iOS). Screen readers hear "Listening..." then "Processing..." | [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow) |
| Slow | After about 4 s: "Taking longer than usual..." plus reassurance that audio is saved, and "Don't show again". Not for commands or retries | [Slow or failed](https://docs.wisprflow.ai/articles/4984532368-fix-taking-longer-than-usual-and-transcription-errors), [Network errors](https://docs.wisprflow.ai/articles/3834764683-why-vpns-or-security-tools-can-block-wispr-flow) |
| Success | The pasted text and a paste sound | [Discreet use](https://docs.wisprflow.ai/articles/9192039587-using-wispr-flow-discreetly-microphone-guide) |
| After a transform | "See changes", with undo | [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) |
| No field | Card with the transcript and Copy; already on the clipboard | [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation) |
| Notetaker recording | Bar becomes visible even if hidden. Its body opens the meeting note; during dictation its controls act on the dictation | [Dictating in meetings](https://docs.wisprflow.ai/articles/8175153619-dictating-during-a-meeting-with-notetaker-beta), [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop) |
| Before set-up ends | Only cancel and confirm accept clicks | [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop) |

**Right-click menu**
- [Official docs, read 1 Jan 2027] Hide for 1 hour; Settings; Transcript history; Paste last transcript; Microphone submenu, including "Show other devices"; Transforms. Not available during dictation, processing or an error. Esc or an outside click closes it. Rows cannot be reached from the keyboard. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop), [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi), [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices), [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)

**Hiding**
- [Official docs, read 1 Jan 2027] Settings > System > "Show Flow Bar at all times" off hides the resting bar indefinitely; it still appears for dictation. The one-hour hide has an Undo and is described in Settings as "Hidden for one hour." The confirmation shows at most twice per user. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop)
- [Official docs, read 1 Jan 2027] While hidden at rest, clicks pass through but tooltips can still appear. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop)
- [Official docs, read 1 Jan 2027] Screen-capture exclusion is off by default and covers the bar only while a meeting is recorded. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop)

**Design intent, visuals and sound**
- [Official site, read 1 Jan 2027] Wispr says it put responsiveness ahead of visible feedback, with one small persistent bar to signal availability. [Design post](https://wisprflow.ai/post/designing-a-natural-and-useful-voice-interface)
- [Official site, read 1 Jan 2027] No live transcript, on purpose, although users said they wanted one: it pulls eyes to the text and makes people stop mid-sentence to correct it. [Product taste post](https://wisprflow.ai/post/hiring-for-product-taste)
- [Official docs, read 1 Jan 2027] One switch, "Dictation and notification sounds", on by default, covers every sound. [Discreet use](https://docs.wisprflow.ai/articles/9192039587-using-wispr-flow-discreetly-microphone-guide)
- [Official docs, read 1 Jan 2027] App zoom does not affect the bar. [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)
- [Review/video observation] [Search summary, page not read] An independent imitation used an 84x30 black capsule with ten centre-weighted white bars, a 38x10 idle sliver and a 64x22 hover size. [imitation PR 73](https://github.com/softmaxe/whisper/pull/73), [imitation PR 76](https://github.com/softmaxe/whisper/pull/76) It later dropped the idle pill. [imitation PR 117](https://github.com/softmaxe/whisper/pull/117) Their interpretation, not Wispr's specification.
- [Review/video observation] [Search summary, page not read] Design write-up: dark overlay, subtle waveform. [Abduzeedo](https://abduzeedo.com/wispr-flow-voice-dictation-app) A competitor's reviewer found the always-on bar distracting. [tl;dv (competitor)](https://tldv.io/blog/wispr-flow-notetaker-review/)

**Notifications**
- [Official docs, read 1 Jan 2027] Four optional categories, stored per computer: Suggestions, Announcements, Milestones, Team updates. Dictation feedback and errors cannot be muted this way. [Notifications](https://docs.wisprflow.ai/articles/2250194357-customize-notification-preferences-by-category)
- [Official docs, read 1 Jan 2027] One card at a time. Errors replace other cards; the rest are skipped, not queued. [Notifications](https://docs.wisprflow.ai/articles/2250194357-customize-notification-preferences-by-category)

### Inferences
- [Inference] The feel comes from restraint: one element, no transcript, text arrival as success. Spend effort on bars that track the voice honestly.
- [Inference] Prototype values, not Wispr facts except where sourced: rest 48x14, hover about 64x22, active about 98x30, size changes 120 to 180 ms ease-out, level updates at 30 to 60 fps, processing indicator only after about 250 ms.
- [Inference] Keep the overlay's hit area to what is visible, and ship edge docking from day one.

### Gaps
- Colours, corner radius, animation curves, bar count, sound files and the vertical layout when side-docked. These need a screen recording studied frame by frame.

## On release: latency, insertion, clipboard, focus, failure and session limits

### Takeaway
Release triggers a cloud round trip and a clipboard paste into whatever field is focused at that moment. Wispr's target is 700 ms. Text is meant never to be lost: failures go to a card, the clipboard and History, with audio kept 14 days.

### Cited Findings

**Latency**
- [Official site, read 1 Jan 2027] Target: full transcription and formatting within 700 ms of the end of speech, budgeted as under 200 ms speech model, under 200 ms language model and at most 200 ms network (September 2025). [Technical challenges](https://wisprflow.ai/post/technical-challenges) A later post says under a second. [Product taste post](https://wisprflow.ai/post/hiring-for-product-taste) Latency is down 30% since the start of 2026, per the July notes. [What's new](https://wisprflow.ai/whats-new)
- [Review/video observation] [Search summary, page not read] Spokenly (competitor): 1 to 2 s end to end. [Spokenly](https://spokenly.app/blog/wispr-flow-review) Willow (competitor): about 400 ms short, 900 ms average, 700 ms long. [Willow](https://willowvoice.com/blog/wispr-flow-worth-it-review) One review reports 8 to 10 s before the app was ready. [Mintavocado](https://mintavocado.com/en/wispr-flow-my-complete-review-after-3-months-of-daily-use-2026/) Treat as rough.

**Insertion**
- [Official docs, read 1 Jan 2027] Inserts only into a focused editable field, using the clipboard and a paste. Mac needs Accessibility permission; Windows needs none. [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation), [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts)
- [Official docs, read 1 Jan 2027] Capitals, spacing and end punctuation adapt to the current line around the cursor, or to the selection. [Capitalisation](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it), [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness)
- [Official docs, read 1 Jan 2027] Dictating into one of Flow's own fields goes straight in. [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts)
- [Official docs, read 1 Jan 2027] Mac: with Finder in front and no text field, nothing is pasted and the transcript is copied. Spotlight, Raycast and Alfred panels still work. [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts)
- [Official docs, read 1 Jan 2027] Windows uses Shift+Insert in VS Code, Cursor, Windsurf and Devin, and Ctrl+V elsewhere. On Mac, long dictations into Claude Code and Codex are pasted in plain-text parts. [IDEs](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides)

**Clipboard**
- [Official docs, read 1 Jan 2027] Mac waits at most 1 s to save the old clipboard, then pastes regardless. It restores text, rich text, HTML, links, file references and one image. In slow apps the dictation can stay on the clipboard for about 7 s. Anything the user copies meanwhile is kept. [Accuracy and limits](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations), [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts)
- [Official docs, read 1 Jan 2027] Windows restores text, HTML and images, normally after about 0.5 s; about 3 s in Outlook, Word and WhatsApp, and longer in remote viewers (5 s on one page, 7 to 8 s on another). Copied files, RTF, PDF, CSV and audio are not restored. [Accuracy and limits](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations), [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts), [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi)
- [Official docs, read 1 Jan 2027] Dictations are kept out of Windows clipboard history and cloud clipboard, and marked as sensitive on Mac. [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi)
- [Official docs, read 1 Jan 2027] After a failed paste the old clipboard is not restored. [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation)

**No field, failed paste, changed focus**
- [Official docs, read 1 Jan 2027] No field: "Select a textbox first, then dictate" with transcript and Copy. It copies automatically, but only if the card is actually shown, and at most once per dictation. [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation), [Terminals](https://docs.wisprflow.ai/articles/6478598909-using-flow-with-linux-wsl-and-terminal-applications)
- [Official docs, read 1 Jan 2027] Empty result: "Click a textbox and use {shortcut} to paste". Nothing is copied. [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation)
- [Official docs, read 1 Jan 2027] Windows app running as administrator: "Update admin settings to paste!" for 6 s, silent, no button. It can appear even when the text landed. [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi), [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts)
- [Official docs, read 1 Jan 2027] If Flow has already sent the paste key it does not retry, to avoid inserting twice. [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi)
- [Official docs, read 1 Jan 2027] No direct paste into WSL, Linux VMs or SSH windows; use Paste last. [Terminals](https://docs.wisprflow.ai/articles/6478598909-using-flow-with-linux-wsl-and-terminal-applications) Remote desktops need clipboard sharing and get no surrounding-text formatting. [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi)
- [Official docs, read 1 Jan 2027] Changing focus during dictation can send the text elsewhere. [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts)

**Session length**
- [Official docs, read 1 Jan 2027] 20 minutes. At 19 a sound plays with "You have <1 minute left before you reach the 20 minute limit!" for about 3 s. At 20 it stops, transcribes and shows "Transcription session ended." with Recover text for about 10 s. [20-minute sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes)
- [Official docs, read 1 Jan 2027] Very long recordings can take up to five minutes to finish. [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation)

**Timing table for an independent build**

| Event | Value | Source |
|---|---|---|
| Hold threshold; double-tap grace; hands-free early-stop window | 0.5 s each | [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts), [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free) |
| Extra-key cancel window | first 1 s | [Why cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts) |
| End of speech to text | 0.7 s target | [Technical challenges](https://wisprflow.ai/post/technical-challenges) [Official site] |
| Slow notice | about 4 s | [Slow or failed](https://docs.wisprflow.ai/articles/4984532368-fix-taking-longer-than-usual-and-transcription-errors) |
| Microphone will not open | 8 s | [Mic troubleshooting](https://docs.wisprflow.ai/articles/4351452717-troubleshooting-mic-issues) |
| Silent from the start | 6 s, stronger at 15 s | [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices), [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows) |
| Stalled session cancelled | 35 s | [20-minute sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes), [Slow or failed](https://docs.wisprflow.ai/articles/4984532368-fix-taking-longer-than-usual-and-transcription-errors) |
| Warning, stop, hard stop | 19, 20 and 21 min | [20-minute sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes) |
| Audio kept for retry and playback | 14 days | [Retry](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions) |
| Inline Retry shown | failed or empty recordings of 5 s or more | [Retry](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions) |
| Dismissed audio not saved | under 0.5 s | [Network errors](https://docs.wisprflow.ai/articles/3834764683-why-vpns-or-security-tools-can-block-wispr-flow) |
| Hub toasts | about 3 s | [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow) |

**Free plan interruption**
- [Official docs, read 1 Jan 2027] Desktop default 2,000 words a week soft limit (daily warning) and 5,000 hard cap, which blocks new dictations. A running dictation is never cut off. Allowances vary by account. The week resets on Sunday at 23:45 UTC. [Free weekly limit](https://docs.wisprflow.ai/articles/4760791189-free-tier-weekly-word-cap-and-bonus-words-remove-desktop-trial-experiment)

### Inferences
- [Inference] Capture the target app at key-down, insert once, and show the card if focus has moved. Flow pastes into current focus, so this would be safer than the original.
- [Inference] Copy the fallback order: insert, then card plus clipboard, then History plus audio.
- [Inference] Restore the clipboard by waiting for the target app to read it, with per-app time limits, as Flow does.

### Gaps
- What happens on desktop when inserting into a password field. Context capture excludes such fields, but dictation still runs. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness)
- No independent, non-competitor latency measurements.

## The main window (Hub): navigation, history, stats, dictionary, snippets, style, Scratchpad and settings

### Takeaway
A sidebar app. Dictation (also called Home) comes first, then feature pages, with Settings and Help at the bottom. History is the recovery centre. The exact order of the middle pages is not documented.

### Cited Findings

**Navigation**
- [Official docs, read 1 Jan 2027] Pages: Dictation/Home, Insights, Style, Dictionary, Snippets, Transforms, Scratchpad, Notetaker, Memory. Header: toggle sidebar, Notifications, Account. Settings and Help at the bottom. [Navigating the app](https://docs.wisprflow.ai/articles/5096240724-navigating-the-wispr-flow-app-desktop-ios-and-android), [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)
- [Official docs, read 1 Jan 2027] Opt/Alt+Up and Down moves between pages; Cmd/Ctrl+[ and ] go back and forward; Cmd/Ctrl+/ opens contact. [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)
- [Official docs, read 1 Jan 2027] Closing the window only hides it; Flow stays in the menu bar or tray. [Quit and reopen](https://docs.wisprflow.ai/articles/7492559320-quit-and-relaunch-wispr-flow)
- [Official site, read 1 Jan 2027] Dark, Light (default) and System themes since 19 October 2026. [What's new](https://wisprflow.ai/whats-new) [Official docs, read 1 Jan 2027] Zoom 80% to 150%. [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)

**Home and history**
- [Official docs, read 1 Jan 2027] Grouped by date, searchable. Clicking a successful row copies it. Hover shows copy, play audio and a flag for feedback. The menu has Undo/Redo AI edit, Retry transcript, Extract audio (WAV) and Delete. [Navigating the app](https://docs.wisprflow.ai/articles/5096240724-navigating-the-wispr-flow-app-desktop-ios-and-android), [Retry](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions), [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices), [Delete history](https://docs.wisprflow.ai/articles/4465314211-delete-transcripts-and-history-in-wispr-flow)
- [Official docs, read 1 Jan 2027] Keyboard: arrows or J/K to move, Enter to copy or retry, Cmd/Ctrl+F or / to search. [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)
- [Official docs, read 1 Jan 2027] Delete asks for confirmation and has no undo. [Delete history](https://docs.wisprflow.ai/articles/4465314211-delete-transcripts-and-history-in-wispr-flow)
- [Official docs, read 1 Jan 2027] Dictation history stays on the device where it was recorded. [Sync](https://docs.wisprflow.ai/articles/5284722493-sync-flow-across-your-devices)

**Insights**
- [Official site, read 1 Jan 2027] Since 15 December 2026 a single page, "Your Flow": streak, words, speed compared with typing, apps, voice profile, notes recorded and one-click sharing. [What's new](https://wisprflow.ai/whats-new)
- [Official docs, read 1 Jan 2027] Words per minute excludes silence. A streak counts days with dictated words or a finished meeting. Heatmap bands: 0, 1 to 249, 250 to 499, 500 to 749, 750 and over. Signing out clears saved stats. [Usage](https://docs.wisprflow.ai/articles/8760230576-your-usage-tab-track-your-dictation-stats-in-wispr-flow), [Delete history](https://docs.wisprflow.ai/articles/4465314211-delete-transcripts-and-history-in-wispr-flow)

**Dictionary and snippets**
- [Official docs, read 1 Jan 2027] Dictionary words can be starred, added automatically from corrections (marked with a sparkle), or set as misspelling to correction. Fields stop at 60 characters. [Dictionary](https://docs.wisprflow.ai/articles/4052411709-teach-flow-your-words-with-the-dictionary), [View dictionary and snippets](https://docs.wisprflow.ai/articles/9639977157-view-shared-dictionary-words-and-snippets-in-the-admin-portal)
- [Official docs, read 1 Jan 2027] Snippets: 60-character trigger, 4,000-character expansion, matched whether spoken alone or inside a sentence, longest trigger wins. Static text only, now with bold, italics, lists and links. [Snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets)
- [Official docs, read 1 Jan 2027] Only the 200 most recently edited entries of each list apply; a snippet trigger spoken alone always works. [View dictionary and snippets](https://docs.wisprflow.ai/articles/9639977157-view-shared-dictionary-words-and-snippets-in-the-admin-portal), [Snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets)
- [Official docs, read 1 Jan 2027] Import: CSV for dictionary, JSON for snippets, 3 MB and 1,000 entries per file, with preview and duplicate count. [Bulk import](https://docs.wisprflow.ai/articles/8955301725-how-do-i-bulk-import-for-dictionary-and-snippets)

**Style, Auto Cleanup and context**
- [Official docs, read 1 Jan 2027] Auto Cleanup: None, Light (default), Medium. [Auto Cleanup](https://docs.wisprflow.ai/articles/4283510616-auto-cleanup-control-how-much-flow-edits-your-dictation-beta) [Official site, read 1 Jan 2027] It launched on 24 April 2026 with four levels. [What's new](https://wisprflow.ai/whats-new)
- [Official docs, read 1 Jan 2027] Styles are English only on desktop, for Personal, Work, Email and Other, all Formal by default. Casual drops the final period up to 10 sentences; Very casual nearly always; with no style set, messaging apps drop it for one or two sentences. [Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles), [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness)
- [Official docs, read 1 Jan 2027] Context Awareness is on by default and reads limited nearby text. With it off, Flow still reads around the cursor, on the device only, to match capitals and spacing. Screenshots are a separate option, off by default. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness)
- [Official docs, read 1 Jan 2027] Spoken corrections such as "actually" or "scratch that" remove the abandoned phrase. Spoken "new line" and "new paragraph" work whatever the formatting setting. [Smart Formatting](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack)

**Transforms, Command Mode, Scratchpad**
- [Official docs, read 1 Jan 2027] Transforms: 1 to 3,000 words, up to eight custom. With nothing selected they use the text box or a dictation from the last 60 s. An option applies one automatically after each dictation. [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta)
- [Official docs, read 1 Jan 2027] Command Mode: off by default, paid or trial. Edits the selection by voice; questions open Perplexity. With no field, the result goes to a notification and the clipboard. [Command Mode](https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode)
- [Official docs, read 1 Jan 2027] Scratchpad: floating notes window, five tabs, 50 versions, saves after 2 s without typing. Tapping its shortcut shows or hides it; holding it dictates into a new tab. [Scratchpad](https://docs.wisprflow.ai/articles/9618237082-using-the-scratchpad-to-save-and-edit-notes)

**Settings tree**

| Page | Settings | Source |
|---|---|---|
| General | Shortcuts; Microphone (with Edit Ranking); My languages; Theme; Zoom; App language (English, German, Spanish, Italian, Portuguese) | [Navigating the app](https://docs.wisprflow.ai/articles/5096240724-navigating-the-wispr-flow-app-desktop-ios-and-android), [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices), [Accessibility](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow), [What's new](https://wisprflow.ai/whats-new) |
| System > App settings | Launch app at login; Show Flow Bar at all times; Show app in dock (Mac) | [Windows install](https://docs.wisprflow.ai/articles/9633655004-installing-wispr-flow-on-windows-what-to-expect-from-the-downloadable-installer), [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop), [Navigating the app](https://docs.wisprflow.ai/articles/5096240724-navigating-the-wispr-flow-app-desktop-ios-and-android) |
| System > Sound | Dictation and notification sounds; mute audio while dictating | [Discreet use](https://docs.wisprflow.ai/articles/9192039587-using-wispr-flow-discreetly-microphone-guide), [Auto-mute](https://docs.wisprflow.ai/articles/7231650589-auto-mute-music-while-dictating-on-macos-how-audio-detection-works) |
| System > other | Notification categories; Scratchpad opening behaviour; Data > Reset app | [Notifications](https://docs.wisprflow.ai/articles/2250194357-customize-notification-preferences-by-category), [Scratchpad](https://docs.wisprflow.ai/articles/9618237082-using-the-scratchpad-to-save-and-edit-notes), [Quit and reopen](https://docs.wisprflow.ai/articles/7492559320-quit-and-relaunch-wispr-flow) |
| Vibe coding | Variable recognition; file tagging in chat | [IDEs](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides) |
| Notetaker | Call detection (on); auto-start (off); stop at call end (on); 30 min to 3 h (2 h default); triple tap (on); live transcript (on); screen-capture exclusion (off); sharing | [Notetaker settings](https://docs.wisprflow.ai/articles/9319084321-notetaker-settings-explained-beta) |
| Connectors; MCP | Calendars and Slack; assistant access | [Product-aware onboarding](https://docs.wisprflow.ai/articles/5926242953-product-aware-onboarding-choosing-dictation-notetaker-or-both-macos) |
| Experimental (paid or trial) | Command Mode; Pause music; Press Enter command; others | [Command Mode](https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode), [Auto-mute](https://docs.wisprflow.ai/articles/7231650589-auto-mute-music-while-dictating-on-macos-how-audio-detection-works) |
| Account; Team; Plans and Billing | Name, sign out, delete; team; subscription | [Navigating the app](https://docs.wisprflow.ai/articles/5096240724-navigating-the-wispr-flow-app-desktop-ios-and-android) |
| Data and Privacy | Improve the model for everyone; Dictation cloud storage; Context awareness; local storage (keep, 24 hours, never); delete and download data | [Data settings](https://docs.wisprflow.ai/articles/9609615338-private-cloud-sync-and-data-sharing-preferences-in-wispr-flow), [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness), [Delete history](https://docs.wisprflow.ai/articles/4465314211-delete-transcripts-and-history-in-wispr-flow) |

**Onboarding**
- [Official docs, read 1 Jan 2027] Browser sign-in; set-up questions; choose Dictation, Notetaker or both; privacy choice; permissions; microphone test ("Do you see the bars light up?"); shortcut test; languages; practice dictation. It resumes at the first unfinished step. [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide), [Product-aware onboarding](https://docs.wisprflow.ai/articles/5926242953-product-aware-onboarding-choosing-dictation-notetaker-or-both-macos)
- [Review/video observation] [Page read] In May 2026 users practised in simulated Gmail and Notion screens. [May 2026 snapshot](https://cdn.jsdelivr.net/npm/@agent-native/core@0.124.6/corpus/templates/clips/desktop/design-refs/wispr-ux.md)

### Inferences
- [Inference] A faithful first version needs Home/history, Dictionary, Snippets, Style and Settings. Insights, Transforms and Scratchpad can wait.
- [Inference] Keep settings search, click-to-copy rows, audio playback and per-row Undo AI edit: cheap, and they build trust.

### Gaps
- Sidebar order, layout measurements and typography.

## Microphone, whisper mode, music muting, languages, menu bar/tray and launch at login

### Takeaway
Few controls, mostly automatic. Microphones are ranked rather than simply chosen. Whispering is a microphone technique, not a switch.

### Cited Findings
- [Official docs, read 1 Jan 2027] Flow uses the highest-ranked connected microphone, then the built-in one, then Auto-detect. Picking one moves it to the top of those connected. A new higher-ranked device takes effect from the next dictation. [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices)
- [Official docs, read 1 Jan 2027] A newly connected microphone prompts Switch or Don't Switch. Virtual inputs sit behind "Show other devices". AirPods trigger a warning at most hourly. [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices)
- [Official docs, read 1 Jan 2027] With a Mac lid closed, the built-in microphone is disabled and marked "Laptop lid is closed". Windows has no lid handling. [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices)
- [Official docs, read 1 Jan 2027] Opening the microphone test ends a running dictation. [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices)
- [Official site, read 1 Jan 2027] Wispr's "whispering mode" page only tells users to pick a close podium microphone and speak about 1 cm away. [Whispering](https://wisprflow.ai/workflow/whispering-in-an-open-office) No toggle appears in the current docs; the May snapshot listed one. [May 2026 snapshot](https://cdn.jsdelivr.net/npm/@agent-native/core@0.124.6/corpus/templates/clips/desktop/design-refs/wispr-ux.md) [Page read]
- [Official docs, read 1 Jan 2027] Muting other audio is off by default on Mac (whole output device) and on by default on Windows (per app). It restores on finish, cancel or lost connection. Pause music is a separate experimental option. No fade is documented. [Auto-mute](https://docs.wisprflow.ai/articles/7231650589-auto-mute-music-while-dictating-on-macos-how-audio-detection-works)
- [Official docs, read 1 Jan 2027] Languages: Auto-detect or a chosen list, more than 100 in all, one recorded per dictation. Variants such as English, British and Canadian exclude each other. Hinglish must be chosen explicitly. [Wrong language](https://docs.wisprflow.ai/articles/5899191431-flow-is-transcribing-in-the-wrong-language), [Accuracy and limits](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations)
- [Official docs, read 1 Jan 2027] After 10 or more dictations of at least five words in a language within 7 days, making up at least 25% of all dictations, Flow can add it, with Undo. [Languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages)
- [Official docs, read 1 Jan 2027] Menu bar or tray: Open, Shortcuts, Microphone, Paste last transcript, check for or install updates, support, Quit. On Windows a left click opens Flow and a right click opens the menu. [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts), [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices), [Updates wait](https://docs.wisprflow.ai/articles/2363354003-why-wispr-flow-waits-to-install-updates-while-you-re-using-it), [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi), [Quit and reopen](https://docs.wisprflow.ai/articles/7492559320-quit-and-relaunch-wispr-flow)
- [Official docs, read 1 Jan 2027] Windows enables launch at login on first launch without asking, and then starts quietly in the tray. [Windows install](https://docs.wisprflow.ai/articles/9633655004-installing-wispr-flow-on-windows-what-to-expect-from-the-downloadable-installer)
- [Official docs, read 1 Jan 2027] Updates download in the background and install at least 20 minutes after the last dictation, never during one. After about 3 hours of waiting, a dialog offers Restart now or Later. [Updates wait](https://docs.wisprflow.ai/articles/2363354003-why-wispr-flow-waits-to-install-updates-while-you-re-using-it)

### Inferences
- [Inference] Mute media apps, never communication apps, and use the same default on both platforms.
- [Inference] Ask before enabling launch at login. Copy the update rules.

### Gaps
- Mac default for launch at login.

## Retry, undo AI edit, history recovery, error messages and offline behaviour

### Takeaway
Flow is cloud-only, but desktop keeps recording when the connection looks bad and holds the audio for retry. Almost every lossy moment has a route back; deleting a transcript does not.

### Cited Findings
- [Official docs, read 1 Jan 2027] Recover is offered for dismissed or interrupted recordings of any length; Retry for failed or empty ones of 5 s or more. Both need audio under 14 days old. [Retry](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions), [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi)
- [Official docs, read 1 Jan 2027] Retry in History never pastes and is all or nothing: a failed retry leaves the old text and audio alone. Retry, Undo, Insert and Recover text on cards do paste into the focused field. [20-minute sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes), [Retry](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions)
- [Official docs, read 1 Jan 2027] Undo AI edit restores the original words without re-transcribing; Redo reverses it. [Smart Formatting](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack)
- [Official docs, read 1 Jan 2027] "Is your internet connected?" is advisory and does not stop recording. [Network errors](https://docs.wisprflow.ai/articles/3834764683-why-vpns-or-security-tools-can-block-wispr-flow)
- [Official docs, read 1 Jan 2027] Quitting mid-dictation tries to save the audio, with Recover offered in History next time. If Flow's window crashes, it reloads and the captured audio is still transcribed. [Quit and reopen](https://docs.wisprflow.ai/articles/7492559320-quit-and-relaunch-wispr-flow)
- [Official docs, read 1 Jan 2027] If local storage is set to never, History shows "History disabled" and nothing can be recovered. [Delete history](https://docs.wisprflow.ai/articles/4465314211-delete-transcripts-and-history-in-wispr-flow), [Remote desktops](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi)
- [Official docs, read 1 Jan 2027] Service incidents show an orange or red banner on Home. A card can also appear after dictations slower than 3 s during an incident, at most hourly. [Service alerts](https://docs.wisprflow.ai/articles/8923966034-service-status-alerts-incident-banners-and-slow-dictation-notifications)

**Message catalogue**

| Situation | Text | Action offered | Source |
|---|---|---|---|
| Transcription failed | "Something's not right" | Retry, Open History | [Slow or failed](https://docs.wisprflow.ai/articles/4984532368-fix-taking-longer-than-usual-and-transcription-errors), [No Model Available](https://docs.wisprflow.ai/articles/3155947051-troubleshooting-guide-for-no-model-available-error) |
| Previous still running | "Flow was processing your last transcript" | Cancel | [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows), [No Model Available](https://docs.wisprflow.ai/articles/3155947051-troubleshooting-guide-for-no-model-available-error) |
| Silent from the start | "No audio received" | Contact us | [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices) |
| Nothing heard on release | "We couldn't hear you" / "Is your microphone muted?" | Select microphone, Troubleshoot | [Mic troubleshooting](https://docs.wisprflow.ai/articles/4351452717-troubleshooting-mic-issues) |
| Microphone unplugged | "Microphone disconnected" | Insert | [Microphone](https://docs.wisprflow.ai/articles/8884408990-connect-and-set-up-external-audio-devices) |
| Microphone slow to open | "Unable to access mic" | Restart App | [Mic troubleshooting](https://docs.wisprflow.ai/articles/4351452717-troubleshooting-mic-issues) |
| Permission off | "Microphone Permission Required" (Mac) / "Microphone access is disabled" (Windows) | Grant Permission / Open Settings | [No Model Available](https://docs.wisprflow.ai/articles/3155947051-troubleshooting-guide-for-no-model-available-error) |
| Network | "Is your internet connected?" | none | [Network errors](https://docs.wisprflow.ai/articles/3834764683-why-vpns-or-security-tools-can-block-wispr-flow) |
| Partial formatting | "Formatting may be missing. Tap to retry" | whole card | [20-minute sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes) |
| Retry problems | "Retry failed. Please try again." / "Cannot retry while dictating." | none | [Retry](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions) |
| Damaged installation | "Shortcuts and dictation are unavailable" | Reinstall Flow | [Reset and restart](https://docs.wisprflow.ai/articles/2999006910-reset-and-restart-the-wispr-flow-app) |
| Start-up stuck for 20 s | "Flow hit a snag" | Restart Flow | [Flow hit a snag](https://docs.wisprflow.ai/articles/4064529186-flow-hit-a-snag-before-setup-finishes) |

### Inferences
- [Inference] Offline is Flow's clearest structural weakness; a local fallback model would beat it.
- [Inference] Write original wording on the same pattern: plain cause, reassurance that audio is safe, one action.

### Gaps
- Whether a desktop dictation begun fully offline always reaches History.

## Mac versus Windows, and what changed through 2026

### Takeaway
Gestures and Hub are close to identical. Differences are default keys, permissions, muting, elevation and clipboard handling. In 2026 Flow grew from a pill into a wider product and added Linux in December.

### Cited Findings

| Area | Mac | Windows | Source |
|---|---|---|---|
| Push to talk | Fn | Caps Lock (Ctrl+Win offered) | [Nothing recorded](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows) |
| System | macOS 12 or later; separate Apple Silicon and Intel builds | Windows 10 or 11, x64 only | [Requirements](https://docs.wisprflow.ai/articles/1036674442-supported-devices-and-system-requirements), [Mac install](https://docs.wisprflow.ai/articles/7682075140-how-to-install-wispr-flow-on-mac) |
| Permissions | Accessibility and Microphone | Microphone access plus desktop-app access | [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide) |
| Clipboard restored | Text, rich text, links, file references, one image | Text, HTML, images | [Text fields and layouts](https://docs.wisprflow.ai/articles/1621472516-flow-fails-to-detect-text-fields-or-inserts-incorrectly-on-non-qwerty-keyboard-layouts) |
| Elevated apps | Not applicable | Flow must be elevated too | [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation) |
| Mute while dictating | Off, whole device | On, per app | [Auto-mute](https://docs.wisprflow.ai/articles/7231650589-auto-mute-music-while-dictating-on-macos-how-audio-detection-works) |
| Esc while dictating | Withheld from the app | Also reaches the app | [Shortcuts](https://docs.wisprflow.ai/articles/2612050838-supported-unsupported-keyboard-hotkey-shortcuts) |
| Site recognition | 13 browsers | Chrome, Edge, Firefox, Opera, Brave | [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) |
| Notetaker | macOS 13 or later, system-audio permission | 16 GB RAM listed as required | [Requirements](https://docs.wisprflow.ai/articles/1036674442-supported-devices-and-system-requirements) |
| Performance | Few complaints found | About 800 MB idle RAM and 8% CPU claimed by a competitor [Search summary, page not read] | [Spokenly](https://spokenly.app/blog/wispr-flow-review) |

**Notetaker, where it touches the bar**
- [Official docs, read 1 Jan 2027] A detected call shows a card; with auto-start on there is a countdown of about 10 s. [Notetaker settings](https://docs.wisprflow.ai/articles/9319084321-notetaker-settings-explained-beta)
- [Official docs, read 1 Jan 2027] You can dictate during a recorded meeting. The microphone is handed over, and dictated words stay out of the meeting transcript. [Dictating in meetings](https://docs.wisprflow.ai/articles/8175153619-dictating-during-a-meeting-with-notetaker-beta)

**2026 timeline** (source: [What's new](https://wisprflow.ai/whats-new), [Official site, read 1 Jan 2027], unless stated)

| Date | Version | Desktop change |
|---|---|---|
| 31 March | 1.4.661 | Language picker on the bar; 20-minute sessions; mouse buttons; starred dictionary words; rebindable cancel; redesigned notifications; lid-closed warning |
| 24 April | 1.5.55 | Insights; Auto Cleanup; local storage options |
| 1 May | 1.5.113 | Scratchpad and Transforms betas; recover after quitting; clearer microphone errors |
| June | 1.5.619 to 1.5.891 | Reliability; Hub in four more languages; cloud sync split from privacy mode; microphone ranking |
| 9 July | | Bar docks left or right; latency down 30% |
| 29 July | 1.6.288 | Rich-text snippets |
| 5 August | 1.6.399 | Notetaker on Mac; audio playback in History |
| 21 August | 1.6.580 | Virtual microphones; double-tap hint; optional hands-free key; quiet Windows start-up |
| 4 September | 1.6.721 | Updates wait until idle |
| 15 September | | Notetaker on Windows |
| 17 September | | Canto speech model |
| 28 September | | "Speaking a different language?" card; Scratchpad sync independent |
| 9 October | | Immediate warning for a silent microphone; offer to add a language |
| 19 October | | Dark mode |
| 24 November | | Canto-2 |
| 15 December | 1.6.1834 | "Your Flow" Insights page; Logitech keypad |
| 16 December | | Linux app [Linux post](https://wisprflow.ai/post/flow-on-linux) |
| 28 December | 1.6.1931 | Meeting slide improvements |

- [Official site, read 1 Jan 2027] Continuous Dictation (December 2026) is iOS only. [What's new](https://wisprflow.ai/whats-new)
- [Official docs, read 1 Jan 2027] Linux: Caps Lock by default where the desktop allows it, Ctrl+Space on Hyprland, Ctrl+Shift+Space on COSMIC. Some desktops allow press-to-toggle only. [Linux install](https://docs.wisprflow.ai/articles/6059562140-install-wispr-flow-on-linux)

### Inferences
- [Inference] Build the dictation loop first and leave meetings out; Notetaker complicates bar states, permissions and privacy.

### Gaps
- No desktop notes for January or February 2026 appear on the what's-new page as served.
- No Reddit threads, full video transcripts or press hands-on tests were obtained. Possible videos: https://www.youtube.com/watch?v=LKvYRzYPhkg (hands-free on Windows), https://www.youtube.com/watch?v=azyZayULBKg (disabling the bar).

### Pages still not read
- Third party: Digital Trends, Abduzeedo, tl;dv, Spokenly, Willow and Mintavocado reviews, and the imitation pull requests (404 when tried).
- Official, low value for dictation UX: Notetaker hub, recording, detection and menu-bar articles; Memory links; admin and billing articles.
- Retired: two articles cited in the first pass (the bar explainer and polish shortcuts) now return 404. Their claims were rechecked against the current Flow Bar and Transforms articles.
