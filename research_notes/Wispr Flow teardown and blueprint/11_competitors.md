# Commercial competitors to Wispr Flow (as of 1 January 2027)

**How far to trust this.** Direct page reads were blocked for every host tried except GitHub. Only GitHub pages were read, through a page summariser. Everything else comes from search summaries, many limited to official vendor or platform domains, and is marked **[Search summary, page not read]**. In tables, a note underneath says which entries this covers.

**Source flags**
- **[V]** vendor describing its own product. Useful for price and features, weak for performance.
- **[C]** competitor, or a vendor comparing itself with rivals. Biased.
- **[P]** platform owner's official documentation.
- **[I]** press or an individual with no evident rival product.
- **[S]** secondary blog or aggregator, often affiliate or SEO content.

**Conflict note:** these notes were written by a Claude model and discuss Claude Quick Write, an Anthropic product. Weigh that section accordingly.

**Currency:** the Reserve Bank of Australia showed about 0.649 USD per AUD on 31 December 2026 ([RBA](https://www.rba.gov.au/)); one market source gave 0.6475 ([Macrotrends](https://www.macrotrends.net/2551/australian-us-dollar-exchange-rate-historical-chart)). AUD figures use **US$1 = A$1.54**, are rounded, and exclude GST and card fees. [Search summary, page not read]

## 1. How do the main products compare?

### Takeaway
No one beats Wispr Flow on everything. Superwhisper is the strongest challenger for control, local models, bring your own key and lifetime pricing. Aqua is strongest for live text and has its own speech model. Willow sells speed and an uncapped free plan. The bigger change is that Claude Desktop and Gemini for Mac now offer clean dictation into other apps, and Claude's is on its free plan.

### Comparison table
Latency is the time from stopping to text appearing. Almost every figure comes from an interested party (see section 2).

| Product | Price USD (approx. AUD) | Processing | Live text | Reported latency | Context, modes, editing | Platforms |
|---|---|---|---|---|---|---|
| **Wispr Flow** | Free with weekly cap; Pro $15/mo or $144/yr (A$23 / A$222) [V] | Cloud only | No, inserts at end | 693 ms mean [C: OnType]; 400 to 900 ms [C: Willow]; about 1.5 s [S: voice-list] | Text context on by default on desktop, screenshots opt-in; four cleanup levels; Command Mode on Pro | Mac, Windows, Linux (Dec 2026), iOS, Android |
| **Superwhisper** | Free unlimited local Whisper; Pro $8.49/mo, $84.99/yr, $249.99 lifetime (A$13 / A$131 / A$385) [V] | Local or cloud, own key | Yes, per mode, on Pro, with certain models | 450 ms mean, cloud model [C: OnType] | Built-in and custom-prompt modes, screen context, agent action, meetings | Mac, Windows, iOS, Android (cloud only, no own key); Linux reported |
| **Aqua Voice** | 2,000 words free; Pro $12/mo or $10/mo annual (A$18 / A$15); Max $24/mo or $19/mo annual (A$37 / A$29) [V] | Cloud, own Avalon 2 model | Yes, Realtime Mode, Max plan, desktop only | 365 ms median [V]; 550 to 800 ms [C: Willow]; about 1 s [S: voice-list] | Deep Context opt-in; custom instructions; "send it"; Aqua Pen for agents | Mac, Windows, iOS 26+, Android 10+ |
| **Willow Voice** | Free, no word cap, Scribe 20 uses/week; Pro $15/mo or $12/mo annual (A$23 / A$18) [V] | Cloud; offline mode on Mac and iOS only | Unclear: its own posts conflict | 190 to 230 ms [V] | Scribe drafts and edits; says it learns style and vocabulary | Mac, Windows, iOS, Android |
| **Monologue (Every)** | 1,000 words and 10 notes free; Pro $15/mo or $12/mo annual (A$23 / A$18) [V] | Cloud; local model on Apple silicon Macs without smart formatting | No, inserts after stop | 500 ms to 1 s [C: Willow] | DeepContext, app and website modes, notes through MCP, API and CLI | Mac, iOS; Windows not confirmed |
| **Typeless** | 8,000 words/week free per its blog; Pro $12/mo annual (A$18) [V]; $30 monthly (A$46) [C] | Cloud transcription | No evidence of it; Android inserts at end | 900 ms to 1.1 s+ [C: Willow]; 1,760 ms [C: OnType]; about 3 s [S: voice-list] | Learns tone; Ask Anything; no raw mode [C] | Mac, Windows, iOS, Android |
| **MacWhisper** | Free tier; Pro one-off 64 to 69 euros; $79.99 or $99.99 (A$123 / A$154) also quoted [S] | Local | Not established | None found | File and meeting transcription first; system-wide dictation on Pro | Mac |
| **Voicy** | $8.49/mo, $82/yr, $260 lifetime (A$13 / A$126 / A$400) [V, C] | Cloud; desktop offline mode in 25 languages [C] | Not established | None found | Broad reach through a browser extension | Mac, Windows, Linux, iOS, Android, Chrome |
| **Talon** | Core free; Talon+ $25/mo (A$39) on Patreon [C] | Not verified | Command driven | None found | Hands-free control, scripting, eye tracking | Mac, Windows, Linux |
| **Dragon Professional v16** | About $699 one-off (A$1,076) [C] | Desktop software | Not checked | None found | Legacy professional tool | Windows only |
| **Apple Dictation** | Included | On-device improved model on recent hardware | Not rechecked | No trustworthy figure | Punctuation, spelling, capitals | Apple devices |
| **Gboard Rambler** | Included | On-device plus Google cloud | No in Rambler, yes in Standard | None found | Removes fillers and self-corrections, rewrites on request | Pixel 10 and 11, some other phones |
| **Gemini for Mac** | No official price found for the feature | Google service | Inserts on release | None found | Fixes corrections, makes bullets and paragraphs | Apple silicon Mac, macOS 15+ |
| **Windows Fluid Dictation** | Included with Copilot+ PCs | On-device small language model | Cleans up as you speak | None found | Grammar, punctuation, fillers, custom vocabulary | Copilot+ PCs, English |
| **Claude Quick Write** | Included, including Free plan; beta; shares Claude usage limits | Claude service, audio not stored | Not established | None found | Clean-up on by default; separate key to draft or edit | macOS 14+, Windows, Linux X11 |
| **ChatGPT Live Dictation** | Included on all plans | OpenAI cloud | Yes | None found | Into ChatGPT's own message box | iOS, Android, web, desktop |

Every entry in this table is [Search summary, page not read]. Sources are in the findings below and in sections 2 and 5.

### Cited Findings

**Wispr Flow (the baseline)**
- Pro is $15 per user per month or $144 per year [V]. Source: [Wispr plans page](https://docs.wisprflow.ai/articles/9559327591-flow-plans-and-what-s-included) [Search summary, page not read]
- Free limits are weekly, with separate desktop and mobile totals. One help page gives example figures of 2,000 words on desktop, 550 on iPhone and 1,000 on Android, and says allowances vary by account [V]. Source: [free tier help](https://docs.wisprflow.ai/articles/4760791189-free-tier-weekly-word-cap-and-bonus-words-remove-desktop-trial-experiment) [Search summary, page not read]
- Context Awareness can send app details, text before and after the cursor, selected text, on-screen text, and file and variable names. It skips password fields and banking apps. Screenshots need a separate opt-in [V]. Source: [Context Awareness help](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Search summary, page not read]
- "May we train on this" is now separate from "may we store this", so turning off training does not by itself turn off storage [V]. Sources: [roadmap](https://roadmap.wisprflow.ai/), [data controls](https://wisprflow.ai/data-controls) [Search summary, page not read]
- Reviews describe a dispute after a user found context screenshots going to cloud servers, was banned, and later received an apology from the CTO [S]. Source: [Laxis](https://www.laxis.com/blog/wispr-flow/). A competitor claimed uploads continued in late May 2026 [C]. Source: [MetaWhisp](https://metawhisp.com/blog/wispr-flow-screenshot-capture-privacy/). Neither claim was verified at source. [Search summary, page not read]
- Linux support launched on 16 December 2026 for x86-64 [V]. Source: [Wispr](https://wisprflow.ai/post/flow-on-linux). Cleanup has four levels from None to High [S]. Source: [release notes](https://releasebot.io/updates/wispr-flow) [Search summary, page not read]
- It raised $280m at a $2bn valuation in August 2026 as it "looks beyond dictation" [I]. Source: [TechCrunch](https://techcrunch.com/2026/08/17/wispr-raises-280m-at-2b-valuation-as-it-looks-beyond-dictation/) [Search summary, page not read]

**Superwhisper**
- Free has unlimited local Whisper dictation. Pro unlocks cloud models, Parakeet and Cohere local models, AI modes, file transcription and own API keys; one licence covers all devices [V]. Sources: [product facts](https://superwhisper.com/llms-full.txt), [pricing comparison](https://superwhisper.com/vs/wispr-flow/pricing) [Search summary, page not read]
- Realtime is switched on per mode and needs Pro. It works with Nova, Scribe and Parakeet models, not Whisper or Cohere [V]. Source: [docs](https://superwhisper.com/docs/common-issues/realtime) [Search summary, page not read]
- It added an Agent action for command-line agents, and lets an agent use meetings through MCP [V]. Source: [changelog](https://superwhisper.com/changelog) [Search summary, page not read]
- It imports vocabulary and history from Wispr Flow, Aqua, Typeless and Willow [S]. Source: [release notes](https://releasebot.io/updates/superwhisper) [Search summary, page not read]

**Aqua Voice**
- Realtime Mode is on Max only [V]. Source: [pricing](https://aquavoice.com/pricing). It is desktop only and was called Streaming Mode until July 2026. Android launched in October 2026 [V]. Source: [llms.txt](https://aquavoice.com/llms.txt) [Search summary, page not read]
- Privacy Mode stops server storage of dictation audio and transcripts, apart from feedback attachments [V]. Source: [Privacy Mode](https://aquavoice.com/guide/privacy-mode). Deep Context is off until enabled [V]. Source: [privacy policy](https://aquavoice.com/info/privacy) [Search summary, page not read]
- Aqua Pen gives an AI agent both what you said and what you were pointing at, on macOS and Windows [V]. Source: [llms.txt](https://aquavoice.com/llms.txt) (one of several Aqua pages returned; exact page not confirmed) [Search summary, page not read]
- Its speech API costs $0.39 per audio hour, or $0.49 for the dictation endpoint (about A$0.60 and A$0.75) [V]. Source: [Aqua API](https://aquavoice.com/docs/api) [Search summary, page not read]

**Willow, Monologue, Typeless**
- Willow's free plan has no word cap [V]. Source: [Willow](https://willowvoice.com/blog/wispr-flow-free-plan-alternatives). Offline mode is Mac and iOS only [V]. Source: [Willow](https://willowvoice.com/blog/best-offline-speech-to-text-tools). iOS Scribe has Draft and Edit modes [V]. Source: [Willow](https://willowvoice.com/blog/best-mobile-dictation-apps-iphone-android) [Search summary, page not read]
- Monologue's offline dictation needs Apple silicon, and smart formatting needs the internet. Dictionary words are added by hand, not learned automatically [V]. Sources: [vs Wispr](https://www.monologue.to/compare/wispr-flow), [vs Superwhisper](https://www.monologue.to/compare/superwhisper) [Search summary, page not read]
- Monologue's notes reach AI tools through MCP, API and CLI [V]. Source: [Monologue](https://www.monologue.to/compare/granola-vs-wispr-flow) [Search summary, page not read]
- Typeless markets on-device history, but reviewers quote its policy as saying audio and context are processed on its cloud servers. Sources: [Medium review](https://medium.com/ai-tools-tips-and-news/i-liked-typeless-then-i-read-its-privacy-policy-91f0a192114a) [S], [Voibe](https://www.getvoibe.com/resources/typeless-privacy-issues/) [C] [Search summary, page not read]
- A competitor says Typeless's rewriting cannot be switched off and monthly billing is $30 [C]. Source: [OnType](https://getontype.app/blog/typeless-review-and-alternatives) [Search summary, page not read]

**MacWhisper, Voicy, Talon, Dragon**
- MacWhisper Pro is a one-off licence. Quoted prices conflict. Sources: [Voibe review](https://www.getvoibe.com/resources/macwhisper-review/) [C], [Makerstack](https://makerstack.co/reviews/macwhisper-review/) [S] [Search summary, page not read]
- Voicy lists a $260 lifetime plan [V]. Source: [Voicy](https://usevoicy.com/blog/voicy-pricing). A competitor says it was $220 in May 2026 [C]. Source: [Voibe](https://www.getvoibe.com/resources/voicy-pricing/) [Search summary, page not read]
- Talon 1.0 is dated 20 September 2026, with newer eye tracking and a more accurate Conformer model [V]. Source: [Talon changelog](https://talonvoice.com/dl/latest/changelog.html). Tier prices are second-hand [C]. Source: [LumeVoice](https://lumevoice.com/vs/talon-voice/) [Search summary, page not read]
- Dragon Professional v16 costs about $699. The Mac version ended in 2018, and one source says Dragon Anywhere stopped selling on 1 July 2026 [C]. Sources: [Voibe](https://www.getvoibe.com/resources/dragon-pricing/), [LumeVoice](https://lumevoice.com/blog/dragon-pricing/) [Search summary, page not read]

### Inferences
- Most subscriptions cluster at $12 to $15 a month. Superwhisper's lifetime licence equals about 21 months of Flow at the annual rate.
- "Zero retention" and "on-device" are used loosely. For each stage (audio, transcript, context, cleanup) the useful question is where it runs and what is kept.

### Gaps
- No trustworthy latency figure for MacWhisper, Voicy, Talon, Dragon, Apple, Google, Microsoft, Claude or ChatGPT.
- Live-text behaviour is unresolved for Willow, MacWhisper and Voicy.
- Price history and past sale prices were not researched.

## 2. What do head-to-head tests say, and can they be trusted?

### Takeaway
No clearly independent, same-conditions test of these apps was found. Almost every detailed benchmark is published by a dictation vendor; voice-list is the exception, and its commercial interests are unclear. The leaders look close on accuracy, and roughly half a second to 1.5 seconds after release is normal. Ignore rankings and decimal places.

### Cited Findings

| Test | Publisher's interest | Main result | Problem |
|---|---|---|---|
| [OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow) | Sells a rival app | Superwhisper cloud 450 ms mean, Wispr Flow 693 ms; memory about 220 MB vs 1.7 GB | Six samples, one M6 Mac mini, apps started cold; Superwhisper's local models not tested |
| [Willow](https://willowvoice.com/blog/dictation-accuracy-zero-edit-rate-benchmark) | Tests itself, and wins | Average dictations: Willow 200 ms, Aqua 600, Superwhisper 700, Wispr 900, Typeless 1,000+ | Another Willow post gives Wispr about 700 ms |
| [Enzo](https://tryenzo.ai/benchmark) | Tests itself, and wins | Word error rate: Enzo 1.13%, Superwhisper 1.34%, Aqua 1.58%, VoiceInk 1.66%, Willow 1.73%, Wispr 1.97%, Apple 6.18% | Clean LibriSpeech read speech, not natural dictation |
| [Speakmac](https://github.com/kiranjd/mac-dictation-wer-benchmark) | Tests itself | Headline page prints only Speakmac's 6.30% | Its own [summary.json](https://raw.githubusercontent.com/kiranjd/mac-dictation-wer-benchmark/main/summary.json) shows Wispr **also at 6.3%** on the same 27 human clips |
| [Lemon](https://www.heylemon.ai/blog/wispr-flow-alternatives) | Vendor blog comparing rivals | "Ready to send" with no edits: Superwhisper 81.24%, Aqua 80.71%, Willow 76.75% | Contradicts Willow's own 98%+ claim |
| [voice-list](https://voice-list.com/alternatives/wispr-flow/) | Review site; says no sponsored placements; affiliate status not confirmed | Aqua about 1 s, Wispr about 1.5 s; accuracy Aqua 99%, Superwhisper 98%, Wispr 96%, Typeless 92% | Uses synthetic ElevenLabs voices |

All rows except Speakmac are [Search summary, page not read].

- In the Speakmac data, all 37 samples gave Speakmac 15.7% and Wispr 20.4%, but the confidence interval for the difference crosses zero (-11.9 to +0.73 points). Two Wispr runs returned no text [C]. Source: [summary.json on GitHub](https://raw.githubusercontent.com/kiranjd/mac-dictation-wer-benchmark/main/summary.json)
- **The model matters more than the app.** In voice-list's test, Superwhisper scored 1.8% word error rate with a local Whisper model but 22.8% with its default cloud model; Wispr Flow scored 3.9% [S]. Source: [voice-list](https://voice-list.com/blog/dictation-app-accuracy-depends-on-model-not-app/) [Search summary, page not read]
- In OnType's test, Wispr handled a mid-sentence self-correction and Superwhisper did not [C]. Source: [OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow) [Search summary, page not read]
- Aqua's 365 ms median is its own Mac test of 12 November 2026 [V]. Source: an [Aqua comparison page](https://aquavoice.com/vs/superwhisper) (exact page not confirmed) [Search summary, page not read]
- Adam Jones compared 21 apps in April 2026 and recommended FluidVoice on Mac and Handy elsewhere. His hard requirements included free and open source, so paid apps were excluded by design [I]. Source: [adamjones.me](https://adamjones.me/blog/best-dictation-apps-2026/) [Search summary, page not read]
- Zapier's 2026 roundup picks Wispr Flow as its top dictation app. This is an editorial opinion, not a measured benchmark [I]. Source: [Zapier](https://zapier.com/blog/best-text-dictation-software/) [Search summary, page not read]
- Comparisons of Quick Write and Flow found so far use published specifications, not measured speed or accuracy [C]. Source: [LumeVoice](https://lumevoice.com/blog/claude-quick-write-vs-wispr-flow/) [Search summary, page not read]

### Inferences
- The same product varies two to four times between testers (Aqua 365 ms to 1 s; Wispr 400 ms to 1.5 s). Clip length, network, region, cold start and the definition of "done" likely explain much of it.
- Plain word error rate is the wrong main measure for an app that tidies speech, because removing "um" counts as an error against a verbatim transcript.
- A sensible build target is under 700 ms at the median to match Flow and under 450 ms to feel faster. This is a design target drawn from biased tests, not an established fact.
- Best next step: test 30 to 50 real recordings in the user's own voice. Score time to text, edits needed, names, numbers, self-corrections, lost dictations and unwanted rewording.

### Gaps
- No Australian-accent or Australian-network test was found. Distance to overseas servers could matter for cloud tools.

## 3. Streaming while you speak, or insert at the end?

### Takeaway
Opinion is split and no proper survey was found. Some people find changing words distracting; the main complaint about Rambler is that it hides them. The best design is to insert clean text at the end, show clearly that speech is being heard, and offer an optional live preview in an overlay rather than in the target app.

### Cited Findings
**Who does which**
- Insert at end: Wispr Flow [C]. Source: [Blabby](https://www.blabby.ai/blog/aqua-voice-vs-wispr-flow) [Search summary, page not read]
- Insert at end: Monologue [V]. Source: [Monologue docs](https://www.monologue.to/docs/getting-started/first-dictation) [Search summary, page not read]
- Insert at end: Gboard Rambler [I]. Source: [Yahoo Tech](https://tech.yahoo.com/phones/articles/pixels-rambler-voice-typing-frustrating-200015920.html) [Search summary, page not read]
- Insert at end: Handy. Source: [GitHub](https://github.com/cjpais/Handy)
- Live, paid: Aqua Max and Superwhisper Pro [V]. Sources: [Aqua](https://aquavoice.com/pricing), [Superwhisper](https://superwhisper.com/docs/common-issues/realtime) [Search summary, page not read]
- Live preview in an overlay, free: FluidVoice, from a small pill to a large preview. Source: [GitHub](https://github.com/altic-dev/FluidVoice)
- ChatGPT moved from after-the-fact to live text on 18 November 2026 and dropped its 10-minute cap [I]. Source: [9to5Mac](https://9to5mac.com/2026/11/18/chatgpt-app-gains-enhanced-live-dictation-streaming-without-10-minute-limit/) [Search summary, page not read]

**For live text**
- The biggest gripe among people who dislike Rambler is losing real-time transcription [I]. Source: [Yahoo Tech](https://tech.yahoo.com/phones/articles/pixels-rambler-voice-typing-frustrating-200015920.html) [Search summary, page not read]
- One project proposed it because users on long messages cannot tell whether they were heard. Source: [icons8/hub #305](https://github.com/icons8/hub/issues/305)

**Against live text**
- "I find showing realtime/streaming results distracting while you are talking." The same maintainer adds that a cleanup step has to rewrite the text anyway. Source: [speedofsound #172](https://github.com/zugaldia/speedofsound/issues/172)
- An OpenAI forum user called live words extremely distracting to their train of thought [I]. Source: [OpenAI forum](https://community.openai.com/t/october-21-dictation-redesign-is-broken/1408594) [Search summary, page not read]

**Middle ground**
- One commenter suggests showing text in a pop-up before inserting it. Source: [speedofsound #172](https://github.com/zugaldia/speedofsound/issues/172)
- The icons8 design shows grey draft words, fixes a word after two passes agree, then swaps in the exact result. It turns the draft off if passes are slow, and keeps the draft if the final pass fails. Source: [icons8/hub #305](https://github.com/icons8/hub/issues/305)

### Inferences
- Two needs are being confused: reassurance ("it can hear me") and proofreading. A waveform, timer and optional last few words meet the first without the distraction of the second.
- Processing audio while the user speaks is separate from displaying words while they speak. We can do the first to cut the wait without doing the second.

### Gaps
- Evidence is a handful of comments and press reports. Reddit could not be searched.

## 4. Which distinct ideas are worth noting?

### Takeaway
Most ideas exist somewhere, but rarely together. The under-served combination is transparent context, easy recovery of the original words, vocabulary the user owns, local fallback, and proper support for coding agents and terminals.

### Cited Findings
- **Custom modes:** Superwhisper offers Voice, Super, Message, Email, Note, Meeting and custom prompts [V]. Source: [Superwhisper](https://superwhisper.com/llms-full.txt) [Search summary, page not read]
- **Automatic modes:** VoiceInk switches by app or web address. Source: [GitHub](https://github.com/Beingpax/VoiceInk)
- **Screen context:** Flow's text context is on by default on desktop, while Aqua's Deep Context is opt-in [V]. Sources: [Wispr](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness), [Aqua](https://aquavoice.com/info/privacy) [Search summary, page not read]
- **Voice editing:** Quick Write edits selected text but loses links and bold when it replaces a selection [P]. Source: [Claude help](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop). Flow Command Mode and Willow Scribe also edit by voice. [Search summary, page not read]
- **Voice editing, open source:** OpenWhispr's voice assistant edits highlighted text in place. Source: [GitHub](https://github.com/OpenWhispr/openwhispr)
- **Agents and coding:** Claude Code has its own `/voice` dictation [P]. Source: [Claude Code docs](https://code.claude.com/docs/en/voice-dictation). Quick Write does **not** work in terminals [P]. Source: [Claude help](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop) [Search summary, page not read]
- **Bring your own key:** Superwhisper Pro supports it, except on Android [V]. Source: [Superwhisper](https://superwhisper.com/llms-full.txt) [Search summary, page not read]
- **Bring your own key, open source:** OpenWhispr and FluidVoice. Sources: [OpenWhispr on GitHub](https://github.com/OpenWhispr/openwhispr), [FluidVoice on GitHub](https://github.com/altic-dev/FluidVoice)
- **Local-first:** Handy, FluidVoice and VoiceInk work offline. FluidVoice also runs its cleanup model locally. Source: [FluidVoice on GitHub](https://github.com/altic-dev/FluidVoice)
- **Hardware:** six devices from $99 to $499 (about A$152 to A$768) were covered in late December 2026, including the Sandbar Stream ring from $249, the Oasis ring at $289 using Wispr Flow, the Relay Q handheld mic at $99, and the Genspark Voicepad keypad with two microphones and five keys [S]. Sources: [Dealroom](https://app.dealroom.co/news/feed/six-dictation-gadgets-for-2026-smart-rings-earbuds-and-a-handheld-mic-from-99), [TAFS](https://tafs.uz/en/2026/12/29/six-voice-dictation-gadgets-rings-earbuds-and-a-microphone-priced-from-99-to-499) [Search summary, page not read]
- **Meetings:** Flow, Superwhisper, Aqua and Monologue all now include meeting capture [V, S]. Sources: [Wispr release notes](https://releasebot.io/updates/wispr-flow), [Superwhisper](https://superwhisper.com/docs/meetings/overview), [Aqua](https://aquavoice.com/guide/privacy-mode), [Monologue](https://www.monologue.to/compare/granola-vs-wispr-flow) [Search summary, page not read]
- **Meetings, open source:** OpenWhispr and FluidVoice both include them. Sources: [OpenWhispr on GitHub](https://github.com/OpenWhispr/openwhispr), [FluidVoice on GitHub](https://github.com/altic-dev/FluidVoice)

### Inferences
- Meetings are crowded and bring consent, storage and speaker-identification problems. They should not be in version one.
- Supporting any programmable key, mouse button or pedal gives most of the hardware benefit at almost no cost.

### Gaps
- No independent evidence on how often people use custom modes or voice editing after the first week.

## 5. Have Apple, Google, Microsoft and the AI assistants changed the market?

### Takeaway
Yes. "Speak, remove the ums, insert at the cursor" is becoming a free feature. Each free version has real gaps: hardware, language, customisation, terminals, or control over rewriting. A personal tool needs to win there, not on basic transcription.

### Cited Findings

**Anthropic, 17 December 2026 (the most direct challenge)**
- Hold Right Command (Mac) or Right Ctrl (Windows, Linux) and dictate into almost any app. It is in beta on Free, Pro, Max and Ultra, not Team or Enterprise [P, I]. Sources: [Claude help](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop), [TechCrunch](https://techcrunch.com/2026/12/17/claude-will-now-let-you-trigger-tasks-and-write-emails-by-voice/) [Search summary, page not read]
- Limits: two minutes per dictation; no terminals, password managers or secure fields; no Wayland [P]. Source: [Claude help](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop). Flow allows up to 20 minutes on a computer [V]. Source: [Wispr help](https://docs.wisprflow.ai/articles/4841123325-longer-dictation-sessions-now-up-to-20-minutes) [Search summary, page not read]
- Audio is not stored. Cleaned-up dictations are kept as text until deleted. Up to 30 custom words are sent when the key is held [P]. Source: [Claude help](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop). Dictation covers 60 languages [P]. Source: [Claude](https://claude.com/resources/articles/talk-instead-of-type) [Search summary, page not read]

**Google: three separate products**
- *Gemini for Mac:* dictation into any app launched on 29 July 2026. Hold Fn to speak, double-tap for hands-free. English only at launch [I]. Source: [Digital Trends](https://www.digitaltrends.com/computing/gemini-on-mac-can-now-type-what-you-say-and-act-on-what-it-sees/) [Search summary, page not read]
- Google says audio is not stored, but transcripts are saved according to an activity setting and may be used to improve Gemini [P]. Source: [Gemini privacy hub](https://support.google.com/gemini/answer/13594961?hl=en) (wording differs between versions) [Search summary, page not read]
- *Gboard Rambler:* announced May 2026, on Pixel 11 in August, extended to Pixel 10 but not 10a in November [I]. Sources: [TechCrunch](https://techcrunch.com/2026/05/12/google-adds-gemini-powered-dictation-to-gboard-which-could-be-bad-news-for-dictation-startups/), [Android Authority](https://www.androidauthority.com/google-gboard-rambler-pixel-10-series-feature-drop-3733419/) [Search summary, page not read]
- Rambler complaints include no live text, and words refused by an offensive-word filter that can be turned off [I]. Source: [Yahoo Tech](https://tech.yahoo.com/phones/articles/pixels-rambler-voice-typing-frustrating-200015920.html) [Search summary, page not read]
- *AI Edge Eloquent:* offline dictation using Gemma models for iOS, macOS and Windows [P]. Source: [Google developers](https://developers.google.com/edge/eloquent). It is free and removes fillers and self-corrections, with an optional cloud mode [I]. Source: [TechCrunch](https://techcrunch.com/2026/04/07/google-quietly-releases-an-offline-first-ai-dictation-app-on-ios/) [Search summary, page not read]

**Apple**
- In macOS 27 an on-device model improves spelling, punctuation and capitalisation. It needs English, an M3 or later and at least 12 GB of memory [P]. Source: [Apple Support](https://support.apple.com/en-au/guide/mac-help/mh40584/mac) [Search summary, page not read]
- On iPhone the new model is limited to recent high-end devices and was off by default in the first iOS 27 beta [I]. Source: [9to5Mac](https://9to5mac.com/2026/06/12/ai-advanced-dictation-preview-ios-27-beta/) [Search summary, page not read]
- Filler removal is **disputed**. Yahoo Tech says iOS 27 removes fillers [I]. Source: [Yahoo Tech](https://tech.yahoo.com/ai/apple-intelligence/articles/tested-ios-27-12-hidden-050200816.html). The Apple Mac guide extract does not mention it. [Search summary, page not read]
- Tom's Guide found the beta faster and more accurate but far from perfect [I]. Source: [Tom's Guide](https://www.tomsguide.com/phones/iphones/ios-27-beta-has-new-and-improved-dictation-software-i-tested-it-by-writing-this-whole-article-with-my-voice). One iPhone 18 Pro owner reported it got much worse [I]. Source: [MacRumors forum](https://forums.macrumors.com/threads/dictation-got-significantly-worse-on-my-iphone-18-pro-ios-27-my-iphone-14-was-much-more-accurate.2493089/) [Search summary, page not read]

**Microsoft**
- Fluid Dictation corrects grammar, punctuation and fillers using on-device small language models on Copilot+ PCs, in all English locales. It is on by default and works in voice access and voice typing [P]. Sources: [Fluid dictation](https://support.microsoft.com/en-us/accessibility/windows/voice-access/fluid-dictation), [voice typing](https://support.microsoft.com/en-us/accessibility/windows/use-voice-typing-to-talk-instead-of-type-on-your-pc) [Search summary, page not read]
- Some users complain that it rewrites too much [I]. Source: [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/questions/5839746/voice-typing-is-rewording) [Search summary, page not read]

**OpenAI**
- Live Dictation is on all plans, in ChatGPT's message box [P, I]. Sources: [OpenAI release notes](https://help.openai.com/en/articles/6825453-chatgpt-release-notes), [9to5Mac](https://9to5mac.com/2026/11/18/chatgpt-app-gains-enhanced-live-dictation-streaming-without-10-minute-limit/). Blog claims of system-wide typing were **not** confirmed in the OpenAI extract. [Search summary, page not read]
- One commentary calls OpenAI's "Skydive" a rival dictation feature [S]. Source: [Franks World](https://www.franksworld.com/2026/12/29/the-rise-and-challenges-of-wispr-flow-in-the-face-of-ai-giants/). TechCrunch describes it as computer use, so that claim looks wrong [I]. Source: [TechCrunch](https://techcrunch.com/2026/12/17/claude-will-now-let-you-trigger-tasks-and-write-emails-by-voice/) [Search summary, page not read]

### Inferences
- The recurring complaint across Microsoft, Google and Typeless is loss of control: unwanted rewording, refused words, or no raw version. A "faithful by default" product has a clear opening.
- Free platform versions look weakest on deep custom vocabulary, consistency across devices, terminals, and explaining what was changed.

### Gaps
- No independent test of Quick Write, Gemini for Mac or the final iOS 27 dictation against Wispr Flow was found.

## 6. Should we build, or just buy?

### Takeaway
**Recommendation: do not build to save money, or to copy Flow feature for feature. Build if the aim is ownership, personal fit and learning, and start narrow.** For dictation alone, existing free tools are good enough to test this week, and they set the bar our build must beat.

### Cited Findings: what free and open source already cover

| Option | What it covers | What it lacks |
|---|---|---|
| [Handy](https://github.com/cjpais/Handy), MIT, about 44,500 stars | Offline Whisper and Parakeet on Mac, Windows and Linux; optional LLM cleanup | No live text described; Wayland limited; can paste old clipboard contents under load |
| [OpenWhispr](https://github.com/OpenWhispr/openwhispr), MIT, about 14,500 stars | Local or own-key models, selected-text editing, meetings, notes, MCP | Broad scope; hosted words capped at 2,000 a week on free |
| [FluidVoice](https://github.com/altic-dev/FluidVoice), GPL-3.0, about 13,900 stars | Local speech and local cleanup, live overlay, Mac voice commands | macOS 15+ is the main version; others in beta |
| [VoiceInk](https://github.com/Beingpax/VoiceInk), GPL-3.0, about 7,500 stars | App and site modes, screen context, dictionary | Mac only |
| [Google Eloquent](https://developers.google.com/edge/eloquent) | Free offline cleanup on iOS, macOS, Windows | No Android version found |
| [Claude Quick Write](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop) | Cleanup and drafting on three desktop systems, on the free plan | No terminals, two-minute cap, beta, cloud |

The four GitHub rows were read directly. Eloquent and Quick Write are [Search summary, page not read].

- Two makers report replacing Flow with homemade Mac apps built with Claude Code. One says Parakeet finished faster than Flow at about the same accuracy. These are personal tests, and one author notes the Flow timing method adds delay that is not the app's fault [I]. Sources: [AI for Mortals](https://www.aiformortals.co/blog/clone-wispr-flow-with-claude-code), [Pat Simmons write-up](https://moderncreator.app/2026-08-20-pat-simmons-i-cancelled-wispr-flow-and-built-my-own-with-claude-code) [Search summary, page not read]
- At Aqua's published $0.39 per audio hour, 20 hours of speech a month would cost $7.80 (about A$12) before any cleanup model. Our calculation from [Aqua API](https://aquavoice.com/docs/api) [Search summary, page not read]

### Inferences

**Case for buying or using what exists**
- Flow costs about A$222 a year. Superwhisper costs about A$385 once. Neither repays weeks of work on cost grounds.
- The hard part is the last 10%: inserting reliably in every app, hotkeys, microphones, mobile keyboards, and never losing a recording. Limitations still listed by Handy, a mature project, show this.
- Flow already covers five platforms with one account. Matching that alone is unrealistic.

**Case for building**
- Full control over what is kept, what is sent, how strongly text is edited, and personal vocabulary.
- It can fit one person's apps, accent, writing style and AI agents, which no mass-market product will prioritise.
- Speech and cleanup models are available off the shelf, so effort goes into the experience.
- It does not depend on one company's pricing, privacy changes or move beyond dictation.

**Where there is room for a personal, independent product**
1. Faithful editing: clean, but never change meaning, with the original one key away.
2. Visible privacy: show exactly what context was used for each dictation.
3. Agents and terminals, which Quick Write excludes.
4. A personal language profile the user owns as a readable file, portable between models.
5. Local fallback when the network fails, with the same key and behaviour.

**Decision rule:** use Handy or FluidVoice, Claude Quick Write, and a Flow or Superwhisper trial for one week, logging every failure. Build what the log shows is missing. Stop if the prototype does not beat the best of them on edits needed and lost dictations after a fortnight of daily use.

### Gaps
- The user's computer, phone, main apps and privacy needs were not in this brief. They decide which free option is the fair baseline.

## 7. Ranked ideas: adopt, avoid

### Takeaway
Adopt reliability, restraint and ownership first. The ranking is a judgement based on sections 1 to 6.

### Cited Findings

| Rank | Idea worth adopting | Seen in | Why |
|---|---|---|---|
| 1 | **Never lose speech:** save audio first, retry, keep a draft if the final pass fails | [ChatGPT retry](https://help.openai.com/en/articles/6825453-chatgpt-release-notes), [icons8 draft fallback](https://github.com/icons8/hub/issues/305) | One lost dictation destroys trust |
| 2 | **Hold to talk, double-tap for hands-free, clean text at the cursor** | [Gemini for Mac](https://www.digitaltrends.com/computing/gemini-on-mac-can-now-type-what-you-say-and-act-on-what-it-sees/) | Becoming the standard gesture |
| 3 | **Cleanup strength from none to high, plus instant "show original"** | [Wispr levels](https://releasebot.io/updates/wispr-flow); the one-key original is our addition | Answers the unwanted-rewriting complaints |
| 4 | **Personal vocabulary that learns from corrections** | [Willow claims it](https://willowvoice.com/blog/best-voice-dictation-software-mac); [Monologue is manual](https://www.monologue.to/compare/superwhisper) | Names and jargon cause most painful edits |
| 5 | **Process while speaking, insert at the end, optional overlay preview** | [FluidVoice overlay](https://github.com/altic-dev/FluidVoice) | Speed without distraction |
| 6 | **Local fallback and swappable models or own key** | [Superwhisper](https://superwhisper.com/llms-full.txt), [OpenWhispr](https://github.com/OpenWhispr/openwhispr) | Works offline, avoids lock-in; the model drives accuracy |
| 7 | **Automatic modes by app or site, kept to about four** | [VoiceInk](https://github.com/Beingpax/VoiceInk) | Useful formatting without set-up work |
| 8 | **Opt-in context with a per-dictation receipt** | Opt-in from [Aqua](https://aquavoice.com/info/privacy); the receipt is our addition | Turns Flow's weak point into a strength |
| 9 | **Voice editing on a separate key, keeping links and formatting** | [Claude Quick Write](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop) | Stops dictation being mistaken for a command |
| 10 | **Agent mode: works in terminals, keeps file names exact, optional "send it"** | [Aqua](https://aquavoice.com/llms.txt), [Superwhisper](https://superwhisper.com/changelog) | Clear gap in Quick Write |
| 11 | **Import and export of words and history** | [Superwhisper import](https://releasebot.io/updates/superwhisper) | Easy switch, user ownership |
| 12 | **Any button as trigger:** mouse, macro key, pedal, phone action button | [Wispr Action Button](https://docs.wisprflow.ai/articles/4500510662-set-up-the-action-button-for-flow-on-iphone) | Hardware benefit without hardware cost |

All non-GitHub sources in this table are [Search summary, page not read].

**Avoid**
- Screenshots or wide context without clear consent. Flow's dispute shows the cost.
- Vague "on-device" or "zero retention" claims. Typeless shows how these backfire.
- Rewriting that cannot be turned off, or silent word filtering.
- Streaming unstable words into the target app by default.
- Meeting notes, hardware and a full mobile keyboard in version one.
- A prompt-heavy settings screen on first run.
- A heavy background app. A competitor, OnType, measured Flow at about 1.7 GB of memory.
- Copying GPL-licensed code from FluidVoice or VoiceInk if the product may ever be closed source.

### Inferences
- Ideas 1 to 5 are the minimum product. Ideas 6 to 10 make it different. Ideas 11 and 12 are cheap additions.

### Gaps
- The order has not been tested with the intended user.

## Could not read
- Direct reads failed (host not reachable under the network policy): getontype.app, tryenzo.ai, acousmos.com, superwhisper.com, aquavoice.com, wisprflow.ai, willowvoice.com, www.typeless.com, www.monologue.to, techcrunch.com, adamjones.me.
- The search tool cannot access Reddit, The Verge, the New York Times (Wirecutter), PCMag, Wired or ZDNet, so their coverage is missing.
- All other cited non-GitHub pages were seen only as search summaries; no direct read was attempted.

## Blocked pages worth reading
1. https://voice-list.com/blog/dictation-app-accuracy-depends-on-model-not-app/ (least conflicted benchmark; check model settings and affiliate status)
2. https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop (limits of the strongest free rival)
3. https://getontype.app/blog/superwhisper-vs-wispr-flow (latency method and full results)
4. https://adamjones.me/blog/best-dictation-apps-2026/ (individual review of 21 apps)
5. https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness (exactly what Flow reads and sends)
6. https://aquavoice.com/llms.txt (Realtime Mode, Aqua Pen and "send it" details)
7. https://superwhisper.com/llms-full.txt (modes, models and own-key facts)
8. https://tech.yahoo.com/phones/articles/pixels-rambler-voice-typing-frustrating-200015920.html (best evidence on live-text preference)
9. https://willowvoice.com/blog/dictation-accuracy-zero-edit-rate-benchmark (method behind the 200 ms claim)
10. https://moderncreator.app/2026-08-20-pat-simmons-i-cancelled-wispr-flow-and-built-my-own-with-claude-code (lessons from a comparable build)
