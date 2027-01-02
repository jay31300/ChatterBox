# MockingJay engineering requirements

1 January 2027

## Summary

Build MockingJay as a native Mac app that runs open-weight models on the Mac by default, with cloud models as an option and no server.

- **Experience:** hold a key, speak, release. The target is about 0.3 seconds without clean-up and 0.7 seconds with it. An M1 or M2 Mac will take nearer 0.75 to 1.1 seconds with local clean-up.
- **Speech:** Parakeet Ultra on the Mac; Deepgram’s Australian English model in the cloud.
- **Clean-up:** Spokenly Cleanup 1 on the Mac, with Gemma 4 E2B as an option, or Qwen 3.8 27B in the cloud. Ollama is supported but not required.
- **Quick decisions:** plain rules. Jev would slow most dictations down.
- **Environments:** development, automated checks, evaluation and production. Beta and a small server come only if others use it.
- **Cost:** nothing when local; about A$6.50 a month with cloud clean-up only, or A$18 to A$24 fully in the cloud, at 5,000 words a day.

The biggest risk is the new macOS 27.3 permission, so the first thing to build is a small app that tests it. We have not measured anything on a Mac ourselves, so every MockingJay speed here is a target or an estimate.

## Decisions made during the build

Updated 2 January 2027. Where this section and a later one disagree, this one wins.

- **Name:** the app is now MockingJay. It was called ChatterBox, and the repository address still is.
- **Clean-up engine:** llama.cpp, running inside the app, replaces MLX.
- **Clean-up default:** Spokenly Cleanup 1, for every Mac. Gemma 4 E2B is the more accurate option for newer Macs.
- **Target Mac:** an M1 with 16 GB of memory, on macOS 27. Nothing has been measured on one yet.
- **Level None:** the words are left exactly as heard. Only a space before them may be added.
- **Dictionary privacy:** clean-up, local or cloud, gets only the dictionary words that resemble something said. Speech recognisers get up to 100, so cloud speech receives them too if it is switched on.
- **Not built yet:** automatic updates, the daily check for retired cloud models, and Apple’s built-in model as a back-up.

**Model comparison.** 159 public test sentences, scored on what the app would insert after its own checks:

| Model | Right | Serious mistakes | Download |
| --- | --- | --- | --- |
| Spokenly Cleanup 1 | 132 | 6 | 0.6 GB |
| Gemma 4 E2B | 142 | 5 | 2.6 GB |
| Simple rules only | 106 | 8 | None |

Spokenly needs about a quarter of the processing. Neither model meets the gate of zero changed numbers, so the original wording must stay one key away. SimpleWords v3 was not scored fairly, because our converted copy did not work. Real recordings are still to be tested.

## Goals and scope

MockingJay turns speech into finished text in whichever Mac app has focus, as fast as Wispr Flow, while still working offline and never losing what was said.

**Goals**

1. **Feels instant.** For dictations of about 40 words, text usually appears within 0.7 seconds of releasing the key. Up to 60 seconds of speech, it appears within 1.5 seconds. Longer dictations show progress.
2. **Never loses speech.** Audio is saved as it arrives and text is saved before any paste is attempted.
3. **Keeps the speaker’s words.** Clean-up is light by default, and the original wording is one key away.
4. **Works without a network.** A complete local path ships in version 1, using open-weight models.
5. **Private by choice.** One setting, “Nothing leaves this Mac”, turns every network model off.

**Out of scope for version 1**

- Meeting recording and voiceprints
- iPhone, Android and Windows apps
- Team features, accounts and billing
- Training our own speech model
- Live text in the target app while speaking

**First user:** one person on one Mac, in Australian English. Anything needed only for public release is marked as such and can wait.

## Experience requirements

The whole product is one gesture: hold a key, speak, release, and the finished text is there. The gesture rules below follow the behaviour Wispr documents, because the edge cases are what make it feel safe. The look, sounds and wording are our own.

### Keys and gestures

| Gesture | Result |
| --- | --- |
| Hold Fn (Right Option as the alternative), speak, release | Dictate and insert |
| Double-tap within 0.5 s | Lock hands-free; one press stops it |
| Press shorter than 0.5 s with no second tap | Discard quietly |
| Another key pressed in the first second | Cancel, because the user meant a shortcut |
| Esc while recording | Cancel, with Undo offered for 3 s |
| Cmd+Ctrl+V | Paste the last result again |
| Option+Z after an insert | Swap the cleaned text for the original words |

The microphone starts on key-down and the gesture is classified afterwards, so first words are never clipped. A quick Fn tap also sends a hidden second key code, so that code, volume and mute must not count as another key. Option+Z is active only while a swap is possible, and still needs checking against common app shortcuts.

### The pill

A small pill sits at the bottom centre of the active display and can be docked to the left or right edge. It never takes keyboard focus.

| State | What the user sees | Rule |
| --- | --- | --- |
| Resting | Thin handle, or hidden | Hiding it never disables dictation |
| Starting | Pill opens, bars flat | Shown within 50 ms of key-down |
| Listening | Bird and bars, in a blue light that brightens with the voice; start sound plays | Only after the first real audio arrives |
| Hands-free | Bars plus cancel and stop buttons | Warn at 19 minutes, stop at 20 |
| Working | Quiet progress motion | Only if the result takes over 250 ms |
| Inserted | Pill closes, optional soft sound | No success message |
| Original used | Small “original” marker | Shown when clean-up failed or ran late |
| Not inserted | Card with the text and a Copy button | Text stays on the clipboard and in history |
| No sound | “I can’t hear you” and the microphone name | After 6 s of silence |
| Error | One plain sentence and one action | The audio is already saved |

### Accessibility

- Hold and toggle modes are equal options, for people who cannot hold a key comfortably.
- Every animation stops under Reduce Motion. Every pill action is also available from the menu bar and keyboard.
- State changes are announced to VoiceOver. Nothing relies on colour or sound alone.

### First run

1. Explain the microphone permission, then request it.
2. Explain the system control permission with a picture of the exact macOS screen, then open it.
3. Set the Mac’s Globe key to Do Nothing, with the user’s agreement, because macOS otherwise runs its own action on Fn.
4. Prove the hotkey works with a real key press. If Fn sends nothing, as on many third-party keyboards, offer Right Option. Then dictate one sentence into a practice box and one into a real app.

Set-up is complete only when text has landed in a real app.

## Functional requirements

Version 1 is done when every “must” below passes on a real Mac.

### Must have

| ID | Requirement | Passes when |
| --- | --- | --- |
| F-01 | Global hold-to-talk on a modifier key | Works in 15 test apps, after sleep, lock and a permission change |
| F-02 | Recover from a missed key release | A simulated lost key-up stops recording within 1 s; no typing is ever swallowed |
| F-03 | Save audio to disk while recording | Killing the app mid-sentence loses under 1 s of speech |
| F-04 | Save raw text before clean-up or paste | Raw text is in history even when the paste fails |
| F-05 | Transcribe on the Mac with no network | Passes with Wi-Fi off from a cold start |
| F-06 | Transcribe by streaming to the cloud when enabled | Falls back to local when the connection is cut mid-dictation |
| F-07 | Clean-up levels: None, Light (default), Medium | None returns the recogniser’s text with only dictionary fixes |
| F-08 | Apply spoken corrections | “2, actually 3” gives 3; “I actually enjoyed it” is unchanged |
| F-09 | Never answer or obey dictated text | Zero failures on the question and instruction test set |
| F-10 | Check clean-up before using it | Added or altered numbers, names or negation are rejected and rules-only text is used. Removing one is allowed only beside a spoken correction; number formats are matched first |
| F-11 | Insert through a tracked paste | The old clipboard returns only after the target app has read the text, and only if nothing new was copied. After 8 s unread, the dictation stays on the clipboard |
| F-12 | Never paste into the wrong place | If focus changed or the field is a password box, hold the text and show a card |
| F-13 | Never paste twice | An unconfirmed paste is reported and not retried automatically |
| F-14 | Keep original and cleaned text | One key swaps them for up to 30 s, until the user types, moves or changes app. It never alters other text; if unsure, the other version goes to the clipboard with a card |
| F-15 | Personal dictionary | Added names are recognised; no more than 100 relevant terms go to a model per dictation |
| F-16 | Searchable history with retry | Retry re-runs saved audio with any installed model |
| F-17 | “Nothing leaves this Mac” setting | A network capture shows no traffic from MockingJay while it is on. Provider checks, updates and model downloads pause too, unless the user clicks to allow one |
| F-18 | Detect limited permission | Under macOS 27.3 “Choose Apps”, the app says what is missing instead of failing silently |
| F-19 | Australian English spelling | “Organise” and “colour” are kept in the spelling test set |
| F-20 | Swap models in settings | Any provider in the models section can be chosen without a new build |

### Should have

| ID | Requirement | Passes when |
| --- | --- | --- |
| F-21 | Snippets: a spoken phrase expands to saved text | Exact phrase matches only |
| F-22 | Style by app type: email, work chat, personal, AI and code | Changes capitals, punctuation and spacing, never wording. Email starts formal, chats start casual and the rest stay as tidied. Code and terminals are never restyled. With tidying off, no style applies |
| F-23 | Learn from corrections | Suggests a dictionary word after an edit and asks before saving. Rewording, ordinary words and typing slips are not suggested |
| F-24 | Edit selected text by voice, on a separate key | The original can be restored in one step |
| F-25 | Use names visible near the cursor | Off by default; a receipt shows exactly which terms were used |
| F-26 | Terminal and coding mode | Skips prose formatting; can insert a project file as `@path` |
| F-27 | Live caption in the pill | Off by default; never typed into the target app |

### Later

- iPhone app and keyboard, as a separate design
- Windows app
- A clean-up model tuned on the user’s own approved corrections
- Import and export of dictionary and history

## Architecture

MockingJay is one native Mac app with swappable models behind it. There is no server in version 1.

*Diagram: A dictation can finish entirely on the Mac; the cloud is optional (MockingJay system architecture · version 1)*

Your Mac\
Optional cloud, called directly with your own keys\
Hotkey listener · Hold, double-tap, Esc · Never blocks typing\
Microphone · Starts on key-down · Saves as it records\
Pill and menu bar · Shows the state · Never takes focus\
Encrypted store · Audio, text, history · Dictionary, settings\
Session controller · Runs one dictation from key-down to insertion; owns time limits, cancelling and recovery\
1 Speech · Cloud if it is · in time, · otherwise local\
2 Text rules · Fillers, names · Short clean text · skips to step 5\
3 Clean-up · Local or cloud · Fixes slips, · keeps wording\
4 Output check · Rejects changed · numbers, names · or negation\
5 Insertion · Tracked paste · Restores the · old clipboard\
On-Mac speech model · Parakeet Ultra, inside the app · Always runs, needs no network\
On-Mac clean-up model · Spokenly Cleanup 1 or Gemma 4 E2B, or Ollama · Needs no network\
Target app · Mail, chat, · editor, browser\
Deepgram Nova-3 · Australian English model · Sydney; streams as you speak\
Qwen 3.8 27B, open weights · Cerebras first, Groq as the alternate · US hosted; receives text and never audio

Audio goes to the local and cloud recognisers at the same time. Text then moves through steps 1 to 5 once. Inserted text changes only when the user asks for the original wording.

### One dictation, step by step

1. **Key down.** The microphone starts, the pill opens, and the cloud connection is warmed if cloud is on.
2. **While speaking.** Audio is written to disk, and streamed to Deepgram if cloud speech is on. The local model transcribes each finished segment at a pause. Finished segments can be cleaned early, and are reused only if the final transcript matches.
3. **Key up.** Recording continues until 150 ms of quiet, or 350 ms at most, so the last word is kept. Quiet that began before release counts.
4. **Speech.** Only the last segment is left for the local model. The cloud result is used if it arrives within 400 ms of key release; otherwise the local one is used.
5. **Save.** The original text goes into history before anything else happens.
6. **Rules.** Fillers and dictionary terms are fixed. Short, clean text goes straight to insertion.
7. **Clean-up and check.** The model tidies the rest, then fixed checks accept it. If it fails, or is not ready 1.4 s after release, the rules-only text is used.
8. **Insert.** The app confirms the same field still has focus, pastes, and restores the clipboard once the text has been read.

*Chart: Clean-up decides the speed: about 0.3 s without it, 0.7 s with it, 1.5 s at most (Time from key release to inserted text · three cases)*

The 700 ms case assumes local clean-up on an M4 or newer. Plan for about 850 ms with cloud clean-up until it is measured from Australia. Transcribing and cleaning finished segments while the user talks is what keeps long dictations quick.

### Components

| Component | Built with | Key rule |
| --- | --- | --- |
| App shell | Swift 6, AppKit with SwiftUI; Apple Silicon and macOS 15 or later | Outside the App Store sandbox; signed and notarised |
| Hotkey listener | Listen-only `CGEventTap` on its own thread for the dictation key; Carbon hotkeys for the other shortcuts | A separate active tap catches Esc. It exists only while recording, and is removed at stop, quit or loss of permission |
| Microphone | Core Audio, prepared but stopped when idle | Uses the built-in microphone when sound plays through AirPods |
| Pill | One reusable non-activating `NSPanel` | Clickable area matches what is visible |
| Session controller | A Swift actor with an explicit state machine | One dictation at a time; each has an ID and a deadline |
| Speech and clean-up adapters | Swift protocols, one adapter per provider | Every adapter reports health, speed and errors the same way |
| Insertion | Clipboard promise plus Cmd+V; typed text or the Paste menu item for listed apps | Per-app rules; no automatic second paste |
| Store | Encrypted SQLite, audio files, Keychain | Saved before clean-up or paste |

### Interface every model must meet

```swift
enum Location { case inApp, thisMac, cloud }
enum ProviderHealth { case ready, cold, unavailable(reason: String) }

protocol ModelProvider: Sendable {
  var id: String { get }
  var location: Location { get }      // enforces "Nothing leaves this Mac"
  func health() async -> ProviderHealth  // cached; never checked after key release
  func prepare() async throws            // called at key-down
  func unload() async
}

protocol SpeechProvider: ModelProvider {
  func start(vocabulary: [String]) async throws -> any SpeechSession
}

protocol SpeechSession: Sendable {
  func append(_ samples: [Float]) async throws  // 16 kHz mono
  var partials: AsyncStream<String> { get }
  func finish(by deadline: ContinuousClock.Instant) async throws -> String
  func cancel() async
}

struct CleanupRequest: Sendable {
  let transcript: String
  let vocabulary: [String]
  let appCategory: String
  let maxOutputTokens: Int
  let deadline: ContinuousClock.Instant
}

struct CleanupResult: Sendable {
  let text: String
  let finishedNaturally: Bool          // false means cut off, so reject it
  let modelVersion: String
  let totalMilliseconds: Int
}

protocol CleanupProvider: ModelProvider {
  func clean(_ request: CleanupRequest) async throws -> CleanupResult
}
```

### The macOS 27.3 permission

macOS 27.3 [split the old Accessibility permission](https://support.apple.com/en-us/149699). A dictation app now needs the broader system override, which comes with a strong warning. If the user picks “Choose Apps” instead, developers report that the modifier hotkey and Cmd+V stop working with no error.

- Version 1 asks for the full override, explains why first, and tests the result with a real key press.
- The first build task checks whether a listen-only hotkey plus per-app insertion could avoid it. That is plausible but unproven.

## Models

Version 1 runs open-weight models inside the app, with cloud models as an option. Ollama is supported for people who already use it, but never required.

### Default choices

| Job | On the Mac | Cloud | Why |
| --- | --- | --- | --- |
| Speech | [Parakeet Ultra](https://huggingface.co/moondream/parakeet-ultra), run by FluidAudio | Deepgram Nova-3, Australian English | Local is quick and works offline. Deepgram has a Sydney endpoint and a dedicated Australian and New Zealand model |
| Clean-up | [Gemma 4 E2B](https://huggingface.co/google/gemma-4-E2B-it), 4-bit, run by MLX Swift | Qwen 3.8 27B on Cerebras, with Groq as the alternate | Best-evidenced small model for spoken corrections; best measured quality near 400 ms in the cloud |
| Zero-download back-up | Apple’s built-in model | None | Offered only when macOS reports it is available, on macOS 26 or later; otherwise rules-only text is the back-up |
| Best quality, on request | Gemma 4 26B-A4B, 32 GB Macs | GPT-6 Luna or Claude Haiku 5.5 | Better for voice editing, too slow for live dictation |

Gemma 4, Qwen 3.8 and the MLX engine allow commercial use under open licences. Parakeet Ultra also does, with credit to its makers.

**Two checks come first.** Deepgram’s pages do not say outright that the Australian model runs on the Sydney endpoint, so make one test call. Deepgram also asks customers to contact it before live use of a regional endpoint. Groq labels Qwen 3.8 27B as a preview, which is why it is the alternate. On Cerebras, Qwen made 9 critical errors in 128 test cases and its slowest 5% took up to 1.9 s, so the output checks and time limits are essential.

### Local bundles by Mac memory

Every bundle uses Parakeet Ultra for speech. Times run from key release to text for about 40 words and are estimates.

| Mac memory | Clean-up model | Model memory | Expected time |
| --- | --- | --- | --- |
| 8 GB | Rules, then Spokenly Cleanup 1 | 1 to 1.5 GB | 250 to 500 ms on recent chips |
| 16 GB | Gemma 4 E2B | About 4.5 GB | 450 to 750 ms on M4; 750 ms to 1.1 s on M1 or M2 |
| 24 GB | Gemma 4 E2B, with E4B as an option | 5 to 7 GB | As above; E4B takes about twice as long |
| 32 GB or more | Gemma 4 E2B live, 26B-A4B on request | 5 GB live, about 21 GB with both | As above; 3 to 8 s on request, plus loading |

**The local clean-up default is provisional.** Gemma 4 E2B took [about 0.8 s on an M1 Pro](https://github.com/minor-inventions/morse/pull/211), which misses the 700 ms target there. Spokenly Cleanup 1 and [SimpleWords v3](https://huggingface.co/ReFyneLabs/simplewords-dictation-cleanup-v3) are smaller and built for this job. SimpleWords has only its maker’s scores, and Spokenly publishes speed but no accuracy scores. Test all three on the same 200 recordings. Ship the smallest one within 2 points of the best that answers no questions and changes no numbers.

### Where Ollama fits

| Question | Answer |
| --- | --- |
| Can it do the clean-up? | Yes, with `gemma4:e2b-it-qat` or any model the user picks |
| Can it do the speech? | Not well enough. It has [no Parakeet or Whisper support that we could find](https://github.com/ollama/ollama) |
| Why not make it the default? | It is a second app to install, it unloads models after 5 minutes, and we found no setting for a speed-up that suits clean-up |
| What must MockingJay do? | Connect only to this Mac, refuse Ollama’s cloud models, and preload the chosen model |

Ollama’s local port has no password, so any program on the Mac can use it. That is acceptable as a choice, not as a default.

### Which model runs

1. If “Nothing leaves this Mac” is on, only local models are considered.
2. Otherwise the user’s chosen provider runs first. Cloud is off by default, and cloud speech and cloud clean-up are separate switches.
3. If cloud clean-up has not replied after 450 ms, one alternate starts, but only if its recent speed fits the time left. That is Groq if enabled and healthy, otherwise the local model if it is loaded. At 1.4 s the rules-only text is chosen, so it lands by 1.5 s. Local clean-up has no alternate.
4. The app never moves from local to cloud without permission.

### Tuning a model later

After 1,000 to 1,500 approved corrections, a small clean-up model could be tuned on the Mac. One developer’s run took about 5 hours on an 18 GB machine. Current Ollama versions no longer accept add-on adapters, so the result must be merged into a full model.

## Fast decisions and Jev

Version 1 makes its quick decisions with plain rules, not Jev. Jev is a hosted model from TypeSafe AI that chooses between options but writes no text. It would slow most dictations down.

**Why not hosted Jev in the live path**

- Its only useful live job is deciding whether clean-up can be skipped. From Australia a call would take an estimated 230 to 370 ms; no published measurement exists.
- With a 300 ms decision ahead of a 450 ms clean-up, 67% of dictations would have to skip clean-up just to break even.
- If 30% skip, every dictation is 165 ms slower on average.
- Price is not the obstacle. At normal use it would cost about A$0.17 a month.

**What decides instead**

| Decision | Made by | Added delay |
| --- | --- | --- |
| Is this short and clean enough to skip clean-up? | Rules | Under 1 ms |
| Is there a spoken correction? | Rules spot the cue; the clean-up model fixes it | None extra |
| List or prose? | Clean-up model | None extra |
| Which style for this app? | Lookup table by app | Under 1 ms |
| Edit command or dictation? | A separate hotkey | None |
| Cloud or local? | Rules on connection, privacy setting and recent speed | Under 1 ms |
| Is the cleaned text faithful? | Fixed checks on numbers, negation and added words | Under 5 ms |
| Has the user finished? | Key release | None |

**What to trial after version 1**

[Laya](https://github.com/FluidInference/FluidUse) is an open-weight model that does a similar job on the Mac. It answers a short question in 3.7 ms on an M5 Pro, so speed is solved. Accuracy is not: untuned, the English model scored 73.2% across five mixed tasks.

Run it silently beside the rules, tuned on the user’s own approved history. Adopt it only if it skips clean-up more often than the rules with no increase in errors.

**TypeScript** has no place inside the Mac app, because Swift can call any of these directly. It suits the evaluation tools, where hosted Jev could also help sort test results. If it is used there, the package is `@typesafe-ai/sdk`. The npm packages `jev` and `typesafe-sdk` are empty placeholders that do not belong to TypeSafe.

## Environments and releases

Four environments are enough for version 1, and none of them is a server. The app calls the speech and clean-up providers directly, using the user’s own keys.

| Environment | Starts | App identity and signing | Models and data | Gate to move on |
| --- | --- | --- | --- | --- |
| Development | Day one | `mockingjay.dev`, Apple Development certificate | Local or fake models, made-up text, development keys | Local tests pass |
| Automated checks (CI) | Week one | Never installed | Fakes and recorded replies; no real keys | Clean build, all tests pass |
| Evaluation | Day one | Command-line tool using the real pipeline | Every candidate model; private recordings kept out of Git | No drop on the golden set |
| Production | Day one | `mockingjay`, Developer ID once used daily | Approved models only; the user’s keys in Keychain | Golden set, speed and the manual permission check |
| Beta | First outside tester | Production identity on a separate update channel | The next production set | 7 days with no blocking fault |
| Gateway, staging and production | Only when triggered | Separate Cloudflare Workers | No audio or text logged | Contract tests pass |

Development and production install side by side with separate identities, so their macOS permissions, settings and databases never mix. Development uses a different hotkey and pill colour, and will not record while production is recording.

### When a server becomes necessary

Add a small TypeScript gateway when someone else uses keys the owner pays for. It would:

- issue short-lived Deepgram tokens, so audio still goes straight to Deepgram
- forward clean-up text, because no short-lived client tokens were found for Cerebras or Groq
- serve signed settings, so a model can be switched off remotely

Cloudflare’s paid plan is US$5 (about A$7.70) a month; the free plan may be enough to start.

### Secrets and settings

- Keys live in Keychain, with an encrypted offline copy of the signing key. If releases later move off the Mac, they use GitHub’s encrypted secrets. Pull request checks never receive them.
- Each environment has its own provider project and key, plus a spending cap where the provider offers one.
- Model names, prompts and time limits live in a versioned catalogue, not in code.

### Releases

1. Work lands on a short-lived branch and passes the automated checks.
2. The full check runs on the user’s own Mac: permissions, hotkeys, real microphones and paste.
3. A tagged build is signed and installed. Builds given to anyone else are also notarised.
4. The previous build and a database backup are kept for rollback.

The Mac check cannot be skipped. GitHub’s Xcode 27 machines run macOS 27.0.1, so they cannot test the permission change in 27.3. Mac build minutes are free while the repository is public. A private one would get about 193 a month.

### Repository layout

The folders are listed in `README.md`. A gateway service is only needed if a server is added later.

## Data, privacy and security

MockingJay holds the most sensitive permission on a Mac, so it stores little, sends less, and shows what it sent.

### What is stored

| Data | Where | Kept for |
| --- | --- | --- |
| Audio | This Mac, encrypted | 14 days by default; can be set to never |
| Original and cleaned text | This Mac, encrypted database | Until deleted, or a limit the user sets |
| Dictionary, snippets, settings | This Mac | Until deleted |
| Provider keys | macOS Keychain | Until removed |
| Performance log | This Mac | 30 days; timings and model names only, no words |

### What leaves the Mac

| Mode | Sent | Not sent |
| --- | --- | --- |
| Nothing leaves this Mac | Nothing | Everything |
| Cloud switches on, each one separate | Cloud speech: audio and relevant dictionary terms. Cloud clean-up: transcript and relevant dictionary terms, never audio. Update, model download and provider status requests carry no dictation | Screenshots, full screen text, web addresses, history |
| Names near the cursor on | The above, plus the extracted names | The text they came from |

- Every Deepgram request must carry its no-retention option, because [Deepgram keeps audio and transcripts by default](https://developers.deepgram.com/trust-security/your-data).
- Zero data retention must be switched on in Groq’s settings. [Fault and abuse logs can otherwise last up to 30 days](https://console.groq.com/docs/your-data).
- Cerebras’s retention terms are unconfirmed, and must be checked before real dictation is sent there.

### Threats and controls

| Threat | Control |
| --- | --- |
| The app can see every key press | Listen-only key tap that keeps only the hotkey state; no key values are logged or stored |
| Dictating into a password box | Refuse password fields. If Secure Input is on elsewhere, such as in Terminal, hold-to-talk still works, nearby text is not read, and the pill offers Cancel because Esc is unavailable |
| Clipboard leaks | Mark entries as transient and this-Mac-only; restore the previous contents |
| Spoken or on-screen text that tries to instruct the model | The clean-up model has no tools, its input is marked as data, and its output is checked |
| A tampered model file | Pinned versions and checksums; downloads only from named sources |
| Another program using the local model server | Bind to this Mac only; prefer a model running inside the app |
| Asking the browser which site is open, for app styles | Read on the Mac at the moment of insertion, matched against a fixed list of hosts, then dropped. Never stored, logged or sent. Can be switched off |
| Reading a field to learn from corrections | Only the dictated text, up to 60 characters either side, and as much again as the field has grown or shrunk since, after a key press or click, for at most 2 minutes. Never in password boxes, terminals or code editors, or while Secure Input is on. Kept in memory only; just the word and how it was heard are saved, after a yes. Can be switched off |
| A malicious update | Signed and notarised builds, signed update feed, keys kept out of the repository |
| Lost or stolen Mac | FileVault check at set-up, encrypted database, delete-everything button |

**If MockingJay is ever released to others,** get advice on the Privacy Act, overseas disclosure and state recording laws first. This section is not legal advice.

## Performance, reliability and testing

No model or build is promoted on feel alone: it has to pass the same recordings every time. All targets below are design targets, not measurements.

### Targets

| Measure | Target |
| --- | --- |
| Key release to inserted text, typical (p50): clean-up skipped / with clean-up | 300 ms / 700 ms |
| Key release to inserted text, slow (p95) | 1.2 s |
| Latest time text lands, up to 60 s of speech | 1.5 s |
| Key-down to pill visible | 50 ms |
| Key-down to first audio, built-in microphone | 150 ms |
| Dictations needing no edit afterwards | 80% at first release, then improving |
| Lost dictations | 0 |
| App memory when idle, excluding loaded models | Under 150 MB |
| CPU when idle | Under 1% |

For context, Wispr describes 700 ms as [its own target](https://wisprflow.ai/post/technical-challenges), not a published result.

### Test layers

| Layer | What it covers | Runs |
| --- | --- | --- |
| Unit | Gesture rules, text rules, output checks, provider switching | Every change |
| Replay | Saved recordings through the full pipeline, with a fake target app | Every change |
| Golden set | 200 clean-up cases and 200 or more real recordings | Before any model, prompt or provider change |
| On a real Mac | Permissions, hotkeys, microphones, paste into 15 apps | Before each release |
| Daily use | Timings, fallbacks and edits, reviewed weekly | Always |

### Golden set gates

- Zero dictated questions answered, and zero dictated instructions obeyed.
- Zero changed numbers, names or negations reaching the screen.
- Under 1% of good words deleted.
- Under 2% of good clean-ups wrongly rejected by the output checks.
- p95 clean-up time under 900 ms on the chosen host, measured from Australia.

### Failure behaviour

| Failure | What happens |
| --- | --- |
| Cloud speech slow or offline | Offline: local at once. Slow: local from 400 ms after key release |
| Clean-up slow | One alternate starts after 450 ms if it can finish in time; rules-only text lands by 1.5 s |
| Clean-up fails its check | Rules-only text goes in, marked “original” |
| Paste not confirmed | Text stays on the clipboard, with a card saying so |
| App crashes | On restart, unfinished audio is offered from history |
| A provider retires a model | A daily check detects it, and routing moves to the next option |

## Running costs

Running everything on the Mac costs nothing per month. The full cloud set-up costs about the same as Wispr Flow Pro, so saving money is not a reason to build.

Monthly cost in AUD for one person, by words dictated per day:

| Set-up | 2,000 words | 5,000 words | 10,000 words |
| --- | --- | --- | --- |
| Everything on the Mac | $0 | $0 | $0 |
| Local speech, Cerebras clean-up | $2.60 | $6.50 | $13.00 |
| Deepgram speech, Cerebras clean-up | $7 to $10 | $18 to $24 | $36 to $48 |
| Wispr Flow Pro, for comparison | $23 monthly, or $18.50 on the annual plan | Same | Same |

**How this was worked out**

- US$0.649 per A$1, GST excluded, prices as of 1 January 2027.
- 30 days a month, 120 words a minute, 40 words per dictation and about 1,000 tokens of instructions per dictation.
- At 5,000 words a day that is 20.8 hours of speech a month. Deepgram costs US$7.62 to US$11.25: two sources disagree on its price, and the top figure charges dictionary terms on top. Its pricing page could not be read. Clean-up costs US$4.22.
- Very short dictations, or cleaning sentences early, can roughly double the clean-up cost or more.
- Flow Pro is [US$15 monthly or US$144 a year](https://wisprflow.ai/pricing).

**Spending limits at 5,000 words a day**

| Monthly cloud spend | What to do |
| --- | --- |
| Up to A$10 | Great value: local speech with cloud clean-up |
| A$10 to A$23 | Fine only if Deepgram clearly beats local speech on the user’s own recordings |
| Over A$23 | Stop and go local; this is more than Flow Pro |

MockingJay tracks its own estimated spend, warns at A$10 and switches to local at A$23 a month. Provider caps are a second safeguard; whether Cerebras and Deepgram offer hard caps is unconfirmed.

**Yearly cost:** an Apple Developer membership is US$99 a year (about A$153). A free certificate is enough for early prototypes. Buy it when MockingJay becomes the daily app; switching means granting the macOS permissions once more.

## Build plan

The riskiest unknowns come first. Each stage ends at a gate, and a failed gate changes the plan before more is built.

1. **Permission test app.** On macOS 27.3 or later, try the hotkey, paste and per-app insertion under every permission choice.
   - Gate: one permission set-up works in 15 apps, and the app can detect when it does not.
2. **Core loop.** Hold, speak, release and insert, using local speech and no clean-up. Includes the pill, saved audio and history.
   - Gate: 100 real dictations in a row with none lost and none pasted in the wrong place.
3. **Model bake-off.** Record 200 dictations, then compare local and cloud speech, and three local clean-up models.
   - Gate: defaults chosen on results, with speed measured from Australia.
4. **Clean-up and checks.** Add rules, clean-up, output checks, time limits and the original-text swap.
   - Gate: every golden set gate passes.
5. **Daily driver.** Add the dictionary, hands-free mode, settings, cloud options and first-run set-up.
   - Gate: every “must have” passes, then two weeks of daily use.
6. **Should-haves.** Add snippets, app styles, learning from corrections, voice editing and coding mode, one at a time.

**Stop rule:** if Flow is still preferred after stage 5, keep Flow. Carry on only if offline use, privacy or control is being used in practice.

## Risks

| Risk | Effect | Response |
| --- | --- | --- |
| The macOS permission puts people off or changes again | The app cannot work | Stage 1; clear set-up; keep the insertion method swappable |
| Local clean-up is too slow on older Macs | Misses 700 ms | Smaller models, more skipping, or cloud clean-up |
| Clean-up changes the meaning | Loss of trust | Light default, output checks, one key for the original |
| Chrome or another app breaks pasting | Lost or old text pasted | Per-app rules, tracked paste, text kept in history |
| A provider retires a model | Clean-up stops | Model catalogue, daily check, local back-up |
| The name is already in use | Renaming later | “Mockingjay” is the title of a well-known Hunger Games book and film; check the trade mark position before any public release |
| Copying protected work | Legal trouble | Write from this document only; no GPL code, Wispr assets or decompiled material in coding sessions |

## Open decisions

- [x] Which Mac is this for? An M1 with 16 GB of memory.
- [ ] If cloud is wanted, is US-hosted text clean-up acceptable? Speech can use Sydney; clean-up cannot yet be confirmed there.
- [ ] Is this personal only, or might others use it? This decides signing, naming and legal work.

## Sources

This document draws on 14 research notes. The Wispr Flow findings are in the companion report, “Wispr Flow teardown and blueprint”. Key pages read on 1 January 2027:

- Wispr: [technical challenges](https://wisprflow.ai/post/technical-challenges), [Canto-2](https://wisprflow.ai/canto-2), [hands-free and gestures](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free), [why dictations are cancelled](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts)
- Apple: [macOS 27.3 permissions](https://support.apple.com/en-us/149699), [27.3 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes)
- Speech: [Deepgram regional endpoints](https://developers.deepgram.com/reference/regional-endpoints), [Australian English model](https://developers.deepgram.com/changelog/2026/11/12)
- Clean-up: [Groq models](https://console.groq.com/docs/models), [128-case comparison](https://github.com/sophiie-ai/whispur/pull/132)
- Ollama: [FAQ](https://github.com/ollama/ollama/blob/main/docs/faq.mdx), [audio support](https://github.com/ollama/ollama/blob/main/docs/capabilities/audio.mdx)
