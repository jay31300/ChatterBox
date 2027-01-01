# Wispr Flow: visual design, motion, sound, brand and onboarding

## Corrections after direct reading

Second pass, 1 January 2027. wisprflow.ai, docs.wisprflow.ai and Growth Dives were opened and read.

1. **Fyxer, not Wispr:** the "+15% from an education screen" result belongs to Fyxer. It must not be cited as Wispr's. [Growth Dives, 12 June 2026](https://www.growthdives.com/p/how-wispr-nails-onboarding)
2. **Typefaces confirmed:** the rebrand article names Figtree and only says "an editorial serif". Wispr's help centre loads EB Garamond for headlines and Figtree for body. [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide)
3. **Colours:** confirmed in Wispr's own page code or home page script: #1A1A1A, #FFFFEB, #F0D7FF, #034F46, #FFA946, #FF6C4C. #FFBCF2, #7232A6 and #EEEBE3 are also used in the script. #E4E4D0 is supported only as rgb(228,228,208) in a navigation rule. #8A8A80 was not found. The yellow-on-black scheme (#FFFF00) was not found and should be dropped. The main stylesheet is on a blocked host, so roles and type sizes remain third-party readings. [Home page](https://wisprflow.ai/), [What's new](https://wisprflow.ai/whats-new), [flow-stack.js, loaded by the home page](https://github.com/aquaNeon/wispr/blob/beb8130cca3dd9d229bad1c7d66b11413b187232/flow-stack.js)
4. **Website timing:** the earlier 150/240/320 ms scale is not what the home page declares. It declares 200, 400, 600, 800, 1,000 and 1,400 ms, all set to 0 under reduced motion. [Home page](https://wisprflow.ai/)
5. **Hiding live words:** the quote came from the product taste post, not the design post. Users *asked for* streaming and Wispr chose not to build it. [Hiring for product taste](https://wisprflow.ai/post/hiring-for-product-taste)
6. **Latency:** 700 ms is described as what users expect, split into 200 ms speech recognition, 200 ms language model and 200 ms network. It is a target, not a measured result. [Technical challenges](https://wisprflow.ai/post/technical-challenges)
7. **Start sound:** Wispr plays it once the microphone is recording, so the cue means "speak now". Our earlier suggestion matches what they already do. [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free)
8. **Windows shortcut:** new users get Caps Lock for push-to-talk by default, with Ctrl+Win as the alternative. The earlier note gave only Ctrl+Win. [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free), [Hold, don't tap](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows)
9. **Reduced motion:** the processing spinner does stop. Loading dots, switches, dropdowns and toasts keep moving. [Accessibility article](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow)
10. **Practice can be skipped on iPhone:** the "no skipping" claim is not true everywhere. [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide)
11. **Design credits:** Kim (design lead), Olivia (illustration), Hunter (web design), Dee (build). Article by Daniel McCallum, 15 September 2025. [Rebranding Flow](https://wisprflow.ai/rebrand)
12. **Trade marks:** the "Wispr, Wispr Flow, Talk Shop" wording comes from the store's terms, not the main terms. The main terms ban decompiling or reverse engineering to access source code, algorithms or other Wispr intellectual property. [Main terms](https://wisprflow.ai/terms-of-service)

**Images: still not seen.** Product screenshots, the GIFs and the rebrand artwork are on cdn.prod.website-files.com, which is blocked. The only Wispr product visual viewed is the pill drawing embedded as vector code in the home page, described in section 3. No Wispr asset was saved in this repository.

**Access status.** Lines marked [read 1 Jan 2027] were read in full or in the relevant part. Lines marked [Search summary, page not read] still rest on search summaries. Text in quotation marks is verbatim only on [read 1 Jan 2027] lines.

Labels: **[Official]** Wispr's own page or staff. **[Observed in published screenshot/video]** a named third party looked at or recorded the product. **[Third-party claim]** everything else external. **[Inference]** ours. Standards and research sources are labelled **[Standard]** or **[Research]**.

## 1. Brand evolution: designers, rebrand, type, colour, illustration, voice

### Takeaway
The current identity was made largely in-house around one idea, "Voice in Motion", and pairs a quiet sans (Figtree) with an editorial serif on warm neutrals. The transferable lesson is the discipline (one idea, two typefaces with separate jobs, few colours), not the cream-and-serif look, which is now the recognisable part.

### Cited Findings
- [Official] Reason for the rebrand: "With one typeface, one tone, and no unifying concept, our system lacked emotional depth, creative flexibility, and visual distinction." It "wasn't recognizable in a feed, and it wasn't memorable in a moment". [Rebranding Flow](https://wisprflow.ai/rebrand) [read 1 Jan 2027]
- [Official] Six weeks from concept to rollout by an "in-house team of 2.5ish". Credits: Kim, design lead; Olivia, illustration; Hunter, web design; Dee, build. No agency is credited. Published 15 September 2025 by Daniel McCallum. The website was redesigned in two weeks for the iPhone launch. [Rebranding Flow](https://wisprflow.ai/rebrand) [read 1 Jan 2027]
- [Official] Core idea: "Voice in Motion", drawn from philosophy, poetry, flow state and rivers. Rejected category habits: icy blues and purples, dense interface heroes, circuit-like geometry, compact bold sans headers and glossy 3D. References included lifestyle magazines, street posters, vintage Nike stickers and AllTrails. [Rebranding Flow](https://wisprflow.ai/rebrand) [read 1 Jan 2027]
- [Official] Type and colour: Figtree for "clarity in product", an editorial serif for "expressiveness in brand". Palette is "anchored in tones like Lumen and Pulse", with soft neutrals and subtle green accents in CTAs and UI details. [Rebranding Flow](https://wisprflow.ai/rebrand) [read 1 Jan 2027]
- [Official] Illustration: fluid, organic forms showing people mid-thought and mid-gesture, "more like a sketchbook". Layout: gentle curves, soft corners, wide margins and two-column pages. Motion: "Subtle microinteractions and slow fades". [Rebranding Flow](https://wisprflow.ai/rebrand) [read 1 Jan 2027]
- [Official] In September 2025 they were midway through "a sonic brand exploration" and considering an updated brand mark. [Rebranding Flow](https://wisprflow.ai/rebrand) [read 1 Jan 2027]
- [Official] The serif is EB Garamond and the body face Figtree on Wispr's help centre, seen in its font loading code. [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide) [read 1 Jan 2027]. Third parties report weight 400 for website display text. [Refero](https://styles.refero.design/style/ac53825c-1e06-4ae0-8489-cace5c5e0339) [Search summary, page not read]
- [Official] The logo is allowed in two versions only: dark on light, light on dark. [Media Kit](https://wisprflow.ai/media-kit) [read 1 Jan 2027]
- [Third-party claim] An earlier identity is credited to J.D. Reeves, 2023. [Branding Style Guides](https://brandingstyleguides.com/guide/wispr/) [Search summary, page not read]
- [Third-party claim] N4 Studio did strategy, design and Webflow build for the Notetaker launch site, not the identity. [N4](https://www.n4.studio/work/wispr) [Search summary, page not read]
- [Third-party claim] A street campaign staged a Wispr persona against a "legacy assistant" persona. [American Guerrilla Marketing](https://americanguerrillamarketing.com/case-studies/wispr-flow-ai-vs-legacy-street-activation-san-francisco-new-york-city/) [Search summary, page not read]

**Website colour roles, as read by third parties. Hex values confirmed in Wispr's own code are marked in the third column; the roles are not official** ([Refero](https://styles.refero.design/style/ac53825c-1e06-4ae0-8489-cace5c5e0339), [Stylr](https://stylr.dev/styles/wispr-flow)) [Third-party claim] [Search summary, page not read]

| Role | Hex | Found in Wispr code? | Contrast on #ffffeb (our calculation) |
|---|---|---|---|
| Canvas cream | #ffffeb | Yes | n/a |
| Ink | #1a1a1a | Yes | 17.2:1 |
| Primary action, lavender | #f0d7ff | Yes | 1.31:1 as a fill edge; ink text on it is 13.2:1 |
| Secondary panel, forest teal | #034f46 | Yes, as a link hover colour | 9.4:1 |
| Active state, ember orange | #ffa946 | Yes | 1.88:1 |
| Coral, used in the "Cleaning up..." gradient | #ff6c4c | Yes | 2.77:1 |
| Border cream | #e4e4d0 | Yes, as RGB | 1.27:1 |
| Muted text | #8a8a80 | Not found | 3.44:1, below 4.5:1 for body text |

- [Third-party claim] Type scale 14, 16, 20, 24, 32, 48, 64, 120 px. Line height tightens from 1.3 at small sizes to 0.95 at 48 to 64 px and 0.85 at 120 px. [Stylr](https://stylr.dev/styles/wispr-flow) [Search summary, page not read]
- [Official] Website motion declares 200, 400, 600, 800, 1,000 and 1,400 ms durations. Page fades use 600 ms after 100 ms, and reduced motion sets all to zero. [Home page](https://wisprflow.ai/) [read 1 Jan 2027]. A third party reported a 150/240/320 ms scale instead, which the page does not support.
- [Third-party claim] Conflicts: button radius is 12 px per [webdesignhot](https://www.webdesignhot.com/design.md/wispr-flow/), but fully rounded in another summary; section radii 40 to 80 px per [Refero](https://styles.refero.design/style/ac53825c-1e06-4ae0-8489-cace5c5e0339). Unresolved, as the stylesheet is blocked. [Search summary, page not read]
- [Third-party claim] Copy: the May 2026 headline "Say it. It's done." became "Don't type, just speak" in June, with 46% fewer sub-header words. The reviewer calls this an A/B test; that is her reading. [Growth Dives, 12 June 2026](https://www.growthdives.com/p/how-wispr-nails-onboarding) [read 1 Jan 2027]. The June headline is still live, with the promise "4x faster than typing" shown as 45 against 220 wpm. [Home page](https://wisprflow.ai/) [read 1 Jan 2027]

### Inferences
- [Inference] The brand is warm and literary because the product's promise is good writing, not audio.
- [Inference] The pale primary fill only works because the label is near-black. Its edge alone fails 3:1, so copying the scheme could carry an accessibility problem into app controls.

### Gaps
- Official names and hex pairs for Lumen and Pulse, the old palette values and the rebrand artwork were not seen. A brand book is available from Wispr on request. No independent critique was found.

## 2. In-app design: hub, components, dark mode, stats, sharing

### Takeaway
The hub is a left-sidebar utility; the pill is where most use happens. Identity-building stats (words, speed, streak) supply the emotional layer. Dark mode arrived only in October 2026.

### Cited Findings
- [Official] The main window is called the Hub. Sidebar, with Settings and Help at the bottom. Home has transcript history grouped by date, hover actions to copy or flag, word count, shortcut and statistics, plus a weekly-words card. [Navigating the app](https://docs.wisprflow.ai/articles/5096240724-navigating-the-wispr-flow-app-desktop-ios-and-android) [read 1 Jan 2027]
- [Official] Header controls: Toggle sidebar, Notifications, Account. Pages include Dictation, Insights, Style, Dictionary, Snippets and Transforms, which can be locked until dictation is set up. Hub zoom runs from 80% to 150% in six steps, but does not enlarge the Flow Bar. [Accessibility article](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow) [read 1 Jan 2027]
- [Official] Scratchpad is a tabbed rich-text editor with up to five tabs per window. [Scratchpad](https://docs.wisprflow.ai/articles/9618237082-using-the-scratchpad-to-save-and-edit-notes) [Search summary, page not read]
- [Official] Dark mode: dated 19 October 2026, for Mac and Windows, with Light still the default and a System option. [What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]
- [Official] Insights first shipped 24 April 2026 with cards for sharing: usage, a voice profile (archetype, catchphrase, most corrected word) and a leaderboard. On 15 December 2026 it became one page, "Your Flow". Sharing never includes meeting topics or people. [What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]
- [Official] Stats detail: "Top X%" speed rank; lifetime words against milestones, with a book counted as 80,000 words; fixes made; category bars. The day grid shades 0, 1 to 249, 250 to 499, 500 to 749 and 750+ words. Streaks count dictation and meeting days, while the Leaderboard counts dictation only, so the numbers can differ. [Your Usage tab](https://docs.wisprflow.ai/articles/8760230576-your-usage-tab-track-your-dictation-stats-in-wispr-flow) [read 1 Jan 2027]
- [Official] Failure is local: a broken calendar shows its own Retry and the other tiles stay. Example empty state: 'No transcripts found for "<query>"'. [Your Usage tab](https://docs.wisprflow.ai/articles/8760230576-your-usage-tab-track-your-dictation-stats-in-wispr-flow), [Accessibility article](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow) [read 1 Jan 2027]
- [Observed in published screenshot/video] User posts show a "How Fast You Flow" card (154 wpm, top 11%), a shareable Highlights card, a longest streak of 15 days and a 67-day streak. Which post shows which was not separated by the search tool. [Zack Proser](https://zackproser.com/blog/wisprflow-review), [Tool Nerd](https://www.thetoolnerd.com/p/wispr-flow-review-one-year), [Medium, KanikaBK](https://medium.com/@KanikaBK/how-i-completely-stopped-typing-the-free-ai-tool-nobody-tells-you-to-use-with-any-app-02ccb7671101) [Search summary, page not read]
- [Observed in published screenshot/video] A design blog describes a minimal dark floating overlay and a clean light-mode dictionary list. [Abduzeedo](https://abduzeedo.com/wispr-flow-voice-dictation-app) [Search summary, page not read]
- [Third-party claim] A monthly stats recap is sent by email. [DigiStorms](https://www.digistorms.ai/library/brand/wispr-flow) [Search summary, page not read]

### Inferences
- [Inference] Home-as-history is a trust surface first: it proves nothing was lost.
- [Inference] Two differing streak numbers is an avoidable design flaw. Define one metric once.
- [Inference] Streaks reward opening the habit, not its quality. For us, lead with "minutes saved" and "sent without edits", and let users switch streaks off.

### Gaps
- No pixel measurements of hub width, row height, sidebar or density. Only a few empty-state strings were recovered. No official "Wrapped" or year in review was found. Needs hands-on capture from a real install.

## 3. Flow Bar motion, sound and haptics

### Takeaway
The best public measurement says the bar works through growth, not recolouring: a faint handle becomes a dark chip with live bars, plus a start sound, then collapses at once on release.

### Cited Findings
**Official pill drawing, rendered from the home page's embedded vector code and viewed** ([Home page](https://wisprflow.ai/), [flow-stack.js, loaded by the home page](https://github.com/aquaNeon/wispr/blob/beb8130cca3dd9d229bad1c7d66b11413b187232/flow-stack.js)) [Official, marketing demo, not app code] [read 1 Jan 2027]
- What it shows: an X on the left, **10 separate rounded vertical bars** of uneven height in the centre, and a tick on the right. The tallest bar is the sixth; the end bars are almost dots. The drawing is asymmetric, not a smooth centred wave.
- Dark pill and cream: the script sets the bars to #FFFFEB. We rendered them on #1A1A1A, which is our assumption for the background.
- Resting dots are 2.25 px wide with a 2 px gap in white at 40% opacity. Active bars are 3 px wide with a 3 px gap, ranging from 3 to 14 px high.
- Opening uses about 300 ms with an overshoot curve and a 180 ms fade; content springs in over about 280 ms; exit is 240 ms.
- The processing demo reads "Cleaning up..." with an animated lavender, orange, coral, pink and purple gradient. It then labels "Filler identified", "Correction identified" and "Repetition identified".
- Limits: this is website animation driven by scrolling. The app's own timing may differ. Do not reuse the values or code.

**Desktop, frame-by-frame study of a real Mac install, 16 August 2026** ([elizaOS issue 20483, comment by wtfsayo](https://github.com/elizaOS/eliza/issues/20483)) [Observed in published screenshot/video]. This page was fetched directly.
- Idle: thin white handle, about 50 x 8 pt, subtle.
- Active: "The transformation is growth, not recoloring: the handle expands into a taller dark chip."
- Waveform: about 11 dense white bars on dark, driven by live audio; they "flatline in silence".
- Sequence: dots appear one frame before bars move, separating activated from hearing.
- Sound: start cue on activation, end cue on release.
- Release: "the chip collapses immediately; the processing state is brief and understated."
- Limits: one 3.5 s synthesised hold, sampled about every 150 ms. Animation durations finer than that are not measurable from it.
- That project's own version (not Wispr's) grows a 48 x 10 handle to an 80 x 28 chip with nine bars, uses a 150 ms click/hold threshold, and treats a flat waveform as a truthful dead-mic signal.

**Official behaviour**
- [Official] Right-clicking the resting bar opens its menu. The separate "three statuses" wording was not found on the current page, so treat resting, recording and processing as descriptive. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop) [read 1 Jan 2027]
- [Official] Edge options are bottom (default), left and right; added 9 July 2026 because the bar could cover controls such as Gmail's send button. It snaps, remembers its edge, and follows the display holding the cursor. Full-screen apps move it to the bottom. [Move and dock](https://docs.wisprflow.ai/articles/1790396454-move-and-dock-the-flow-bar-on-desktop), [What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]
- [Official] The resting bar can be hidden for one hour or indefinitely; the tray icon remains, and clicks pass through while it is hidden. [Flow Bar troubleshooting](https://docs.wisprflow.ai/articles/5002934560-why-is-the-wispr-bar-is-not-appearing-or-disappearing) [read 1 Jan 2027]
- [Official] Hands-free: double-tap push-to-talk within half a second, or click the bar. Stop with the shortcut or stop (■) icon; X or Escape cancels, with Undo. Users are told to "speak after the start sound, which plays once your microphone is recording". [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free) [read 1 Jan 2027]
- [Official] Accident handling: a release within 500 ms waits another 500 ms for a second tap, then shows "Don't tap. Hold down". An unrelated extra key cancels only in the first second. [Hold, don't tap](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows) [read 1 Jan 2027]
- [Official] Recovery: cancelled audio over 500 ms can be retried for up to 14 days if storage is allowed. Notices offer Undo, Recover text, Insert or Retry. [Hold, don't tap](https://docs.wisprflow.ai/articles/4363488655-dictation-starts-but-nothing-is-recorded-cancelled-dictation-and-hold-don-t-tap-notifications-mac-windows), [Longer sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes) [read 1 Jan 2027]
- [Official] Since 9 October 2026 Flow warns straight away when the microphone picks up no sound. [What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]
- [Official] Notification actions show a tick when pressed, because clicks previously felt unresponsive. Categories can be muted separately. 31 March 2026. [What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]
- [Official] Only one Flow Bar notice shows at a time; Escape, close or a new dictation clears it. [Longer sessions](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes) [Search summary, page not read] The linked page was read and does not say this, so treat it as unconfirmed.
- [Official] Left click on the bar starts hands-free; right click opens language and microphone. A language picker was added later. [Changelog](https://roadmap.flowvoice.ai/changelog) [Search summary, page not read]
- [Official] Dictation sounds can be switched on or off. Mute-other-audio excludes Flow's own cues on macOS 14.2 and later. [Auto-mute](https://docs.wisprflow.ai/articles/7231650589-auto-mute-music-while-dictating-on-macos-how-audio-detection-works) [read 1 Jan 2027]

**Mobile**
- [Official] iPhone keyboard start and stop sounds were added 27 November 2026 and follow the Interaction sounds setting. [What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]. Settings list "Keyboard feedback" under General and interaction sounds under Audio, without saying whether the first controls haptics. [Navigating the app](https://docs.wisprflow.ai/articles/5096240724-navigating-the-wispr-flow-app-desktop-ios-and-android) [read 1 Jan 2027]
- [Official] Android hands-free vibrates at 3:59 to warn of a five-minute limit; the bubble is 56 dp at 1.0x and defaults to 0.85x, with optional shrinking to an icon or dot. [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free), [Bubble size](https://docs.wisprflow.ai/articles/2807859589-customize-flow-bubble-size-and-shrink-behavior-on-android) [read 1 Jan 2027]

**Designer commentary**
- [Official] "We wanted Flow to disappear while you spoke. So we showed almost nothing, waited until the thought was finished, and pasted the correctly formatted final text." Users said they wanted streaming; the team judged that reading and fixing it mid-sentence pulled attention from the thought. It required a "latency budget of under a second". [Hiring for product taste](https://wisprflow.ai/post/hiring-for-product-taste) [read 1 Jan 2027]
- [Official] Aditya Mankare calls the bar "small, persistent" so it "signals availability without noise", and says they "prioritized responsiveness over visible feedback". 18 July 2025. [Designing a natural and useful voice interface](https://wisprflow.ai/post/designing-a-natural-and-useful-voice-interface) [read 1 Jan 2027]

### Inferences
- [Inference] Silence is information: bars must be driven by real microphone level and never by a canned loop.
- [Inference] Follow the same rule as Wispr: play the cue only once capture is live, and keep the cue out of the transcript. Show "starting" visually until then, as Bluetooth microphones may start slowly. [Missing first words](https://docs.wisprflow.ai/articles/3566082841-fix-missing-first-words-in-transcriptions) [read 1 Jan 2027]

### Gaps
- No published pitch, length, loudness or sound-designer credit; no app-level easing or durations; no documented iPhone haptic pattern. The public web demo code references start and stop sound files, which were deliberately not downloaded. No user reviews assessing the sounds were found.

## 4. Onboarding, step by step

### Takeaway
It is long (16 steps, about 8 minutes, in one teardown) yet praised, because each step answers a doubt and dictations rise in difficulty. Wispr has also pushed users towards dictating in their own apps.

### Cited Findings
**Desktop sequence, our composite from several sources. Exact order varies by platform and plan, and was not verified in the app.** Rows 1 and 3 to 8 [read 1 Jan 2027]; rows 2 and 9 [Search summary, page not read]

| Step | What happens | Source |
|---|---|---|
| 1 | Sign in through the browser | [Official: Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide) |
| 2 | "Which of these resonate with you?" lists problems solved. The reviewer calls it the very first screen; the current docs list Welcome and "Where did you hear about us?" first | [Observed: Berman](https://kristenberman.substack.com/p/wispr-flow-8-lessons-from-the-best) |
| 3 | "How can Flow help you?": Dictation, Notetaker or both, which tailors what follows | [Official: Product-aware onboarding](https://docs.wisprflow.ai/articles/5926242953-product-aware-onboarding-choosing-dictation-notetaker-or-both-macos) |
| 4 | "Where do you spend time typing?" and other questions; "About yourself"; a Privacy screen offering Improve the model for everyone or Don't use my data for training | [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide), [Growth Dives, 12 June 2026](https://www.growthdives.com/p/how-wispr-nails-onboarding) |
| 5 | Permissions: Accessibility and microphone on Mac, microphone on Windows. Buttons say Allow on Mac, Open settings on Windows. Grants are detected automatically and Continue stays blocked until done | [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide) |
| 6 | "Speak to test your microphone", then "Do you see the bars light up?". Built-in microphone is chosen by default; each failure has its own message and action | [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide) |
| 7 | Press the displayed shortcut: Fn on Mac, Ctrl+Opt without Fn, Caps Lock for new Windows users (Ctrl+Win offered) | [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide), [Hands-free](https://docs.wisprflow.ai/articles/6391241694-use-flow-hands-free) |
| 8 | Languages, practice dictations, time-savings screen, then the Hub opens. Reopening resumes at the first incomplete page | [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide), [Product-aware onboarding](https://docs.wisprflow.ai/articles/5926242953-product-aware-onboarding-choosing-dictation-notetaker-or-both-macos) |
| 9 | Style personalisation | [Observed: Berman](https://kristenberman.substack.com/p/wispr-flow-8-lessons-from-the-best), [Growth Dives](https://www.growthdives.com/p/how-wispr-nails-onboarding) |

- [Observed in published screenshot/video] 16 steps in 8 minutes, grouped as signup, permissions, setup, learn, personalise. Four speaking moments rise in difficulty: microphone test, Slack line, email, list. Apps are mock-ups, text is scripted and success is praised at once ("Well done!", "List created!"). [Growth Dives, 12 June 2026](https://www.growthdives.com/p/how-wispr-nails-onboarding) [read 1 Jan 2027]
- [Observed in published screenshot/video] The email script contains a deliberate slip, "Umm Hi Greg... Friday at 3, no actually 4?", and returns a clean email. This demonstrates the product's value inside the lesson. [Growth Dives, 12 June 2026](https://www.growthdives.com/p/how-wispr-nails-onboarding) [read 1 Jan 2027]
- [Official, Wispr-authored article on Attio's site, June 2026] The old flow ended after one dictation into a simulated Slack box. It was replaced by three uses: core behaviour, an auto-formatted email, and a whispered note. No lift figure is given. [Replace the workflow](https://atlas.attio.com/replace-the-workflow) [Search summary, page not read]
- [Third-party claim] **Not Wispr data.** James Troughton of Fyxer says Fyxer's own education screen before a permission request raised connection rates about 15%, and that users who reach the aha moment in the first day or two retain about 4x better. [Growth Dives, 12 June 2026](https://www.growthdives.com/p/how-wispr-nails-onboarding) [read 1 Jan 2027]
- [Third-party claim] Irrational Labs' eight lessons: build a mental model in sign-up; teach just in time; no skipping; low-stakes sandbox; make errors hard; make progress feel faster ("one more step"); get users to invest; use required onboarding as a filter. [Berman](https://kristenberman.substack.com/p/wispr-flow-8-lessons-from-the-best) [Search summary, page not read]
- [Observed in published screenshot/video] It asks the intended use, then demonstrates in that context, with a picture-in-picture tutorial. [Built for Mars](https://builtformars.com/design-examples/onboarding-examples) [Search summary, page not read]
- [Third-party claim, attributed to TechCrunch] Many non-technical users tried Flow only inside its own app, so onboarding was changed to guide them into apps they already use. [Product Growth](https://www.productgrowth.blog/p/wispr-flow-growth-teardown) [Search summary, page not read]
- [Official] iPhone practice can ask for any phrase, an email and a whispered phrase. Skip can bypass it. [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide) [read 1 Jan 2027]. Home then shows "Try Flow first" and keeps other areas locked until the user dictates in another app, with a choice of to-dos, a quick message or an email and a Picture-in-Picture guide. Notetaker is never locked. [Try Flow in your apps](https://docs.wisprflow.ai/articles/7523910584-try-flow-in-your-apps-ios-post-onboarding-experience) [read 1 Jan 2027]
- [Third-party claim] iOS: 18 steps with a forced dictation test ([ScreensDesign](https://screensdesign.com/showcase/wispr-flow-ai-voice-keyboard)); an 11-screen account setup flow ([Vibecode](https://www.vibecodeapp.com/design-library/apps/wispr-flow)). Mobbin has a 21-screen flow behind login ([GitHub issue](https://github.com/getdictus/dictus-ios/issues/845)). [Search summary, page not read]
- [Official] iPhone needs keyboard Full Access and microphone access. Android needs microphone, display over other apps and an accessibility service, with a consent screen first. [Setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide) [read 1 Jan 2027]
- [Observed in published screenshot/video] Weakness: a returning desktop user was treated as new on Android. [Riya Jawandhiya](https://riyajawandhiya.medium.com/wispr-flow-remembered-my-word-count-but-forgot-i-was-already-a-user-07e11b6e0889) [Search summary, page not read]
- [Third-party claim] Trial: 14 days of Pro, no card. [DigiStorms](https://www.digistorms.ai/library/brand/wispr-flow), [Berman](https://kristenberman.substack.com/p/wispr-flow-8-lessons-from-the-best). [ScreensDesign](https://screensdesign.com/showcase/wispr-flow-ai-voice-keyboard) also lists "No Free Trial, Soft Paywall", which conflicts and may describe only the App Store paywall. [Search summary, page not read]
- [Third-party claim] Email: a welcome that asks for one dictation that day ([Nitrosend](https://nitrosend.com/email-examples/welcome/saas)); near-daily single-action nudges in week one, then monthly recap, expiry warning and one-click NPS ([DigiStorms](https://www.digistorms.ai/library/brand/wispr-flow)); expiry subject "Your Flow Pro access ends soon" ([DigiStorms blog](https://www.digistorms.ai/blog/lifecycle-email-marketing-examples)). [Search summary, page not read]

**Funnel data, all company-reported and unaudited**
- [Official] After six months the average user types 72% of their characters with Flow, across nearly 70 apps and sites. [Media Kit](https://wisprflow.ai/media-kit) [read 1 Jan 2027]
- [Official] About 20% paid conversion ([Product Hunt](https://www.producthunt.com/p/wisprflow/how-wispr-flow-found-pmf-through-a-pivot)); 19% in June 2025 ([TechCrunch](https://techcrunch.com/2025/06/03/wispr-flow-releases-ios-app-in-a-bid-to-make-dictation-feel-effortless/)). [Search summary, page not read]
- [Official] 70% retention over 12 months, stated by the CEO ([TechCrunch, Nov 2025](https://techcrunch.com/2025/11/20/as-its-voice-dectation-app-takes-off-wispr-secures-25m-from-notable-capital/)). [Wikipedia](https://en.wikipedia.org/wiki/Wispr_Flow) gives about 80% at six months. Definitions were not found. [Search summary, page not read]

### Inferences
- [Inference] There are two aha moments: clean text from messy speech (sandbox), then it appearing in your own app. The second is the better predictor of habit, which we should test.
- [Inference] Even Wispr allows skipping of iPhone practice. We should offer a visible "set up later" everywhere, with the consequence explained.

**Recommended onboarding for our product (ours, target under 4 minutes)**
1. One line of promise and a 10 s demo. No account if local mode is offered.
2. "Where will you use this most?" The answer chooses the practice task.
3. Microphone: explain, then prompt. Live meter as immediate proof.
4. Press the shortcut. Offer hold or toggle as equals.
5. Dictate one messy sentence, with raw speech and cleaned result side by side.
6. Accessibility permission, asked only now: "so your words can appear in other apps".
7. Dictate into the user's real app. This is the activation event.
8. Show how to undo and recover. Then the data choice in plain English. Style comes later, on day two.

If audio goes to a server, move the data choice before step 3. Instrument each step, time to first real-app insertion, and repeat use on days 2 and 7.

### Gaps
- No per-step drop-off or activation rate was found. Exact permission copy, practice scripts and full email set were not recovered.

## 5. Product philosophy

### Takeaway
Three ideas recur: text should need no edits, the interface should disappear, and speaking is a habit that must be taught.

### Cited Findings
- [Official] "Zero edit rate": "you shouldn't have to edit anything before hitting send". Every mistake "feels like a paper cut". Voice is "fundamentally a trust game". [The Master Plan](https://wisprflow.ai/post/the-master-plan) [read 1 Jan 2027]
- [Official] Kothari claims 85% zero edit against about 10% for Apple and Google. No public method was found. [World of DaaS](https://www.worldofdaas.com/p/wisprflow-tanay-kothari), [AIX Ventures](https://www.aixventures.com/fireside-chat-with-tanay-kothari-at-wispr-flow) [Search summary, page not read]
- [Official] Users "expect" text within 700 ms of stopping; the stated budget is under 200 ms each for speech recognition and language model, and at most 200 ms for network. [Technical challenges](https://wisprflow.ai/post/technical-challenges) [read 1 Jan 2027]. In July 2026 they reported latency down 30% since the start of the year. [What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]. A 54% fall in slow desktop dictations after Canto 1 rests on a summary. [Canto 1](https://wisprflow.ai/canto-1-results) [Search summary, page not read]
- [Official] Flow is described as "an invisible user interface", so teaching people to speak instead of type is a design problem. The aim is a product that "never makes the same mistake twice", and one that tells users when and what to review. [Technical challenges](https://wisprflow.ai/post/technical-challenges) [read 1 Jan 2027]
- [Official] Taste includes knowing where constraints are real, where they can be bent, and where another idea raises the ceiling. Wispr's shelved "Lens" product failed user observation because people had no clear moment to use it: "Without a trigger, there was no habit." The CEO treats data loss as a metric that should always be zero. [Hiring for product taste](https://wisprflow.ai/post/hiring-for-product-taste) [read 1 Jan 2027]
- [Official] Habit curve: about 20% of laptop work by voice in month one, rising to about 80% after four months. [World of DaaS](https://www.worldofdaas.com/p/wisprflow-tanay-kothari). A related figure is about 100 dictations a day. [Product Hunt](https://www.producthunt.com/p/wisprflow/how-wispr-flow-found-pmf-through-a-pivot) [Search summary, page not read]
- [Official] "Currently engaged" users, still active more than a week after sign-up, are the daily-active measure they optimise. [Replace the workflow](https://atlas.attio.com/replace-the-workflow) [Search summary, page not read]

### Inferences
- [Inference] "Feels good" is mostly fast, clean and reversible. Visual polish amplifies those; it cannot replace them.
- [Inference] Measure edits within about 60 s of insertion, locally. Silence is not proof of satisfaction, as users may fix errors elsewhere or give up.

### Gaps
- No independent verification of zero edit rate, retention or latency.
- One search summary said Kothari sat in on the first 500 onboarding calls, without a clear source. A second search could not confirm it.

## 6. Perceived latency: evidence and a pill specification

### Takeaway
Acknowledge the key inside 100 ms, show truthful input during speech, deliver text inside 1 s, and explain anything slower. Wispr's case for hiding live text is plausible, but one controlled study found benefits from showing it, so make it an option.

### Cited Findings
- [Standard] 0.1 s feels instantaneous; 1 s preserves flow of thought; 10 s is the limit of attention, beyond which show percent done and a clear way to interrupt. [NN/g](https://www.nngroup.com/articles/response-times-3-important-limits/) [Search summary, page not read]
- [Research] Counter-evidence: "Voice Typing" (Kumar, Paek, Lee, CHI 2012) transcribed utterances as produced and found lower error, effort and frustration than conventional dictation on touchscreens. It predates LLM clean-up, and I saw secondary summaries only. [ACM](https://dl.acm.org/doi/abs/10.1145/2207676.2208386), [Microsoft Research](https://www.microsoft.com/en-us/research/publication/voice-typing-new-speech-interaction-model-dictation-touchscreen-devices-2/) [Search summary, page not read]
- [Research] Partial results are of relatively lower quality. [Partial Rewriting for Multi-Stage ASR](https://arxiv.org/pdf/2312.09463) [Search summary, page not read]
- [Third-party claim] Showing partial results makes systems feel more responsive; no study data given. [Keen Research](https://keenresearch.com/blog/evaluation/evaluating-asr-systems-part-3-latency-responsiveness.html) [Search summary, page not read]
- [Research] In a warehouse-scanning task, richer auditory feedback lowered perceived workload, frustration and annoyance compared with conventional earcons. [ACM](https://dl.acm.org/doi/fullHtml/10.1145/3673805.3673822) [Search summary, page not read]
- [Standard] Motion must not be the only channel for important information. [HIG Motion](https://developer.apple.com/design/human-interface-guidelines/motion) [Search summary, page not read]

### Inferences
**Pill specification. All values are our starting points to test, not Wispr measurements**

| State | Trigger and time | Visual | Sound or haptic | VoiceOver |
|---|---|---|---|---|
| Ready | resting | small outlined mark, optional | none | "Ready" on focus |
| Armed | key down; first frame under 50 ms, hard limit 100 ms | grows over 120 to 160 ms, no overshoot | soft cue, about 80 ms; light tap | "Recording" |
| Hearing | real voice level detected | live level, 30 to 60 fps, attack about 30 ms, release about 150 ms | none | none |
| No input | 1.5 s flat level | flat line plus "Can't hear you" and mic name | none | announce once |
| Finishing | key up, under 100 ms | settles to still or one gentle sweep | lower-pitched end cue, about 80 ms | none |
| Slow | after 1 s | "Still working" | none | announce once |
| Very slow | after 5 s | "Audio saved. Retry or cancel" | none | announce |
| Done | text inserted | collapse in 120 to 180 ms; brief tick only if slow | none by default | "Inserted" |
| Failed | any time | stays until dismissed; icon, words, one action | error cue; distinct tap | announce |

- [Inference] Never show fake percentages. A sub-second job needs no spinner.
- [Inference] Save audio before sending. Failure must never cost the user their words. Every error offers the single best next action: Retry, Copy, Paste here or Choose microphone.
- [Inference] If focus changed while processing, do not paste blindly. Offer "Paste here" or Copy.
- [Inference] Perceived wait starts at key up, so report p50, p95 and share over 1 s from key up to visible text.

### Gaps
- No study was found on optimum start-cue timing or clipped first words, nor a modern comparison of live against final-only text with LLM clean-up. Run our own test.

## 7. Accessibility

### Takeaway
Wispr documents reduced-motion and screen-reader support, including known gaps. A keyboard-accessible, zoomable pill, equal hold and toggle modes, complete reduced-motion coverage and a published conformance statement are openings for us.

### Cited Findings
- [Official] Reduce Motion is followed on every platform. On desktop it stops tip movement, meeting-processing animation, loading pulses and the rotating processing spinner. Loading dots, switches, dropdowns and toasts keep moving. On iPhone it skips the intro video and keeps "Processing..." static; increased contrast does the latter too. [Accessibility article](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow) [read 1 Jan 2027]
- [Official] Tested with VoiceOver, NVDA, JAWS and TalkBack; no verification on Linux. [Accessibility article](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow) [read 1 Jan 2027]
- [Official] Published gaps: **the Flow Bar's own menu cannot be used by keyboard**; zoom does not affect the Flow Bar; some switches have no spoken name; iPhone key labels ignore text size; Android list edit and delete need a swipe with no TalkBack alternative; looping setup videos have no description. [Accessibility article](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow) [read 1 Jan 2027]
- [Official] iPhone states are spoken and shown as "Starting...", "Listening...", "Processing...", then "Taking longer than usual...". [Accessibility article](https://docs.wisprflow.ai/articles/3941699399-keyboard-and-screen-reader-accessibility-in-wispr-flow) [read 1 Jan 2027]
- [Official] Wispr markets to people with pain, vision or mobility challenges, with quotes from users with Parkinson's, arthritis and RSI. [Accessibility page](https://wisprflow.ai/accessibility) [read 1 Jan 2027]
- [Standard] WCAG 2.2: 3:1 for non-text UI ([WCAG 2.2](https://www.w3.org/TR/WCAG22/)) and 24 x 24 CSS px minimum targets, with exceptions ([Target size](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html)). [Search summary, page not read]
- [Standard] Apple: pair audio cues with haptics for those who cannot hear them; reduce repetitive, zooming and peripheral motion under Reduce Motion ([HIG Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)). Keep haptics optional, short and consistent with system meanings ([HIG Haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics.md)). [Search summary, page not read]
- [Third-party claim, vendor blogs including competitors] Holding a key can aggravate RSI; toggle mode or a foot pedal is advised. No clinical evidence was found. [Voibe](https://www.getvoibe.com/resources/best-dictation-software-for-rsi/), [Dicta](https://dicta.to/blog/dictation-rsi-carpal-tunnel-mac/) [Search summary, page not read]

### Inferences
**Requirements for us** [Inference]
- Reduced motion: replace growth with a 100 ms fade and the waveform with a stepped level meter. Apply to every animation, including processing and toasts.
- Contrast: a dark pill on a black background has almost no edge (our suggested #12181F on #000000 is 1.18:1). Add a permanent light outline; test on white, black and photographic wallpapers.
- State must never rely on colour, motion or sound alone. Every cue has a visual twin; every visual state has text available.
- VoiceOver: use concise announcements, and stop them while recording so speech output is not transcribed. Recommend headphones in that mode.
- Pill: every menu row and action must work by keyboard and screen reader, and the pill must scale with the app's zoom setting. Both are published gaps in Flow.
- RSI: ask hold or toggle during setup; single-key, mouse, foot pedal and Shortcuts triggers; no rapid double-tap as the only route; adjustable thresholds.
- Hearing impairment: offer an optional live caption mode and adjustable pill size.
- Speech differences: allow long pauses and never auto-stop by default in hold or toggle modes.
- Controls may look small, but hit areas should be at least 24 x 24 px on desktop and, as our target, 44 x 44 pt on touch.

### Gaps
- No VPAT, WCAG conformance statement or independent accessibility audit of Wispr was found.

## 8. What to do differently, and legal caution

### Takeaway
Borrow behaviour and standards, not identity. Keep hold-to-talk, truthful levels and fast insertion; change the name, silhouette, colours, type pairing, sounds, copy and onboarding script. Get professional trade mark clearance before launch.

### Cited Findings
- [Official] The store terms claim "Wispr", "Wispr Flow", "Talk Shop", plus associated logos, names, designs and slogans as trade marks. [Store terms](https://store.wisprflow.ai/policies/terms-of-service) [Search summary, page not read]
- [Official] The main terms forbid users to "take apart, decompile or reverse engineer any part of the Services in an effort to access source code, algorithms, or other Wispr intellectual property". Our teardown should stay with public pages and ordinary use. [Main terms](https://wisprflow.ai/terms-of-service) [read 1 Jan 2027]
- [Third-party claim] An aggregator lists about 19 class 9 filings by Wispr AI, including WISPR FLOW (serial 50174661, classes 9 and 42, filed 21 October 2026) and WISPR NOTETAKER (50174932). [FoxAPIs](https://foxapis.com/trademarks/owner/wispr-ai-inc/). WISPR VOICE is serial 98145525, filed August 2023. [Trademark Elite](https://www.trademarkelite.com/trademark/trademark-detail/98145525/WISPR-VOICE). No registration was confirmed; check USPTO directly. [Search summary, page not read]
- [Third-party claim] An unrelated party also holds a WISPR mark: Wisc Med, registration 6059630, otoscopes. [Justia](https://trademarks.justia.com/882/06/wispr-88206646.html) [Search summary, page not read]
- [Research] US GUI trade dress generally needs distinctiveness, non-functionality and likely confusion. Functional elements may be protectable in combination, and one commentary says deliberate copying may be evidence. The tool did not separate which source makes which point, and some are decades old. [WilmerHale, 2002](https://www.wilmerhale.com/en/insights/publications/protecting-a-companys-graphical-user-interface-may-6-2002), [Richmond JOLT](http://jolt.richmond.edu/jolt-archive/v4i2/musone.html), [Turley Law](https://turleylaw.com/blog/trade-dress-protection-websites-digital-products), [Revision Legal](https://revisionlegal.com/trademark/trademark-law/trade-dress-protection-legal-guide/) [Search summary, page not read]

### Inferences (not legal advice)

| Area | Avoid | Our direction |
|---|---|---|
| Name | Wispr, Whisper, Flow, "Flow Bar", "Flow Bubble", "How Fast You Flow" | A name unrelated to whispering or flowing. Search Australian, US, UK and EU registers, domains and app stores. "ChatterBox", the repository name, needs its own clearance: it is a common word and probably crowded |
| Pill | dark capsule with X, about 10 uneven rounded bars and a tick; white handle that grows | One continuous ribbon or a five-step level block beside a text state; side-anchored by default |
| Palette | cream, lavender, forest teal and ember orange together | Cool slate neutrals and one cyan signal, below |
| Type | EB Garamond with Figtree | One family with strong tabular figures, or the system face in-app; a different brand display face |
| Sound | recording or imitating Wispr's cues | Original two-note motif: rising start, falling end, low volume, off switch |
| Concept | "Voice in Motion" | Lead with control: "See what changed. Undo anything." |
| Stats | words and streak first | Sent without edits, minutes saved, private local calculation |
| Onboarding | the same simulated Slack, email, whisper sequence | User's own use case, then own app |

**Starter palette (ours, contrast calculated)**

| Token | Hex | On | Ratio |
|---|---|---|---|
| Night surface | #12181F | white | 17.9:1 |
| Night text | #F2F5F7 | #12181F | 16.3:1 |
| Night secondary text | #9BA7B3 | #12181F | 7.3:1 |
| Night outline | #6B7887 | #12181F | 4.0:1 |
| Listening signal | #4CC2E0 | #12181F | 8.6:1 |
| Warning | #F2B544 | #12181F | 9.8:1 |
| Error | #FF7A6B | #12181F | 7.0:1 |
| Day surface | #F4F6F8 | #12181F | 16.5:1 |
| Day accent text | #0B6E87 | #F4F6F8 | 5.4:1 |
| Day secondary text | #566270 | #F4F6F8 | 5.7:1 |

**Starter system** [Inference]: 4 px spacing grid; 13 to 14 px hub body; 36 to 40 px rows; radii 6, 10 and full; 120 ms micro, 180 ms standard, 240 ms panel; ease-out entering, faster exit; light, dark and system themes from day one.

**Five principles for comparable polish** [Inference]
1. Truthful: every signal reflects the real microphone or job state.
2. Fast first: spend engineering time on key-to-feedback and release-to-text before ornament.
3. Quiet: one notice at a time, no confetti in the work path.
4. Reversible: original words, undo and retry always within one action.
5. Inclusive by default: hold and toggle equal, no single-channel cue.

### Gaps
- No reported trade mark or trade dress dispute involving Wispr was found. That is not clearance.
- No Australian, UK or EU register searches were done and no registration status was confirmed. Counsel should check current trade dress authority.
- **Best next step:** a one-hour capture of ordinary use on an installed copy, after checking the terms, at 60 fps with audio, covering bar durations, easing, cue length, hub dimensions and exact onboarding order.

## Could not read

- cdn.prod.website-files.com is blocked. It holds the site stylesheet, all Hub and Flow Bar screenshots, the dark mode image, Insights images and rebrand artwork.
- Images in the Growth Dives article are on a separate image host and were not fetched.
- All links still tagged "Search summary, page not read" were not opened. Mobbin needs a login. YouTube, App Store screenshots and podcasts were not viewed.

## Blocked pages worth reading

1. https://cdn.prod.website-files.com/682f84b3838c89f8ff7667db/css/flowsite-dev.webflow.shared.d5c731e43.min.css (all colour, type and radius tokens)
2. https://cdn.prod.website-files.com/682fa12727f78b943ed45584/6ad6374a4e48552bfc782017_ui_dark_dictation_480x240.png (dark mode Hub)
3. https://cdn.prod.website-files.com/682fa12727f78b943ed45584/6a3dcd4b5e942844812a8925_CleanShot%202026-06-25%20at%2017.01.06%402x.png (Insights)
4. https://cdn.prod.website-files.com/682f84b3838c89f8ff7667db/68c51799da1d1ea0ab5b6022_rebr-9-v2.svg (rebrand artwork in the colour section)
5. https://cdn.prod.website-files.com/682fa12727f78b943ed45584/69cd48504a0c73eedc44a18f_Screenshot%202026-04-01%20at%209.30.47%E2%80%AFAM.png (notification design)
6. https://kristenberman.substack.com/p/wispr-flow-8-lessons-from-the-best
7. https://atlas.attio.com/replace-the-workflow
8. https://www.vibecodeapp.com/design-library/apps/wispr-flow
9. https://styles.refero.design/style/ac53825c-1e06-4ae0-8489-cace5c5e0339
10. https://www.digistorms.ai/library/brand/wispr-flow
