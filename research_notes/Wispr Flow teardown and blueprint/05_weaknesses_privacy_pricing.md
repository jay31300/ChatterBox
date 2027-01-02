# Wispr Flow: weaknesses, privacy, security, sentiment, pricing and reliability

Research date: 1 January 2027.

## Corrections after direct reading

Second pass, 1 January 2027, after wisprflow.ai, docs.wisprflow.ai and wensenwu.com became readable. First-pass statements that were wrong or incomplete:

1. **Postmortems exist.** The first pass said none were found. Wispr published explanations on 4, 10 and 17 June 2026: [What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]
2. **Offline behaviour was overgeneralised.** "Starting offline records nothing" applies to Android. Desktop says audio is saved for retry, and iPhone saves offline recordings to History: [Status alerts](https://docs.wisprflow.ai/articles/8923966034-service-status-alerts-incident-banners-and-slow-dictation-notifications); [Network errors](https://docs.wisprflow.ai/articles/3834764683-why-vpns-or-security-tools-can-block-wispr-flow) [read 1 Jan 2027]
3. **The 30-day versus zero-retention conflict is mostly one of scope.** See "AI provider retention" below. The dictation-specific promise is zero retention; the 30-day wording is a general statement. Wispr does not reconcile them itself.
4. **Cloud storage is on by default on desktop, and its effect is described inconsistently.** The first pass found no default and missed the contradiction.
5. **"Delete your data" is not complete.** Wispr says it "permanently retains analytics data, including raw dictation data". Missed in the first pass.
6. **The macOS investigation's "security protections disabled" claim is overstated.** Its own appendix shows the hardened runtime flag set, with broad exceptions.
7. **The hourly upload finding is stronger than first stated.** The author quotes logs of metadata uploads with sharing off, and Wispr's help centre confirms such metadata is uploaded.
8. **AUD figures may differ from what an Australian is charged.** Wispr fixes prices per currency rather than converting from USD.
9. **The Cloud Sync split is dated:** it appears in the 17 June 2026 release notes.

**How the evidence was gathered.** "[read 1 Jan 2027]" means the page text was fetched and the relevant passages were read directly. "[Search summary, page not read]" means only a search-engine summary was seen. Where a line cites both kinds, it says so. The GitHub Windows teardown was read directly in the first pass. Reading a company page confirms what the company says, not that it is true.

**Evidence labels**
- **[Company]**: stated by Wispr. Confirms what Wispr says, not that it is true.
- **[Independent]**: third-party technical or audit work.
- **[Press]**: mainstream or trade press.
- **[User claim]**: reviews, forum posts or bug reports, unverified.
- **[Competitor]**: Voibe, Spokenly, Willow, EmberType and similar sell rival products. Treat as advocacy.

## Privacy: what is captured, sent, retained and trained on, and what went wrong?

### Takeaway
Transcription is always in the cloud. Model training (Free and Pro), desktop context reading and desktop cloud storage are all on by default. Wispr now claims A-LIGN audited SOC 2 Type II and ISO 27001. The lasting weakness is clarity: its own pages disagree about what the storage switch does, how long AI providers keep data, and what stays after deletion.

### Cited Findings

**Capture and transmission**
- [Company] Context Awareness can capture app information, on-screen text, conversation text and participants, and coding variable and file names. It also sends text around a highlight when it can locate it: [Context Awareness docs](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [read 1 Jan 2027]
- [Company] URLs are normally reduced to the domain, but Google Meet, Discord and Zoom addresses keep their paths. Browser URL bars are excluded: [Context Awareness docs](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [read 1 Jan 2027]
- [Company] Context Awareness is "on by default on Mac, Windows and Linux". Screenshots are off by default and need a second setting; once on, Flow "takes and sends a screenshot during dictation to read names": [Context Awareness docs](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [read 1 Jan 2027]
- [Company] Standard password fields are excluded on Mac and Windows, but custom or web password fields on Mac may still be read if not flagged as secure: [Context Awareness docs](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [read 1 Jan 2027]
- [Company] With Context Awareness off, text around the cursor is still read, but used only on the device. Name, dictionary words, languages, styles, account identifier, app identity and site domain are still sent: [Context Awareness docs](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [read 1 Jan 2027]
- **Wording conflict.** Wispr's privacy page says that with it off, Flow "transcribes without reading anything on your screen": [Privacy](https://wisprflow.ai/privacy). The help centre says it "still reads the text immediately around your cursor": [Context Awareness docs](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [read 1 Jan 2027]
- [Company] Captured text is cleared when a dictation ends, but screenshots and extracted words can remain in local history, and Slack context and coding file names can be reused: [Context Awareness docs](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [read 1 Jan 2027]
- [Company] On iOS, "background Flow" keeps recording from the microphone to avoid app switching, but transcribes only when the user starts a dictation: [Enterprise privacy](https://wisprflow.ai/enterprise-privacy) [read 1 Jan 2027]
- [Company] Data is processed and stored in the United States: [Security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq) [read 1 Jan 2027]
- [Company] "Transcription always happens in the cloud", as quoted from Wispr's site by a teardown that also found no speech model in the Windows app: [Teardown](https://github.com/az9713/wispr-flow-rea-teardown) (teardown read directly)

**Training and retention**
- [Company] "Improve the model for everyone" is on by default for Free and Pro, with an opt-out during onboarding: [Security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq). One third-party blog says the default is off; the official docs are preferred: [Blabby](https://www.blabby.ai/blog/is-wispr-flow-safe) [Wispr pages read 1 Jan 2027; other links: search summary, page not read]
- [Company] Training is locked off for all members on Growth and Enterprise: [Privacy](https://wisprflow.ai/privacy) [read 1 Jan 2027]
- [Company] Opting out is not retrospective: a dictation recorded while sharing was on "stays shared even if you turn sharing off later". With sharing off, Flow still uploads "word count, duration, app, URL, timestamp", microphone, language and edit statistics: [Data sharing docs](https://docs.wisprflow.ai/articles/9609615338-private-cloud-sync-and-data-sharing-preferences-in-wispr-flow) [read 1 Jan 2027]
- [Company] Content sent through Report or feedback is retained and can be used for training even when model improvement is off: [Data controls](https://wisprflow.ai/data-controls) [read 1 Jan 2027]
- [Company] On 17 June 2026 Wispr split Privacy Mode. It wrote: "Until now, Privacy Mode meant zero data retention: nothing stored, nothing trained on." Privacy Mode became training-only and a new Cloud Sync switch governed storage, to support features such as personalised speech models. Existing Privacy Mode users kept Cloud Sync off. The settings are now called "Improve the model for everyone" and "Dictation cloud storage": [What's new](https://wisprflow.ai/whats-new); [Data controls](https://wisprflow.ai/data-controls) [read 1 Jan 2027]
- [Company] "Data sharing off, paired with dictation cloud storage off, guarantees zero data retention for dictation data": [HIPAA post](https://wisprflow.ai/post/hipaa-is-here) [read 1 Jan 2027]
- [Company] Desktop privacy switches "default to on unless restricted", and desktop sign-out "resets the cloud-storage preference to on". Android has no separate storage switch: [Data sharing docs](https://docs.wisprflow.ai/articles/9609615338-private-cloud-sync-and-data-sharing-preferences-in-wispr-flow) [read 1 Jan 2027]
- **What does the cloud storage switch do?** Wispr's pages disagree [read 1 Jan 2027]:
  - Data controls (18 August 2026): it "controls whether Wispr stores your transcription data (transcripts, audio, and dictation history) on Wispr's servers": [Data controls](https://wisprflow.ai/data-controls)
  - CCPA notice: with it on, data is "retained until account deletion"; with it off, "processed in real time and not retained on our servers": [CCPA notice](https://wisprflow.ai/ccpa-notice)
  - Company article (6 November 2026): "It doesn't currently change what Wispr Flow stores." It says the model-improvement switch decides that: [Is Wispr Flow safe](https://wisprflow.ai/dictation-blogs/is-wispr-flow-safe-security-and-privacy)
  - Practical reading: turn both off
- **AI provider retention: zero or 30 days?** [read 1 Jan 2027]
  - Data controls (18 August 2026): "Wispr always maintains zero data retention agreements with all third-party AI providers. All third party AI models used in Flow Dictation are subject to these agreements." It then adds an exception: features "such as briefs for Notetaker" use providers "not supported under zero data retention": [Data controls](https://wisprflow.ai/data-controls)
  - Privacy policy (19 August 2026): Customer Content, including Meeting Data, "is generally deleted within 30 days, subject to the provider's applicable retention practices and legal obligations": [Privacy policy](https://wisprflow.ai/privacy-policy). The enterprise page repeats "generally deleted within 30 days": [Enterprise privacy](https://wisprflow.ai/enterprise-privacy)
  - Help centre: provider terms "differ by provider": [Security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq)
  - **Verdict:** for Dictation, the specific published promise is zero retention by AI providers. Some Notetaker features are outside it, and 30 days is the general statement for all content. Wispr does not say this outright, and "always" and "all" in its first sentence are contradicted by its own exception. The DPA would settle it but was not read
- [Company] Self-serve account deletion "completes within 90 days". Billing, data-request and support records, including reported transcripts and audio, are kept: [Data requests](https://docs.wisprflow.ai/articles/8254696706-data-requests-get-a-copy-of-your-data-or-ask-us-to-delete-it) [read 1 Jan 2027]
- [Company] The lighter option, deleting data but keeping the account, "permanently retains analytics data, including raw dictation data; account deletion handles that data separately": [Data requests](https://docs.wisprflow.ai/articles/8254696706-data-requests-get-a-copy-of-your-data-or-ask-us-to-delete-it) [read 1 Jan 2027]. Wispr does not explain what the raw data contains
- [Company] Deleting data without closing the account takes up to 30 minutes on the server. Local copies on other devices stay until removed there: [Security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq); [Uninstall docs](https://docs.wisprflow.ai/articles/3884018196-completely-removing-wispr-flow-from-your-device) [read 1 Jan 2027]
- [Company] Local history can be kept, auto-deleted after 24 hours, or never stored. Desktop audio for retry expires after 14 days: [Security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq); [Retry docs](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions) [read 1 Jan 2027]
- [Company] Data is encrypted in transit and at rest on servers but not end-to-end, and customer-managed keys are not supported. On the device, "locally stored voiceprint data, related logs and source microphone recordings are not encrypted while retained": [Security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq) [read 1 Jan 2027]

**Certifications**
- [Company] The Trust Center lists a SOC 2 Type II report by A-LIGN covering Security, Availability and Confidentiality together with HIPAA/HITECH requirements, unqualified with no exceptions noted, plus an ISO/IEC 27001:2022 certificate. Some documents need an NDA: [Vendor assessments docs](https://docs.wisprflow.ai/articles/2941320990-vendor-security-assessments-and-questionnaires); [Security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq) [read 1 Jan 2027]. The reports themselves were not seen
- [Company] The current SOC 2 period is 23 April to 23 July 2026, covering Dictation: [Is Wispr Flow safe](https://wisprflow.ai/dictation-blogs/is-wispr-flow-safe-security-and-privacy) [read 1 Jan 2027]
- [Company] Meeting Notetaker launched after the audit periods and was not assessed: [Notetaker privacy](https://docs.wisprflow.ai/articles/4497184932-notetaker-privacy-and-security-overview) [read 1 Jan 2027]
- [Company] HIPAA support needs a signed BAA on Growth or Enterprise. Signing locks training and cloud storage off, but Context Awareness must be disabled separately: [Context Awareness docs](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness); [Is Wispr Flow safe](https://wisprflow.ai/dictation-blogs/is-wispr-flow-safe-security-and-privacy) [read 1 Jan 2027]
- Conflict: some third-party pages say only Type I is complete, or that ISO 27001 is unfinished: [Blabby](https://www.blabby.ai/blog/is-wispr-flow-safe). These may simply be older than the current docs [Search summary, page not read]

**Subprocessors**
- [Competitor] Commonly listed: Baseten, OpenAI, Anthropic, Cerebras and AWS us-east-1: [Voibe](https://www.getvoibe.com/resources/is-wispr-flow-safe/) [Search summary, page not read]
- [Independent] One audit counts 34 subprocessors in Annex 2 of the DPA and says a public list existed until April 2026, then moved behind an NDA: [GetRoutines](https://getroutines.ai/transparency/wispr-flow). Not confirmed against Wispr's documents [Search summary, page not read]
- [Company] The list is available through the Trust Center, which also carried a notice adding Meta and Crustdata: [Notetaker privacy](https://docs.wisprflow.ai/articles/4497184932-notetaker-privacy-and-security-overview); [Trust Center](https://trust.wispr.ai/) [Wispr pages read 1 Jan 2027; other links: search summary, page not read]

**Controversies and responses** [Search summary, page not read] except where marked

| Date | Event | Status | Company response |
|---|---|---|---|
| 2025 (one source says May 2026) | A Reddit user watching network traffic reported active-window screenshots going to cloud servers, then was banned | Consistent secondary accounts, mostly competitors. Original thread not seen. [EmberType](https://embertype.com/blog/the-day-wispr-flow-banned-a-user/), [Kintal](https://kintal.co/thinking/what-wispr-flow-actually-does) | CTO reportedly apologised, including for the ban, and restored the account. Primary statement not found. [EmberType](https://embertype.com/blog/the-day-wispr-flow-banned-a-user/) |
| 19 March 2026 | Anonymous Substack alleged compliance vendor Delve issued near-identical SOC 2 reports (99.8% of 494 sharing boilerplate), naming Wispr as a customer. Delve denies the core claims | Allegation against Delve. Secondary accounts say it did not test Wispr's own controls. [Substack](https://deepdelver.substack.com/p/delve-fake-compliance-as-a-service), [Axipro](https://axipro.co/the-delve-compliance-scandal/), [Delve's denial](https://evanepstein.substack.com/p/when-the-compliance-company-becomes) | 27 March: Wispr announced a move to Drata and an A-LIGN re-audit, writing that "a vendor cut corners on verification" [read 1 Jan 2027]. [Wispr post](https://wisprflow.ai/post/new-independent-audit). A competitor also reports a 19 March note saying controls were built independently of Delve; not found first-hand. [Voibe](https://www.getvoibe.com/resources/is-wispr-flow-safe/) |
| 4 April 2026 | An engineer published a local analysis alleging broad keyboard interception, URL capture and hourly uploads | Single source; now read directly, see next section. [Investigation](https://www.wensenwu.com/thoughts/wispr-flow-investigation) | No direct reply found. Wispr's general position is that it does not log keystrokes. [Is Wispr Flow safe](https://wisprflow.ai/dictation-blogs/is-wispr-flow-safe-security-and-privacy) |
| June and August 2026 | CEO reportedly described per-user analytics on a podcast; a staff member reportedly posted word-frequency data drawn from dictations | Unverified, one competitor source. [Voibe](https://www.getvoibe.com/resources/is-wispr-flow-safe/) | None found |

- No data breach and no lawsuit against Wispr turned up. Third-party overviews say the same: [Voibe](https://www.getvoibe.com/resources/is-wispr-flow-safe/); [LeadWave](https://getleadwave.io/dossier/wispr-flow). This is absence of evidence, not proof [Search summary, page not read]

### Inferences
- The repeated problem is disclosure rather than a proven breach. Users reported finding things before the company explained them clearly, and current pages still contradict each other.
- The privacy policy does not mention keystrokes, keyboard monitoring or URLs. The help centre does disclose URL upload, so that detail is public but not where most people would look.
- An independent app can win with one plain switch ("nothing leaves this device"), plus a per-dictation view of exactly what was sent.
- Certifications matter for enterprise sales. For a personal app, a local default removes much of the risk they address.

### Gaps
- The DPA, subprocessor list and audit reports were not read. The privacy policy and data controls page now have been.
- The original Reddit thread, CTO apology and reported 19 March note were not seen first-hand.

## What does independent technical analysis show?

### Takeaway
Two independent analyses show deep keyboard and screen-context access. Neither captured network traffic, and neither proves that the content of ordinary typing is uploaded. The October 2026 Windows teardown finds no screenshot pixels sent in that build, but does find OCR words and accessibility HTML in the context sent to the server.

### Cited Findings
**Windows teardown, version 1.6.1102, 11 October 2026.** AI-assisted static analysis; the app was never run. Read directly. All from the [teardown repository](https://github.com/az9713/wispr-flow-rea-teardown):
- Electron shell of about 235 MB, a 133 MB JavaScript bundle and a 20 MB native helper.
- The helper uses a low-level Windows keyboard hook and sends key events back to the main process.
- Context gathered per dictation includes app name, URL, text before and after the cursor, selected text, accessibility words, OCR screen words, VS Code names and an accessibility HTML snapshot. The author marks it as proven that screen context goes to the server.
- The protocol has a screenshot field, but this build fills it with an empty value, so no screenshot pixels are sent through that field.
- The user's first name, last name and email are included in each session's preferences.
- The local history database can keep accessibility text and HTML of the target app for each dictation.
- After pasting, the helper watches the field and the app records edit distance and correction counts.
- Text is inserted through the clipboard, which is then restored after 500 ms, 3 s or 5 s depending on the app.
- The bundle contains an API key literal for the inference host. The author did not publish its value. Its privileges are unknown.
- What the server stores is marked as hidden; the client cannot prove it.

**macOS investigation, version 1.4.752, 4 April 2026.** Based on logs, binary strings, code-signing data and the local database. All from the [investigation](https://www.wensenwu.com/thoughts/wispr-flow-investigation) [read 1 Jan 2027]:
- A system-wide active CGEventTap that runs even when dictation is not active, and can suppress keys.
- A stuck Right Option key made Flow treat every spacebar press as its shortcut. 145 presses were suppressed in under 10 minutes. Recovery code existed but never cleared that key. The log also shows 16 buffer flushes in about 30 hours.
- App and site checks were logged 1,688 times in about 30 hours, for example "Sending application info request for bundle ID: com.google.Chrome and URL: github.com". This is local logging; the article does not prove each entry was sent.
- Local database of 694 MB with 3,404 dictations, including 198 MB of audio and columns for screenshots, accessibility text and HTML. The screenshot column was not filled for all entries.
- Hourly uploads continued with sharing off. The quoted log says "Usage data sharing is off, only uploading metadata", and one batch was 8 rows and 5,222 bytes. That supports metadata, not audio or full transcripts.
- Accessibility text, app, URL and text box contents were sent with audio during dictation, per the logs. One context read took 336 ms.
- Model time was about 0.21 s, with network overhead dominating the remainder.
- Event names in the binary include generic_keypress and key_event_press. Names alone do not show that typed content was collected.
- **Overstated:** the author says hardened runtime is disabled and that any process can inject code. The appendix shows "flags=0x10000(runtime)", so it is on, but weakened by exceptions for library validation and DYLD variables. The app is also not sandboxed. The weakening is a fair criticism; the "any process" claim is not demonstrated.
- **Not demonstrated:** the legal claims are the author's opinion, and no reply from Wispr appears in the article.

**Company position**
- [Company] Wispr answers "No" to logging keystrokes: it "doesn't record, log, or transmit anything you type outside an active dictation session". Input Monitoring detects the shortcut; Accessibility inserts text and supports Context Awareness: [Is Wispr Flow safe](https://wisprflow.ai/dictation-blogs/is-wispr-flow-safe-security-and-privacy) [read 1 Jan 2027]
- [Company] macOS 27.3 renames Accessibility to "System & App Protection Override". Flow's shortcut needs the full override; per-app access does "not pass your key presses to Flow". Apple's prompt warns that apps request this "to gain access to all of your data and fully control your Mac": [macOS 27.3 setup](https://docs.wisprflow.ai/articles/5675575363-set-up-wispr-flow-on-macos-27-3) [read 1 Jan 2027]

**Resource use**
- [User claim, repeated by competitors] About 800 MB RAM and 8% CPU at idle, reportedly from a Reddit test on a 2021 MacBook Pro: [Voibe](https://www.getvoibe.com/resources/wispr-flow-review/). Spokenly ties similar figures to the Windows build and says Wispr was working on performance: [Spokenly](https://spokenly.app/blog/wispr-flow-review) [Search summary, page not read]
- [User claim] Startup of 8 to 10 seconds: [NeuralPaws review](https://neuralpaws.com/wispr-flow-review-2026/) [Search summary, page not read]

### Inferences
- "Able to see keystrokes" and "logs keystrokes" are different claims. The first is well supported, and Wispr's own macOS 27.3 page confirms it detects and suppresses its shortcut key system-wide. The second is not proven.
- A passive key monitor, as the author recommends, cannot swallow the shortcut key, so the key's normal action would also fire. Use the narrowest active tap or a registered hotkey, with a stuck-key watchdog.
- The 800 MB and 8% figures may trace to one or two posts. Do not use them as a benchmark; measure directly.
- "Limited text" undersells what the October build can collect.

### Gaps
- No reproducible packet capture of a current version, and no controlled RAM or CPU benchmark, was found.

## How reliable is it?

### Takeaway
Cloud dependence is the main reliability weakness, and Wispr has admitted it. Official entries show a cluster of incidents in late May and June 2026. Clipboard insertion is the second weakness. Audio recovery is better than the first pass suggested, but there is no offline transcription on desktop.

### Cited Findings
**Incidents in 2026** [Search summary, page not read]

| Date | Incident | Source |
|---|---|---|
| January | Elevated production latency; extra monitoring added after a 21 January incident | [Status: latency](https://statuspage.incident.io/wispr-flow/incidents/01KEJ6VRSZ2S0Q65MJZNGRAXYB), [Status: slow performance](https://statuspage.incident.io/wispr-flow/incidents/t1189cxn) |
| 27 March | Sign-in and sign-up failures on all platforms | [Status](https://statuspage.incident.io/wispr-flow/incidents/1h9wt7ch) |
| 28 May | Slow dictation in US, Europe and APAC. Voibe's log lists a full outage; the official notice described slower speeds | [Status](https://statuspage.incident.io/wispr-flow/incidents/2b51m99d), [Voibe log](https://www.getvoibe.com/resources/is-wispr-flow-reliable/) |
| 2 to 8 June | Further latency and a capacity incident of about six days | [Status](https://statuspage.incident.io/wispr-flow/incidents/01KT3H6F2Z4ERVGFH9DQDSDW8A), [Voibe log](https://www.getvoibe.com/resources/is-wispr-flow-reliable/) |
| 9 to 10 June | Login unavailable | [Status](https://statuspage.incident.io/wispr-flow/incidents/01KTPJDRCT4FAC6VH7YS5HG00J) |
| 27 June | Dictation latency | [Status](https://statuspage.incident.io/wispr-flow/incidents/01KW3RYRH2V4ZQJE8HVE0BRPKR) |
| 2 to 5 August | Android dictation failures | [ServiceAlert](https://servicealert.ai/incident/wisprflow/01kz2dfb2nfg0dmpedjczsx96s) |
| October | DNS problem affecting about 1% of requests | [Status page](https://status.wisprflow.ai/) |

- StatusGator reports more than 87 outages in about a year: [StatusGator](https://statusgator.com/services/wispr-flow). Wispr's incident page showed 100% uptime for September to December 2026, which conflicts with the October notice: [Wispr status](https://statuspage.incident.io/wispr-flow). IsDown showed zero incidents, apparently from a stale June snapshot: [IsDown](https://isdown.app/status/wispr-flow) [Search summary, page not read]
- **Wispr's own explanations** ([What's new](https://wisprflow.ai/whats-new) [read 1 Jan 2027]):
  - 4 June 2026: outages "stemmed from infrastructure changes made while scaling up capacity. The rollout moved faster than planned, and failover didn't hold up the way it should have."
  - 10 June: "a combination of vendor failures and our own scaling issues", then separate backend instability. Redundancy added after the first round "wasn't enough".
  - 17 June: rapid growth caused slower dictation, lower accuracy and sign-in trouble. UK English and Swiss German were not always routed to the right place, which hurt accuracy; Wispr says this is fixed.
- [Company] Desktop shows a slow notice after about 4 seconds, and a stuck session can end after 35 seconds: [Slow transcription docs](https://docs.wisprflow.ai/articles/4984532368-fix-taking-longer-than-usual-and-transcription-errors) [read 1 Jan 2027]
- [Company] Offline behaviour differs by platform. Android refuses to start. Desktop warns and says "Your audio will be saved for retry if the transcription fails." iPhone saves the recording to History. All need a connection to transcribe, apart from an iOS "Backup/Offline Dictation" mode the docs mention without detail: [Status alerts](https://docs.wisprflow.ai/articles/8923966034-service-status-alerts-incident-banners-and-slow-dictation-notifications); [Network errors](https://docs.wisprflow.ai/articles/3834764683-why-vpns-or-security-tools-can-block-wispr-flow); [Security overview](https://docs.wisprflow.ai/articles/3467817258-security-and-compliance-faq) [read 1 Jan 2027]
- [Company] Failed dictations usually keep their audio. Exceptions include the "never store" setting, low storage, sign-out on iPhone and account switching on Android. Retries from History do not paste automatically: [Retry docs](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions) [read 1 Jan 2027]
- [Company] On iPhone, automatic recovery after a dropped connection "can omit the end without warning": [iOS missing audio](https://docs.wisprflow.ai/articles/9620169737-ios-missing-audio-chunks-during-unstable-internet) [read 1 Jan 2027]
- [Company] Desktop dictations stop at 20 minutes; iPhone and Android at 5: [Slow transcription docs](https://docs.wisprflow.ai/articles/4984532368-fix-taking-longer-than-usual-and-transcription-errors) [read 1 Jan 2027]
- [Company] Restarting after local database corruption deletes local history, notes and meetings: [Slow transcription docs](https://docs.wisprflow.ai/articles/4984532368-fix-taking-longer-than-usual-and-transcription-errors) [read 1 Jan 2027]
- [Company] On Mac, a dictation can stay on the clipboard for up to about 7 seconds in a busy app. On Windows the old clipboard returns after about half a second: [Known limitations](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations) [read 1 Jan 2027]
- [Company] Credit where due: Flow asks clipboard managers and Windows clipboard history to skip dictated text: [Paste troubleshooting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation) [read 1 Jan 2027]
- [Company] Signing out on iPhone deletes local transcripts and audio: [Retry docs](https://docs.wisprflow.ai/articles/2503460374-retry-failed-transcriptions) [read 1 Jan 2027]
- [Company] On Windows, pasting into administrator apps is blocked unless Flow also runs as administrator. Shortcuts can be intercepted by other apps: [Paste troubleshooting](https://docs.wisprflow.ai/articles/7971211038-fix-text-not-pasting-after-dictation) [read 1 Jan 2027]
- [Company] On Mac, another app holding Secure Keyboard Entry can block Flow's shortcuts: [Secure input docs](https://docs.wisprflow.ai/articles/8841649969-fix-flow-shortcuts-blocked-by-macos-secure-keyboard-entry-secure-event-input) [read 1 Jan 2027]
- [Company] On remote desktops, not all clipboard content returns after dictation: [Remote desktop docs](https://docs.wisprflow.ai/articles/7336156466-use-flow-with-remote-desktops-citrix-rdp-vdi) [read 1 Jan 2027]
- [User claim] Clipboard race: Chrome can paste the old clipboard, or nothing, because the app restores the clipboard before the page reads it: [Selkies issue 742](https://github.com/selkies-project/selkies/issues/742); [bridge-commander change 165](https://github.com/tonylampada/bridge-commander/pull/165) [Search summary, page not read]
- [User claim] Claude Code's clipboard warning fires on every Wispr dictation on Windows: [Issue 90747](https://github.com/anthropics/claude-code/issues/90747) [Search summary, page not read]
- [User claim] Paste into Claude Code on Windows broke after Claude Code v2.1.83. Fixes varied and the issue was closed as not planned; the trigger was a Claude Code release, not Wispr: [Issue 38620](https://github.com/anthropics/claude-code/issues/38620) [Search summary, page not read]
- [User claim, via competitor] VS Code and Notepad++ freezing during dictation on Windows: [Spokenly](https://spokenly.app/blog/wispr-flow-review) [Search summary, page not read]

### Inferences
- Write audio to disk from the first moment, online or not, and keep it until text is confirmed inserted. Wispr now does much of this; the gain is transcribing offline, not only saving audio.
- A local fallback model removes login, DNS and capacity failures as total blockers.
- Confirm the target has read the clipboard before restoring it. A fixed delay will fail in some apps.
- Do not quote raw StatusGator counts as confirmed outages.

### Gaps
- The June explanations are short and give no figures for users affected or dictations lost. Status history pages were not read directly.

## What do users praise and complain about, and why do they leave?

### Takeaway
Users like the speed, cleanup quality and ability to work in any app. Complaints centre on support, billing, regressions, subscription cost and cloud privacy. Store ratings are high while Trustpilot is poor, and the Trustpilot sample is tiny.

### Cited Findings
**Ratings, approximate, late 2026** [Search summary, page not read]

| Platform | Rating | Sample | Pattern |
|---|---|---|---|
| App Store (US) | 4.8/5 | about 10,000 ratings | Strong overall; some price, lost-transcript and keyboard-switching complaints. [App Store](https://apps.apple.com/us/app/wispr-flow/id6497229487?see-all=reviews) |
| G2 | 4.6/5 | 213 reviews | Positive; support mixed. [G2](https://www.g2.com/products/wispr-flow/reviews) |
| Trustpilot, wisprflow.ai | 2.6 to 2.7/5 | 42 to 47 reviews, about 45% one-star | Unanswered support, bugs, broken shortcuts and paste. [Trustpilot](https://uk.trustpilot.com/review/wisprflow.ai?page=2) |
| Trustpilot, wispr.ai | 2.9/5 | 6 reviews | Includes a double-billing claim (App Store plus card). [Trustpilot](https://www.trustpilot.com/review/wispr.ai) |

- [Company] Wispr has replied to some App Store reviews about keyboard switching, passing them to its product team: [App Store](https://apps.apple.com/us/app/wispr-flow-ai-voice-keyboard/id6497229487?see-all=reviews) [Search summary, page not read]
- [User claim] A Product Hunt reviewer blames the iOS switching popup on Apple's keyboard limits, not Wispr: [Product Hunt](https://www.producthunt.com/products/wisprflow/reviews) [Search summary, page not read]
- [User claim] A Hacker News commenter's main gripe is that it is slow and transcribes in one pass only after speaking ends: [HN](https://news.ycombinator.com/item?id=46824506) [Search summary, page not read]
- [User claim] Another HN thread asks why users pay annual subscriptions when Whisper runs locally: [HN](https://news.ycombinator.com/item?id=45923353) [Search summary, page not read]
- [User claim] Users ask directly for non-cloud alternatives: [HN](https://news.ycombinator.com/item?id=49809670) [Search summary, page not read]
- [User claim] Handy, often with Parakeet, is a commonly recommended free local option: [HN Handy thread](https://news.ycombinator.com/item?id=46628397). Commenters also report 1 to 2 seconds of lag and stuttering, with Hex described as faster on Mac; the exact comment links were not resolved [Search summary, page not read]
- [User claim] Superwhisper is chosen for offline use. One month-long tester found it cost them cross-platform reach and easy setup: [Comparison](https://mjunaidkhalid.com/2026/07/10/wispr-flow-vs-superwhisper-i-ran-both-for-a-month-2026/?amp=1). Its lifetime licence is listed at about US$249 (about A$384): [Spokenly](https://spokenly.app/blog/superwhisper-review) [Search summary, page not read]

### Inferences
- People appear to look elsewhere for privacy, price or offline use, but give up some polish and simplicity. The opening is a local-first app with Wispr-level cleanup and setup.
- Live partial text while speaking would answer a specific speed complaint, even if final latency is unchanged.

### Gaps
- Reddit refused the search tool, so there is no first-hand r/macapps evidence. No reliable data was found on how many users switch, or to what. Dated App Store reviews retrieved were from 2025.

## What does it cost?

### Takeaway
Pro is US$15 monthly or US$144 a year, about A$23 or A$222. The free tier is enough to test the product, not to rely on it. Growth split into two seat types around 1 December 2026.

### Cited Findings
**Exchange rate used:** A$1 = US$0.6491, RBA 4 pm, 31 December 2026: [RBA](https://www.rba.gov.au/). AUD figures are conversions. Wispr says prices are "fixed per currency in 24 supported currencies rather than converted from USD", so an Australian charge may differ; whether AUD is included was not stated. GST, card fees and App Store pricing are not included. [Search summary, page not read]

**Plans** [read 1 Jan 2027]. Live price page checked: [Pricing](https://wisprflow.ai/pricing)

| Plan | USD as published | Approx. AUD | Notes |
|---|---|---|---|
| Free | $0 | A$0 | Weekly limits below |
| Pro, monthly | $15 per user/month | A$23.11 | No weekly dictation cap. [Plans](https://docs.wisprflow.ai/articles/9559327591-flow-plans-and-what-s-included) |
| Pro, annual | $144 per user/year ($12/month) | A$221.85 (A$18.49/month) | 20% saving. [Plans](https://docs.wisprflow.ai/articles/9559327591-flow-plans-and-what-s-included) |
| Growth, Limited seat | $23/month or $216/year ($18/month) | A$35.43 or A$332.77 (A$27.73/month) | Dictation only. [Growth docs](https://docs.wisprflow.ai/articles/1841503498-sign-up-for-flow-growth) |
| Growth, Full seat | $33/month or $312/year ($26/month) | A$50.84 or A$480.67 (A$40.06/month) | Adds unlimited Notetaker. [Growth docs](https://docs.wisprflow.ai/articles/1841503498-sign-up-for-flow-growth) |
| Enterprise | Custom | n/a | Adds SCIM and audit logs. [Plans](https://docs.wisprflow.ai/articles/9559327591-flow-plans-and-what-s-included) |
| Student | 3 months Pro free, then $6/month | about A$9.24/month | Free months are for students new to Pro; .edu or other proof. Educators get 40% off. [Students](https://wisprflow.ai/students) |

**Free weekly limits** [Company]: [Free tier docs](https://docs.wisprflow.ai/articles/4760791189-free-tier-weekly-word-cap-and-bonus-words-remove-desktop-trial-experiment) [read 1 Jan 2027]
- Mac and Windows: 2,000-word soft limit, 5,000-word hard cap. Some accounts get a temporary bonus of 8,000 words, and limits vary by account.
- Android: 1,000 soft, 1,500 hard.
- iOS: 550 soft, 750 hard.
- iOS and Android share one mobile count. Blogs claiming unlimited Android or 1,000 words on iPhone conflict with this.

**Billing friction** [read 1 Jan 2027]
- Pro bought on the website or desktop "can only be cancelled from the Mac or Windows app"; there is no web or mobile cancel page: [Billing docs](https://docs.wisprflow.ai/articles/4152811715-manage-your-billing-invoices-company-details-payment-method-and-cancellation)
- Another help page tells personal Pro users to contact support to cancel, which conflicts with the billing page: [Plans](https://docs.wisprflow.ai/articles/9559327591-flow-plans-and-what-s-included)
- Deleting a Wispr account cancels a Wispr-billed plan at once with no automatic refund, but does not cancel an App Store or Google Play plan: [Data requests](https://docs.wisprflow.ai/articles/8254696706-data-requests-get-a-copy-of-your-data-or-ask-us-to-delete-it)
- Tax is checked by location and listed prices exclude it: [Tax docs](https://docs.wisprflow.ai/articles/6671605687-vat-gst-tax-on-wispr-flow-invoices); [Pricing](https://wisprflow.ai/pricing)

**History**
- Teams was US$12 per user/month, or US$10 billed yearly, in March 2025. It reportedly folded into Pro in late 2025, lifting the yearly seat to US$12: [Rubil](https://www.rubil.io/blog/wispr-flow-pricing) [Search summary, page not read]
- Annual Pro has stayed at US$12/month. Most trackers show monthly at US$15 throughout; one records a rise from US$12 to US$15: [PricingSaaS](https://pricingsaas.com/companies/wisprflow) [Search summary, page not read]
- Around 2 November 2026 Pro Notetaker became unlimited and Free limits were trimmed: [PricingSaaS](https://pricingsaas.com/companies/wisprflow/diffs/2026W45) [Search summary, page not read]
- Around 1 December 2026 Growth split into Limited and Full seats: [PricingSaaS](https://pricingsaas.com/companies/wisprflow/diffs/2026D335) [Search summary, page not read]

### Inferences
- A personal app using local models has almost no running cost, so beating A$222 a year is easy on cash cost but not on development time.

### Gaps
- Actual Australian prices, in the app or at checkout, were not found.

## Which company facts should shape product priorities?

### Takeaway
Wispr is well funded and moving beyond dictation. Compete on privacy, offline reliability and personal fit, not breadth.

### Cited Findings
- [Press] US$280 million Series B at a US$2 billion valuation, 17 August 2026: [Fortune](https://fortune.com/2026/08/17/wispr-2-billion-valuation-dictations-only-the-beginning/) [Search summary, page not read]
- [Company claim via press] Millions of consumers, 100,000 businesses and four quarters of revenue growth above 150%: [Fortune](https://fortune.com/2026/08/17/wispr-2-billion-valuation-dictations-only-the-beginning/) [Search summary, page not read]
- [Company claim via press] About 70% retention after 12 months (May 2026): [TechCrunch](https://techcrunch.com/2026/05/09/voice-ai-in-india-is-hard-wispr-flow-is-betting-on-it-anyway/) [Search summary, page not read]
- [Company claim via press] After three months, the average user enters more than 50% of characters through Flow (November 2025): [TechCrunch](https://techcrunch.com/2025/11/20/as-its-voice-dectation-app-takes-off-wispr-secures-25m-from-notable-capital/) [Search summary, page not read]
- [Company] Marketing compares 220 words per minute with 45 on a keyboard, "4x faster": [Homepage](https://wisprflow.ai/). Its blog uses 150 or more against 40: [Blog](https://wisprflow.ai/post/voice-productivity). No test method found [read 1 Jan 2027]
- [Vendor] Baseten describes a p99 end-to-end target under 700 ms, with the Llama step under 250 ms: [Baseten](https://www.baseten.co/resources/customers/wispr-flow/). Not independently tested [Search summary, page not read]
- [Press] The in-house Canto model is said to cut error rates from 30% to under 10%: [SQ Magazine](https://sqmagazine.co.uk/wispr-280-million-series-b-2-billion-valuation/). No method found [Search summary, page not read]. Wispr announced Canto-2 on 24 November 2026: [listing on Wispr blog](https://wisprflow.ai/post/new-independent-audit) [read 1 Jan 2027]

### Inferences
- The useful success measure is share of typing replaced after three months, not headline words per minute.
- Under 700 ms from key release to text is a sensible target to match.

### Gaps
- Retention definitions are not published in anything retrieved.

## What threat model should an independent dictation app use?

### Takeaway
The app holds keyboard, screen, microphone and clipboard access together, so its own compromise is the largest risk. Keep speech and context local by default, treat on-screen text as hostile, and give the language model no ability to act.

### Cited Findings
- Event taps can see keystrokes system-wide unless secure input is active; the relevant Apple note is TN2150: [Mozilla bug 394106](https://bugzilla.mozilla.org/show_bug.cgi?id=394106) [Search summary, page not read]
- Secure input is not perfect. Chromium has a report of a revealed password field failing to re-enable it: [Chromium issue](https://issues.chromium.org/issues/519230894) [Search summary, page not read]
- Clipboard tools recognise macOS markers ConcealedType, TransientType and AutoGeneratedType, and Windows markers including ExcludeClipboardContentFromMonitorProcessing and CanIncludeInClipboardHistory set to 0: [CrossPaste issue](https://github.com/CrossPaste/crosspaste-desktop/issues/5014); [CrossPaste change](https://github.com/CrossPaste/crosspaste-desktop/pull/5015) [Search summary, page not read]
- CanUploadToCloudClipboard set to 0 blocks roaming only; the text stays in local Win+V history: [CrossPaste change](https://github.com/CrossPaste/crosspaste-desktop/pull/5015) [Search summary, page not read]
- OWASP advises separating untrusted content, least privilege, and running privileged calls in application code with policy checks. It warns that labelling can be bypassed: [OWASP LLM01:2026](https://genai.owasp.org/llm2026/llm012026-prompt-injection/) [Search summary, page not read]
- OWASP says screening is not a security boundary: [OWASP cheat sheet](https://cheatsheetseries.owasp.org/cheatsheets/LLM_Prompt_Injection_Prevention_Cheat_Sheet.html) [Search summary, page not read]

### Inferences
Recommended mitigations (design judgement, built on the findings above):

| Threat | Mitigation |
|---|---|
| Global key monitoring | Register one specific hotkey where the OS allows. If a tap or hook is needed, discard everything but the hotkey in memory, never log key codes, and release the tap if a modifier appears stuck. Offer a shortcut that avoids the macOS 27.3 full override |
| Accessibility over-reach | Keep it in a small signed helper. Ask only when needed. If refused, dictation should still work by copy |
| Secure fields | Check for secure input and password roles before reading or inserting. If unsure, read nothing. Block password managers and banking apps by default |
| Clipboard leakage | Prefer direct insertion. Otherwise mark text transient and excluded from history, and restore only if the clipboard has not changed |
| Prompt injection through screen context | Use context only as a short list of names and terms. Give the cleanup model no tools or network. Compare output with the raw transcript and fall back to raw if it diverges |
| Automatic execution | Never press Enter automatically, and strip trailing newlines and control characters in terminals |
| Transcript storage | Encrypt audio, transcripts and any voice profile at rest with an OS-held key (Wispr leaves some local voice data unencrypted), delete audio on success by default, offer 24-hour or no history, and exclude from cloud backup |
| Cloud calls | Off by default. Show a visible indicator and a viewable log of each payload. Never ship a shared API key in the client |
| Supply chain | Signed builds and updates, pinned and checksummed models, no third-party analytics |

### Gaps
- Apple's TN2150 and Microsoft's clipboard documentation were not read. Confirm behaviour on current OS versions, especially the macOS 27.3 permission change: [macOS 27.3 setup](https://docs.wisprflow.ai/articles/5675575363-set-up-wispr-flow-on-macos-27-3) [read 1 Jan 2027]

## Which Australian privacy and recording law points matter if it is distributed?

### Takeaway
A personal local-only tool raises little privacy-law concern. Distribution with cloud processing raises overseas disclosure and consent issues. Recording other people is governed by state and territory law and is the sharper risk. This is general information, not legal advice.

### Cited Findings
**Privacy Act**
- Businesses with turnover of A$3 million or less are generally exempt. Exceptions include health service providers holding health information: [OAIC small business](https://www.oaic.gov.au/privacy/privacy-guidance-for-organisations-and-government-agencies/organisations/small-business) [Search summary, page not read]
- As of September 2026 the exemption remained in force, and the 31 August 2026 exposure draft did not remove it: [NGN](https://ngn.au/insights/privacy-act-10-december-2026/). Some vendor blogs claim otherwise. Later changes were not confirmed [Search summary, page not read]
- Small businesses can opt in, but need a privacy policy: [OAIC opt-in](https://www.oaic.gov.au/privacy/privacy-guidance-for-organisations-and-government-agencies/organisations/opting-in-to-the-privacy-act) [Search summary, page not read]
- The statutory tort for serious invasions of privacy has applied since 10 June 2025, regardless of the exemption: [NGN](https://ngn.au/insights/privacy-act-10-december-2026/) [Search summary, page not read]
- Under APP 8, a covered entity must take reasonable steps before disclosing data overseas and can be accountable for the recipient's conduct. Mere transit through overseas servers is usually a use, not a disclosure: [OAIC APP guidelines, October 2025](https://www.oaic.gov.au/__data/assets/pdf_file/0019/258121/Consolidated-APP-guidelines.pdf) [Search summary, page not read]
- Biometric information, including voice, is sensitive information when used for automated identification or verification: [OAIC biometric scanning](https://www.oaic.gov.au/privacy/your-privacy-rights/surveillance-and-monitoring/biometric-scanning) [Search summary, page not read]
- OAIC says privacy obligations cover personal information in AI inputs and outputs, and recordings may contain sensitive information needing consent: [OAIC AI guidance](https://www.oaic.gov.au/privacy/privacy-guidance-for-organisations-and-government-agencies/guidance-on-privacy-and-the-use-of-commercially-available-ai-products) [Search summary, page not read]

**Recording conversations**
- Queensland, Victoria and the Northern Territory generally allow a participant to record. WA and SA are described as stricter, without an equivalent personal-use exception. NSW, Tasmania and the ACT turn on consent and exceptions, and sources describe them differently: [Recording Law](https://www.recordinglaw.com/world-laws/world-recording-laws/australia-recording-laws/); [Record Phone Call](https://recordphonecall.com/legal/australia/); [Astor Legal](https://astorlegal.com.au/is-it-legal-to-record-a-conversation-in-australia/) [Search summary, page not read]
- Sharing or publishing a recording can be an offence even where making it was lawful: [Recording Law](https://www.recordinglaw.com/world-laws/world-recording-laws/australia-recording-laws/) [Search summary, page not read]

### Inferences
- Ordinary single-speaker dictation is low risk, but an open microphone can pick up others. Use push-to-talk, a visible recording indicator and no background listening.
- Leave meeting recording out of the first version. If added, require all-party consent everywhere.
- Avoid voiceprints or speaker identification. They move the app towards sensitive-information territory. Wispr stores voiceprint data locally and sends "short speaker voice samples" to AI providers for Notetaker: [Notetaker privacy](https://docs.wisprflow.ai/articles/4497184932-notetaker-privacy-and-security-overview) [read 1 Jan 2027]

### Gaps
- State Acts were not read. Obtain legal advice before commercial distribution.

## Blocked pages worth reading

Now readable and removed from this list: wisprflow.ai, docs.wisprflow.ai and wensenwu.com. Still unread, ranked by value:

1. https://trust.wispr.ai/ (subprocessor list, DPA Annex 2, audit summaries)
2. https://embertype.com/blog/the-day-wispr-flow-banned-a-user/ (should lead to the original Reddit thread)
3. https://statuspage.incident.io/wispr-flow
4. https://status.wisprflow.ai/
5. https://uk.trustpilot.com/review/wisprflow.ai
6. https://getroutines.ai/transparency/wispr-flow
7. https://roadmap.wisprflow.ai/
8. https://deepdelver.substack.com/p/delve-fake-compliance-as-a-service
9. https://news.ycombinator.com/item?id=49809670
10. https://www.oaic.gov.au/__data/assets/pdf_file/0019/258121/Consolidated-APP-guidelines.pdf
