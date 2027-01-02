# Wispr Flow wins on feel, not secrets

Wispr Flow is a cloud dictation service wrapped in a small desktop pill. Audio streams to hosted GPUs while the user speaks, an in-house speech model called Canto transcribes it, a fine-tuned language model tidies it, and the finished text arrives in one clipboard paste. Nothing found in this research makes that pipeline unreachable for an independent product. Commercial speech APIs come within about one percentage point of Flow's newest English model on Wispr's own test, and an open source project has reported a 451 ms median from key release to inserted text using shared public endpoints. What is hard to match is everything around the models: gesture rules, paste reliability in every app, recovery when something fails, dictionary accuracy, and coverage of five platforms. The recommendation is therefore split. **Buy or use a free tool if the goal is simply good dictation. Build MockingJay if the goal is ownership, offline use, visible privacy and personal fit, and start with one platform.** Two outside events shape the timing: macOS 27.3 made the permissions this kind of app needs far more alarming, and Google and Anthropic now build dictation into their own apps.

**How to read the evidence.** Unmarked links were opened during the research on 1 January 2027, although many GitHub issue and pull request pages came through a summarising fetch tool. **(S)** means only a search engine summary was seen, so check it before relying on it. **(C)** means the source sells a competing product. "Inference" marks our own reasoning. Reading a Wispr page confirms what Wispr says, not that it is true. No product was run, and no product screenshots were viewed.

**Conflict of interest.** This report was written by a Claude model. Claude Quick Write, discussed below as a rival, is made by Anthropic, which also makes Claude. Weigh those passages accordingly.

## Audio streams early, text lands once

### The pipeline

Flow's founders describe the product as a button press, audio sent to a server, a speech model and then a language model ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/)). Transcription happens in the cloud on every platform. The fuller picture comes from third parties. One engineer read the macOS app's own logs in April 2026 ([Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation)), and another author published a static analysis of the October 2026 Windows build without running it ([az9713 teardown](https://github.com/az9713/wispr-flow-rea-teardown)). Both point to **compressed Opus audio over a streaming gRPC connection**, with app context sent alongside it and a fallback route if the stream fails. In the Windows analysis, the fallback re-sends the whole recording and uses whichever answer arrives first.

The crucial design choice is that upload streams but display does not. Wispr says the model waits for the whole thought before writing ([design post](https://wisprflow.ai/post/designing-a-natural-and-useful-voice-interface)). Our inference is that this is the most valuable pattern to learn from: streaming removes upload time from the wait, while holding the text back preserves whole-sentence accuracy.

| Layer | What Flow uses | Evidence |
|---|---|---|
| Mac client | Electron plus a Swift helper | [Logs and binary, v1.4.752](https://www.wensenwu.com/thoughts/wispr-flow-investigation) |
| Windows client | Electron plus a C#/.NET helper | [Static analysis, v1.6.1102](https://github.com/az9713/wispr-flow-rea-teardown) |
| Linux client | Native layer in Rust | [Wispr](https://wisprflow.ai/post/flow-on-linux) (S for this detail) |
| iOS and Android | Swift; Kotlin | Job adverts: [iOS](https://jobs.ashbyhq.com/wispr-flow/1e0fb608-a760-4996-b457-12566eaedd67) (S), [Android](https://jobs.av.vc/companies/wispr-ai-2/jobs/50325091-android-engineer-kotlin) (S) |
| Speech | Canto-2, in-house, rolling out from 24 November 2026 | [What's new](https://wisprflow.ai/whats-new) |
| Cleanup | Fine-tuned Llama models on dedicated Baseten deployments | [Baseten case study](https://www.baseten.co/resources/customers/wispr-flow/), a supplier's account |

No official page was found that names Electron. Wispr's founder said in January 2026 that the company hosts all its models, yet third parties also list OpenAI, Anthropic and Cerebras as text processors ([Voibe](https://www.getvoibe.com/resources/is-wispr-flow-safe/), C, S). That conflict is unresolved.

### The speech model

Flow used to run several recognisers on each dictation and keep the best result, which meant waiting for the slowest. Canto-1 replaced them in September 2026. Wispr reports that dictations taking over one second then fell **54% on desktop and 37% on mobile**, without giving the starting share ([Canto-1 results](https://wisprflow.ai/canto-1-results)).

Canto-2 is ten times larger. On Wispr's own ten-hour English set it scored a 2.73% word error rate, against 3.16% for Canto-1, 3.39% for Gemini 3.1 Pro and 3.82% for AssemblyAI ([Canto-2](https://wisprflow.ai/canto-2), [model comparison](https://wisprflow.ai/dictation-blogs/best-speech-to-text-models-compared)). Names are the bigger gain: recall of hard dictionary terms rose from **41.2% to 69.2%**, while wrongly inserted terms rose slightly, from 3.4% to 3.75%. Rivals such as Gemini recovered more names but inserted far more wrong ones. Our inference is that an independent product can buy most of the raw accuracy, and will lose ground on names unless it handles vocabulary carefully.

**Flow's lead on the outside benchmark is contested.** Flow came first in the November 2026 launch round of Voice Arena ([summary](https://artrealmai.com/article/voice-arena-dictation-bench-wispr-flow-tops-10-apps), S). In December, Wispr's own comparison page listed **SpeechifyAI at 85.47% and Flow at 83.49%, reported as a statistical tie** ([model comparison](https://wisprflow.ai/dictation-blogs/best-speech-to-text-models-compared)). Another Wispr page still says Flow is first of 22 ([best apps](https://wisprflow.ai/best-dictation-apps)). The recordings are private and the judges are language models, and the live leaderboard was not read. "Top group" is fair. "Number one" is not.

### The speed

**The famous 700 ms is a target, not a measured result.** Wispr describes it as what users expect, budgeted at under 200 ms for speech recognition, under 200 ms for the language model and up to 200 ms for the network ([Technical challenges](https://wisprflow.ai/post/technical-challenges)). Baseten describes the pipeline as under 700 ms at the 99th percentile, which is a supplier's claim ([Baseten](https://www.baseten.co/resources/customers/wispr-flow/)). Wispr publishes no percentile distribution.

Outside timing is thin. A competitor measured a **693 ms mean and 700 ms median** over six clips on Canto-2 ([OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow), C). One dictation in the April 2026 logs took about 538 ms from final audio to completed paste, by our arithmetic, but the log does not show whether cleanup ran ([Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation)). Willow reports between 400 and 900 ms and contradicts itself across posts ([Willow](https://willowvoice.com/blog/speech-to-text-latency-benchmark), C, S).

The engineering lessons are more useful than the numbers. The chief technology officer says users judge by the slowest few per cent of dictations. Placing the two models in different regions once added 300 to 400 ms. Speculative decoding, which guesses that the output will mostly repeat the input, cut language model latency by more than half in many cases ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/)).

## Half-second rules create the feel

The gesture vocabulary is small: hold to talk, double-tap to lock hands-free, Escape to cancel, and a shortcut to paste the last transcript. The Mac default is Fn. New Windows users get Caps Lock, with Ctrl+Win offered instead ([Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free)). The polish sits in the edge cases, which Wispr documents in unusual detail.

| Moment | Flow's documented behaviour | Source |
|---|---|---|
| Press released within 0.5 s | Pastes nothing, then waits another 0.5 s for a second tap | [Tap versus hold](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts) |
| Stray extra key | Cancels only within the first second | [Same page](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts) |
| Start sound | Plays only once the microphone is recording | [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free) |
| Processing runs long | Notice after about 4 s, with reassurance that audio is saved | [Slow dictation](https://docs.wisprflow.ai/articles/4984532368-fix-taking-longer-than-usual-and-transcription-errors) |
| Cancelled by mistake | Undo for about 3 s re-transcribes the saved audio | [Tap versus hold](https://docs.wisprflow.ai/articles/2012729330-why-your-dictation-was-cancelled-tap-vs-hold-and-interrupted-starts) |
| No text field in focus | Shows a card with the transcript and copies it | [Text not pasting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation) |
| Failed transcription | Audio kept for retry for 14 days | [Retry](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions) |
| Maximum length on desktop | Warning at 19 minutes, stop at 20 | [Longer sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes) |

Three principles explain why this feels good. First, **every signal is true**. The cue means "speak now", and the waveform follows the real microphone. Second, **almost every failure has a route back**: undo, retry, history or clipboard. Third, **nothing competes for attention**. Users asked to see live words, and Wispr chose not to show them because reading and correcting mid-sentence breaks the thought ([product taste post](https://wisprflow.ai/post/hiring-for-product-taste)).

That last decision is a judgement, not settled science. A 2012 study found that showing words as they were spoken lowered errors and frustration compared with conventional dictation on touchscreens ([ACM](https://dl.acm.org/doi/abs/10.1145/2207676.2208386), S), although it predates language model cleanup. An optional preview in the app's own overlay would test the question without putting unstable words in the user's document.

Insertion is less magical than it looks. Flow saves the clipboard, pastes, then restores the old contents, normally after about half a second on Windows. On a Mac, a slow app can leave the dictation on the clipboard for about seven seconds ([known limitations](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations)). Text goes to whichever field has focus at the moment of insertion, so changing windows can send it to the wrong place. Wispr's own pages also disagree about overlapping dictations: one says the second recording waits its turn, while two others say it is rejected. Only a hands-on test will settle that.

## Words pass through rules, then restraint

Flow behaves less like one clever prompt and more like a pipeline with fixed rules at both ends and a light language model edit in the middle. The exact order is inference, but the separate behaviours are documented.

**Cleanup is deliberately conservative.** The available levels are None, Light and Medium, with Light as the default. A fourth level, High, has been withdrawn ([Auto Cleanup](https://docs.wisprflow.ai/articles/4283510616-auto-cleanup-control-how-much-flow-edits-your-dictation-beta)). Wispr also blamed "the biggest driver of recent accuracy issues" on a cleanup setting that was too aggressive, and later reported it fixed ([What's new](https://wisprflow.ai/whats-new)). Older pages and some third-party reviews still list four levels.

**Self-correction follows a clear contract.** A phrase such as "at 2, actually 3" becomes "at 3". A cue word alone is not enough, an explicit cancellation can remove a thought, and an ambiguous correction keeps both versions ([Smart Formatting](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack)). The rule favours keeping words over silently losing them. Wispr still lists mistakes here as a known issue.

**AI apps and coding-agent terminals skip AI formatting.** This is by design ([Smart Formatting](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack)). It makes sense, because a chatbot tolerates "um" and may be misled by a reworded instruction. Flow does not make the behaviour very visible, so an explicit per-app switch would be an easy improvement.

**Styles are mechanical.** Formal, Casual, Very casual and Excited change only capitals, punctuation and spacing, not wording ([Personalised style](https://wisprflow.ai/post/personalized-style)). Our inference is that they can be ordinary code, which is instant, free and testable.

**Cursor fitting supplies much of the magic.** Flow reads the current line, lowercases the first letter mid-sentence, adds a missing space and drops a final full stop when more text follows ([capitalisation guide](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it)). With Context Awareness off, the text around the cursor is read on the device only.

**The dictionary is a shortlist, not a warehouse.** On desktop, Flow applies up to 200 recently edited entries from each of four lists ([Dictionary](https://docs.wisprflow.ai/articles/4052411709-teach-flow-your-words-with-the-dictionary)). There is a good reason for a cap. Canto-2's recall of hard terms falls from 69.2% with a short list to 46.1% with 2,000 entries ([Canto-2](https://wisprflow.ai/canto-2)). Choosing words by relevance to the current app should beat choosing by last edit, though that is our inference.

Flow also has a dedicated place for instructions. Saved rewrites called Transforms act on selected text, and Command Mode is a separate shortcut that is off by default ([Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta), [Command Mode](https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode)). That separation matters because cleanup models in other dictation apps have obeyed or replied to dictated text instead of tidying it ([Handy issue 1261](https://github.com/cjpais/Handy/issues/1261)). No public report was found of Flow doing this, but Reddit could not be searched, so the absence is weak evidence.

## A quiet pill, a talkative onboarding

The pill communicates by growing, not by changing colour. A frame-by-frame study of a real Mac install in August 2026 found a faint white handle of about 50 by 8 points that expands into a dark chip with about 11 live white bars, which go flat in silence and collapse as soon as the key is released ([elizaOS issue 20483](https://github.com/elizaOS/eliza/issues/20483)). Measurements from an unofficial Linux port differ: about 48 by 14 at rest and up to 98 by 30 when active ([helper PR 34](https://github.com/wispr-flow-linux/helper/pull/34), [port PR 67](https://github.com/wispr-flow-linux/wispr-flow-linux/pull/67)). Wispr's website animation uses 10 bars ([home page](https://wisprflow.ai/)). None of these is an official specification, and Wispr publishes no app animation timings or sound details.

The bar can sit at the bottom, left or right edge, and it follows the display holding the cursor. Edge docking arrived only in July 2026, because the bar could cover controls such as Gmail's send button ([Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop), [What's new](https://wisprflow.ai/whats-new)). The main window is a conventional sidebar app, with searchable history on its home page. That history is mainly a trust feature, in our view, because it proves nothing was lost.

The brand is warm and literary. A small in-house team rebuilt it in six weeks around "Voice in Motion", pairing the Figtree sans serif with an editorial serif ([Rebranding Flow](https://wisprflow.ai/rebrand)). Wispr's code contains near-black #1A1A1A, cream #FFFFEB and lavender #F0D7FF. Learn from the discipline of one idea and two typefaces with separate jobs. Do not borrow the cream palette, the name, the sounds or the silhouette of an X, uneven bars and a tick.

Onboarding is long and still praised. One reviewer counted **16 steps over about eight minutes** in June 2026 ([Growth Dives](https://www.growthdives.com/p/how-wispr-nails-onboarding)). It tests the microphone, confirms the shortcut, then raises the difficulty from a chat line to an email to a list. The email script contains a deliberate slip and comes back clean, so the lesson demonstrates the product. A commonly repeated 15% uplift from an education screen belongs to another company, Fyxer, not Wispr. Our inference is that there are two moments of conviction: seeing messy speech become clean text, then seeing that text appear in the user's own app. The second should count as activation.

Accessibility is an opening. Wispr openly documents that the bar's menu cannot be used from the keyboard and that zoom does not enlarge the bar ([accessibility guide](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)).

## iPhone changed in November; Android depends on permissions

**iOS dictation no longer needs the app round trip.** Older reviews describe tapping a button, jumping to the Flow app and swiping back. Flow's keyboard now normally records in place. The app route remains for Lockdown Mode, an already-running session or users who turn the newer mode off ([Adapting to iOS 26.4](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4)). Raycast reportedly shipped this first on 19 November 2026, with others following ([Yahoo Tech](https://tech.yahoo.com/phones/articles/third-party-voice-typing-iphone-060911399.html), S).

The change rests on uncertain ground. Apple still lists no microphone access among the limits on custom keyboards ([Apple](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard)). Open projects work around this with a tiny hidden web view that captures audio through public browser functions ([ios-keyboard-dictation](https://github.com/stephancill/ios-keyboard-dictation)). Wispr has not said how it does it, so assuming the same method is inference. KeyboardKit confirmed that the technique works but fears Apple may disable it ([KeyboardKit](https://keyboardkit.com/blog/2026/11/20/raycast-has-solved-keyboard-dictation-without-main-app-round-trip)). One developer measured 735 ms from the first tap to the first audio, then 433 to 571 ms on later attempts ([InkFlow 355](https://github.com/nervouna/InkFlow/issues/355)).

Falling back to the app carries review risk too, because Apple's guidelines say keyboards must not launch apps other than Settings ([guideline 4.4.1](https://developer.apple.com/app-store/review/guidelines/)). Wispr's own pages also conflict on what happens when the keyboard is hidden during recording: one says recording continues, another says it lasts three seconds, and a third says the session ends. Test on a device rather than copying any one version.

**Android is a floating bubble, not a keyboard.** It sits beside whatever keyboard the user already has and needs microphone, overlay and accessibility permissions on Android 13 or later ([Android setup](https://docs.wisprflow.ai/articles/8858845757-setup-wispr-flow-on-android-android-settings), [requirements](https://docs.wisprflow.ai/articles/6344532666-android-system-requirements)). Wispr hides it in password fields and recognised banking apps, and lets users snooze it for ten minutes. The main threat is policy. Google Play requires disclosure and consent for non-accessibility uses of that permission ([Play policy](https://support.google.com/googleplay/android-developer/answer/10964491?hl=en), S). Press reports say Android 17's optional Advanced Protection blocks such apps entirely ([The Hacker News](https://thehackernews.com/2026/10/android-17-advanced-protection-locks.html), S).

Both mobile platforms stop a dictation at about five minutes. Each needs its own design, so mobile should not be treated as a port of the desktop app.

## Flow's weak points are trust, offline use and weight

### Privacy is disclosed, but not clearly

Three desktop defaults matter. Model training is on for Free and Pro users, with an opt-out ([security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq)). Context reading is on. So is cloud storage, and signing out resets that preference to on ([data sharing](https://docs.wisprflow.ai/articles/9609615338-private-cloud-sync-and-data-sharing-preferences-in-wispr-flow)). Turning off both training and storage gives what Wispr calls zero retention for dictation data ([HIPAA post](https://wisprflow.ai/post/hipaa-is-here)). Screenshots are a separate option, off by default ([Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness)).

Wispr's own pages then contradict each other. Its privacy page says that with Context Awareness off, Flow works "without reading anything on your screen" ([Privacy](https://wisprflow.ai/privacy)), but the help centre says it still reads text around the cursor, on the device only. One page says the storage switch controls what sits on Wispr's servers ([Data controls](https://wisprflow.ai/data-controls)); a later article says it does not currently change what is stored ([Is Wispr Flow safe](https://wisprflow.ai/dictation-blogs/is-wispr-flow-safe-security-and-privacy)). Deleting data while keeping the account "permanently retains analytics data, including raw dictation data" ([data requests](https://docs.wisprflow.ai/articles/8254696706-data-requests-get-a-copy-of-your-data-or-ask-us-to-delete-it)).

Two claims need careful handling. The app can see keystrokes system-wide, because it must detect its shortcut. That is not evidence that it logs them, and [Wispr says it does not](https://wisprflow.ai/dictation-blogs/is-wispr-flow-safe-security-and-privacy). The [April investigation](https://www.wensenwu.com/thoughts/wispr-flow-investigation) quoted hourly uploads with sharing off, but its logs describe metadata only. Separately, accounts of a user being banned after reporting screenshot uploads come mostly from competitors ([EmberType](https://embertype.com/blog/the-day-wispr-flow-banned-a-user/), C, S), and the original thread was not seen. **No confirmed breach or lawsuit was found**, which is absence of evidence rather than proof.

### Reliability and weight are the product gaps

Flow cannot transcribe without a connection in normal use. Desktop keeps the audio for retry and Android refuses to start ([status alerts](https://docs.wisprflow.ai/articles/8923966034-service-status-alerts-incident-banners-and-slow-dictation-notifications)). One Wispr page mentions an iOS backup or offline mode without explaining it. In June 2026 Wispr published candid explanations of outages, citing supplier failures, its own scaling changes and failover that did not hold ([What's new](https://wisprflow.ai/whats-new)).

Memory reports conflict. A competitor recorded about **1.7 GB idle across 12 processes** ([OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow), C), while a reviewer saw about 166 MB, possibly for only one process ([Technovice](https://www.technovice.net/post/wispr-flow-review), S). Measure it directly before making any claim. User ratings also diverge: about 4.8 out of 5 on the US App Store ([App Store](https://apps.apple.com/us/app/wispr-flow/id6497229487?see-all=reviews), S), against about 2.6 to 2.7 on Trustpilot from fewer than 50 reviews ([Trustpilot](https://uk.trustpilot.com/review/wisprflow.ai?page=2), S).

### What it costs

Conversions use A$1 = US$0.6491, the Reserve Bank rate for 31 December 2026 ([RBA](https://www.rba.gov.au/), S). Wispr fixes prices by currency and excludes tax, so an Australian checkout may show a different figure.

| Plan | USD | Approx. AUD | Source |
|---|---|---|---|
| Free, desktop | $0; soft limit 2,000 words a week, hard cap 5,000 | A$0 | [Free limits](https://docs.wisprflow.ai/articles/4760791189-free-tier-weekly-word-cap-and-bonus-words-remove-desktop-trial-experiment) |
| Pro, monthly | $15 | A$23.11 | [Plans](https://docs.wisprflow.ai/articles/9559327591-flow-plans-and-what-s-included) |
| Pro, annual | $144 a year | A$221.85 a year, A$18.49 a month | [Plans](https://docs.wisprflow.ai/articles/9559327591-flow-plans-and-what-s-included) |
| Growth, per seat | $23 to $33 a month | A$35.43 to A$50.84 | [Growth](https://docs.wisprflow.ai/articles/1841503498-sign-up-for-flow-growth) |

These prices are per user, and free limits vary by account. Annual billing pays off only after about ten months of use, so choose monthly for an evaluation. Website subscriptions can be cancelled only from the Mac or Windows app, according to the [billing page](https://docs.wisprflow.ai/articles/4152811715-manage-your-billing-invoices-company-details-payment-method-and-cancellation), although another help page tells Pro users to contact support.

## Open source projects already paid for the lessons

The open projects have converged on one shape: a native key listener, capture that starts before the interface, guarded cleanup, clipboard insertion and local history. Their reversals teach more than their features, because most came from trusting a timer or a flag instead of checking the real event.

| First approach | What they changed to | Evidence |
|---|---|---|
| Restore the clipboard after a fixed delay | Wait until an app has read the text, and check ownership first | [Handy 502](https://github.com/cjpais/Handy/issues/502), [Handy source](https://github.com/cjpais/Handy/blob/main/src-tauri/src/paste_tx/mod.rs) |
| Show "listening" at once | Show it when audio actually arrives | [Handy 1879](https://github.com/cjpais/Handy/issues/1879) |
| Draw the pill, then open the microphone | Open the microphone first | [OpenWhispr changelog](https://github.com/OpenWhispr/openwhispr/blob/main/CHANGELOG.md) |
| Trust the cleanup prompt | Reject changed numbers or flipped negation, then use the original | [VoiceTypr changelog](https://github.com/moinulmoin/voicetypr/blob/main/CHANGELOG.md) |
| Paste the same way everywhere | Type short lines directly into Chromium browsers | [OpenWhispr source](https://github.com/OpenWhispr/openwhispr/blob/main/resources/macos-fast-paste.swift) |

Pasting is the soft underbelly, including for Flow. One commenter, reading Flow's local records, counted **64 missed pastes in 503 dictations on Chrome 155, against 1 in 239 on Chrome 154**, and blamed a new Chrome check on clipboard changes ([VoiceInk 1000](https://github.com/Beingpax/VoiceInk/issues/1000)). The cause was not independently confirmed. Bluetooth is the second trap: one reporter saw AirPods stall for more than a second when restarted soon after a dictation ([FluidVoice 1718](https://github.com/altic-dev/FluidVoice/issues/1718)).

Licences decide how the lessons may be used. Handy, OpenWhispr, Hex, FreeFlow and Amical are MIT. VoiceInk and FluidVoice are GPL-3.0, and VoiceTypr is AGPL-3.0. Since the aim is insight and not derived code, the safest practice is to write behaviour in our own words and keep GPL and AGPL source out of any coding session. This research did read some of that source, so the separation should be recorded. Wispr's terms also forbid reverse engineering its software to reach its source code, algorithms or other intellectual property ([terms](https://wisprflow.ai/terms-of-service)), so the published teardowns should inform understanding only.

### Platform owners now cover the basics

Superwhisper is the strongest paid challenger for control, with local models, the option to use the customer's own API key and a US$249.99 (about A$385) lifetime licence ([Superwhisper](https://superwhisper.com/vs/wispr-flow/pricing), C, S). Aqua Voice is strongest for live text and runs its own speech model, with Pro at US$12 a month (about A$18) and live mode reserved for a dearer plan ([Aqua](https://aquavoice.com/pricing), C, S).

The larger shift is dictation built in by platform owners. Gemini for Mac has dictated into other apps since July 2026, though no price was found for the feature ([Digital Trends](https://www.digitaltrends.com/computing/gemini-on-mac-can-now-type-what-you-say-and-act-on-what-it-sees/), S). Anthropic launched **Claude Quick Write** on 17 December 2026. It is in beta, includes the Free plan, limits each dictation to two minutes, and does not work in terminals or password managers ([Claude help](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop), S). Again, this is an Anthropic product described by an Anthropic model. No independent test against Flow was found.

Treat rival speed rankings with suspicion. Almost every detailed benchmark is published by a company that sells one of the apps, and the same product varies by two to four times between testers.

## macOS 27.3 makes the right permission look dangerous

This is the largest platform risk to a Mac version. Apple has split the old control permission in two. True assistive technologies can apply for a simple Accessibility prompt. Everything else falls under **"System & App Protection Override"** ([27.3 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes)). Granting it in full means acknowledging five categories of access, including the ability to capture every keystroke, then entering a password ([Apple support](https://support.apple.com/en-us/149699)).

The gentler "Choose Apps" option is a trap. Wispr says per-app access "does not pass your key presses to Flow", and that only the full override works for its app ([Wispr's 27.3 guide](https://docs.wisprflow.ai/articles/5675575363-set-up-wispr-flow-on-macos-27-3)). Developers report that the usual trust check still returns true in this state while the shortcut and the synthetic paste both fail ([VoiceInk source](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/VoiceInk/Infrastructure/SystemIntegration/Accessibility/ControlPermission.swift), [Apple forum 860768](https://developer.apple.com/forums/thread/860768), page summary). An app can therefore believe it is ready when it is not.

Existing grants survive the update, so the burden falls on new products such as MockingJay. Apple has not published the entitlement's name or an application form, and Wispr itself uses the override. Plan on not getting an exemption. Onboarding should **prove that a key press arrives**, rather than asking the system whether permission exists.

A limited mode looks possible. One controlled test found that ordinary key-combination shortcuts still fired under Choose Apps, although a bare modifier key did not ([EnviousWispr 4923](https://github.com/saurabhav88/EnviousWispr/issues/4923), page summary, one run per setting). Whether Input Monitoring plus Choose Apps supports a hold-Fn gesture is unknown. Apple's documents suggest it could, but nobody has published the test. That experiment should come before any interface work.

## Build for ownership, not savings

**The models are within reach.** The open source whisper-dictate project reported a 451 ms median from key release to verified insertion with public speech and cleanup endpoints, though over only 12 warm trials on one PC ([whisper-dictate](https://github.com/andrew99666/whisper-dictate)). In a separate 128-case cleanup test, Qwen 3.8 27B on Cerebras passed 114 at a 410 ms median, with nine critical failures ([Whispur PR 132](https://github.com/sophiie-ai/whispur/pull/132)). That failure count is why guards and a raw-text fallback are essential. Neither test states that it was run from Australia, where distance to overseas servers would add delay.

**Local speech is strong; local cleanup is slower.** In a call-centre test with ten Australian speakers, Parakeet v3 made 5.2% word errors against 8.1% for Whisper large-v3 ([AppTek paper](https://arxiv.org/pdf/2604.27543)). Commercial APIs were not in that test. On an older M1 Pro, the small Gemma 4 E2B model took a 780 ms median for cleanup alone and fixed six of nine self-corrections ([Morse PR 211](https://github.com/minor-inventions/morse/pull/211)). Our inference is that a fully offline mode can beat Flow on availability today, but will not match its speed and polish on older Macs.

**The cash saving is smaller than it seems.** At 5,000 words a day, a cheap pairing of Groq speech and Cerebras cleanup works out at about US$5.05 (A$7.78) a month, based on prices read from [Groq](https://console.groq.com/docs/models) and [Cerebras](https://inference-docs.cerebras.ai/models/qwen-3.8-27b) and our usage assumptions. Swapping in streaming speech from Deepgram, which has a Sydney endpoint, raises our estimate to about A$18 to A$24 a month, depending on which quoted price is right and whether dictionary terms cost extra ([Deepgram](https://deepgram.com/pricing), S; [LiteLLM registry](https://raw.githubusercontent.com/BerriAI/litellm/main/model_prices_and_context_window.json)). That roughly equals annual Flow Pro. Only the cheap or local routes save money, and neither repays the development time.

| Goal | Recommendation |
|---|---|
| Good dictation this month | Use Flow's free tier, or Pro monthly. Skip the annual plan until it has proved itself |
| Free and offline | Try Handy first, which is MIT licensed and covers Mac, Windows and Linux |
| Occasional cleanup, already in the Claude app | Try Quick Write, noting its two-minute limit, its terminal gap and our conflict of interest |
| Full Flow parity on five platforms | Do not build it. Wispr has raised US$280 million ([TechCrunch](https://techcrunch.com/2026/08/17/wispr-raises-280m-at-2b-valuation-as-it-looks-beyond-dictation/), S), and even [OpenWhispr](https://github.com/OpenWhispr/openwhispr), a mature open project, has about 200 open issues |
| Ownership, visible privacy, personal vocabulary, offline fallback | Build, on one platform, with a stop rule |

The stop rule should be strict. Use two of the existing tools for a week and log every failure. Build what the log shows is missing. Stop if, after a fortnight of daily use, the prototype does not beat the best alternative on edits needed and dictations lost. No source gave a reliable estimate of build effort, so none is offered here.

## Conclusion: what this implies for MockingJay

The research changes the shape of the problem. Copying Flow's models is unnecessary, and copying its appearance is unwise. The experience worth matching is a promise: the microphone is live when the sound plays, the text appears in about the time it takes to look up, the meaning never changes, and the words are never lost. Most of that depends on engineering discipline around keys, audio, paste and recovery. MockingJay can also go where Flow is structurally weak: transcribing when the network fails, showing exactly what context was used for each dictation, keeping the original wording one key away, and running as a light native app.

The sequence follows from the risks. Test the macOS 27.3 permission states on a clean account first, then paste behaviour across the apps the user actually relies on, then microphone start times with Bluetooth. After that, compare speech and cleanup options on a few hundred of the user's own recordings, because no public benchmark covers Australian push-to-talk dictation. Use 700 ms as a ceiling to measure against, tracking the slowest dictations as well as the median. Judge success by text sent without edits and dictations never lost. Leave meetings and mobile until the desktop loop has earned daily use, and clear the MockingJay name before any public launch.
