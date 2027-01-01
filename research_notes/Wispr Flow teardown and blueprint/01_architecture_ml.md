# Wispr Flow: backend, ML models, latency and client stack

**As of 1 January 2027.**

**Labels**
- [Official]: Wispr's own page, docs, job ad or a founder speaking. Still self-reported, not audited.
- [Third-party verified]: corroborated by at least two independent non-Wispr examinations.
- [Third-party claim]: one outside source, or a vendor or competitor.
- [Inference]: my reasoning.
- [read 1 Jan 2027]: I opened and read the page itself.
- [Search summary, page not read]: the fact came from a search-engine summary. Re-check wording before quoting.

**How the evidence was read**
- First pass: search summaries plus GitHub. Second pass: about 20 key pages read directly (Wispr engineering and research posts, API docs, Baseten, SE Radio 703, Wensen Wu, OnType). For the long What's new, best-apps, explainer and model-comparison pages I read the relevant passages only.
- Charts published as images could not be opened (image host blocked), so numbers that appear only in those images are missing.
- Dates marked "c." are calculated from the search index's page age, so they may reflect a last edit and not first publication.

**Clean-room warning**
- Some public GitHub sources (the az9713 teardown, the Linux port) are other people's reverse engineering of the shipped app. I did no decompilation. They are summarised here at architecture level only.
- Do not copy their pseudocode, protobuf or IPC schemas, endpoints or embedded credentials into our product. Do not call Wispr's private service. The techniques needed are available from public OS documentation.

## Corrections after direct reading

1. **Ensemble confirmed.** Flow ran several recognisers per dictation, used the best result, and had to wait for the slowest. In January 2026 it also picked engines by language and named Scribe and Gemini as better than Whisper in Asian languages. Earlier I called the selection method unconfirmed. ([Canto-1 results](https://wisprflow.ai/canto-1-results), 9 Nov 2026; [100 languages](https://wisprflow.ai/research/supporting-languages), 19 Jan 2026) [read 1 Jan 2027]
2. **Speculative decoding is stated, not inferred.** Garg says it cut LLM latency by over half in many cases, which paid for a third and fourth model. ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/), 14 Jan 2026) [read 1 Jan 2027]
3. **"Flow ranks first" is contested.** Wispr's own comparison page says SpeechifyAI scored 85.47% against Flow's 83.49%, reported as a statistical tie. Another Wispr page still says first of 22. ([model comparison](https://wisprflow.ai/dictation-blogs/best-speech-to-text-models-compared); [best apps](https://wisprflow.ai/best-dictation-apps)) [read 1 Jan 2027]
4. **Canto-2 false flips rose slightly, not "no change".** The chart gives 3.4% for Canto-1 and 3.75% for Canto-2, and the text says they accepted a slightly higher rate to maximise recall. Gemini's 80.3% recall came with 23.1% false flips. ([Canto-2](https://wisprflow.ai/canto-2), 23 Nov 2026) [read 1 Jan 2027]
5. **The attention-shaping result (62.3% v 56.7%) is an experimental run,** compared at step 249 v step 199. It is not the shipped Canto-2 result. ([Canto-2](https://wisprflow.ai/canto-2)) [read 1 Jan 2027]
6. **Dates fixed.** Canto-1 launched 3 Sep 2026 and was announced as live for everyone on 17 Sep. Canto-2 rollout began 24 Nov 2026. All three are official. ([Canto-1 results](https://wisprflow.ai/canto-1-results); [What's new](https://wisprflow.ai/whats-new)) [read 1 Jan 2027]
7. **p50 is tracked now.** Baseten quotes Garg not caring about p50; in January 2026 he describes separate average and p99 targets, both soft. ([Baseten](https://www.baseten.co/resources/customers/wispr-flow/); [SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/)) [read 1 Jan 2027]
8. **OnType's 693 ms test was on Canto-2.** So an outside Canto-2 latency figure does exist, from a competitor with six clips. ([OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow), 17 Dec 2026) [read 1 Jan 2027]
9. **Auto Cleanup problem is closed.** "Rollback being tested" was 4 June 2026; by 9 July Wispr said it was fixed. ([What's new](https://wisprflow.ai/whats-new)) [read 1 Jan 2027]
10. **API "partials" are not live captions.** Interim results arrive roughly every 30 seconds. I also missed `user_first_name`, `user_last_name` and the MessagePack binary mode. ([WebSocket API](https://api-docs.wisprflow.ai/websocket_api); [Request schema](https://api-docs.wisprflow.ai/request_schema)) [read 1 Jan 2027]
11. **Canto-1 WER, 3.16% v 3.4%.** Not explained by Wispr. See section 3 for the likely reason.

## 1. What is the end to end pipeline from key press to inserted text?

### Takeaway
Flow appears to stream audio up while you speak but shows nothing until you stop: final ASR text goes through an LLM formatter and is inserted in one paste. The best evidence for the Windows build is 16 kHz mono Opus over a bidirectional gRPC stream to hosted GPUs, with a whole-recording unary retry as the fallback. Recognition has gone from several parallel recognisers to one in-house model (Canto).

### Cited Findings

**Product-level shape**
- [Official] Press a button, speak, audio goes to a server. The pipeline is a speech model plus an LLM, and Garg says they host all of the models themselves. ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/), 14 Jan 2026) [read 1 Jan 2027]
- [Official] Output deliberately does not stream: the LLM post-processes so that Flow "can wait, understand, and then write what you meant". ([Designing a natural and useful voice interface](https://wisprflow.ai/post/designing-a-natural-and-useful-voice-interface), 18 Jul 2025) [read 1 Jan 2027]
- [Official] Garg, speaking about his own prototypes of AI output generally: streaming one word at a time changes the screen too fast to read. ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/), 14 Jan 2026) [read 1 Jan 2027]
- [Official] On Android, offline dictation does not start ("No internet. Try again later."). No on-device fallback for live dictation was found on any platform. ([service status doc and related docs](https://docs.wisprflow.ai/articles/8923966034-service-status-alerts-incident-banners-and-slow-dictation-notifications), undated) [Search summary, page not read]

**Windows step by step.** All [Third-party claim] from one static analysis of v1.6.1102 that the author did not run ([az9713 teardown](https://github.com/az9713/wispr-flow-rea-teardown), 11 Oct 2026). It predates Canto-2.

| Stage | Reported behaviour |
|---|---|
| Hotkey | Native helper owns a low-level keyboard hook and sends key events to the Electron main process |
| Capture | An Electron renderer calls getUserMedia. AudioContext at 16 kHz with an AudioWorklet emitting 640-sample (40 ms) blocks |
| Silence | Silent chunks before the first real audio are dropped. No model files of any kind in the bundle, so no neural VAD on the client |
| Codec | WebCodecs Opus, 16 kHz mono, 64 kbps, 20 ms packets. Falls back to 16-bit PCM WAV |
| Context | App name, URL and type; text before, selected and after the cursor; accessibility text; OCR words; VS Code file and variable names |
| Transport | Bidirectional gRPC stream over TLS carrying four kinds of content: init (metadata and preferences), context, audio, commit. Keepalives and a heartbeat timeout |
| Response | Streamed state (raw text, formatted text, transcriber and formatter progress, candidate beams, SNR, volume), then a final result in plain text and HTML |
| Fallback | If the stream fails or its heartbeat lapses, the whole recording is re-sent in one unary call and whichever answer arrives first wins |
| Insert | Snapshot clipboard, write text and optional HTML, synthesise paste, restore clipboard. Restore delay varies by target app (0.5 to 5 s). Delayed clipboard rendering is used to detect that the target really read the text |
| Verify and learn | Re-reads the field after the paste to verify, then observes user edits and stores edit distance and correction counts locally |

**Corroboration of transport and codec**
- [Third-party verified] Opus over gRPC to a Baseten-hosted model, with WAV fallback, also appears in the logs of v1.4.752 on macOS. A "use Opus" flag reads false, yet the same log shows the Opus encoder starting, so the flag's meaning is unclear. HTTP fallback goes to a Baseten chain, with a 30-minute cool-down before gRPC is retried. ([Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation), 4 Apr 2026) [read 1 Jan 2027]

**One real dictation, timed from the macOS app's own log** [Third-party claim] (my arithmetic on timestamps in [Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation), 4 Apr 2026, v1.4.752, before Canto) [read 1 Jan 2027]

| Time from stream open | Event |
|---|---|
| 0 ms | gRPC stream opens |
| about 100 ms | Opus encoder ready |
| about 310 ms | First context update sent (app, then more) |
| about 335 ms | Accessibility text sent; collection had taken 336 ms |
| about 1,080 ms | Names extracted from context by a separate LLM call (747 ms, 5 names) and sent |
| about 3,360 ms | Final audio sent |
| final audio + 321 ms | Raw transcript state received |
| final audio + 417 ms | Transcription complete; the log puts model transcription time at 210 ms |
| final audio + 538 ms | Paste finished (115 ms of that is the helper's paste step) |
| paste + about 490 ms | Clipboard restored |

- This was on a poor link (593 ms TCP ping logged). It is one sample only. The log excerpt does not show whether LLM formatting ran in this dictation, so do not read 538 ms as a full ASR plus LLM time.
- [Third-party claim] Another static reading reports gRPC first, then WebSocket, then a one-shot HTTPS POST. [Search summary, page not read] ([shepetal PR 6](https://github.com/backant-io/shepetal/pull/6), undated)
- [Third-party claim] The client can be switched remotely between equivalent services hosted on Baseten and on Modal. ([az9713 teardown](https://github.com/az9713/wispr-flow-rea-teardown), 11 Oct 2026)

**Public partner API (a different, older surface)**
- [Official] WebSocket sequence: `auth` first (also carries language and context), then `append` messages, then `commit` with the total packet count. The server acknowledges the commit. Each `append` holds a batch of packets with per-packet volumes and a duration. ([WebSocket API](https://api-docs.wisprflow.ai/websocket_api), undated) [read 1 Jan 2027]
- [Official] Interim text arrives roughly every 30 seconds, then one final result. A MessagePack binary mode avoids base64 overhead. ([WebSocket API](https://api-docs.wisprflow.ai/websocket_api), undated) [read 1 Jan 2027]
- [Official] Audio is base64 16-bit mono PCM WAV at 16 kHz. The reference recommends equal chunks of about 1 s; the quickstart uses 50 ms buffers, so the docs conflict. ([WebSocket API](https://api-docs.wisprflow.ai/websocket_api), undated) [read 1 Jan 2027]

**Parallel ASR / ensemble**
- [Official] Before Canto, several recognisers ran on each dictation and the best result was used, so every dictation waited for the slowest. Canto-1 was A/B tested against that set-up on live traffic before the others were removed. ([Canto-1 results](https://wisprflow.ai/canto-1-results), 9 Nov 2026) [read 1 Jan 2027]
- [Official] January 2026 design: choose the most accurate engine per language (said to cut errors by more than half in internal tests on weak languages), and use "accent confidence scoring" to compare several transcriptions. ([100 languages](https://wisprflow.ai/research/supporting-languages), 19 Jan 2026) [read 1 Jan 2027]
- [Third-party claim] On one April 2026 install the ensemble feature flag was off. ([Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation)) [read 1 Jan 2027]
- [Third-party claim] The October 2026 client has origin labels MIXTURE, WHISPER, SCRIBE, VOXTRAL, QWEN and canto_1.0, 1.0.1, 1.1. ([az9713 teardown](https://github.com/az9713/wispr-flow-rea-teardown), 11 Oct 2026)

### Inferences
- [Inference] Streaming the audio removes upload time from the post-release wait, while showing only the final text keeps whole-utterance accuracy. This is the most important pattern to copy.
- [Inference] The MIXTURE label fits an ensemble or router over Whisper, ElevenLabs Scribe, Mistral Voxtral and Qwen ASR. Only the names support this. It does not show which are or were live.
- [Inference] Racing a whole-recording re-send against the stream is a cheap tail-latency defence. Keep the recording until the insert is confirmed.

### Gaps
- iOS and Android wire protocol: no detailed source. The macOS evidence is from April 2026 only.
- Whether ASR decodes incrementally while the user speaks: unknown.
- How hands-free mode detects the end of speech: undocumented.

## 2. What is the latency budget and its breakdown? What do published measurements show?

### Takeaway
Target: text within 700 ms of the user stopping, split roughly 200 ms ASR, 200 ms LLM, 200 ms network. The best outside timing (a competitor's, six clips, Canto-2) shows a median of 700 ms. One logged dictation took about 540 ms from final audio to pasted text, though it is unclear whether formatting ran. Wispr does not publish percentiles.

### Cited Findings

| Item | Figure | Label and source |
|---|---|---|
| End to end | under 700 ms from end of speech, covering ASR, formatting, OS and network | [Official] [Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025; restated in [Canto-1 results](https://wisprflow.ai/canto-1-results), 9 Nov 2026 [read 1 Jan 2027] |
| ASR inference | under 200 ms | [Official] [Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025 [read 1 Jan 2027] |
| LLM inference | under 200 ms | [Official] [Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025 [read 1 Jan 2027] |
| Network | 200 ms maximum, even on poor connections | [Official] [Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025 [read 1 Jan 2027] |
| LLM step, vendor version | 100+ tokens in under 250 ms; pipeline under 700 ms at p99 | [Third-party claim, vendor] [Baseten](https://www.baseten.co/resources/customers/wispr-flow/), updated 4 Nov 2026 [read 1 Jan 2027] |
| LLM step, founder version | 250 ms for 50 to 100 words | [Official] [SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/), 14 Jan 2026 [read 1 Jan 2027] |
| Tolerable voice latency | 500 to 600 ms | [Official] [SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/), 14 Jan 2026 [read 1 Jan 2027] |
| Job-ad LLM target | LLM responses under 500 ms across millions of requests | [Official] [ML Engineer ad](https://jobs.ashbyhq.com/wispr-flow/9cf022b6-55b1-4fcc-940a-6988bd94b6d3), undated [Search summary, page not read] |

- [Official] Everything Garg says on latency in [SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/), 14 Jan 2026 [read 1 Jan 2027]:
  - **Definition:** from the user's action to the user seeing the response. Users judge by p95 to p99; complaints usually trace to one or two outliers.
  - **Thresholds:** voice 500 to 600 ms is tolerable. A button press should respond within 30 to 40 ms.
  - **Budget method:** fix the end-user target, measure every step, then move saved time to the models. Targets are soft, with separate average and p99 goals.
  - **Network:** the first suspect for p99. Every hop is timed.
  - **Region incident:** ASR in California and the LLM in the Midwest added 300 to 400 ms between the two models, caused by a deployment setting.
  - **Batching:** waiting to group requests can double throughput per GPU but delays each user. Mixed-length requests in one batch also slow each other. At scale, send similar requests to the same server.
  - **GPU tuning:** one CUDA kernel flag changed performance by 25% under one load pattern. Found by profiling, not predicted.
  - **Speculative decoding:** cut LLM latency by over half in many cases.
  - **Quantising and shrinking:** quantised or too-small models were less accurate for them; bigger models at some point stopped helping or broke the budget.
  - **Testing:** no dedicated latency regression tests. They rely on per-event analytics and gradual rollouts.
  - **Golden rule:** remove everything non-essential from the critical path. Small blocking calls add up.
- [Third-party claim, vendor] Garg is quoted as measuring p90 or p99 per user and not caring about p50. Later superseded by his January 2026 description above. ([Baseten](https://www.baseten.co/resources/customers/wispr-flow/), published 3 Apr 2025, updated 4 Nov 2026) [read 1 Jan 2027]
- [Official] After Canto-1, dictations over 1 s fell 54% on desktop and 37% on mobile, measured May to November 2026. No baseline share is given. They track "share of dictations over one second" because averages hide slow moments. ([Canto-1 results](https://wisprflow.ai/canto-1-results), 9 Nov 2026) [read 1 Jan 2027]
- [Official] Dictation latency down 30% since the start of the year and 99.9% uptime "over the past few weeks", both as of 9 July 2026. ([What's new](https://wisprflow.ai/whats-new)) [read 1 Jan 2027]
- [Official] A dictation over 5 s triggers an immediate status check in the client. ([docs](https://docs.wisprflow.ai/articles/8923966034-service-status-alerts-incident-banners-and-slow-dictation-notifications), undated) [Search summary, page not read]

**Outside measurements (weak: both testers sell competing apps)**
- [Third-party claim, competitor] OnType, Flow v1.6.1850 on Canto-2, languages English and Chinese, 24 GB M6 Mac mini, virtual microphone, cold start, no dictionary, hotkey release to final text in the field, six clips: Flow mean 693 ms, median 700 ms; Superwhisper (cloud) mean 450 ms, median 458 ms. OnType's own app claims 181 ms in streaming mode without rewriting and 1,128 ms with it. ([OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow), 17 Dec 2026) [read 1 Jan 2027]
- [Third-party claim] Willow: Flow about 400 ms on short and 900 ms on average dictations. Its own posts contradict each other, so low reliability. ([Willow](https://willowvoice.com/blog/speech-to-text-latency-benchmark), Sep to Dec 2026) [Search summary, page not read]
- [Third-party claim] Voice Arena lists latency as "coming soon", so there is no neutral ranking yet. ([Voice Arena](https://voicearena.com/dictation-bench), Dec 2026) [Search summary, page not read]

### Inferences
- [Inference] 200 + 200 + 200 leaves about 100 ms for OS work: audio tail flush, context, clipboard, paste.
- [Inference] OnType's own 181 ms against 1,128 ms shows the trade: streaming raw text is fast, LLM rewriting is the expensive step. A fast small formatter is what sets the experience.
- [Inference] The budget only works if audio is already uploaded at key release, the connection is warm, and ASR and LLM are co-located.
- [Inference] A sensible target for us: p50 500 ms, p95 800 ms, measured from key release to text visible in the field, logged per stage and per region.

### Gaps
- No official Canto-2 latency, even though it is about 10 times larger than Canto-1. Wispr does not explain how speed is held.
- No official p50/p95/p99 distribution.

## 3. What ASR models have been used over time?

### Takeaway
Multiple recognisers until September 2026, then Canto-1 in-house, then Canto-2 from 24 November 2026. Canto starts from a pretrained speech-and-text model, then supervised fine-tuning, then reinforcement learning. Accuracy claims are mostly Wispr's own. The one outside benchmark puts it at or near the top.

### Cited Findings

**Timeline**

| Date | Event | Label and source |
|---|---|---|
| Jan 2026 | Ensemble plus per-language engine choice; Scribe and Gemini named as beating Whisper in Asian languages | [Official] [100 languages](https://wisprflow.ai/research/supporting-languages), 19 Jan 2026 [read 1 Jan 2027] |
| 24 Jul 2026 | Wispr Advanced Interfaces Lab launched under Ariya Rastrow (founding Alexa team) | [Official] [Lab launch](https://wisprflow.ai/post/wispr-labs) [read 1 Jan 2027] |
| 17 Aug 2026 | Canto previewed alongside $280M Series B | [Third-party claim] [Wain blog](https://ai.wain.blog/en/wispr-series-b-canto-model-sqGCPz0s/), Aug 2026; round also in [TechCrunch](https://techcrunch.com/2026/08/17/wispr-raises-280m-at-2b-valuation-as-it-looks-beyond-dictation/), 17 Aug 2026 [Search summary, page not read] |
| 3 Sep 2026 | Canto-1 launched | [Official] [Canto-1 results](https://wisprflow.ai/canto-1-results), 9 Nov 2026 [read 1 Jan 2027] |
| 17 Sep 2026 | Canto-1 announced as live for everyone | [Official] [What's new](https://wisprflow.ai/whats-new); [Canto](https://wisprflow.ai/canto) [read 1 Jan 2027] |
| 24 Nov 2026 | Canto-2 starts rolling out on Mac, Windows, iOS and Android, Americas first | [Official] [What's new](https://wisprflow.ai/whats-new); [Introducing Canto-2](https://wisprflow.ai/post/introducing-canto-2) [read 1 Jan 2027] |
| Late 2026 | Europe still waiting, as audio is processed in the US | [Third-party claim] [i-SCOOP](https://www.i-scoop.eu/wispr-canto-2/) [Search summary, page not read] |

**How Canto is built**
- [Official] Starts from a model pretrained on a very large body of speech and text ("millions of hours"). Then supervised fine-tuning on audio with reference transcripts, then RL that scores several candidate transcripts. ([Canto](https://wisprflow.ai/canto), 2026) [read 1 Jan 2027]
- [Official] RL detail: for each clip the model samples several transcripts. Each is scored as 1 minus WER against the reference, then compared within its group. ([Canto](https://wisprflow.ai/canto), 17 Sep 2026) [read 1 Jan 2027]
- [Official] Learning from corrections (opted-in users only): forced-alignment confidence plus the place and shape of an edit separate recognition errors from rewrites. Only the likely error is grafted into the reference transcript; the rest of the edit is ignored. ([Canto](https://wisprflow.ai/canto)) [read 1 Jan 2027]
- [Official] Context can backfire: after RL with correct context in 10% of examples, the model adopted the most similar-sounding wrong terms nearly five times as often as before. Training with sound-alike distractors reduced this. ([Canto](https://wisprflow.ai/canto)) [read 1 Jan 2027]
- [Official] The distractor mix matters: some examples include the right term among sound-alikes, some withhold it, some have no context. ([Canto-2](https://wisprflow.ai/canto-2), 23 Nov 2026) [read 1 Jan 2027]
- [Official] Terms from the user's dictionary are supplied to the model at run time. ([Canto](https://wisprflow.ai/canto), 2026) [read 1 Jan 2027]
- [Official] Canto-2 is 10 times Canto-1's size. New data includes spontaneous conversation, multi-speaker speech and multilingual examples from Wispr's own usage. ([Canto-2](https://wisprflow.ai/canto-2), 23 Nov 2026) [read 1 Jan 2027]
- [Official] Plain GRPO raised recall and false flips together. Entity-GRPO adds a bonus for recovering target names and a penalty for copying unspoken context terms, and improved both. Attention shaping was an experimental extra: it nudges failed candidates to attend to the context list as successful ones did. ([Canto-2](https://wisprflow.ai/canto-2), 23 Nov 2026) [read 1 Jan 2027]
- [Third-party claim] Canto-1 is about 2 billion parameters. Single source, not confirmed by Wispr. ([Forasoft](https://www.forasoft.com/learn/ai-for-video-engineering/articles-ai/whisper-flow-app-engineering-walkthrough), late 2026) [Search summary, page not read]
- [Third-party claim, competitor] No training-data disclosure as of 25 Aug 2026. ([Voibe](https://www.getvoibe.com/resources/wispr-canto-voice-model-training-data/), Aug 2026) [Search summary, page not read]

**English WER on Wispr's own set** (about 10 hours, over 2,300 speakers, opted-in users, train and test speakers kept separate)

| Model | WER |
|---|---|
| Canto-2 | 2.73% |
| Canto-1 | 3.16% (Nov 2026 chart); 3.4% (autumn explainer) |
| Gemini 3.1 Pro | 3.39% |
| OpenAI GPT Transcribe | 3.73% |
| AssemblyAI Universal-3.6 Pro | 3.82% |
| Gemini 3.5 Transcribe | 4.19% |
| Meta Muse Transcribe, Gemini 3.5 Transcribe Live | 4.22% each |
| Soniox v6 | 4.81% |
| Deepgram Nova-3 | 6.94% |

- [Official] Sources for the table: [Canto-2](https://wisprflow.ai/canto-2) chart data and [model comparison](https://wisprflow.ai/dictation-blogs/best-speech-to-text-models-compared), Nov to Dec 2026. [read 1 Jan 2027]
- **Why 3.16% and 3.4% differ.**
  - Fact: 3.4% appears in an [explainer](https://wisprflow.ai/dictation-blogs/speech-to-text-how-it-works) written before Canto-2, describing a six-model test at launch. 3.16% appears in the Canto-2 chart from November, which compares ten models. Wispr does not reconcile them. [read 1 Jan 2027]
  - Fact: neither Canto-1 research post states a number in text; the launch chart is an image I could not open. The set is called 10 hours in the post and 9.8 hours in What's new.
  - [Inference] Most likely a re-run: either later Canto-1 weights (an October client lists canto_1.0, 1.0.1 and 1.1) or changed scoring or references. Use 3.16% against Canto-2's 2.73%, because both come from the same chart. Do not mix in 3.4%.
  - Do not confuse it with the 3.4% false-flip rate for Canto-1, which is a different metric.

**Other official results, including unfavourable ones**
- [Official] Hard 3-hour set (noise, music, wind, whispers, 1 to 2 word clips): Canto-1 second to Gemini 3.1 Pro, best of the real-time models at 9.1%. Short clips were worst for every model. ([Canto](https://wisprflow.ai/canto), 17 Sep 2026; figure from [explainer](https://wisprflow.ai/dictation-blogs/speech-to-text-how-it-works)) [read 1 Jan 2027]
- [Official] Canto-1 public sets: tied for best on LibriSpeech, did not lead FLEURS or Common Voice. ([Canto](https://wisprflow.ai/canto), 17 Sep 2026) [read 1 Jan 2027]
- [Official] Canto-2: 14-language average error 9.9% to 6.3% over 35,943 clips. Character error rate is used for Cantonese, Chinese, Korean and Thai, so it is not pure WER. Hindi is still 11.8%. ([Canto-2](https://wisprflow.ai/canto-2), 23 Nov 2026) [read 1 Jan 2027]
- [Official] Names and terms, from [Canto-2](https://wisprflow.ai/canto-2) chart data, 23 Nov 2026 [read 1 Jan 2027]:

| Model | Hard recall | False flips | Hard recall with a maxed-out dictionary |
|---|---|---|---|
| Canto-2 | 69.2% | 3.75% | 54.4% (1,000 entries); 46.1% (2,000) |
| Canto-1 | 41.2% | 3.4% | not given |
| AssemblyAI Universal-3.6 Pro | 58.1% | 5.2% | 41.6% (100) |
| Soniox v6 | 69.7% | 7.4% | 22.0% (about 1,370) |
| Deepgram Nova-3 | 65.7% | 9.2% | 54.7% (about 108) |
| OpenAI gpt-transcribe | 69.7% | 9.4% | 18.7% (997) |
| Gemini 3.5 Transcribe Live | 80.3% | 23.1% | 48.1% (1,000) |
| Meta Muse 1.0 | 82.5% | 23.3% | 65.1% (500) |
- [Official] Canto-2 does not win everywhere: AssemblyAI leads Common Voice (6.1% v 6.8%); Azure Speech (3.47%) and ElevenLabs Scribe v2 (3.57%) beat its 3.71% on a seven-language set; Soniox v6 leads Polish and Portuguese. ([model comparison](https://wisprflow.ai/dictation-blogs/best-speech-to-text-models-compared), Dec 2026) [read 1 Jan 2027]

**Outside benchmark: Voice Arena Dictation Bench**
- [Third-party claim] Plays recordings into the real Mac apps. Five LLM judges decide whether the draft can be sent unedited. Launch round (Canto-1, 761 clips, 87 US English speakers, 10 apps): Flow 79.4%. ([artrealmai](https://artrealmai.com/article/voice-arena-dictation-bench-wispr-flow-tops-10-apps), autumn 2026) [Search summary, page not read]
- December 2026 (Canto-2, 757 clips, 22 apps), **sources conflict**:
  - [Official] Wispr's comparison page: Flow 83.49%, SpeechifyAI 85.47%, reported as a statistical tie. ([model comparison](https://wisprflow.ai/dictation-blogs/best-speech-to-text-models-compared)) [read 1 Jan 2027]
  - [Official] Another Wispr page: Flow first of 22. ([best apps](https://wisprflow.ai/best-dictation-apps)) [read 1 Jan 2027]
  - [Third-party claim] Leaderboard snapshot: Flow 83.49%, Function Voice 1 82.96%, Aqua Voice 80.71%. ([Voice Arena](https://voicearena.com/dictation-bench), [Benchmark Almanac](https://www.benchmarkalmanac.com/benchmarks/dictation-bench-voicearena/), Dec 2026) [Search summary, page not read]
  - Say "top group", not "number one", until the live leaderboard is checked.
- [Third-party claim] Cautions: clips are private, and a commentator says the launch video carried a paid-partnership label with Wispr. The top two are about 0.5 points apart. ([artrealmai](https://artrealmai.com/article/voice-arena-dictation-bench-wispr-flow-tops-10-apps) and related results, 2026) [Search summary, page not read]

### Inferences
- [Inference] With current commercial APIs at 3.4% to 3.8% on Wispr's own data, an independent product can get within about 1 point of Canto-2 in English without training ASR. Dictionary and context handling is where the gap shows.
- [Inference] "False-flip rate" is worth adopting as a first-class metric: how often a dictionary word replaces a similar word that was actually spoken.
- [Inference] Prefer "zero-edit rate" as the headline metric. WER ignores formatting and weights all errors equally.
- [Inference] Commercial APIs collapse with big dictionaries. Do not send the whole dictionary: pick the 20 to 100 entries most relevant to the current app and text, and include the exact spelling.
- [Inference] Of the commercial options on Wispr's numbers, AssemblyAI Universal-3.6 Pro is the best starting point for English dictation: 3.82% WER and the lowest false flips (5.2%). Confirm on our own recordings and accents.

### Gaps
- Base checkpoint, architecture, confirmed parameter count and training hours for either Canto model.
- Officially, which recognisers were used before Canto.

## 4. What LLMs are used for formatting? Serving? RL and personalisation?

### Takeaway
The only publicly named formatter is fine-tuned Llama on Baseten (TensorRT-LLM plus Chains, on AWS), first published April 2025 and still described that way in the page updated November 2026. Speculative decoding is what made it fast. Third parties also name OpenAI, Anthropic and Cerebras for text processing.

### Cited Findings
- [Third-party claim, vendor] Open-source Llama models fine-tuned for clean-up using the user's context and preferences. Private dedicated deployments, TensorRT-LLM engine builder, Chains for multi-step inference, AWS in several regions, autoscaling with scale to zero. 100+ tokens in under 250 ms. ([Baseten](https://www.baseten.co/resources/customers/wispr-flow/), published 3 Apr 2025, updated 4 Nov 2026) [read 1 Jan 2027]
- [Official] Model choice: fix the LLM budget, then train several sizes and families and keep the most accurate that fits. ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/), 14 Jan 2026) [read 1 Jan 2027]
- [Official] Speculative decoding: guess that the output repeats the input until a change is needed, then verify. LLM latency fell by over half in many cases, and the saving was spent on a third and fourth model in the pipeline. What those do is not stated. ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/)) [read 1 Jan 2027]
- [Official] Strict rule that output length stays close to input length. Filler words are kept in casual chat because they carry tone; long emails get paragraphs and light structure. ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/)) [read 1 Jan 2027]
- [Official] Runaway output (loops, answering instead of transcribing) is handled by length cut-offs and by checking the text while it is generated. Described as general practice. ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/)) [read 1 Jan 2027]
- [Official] Distillation is described as a general technique: a large model labels data to train a small one. He does not say Flow's formatter was built that way. ([SE Radio 703](https://se-radio.net/2026/01/se-radio-703-sahaj-garg-on-low-latency-ai/)) [read 1 Jan 2027]
- [Official] The formatter is trained on real user edits to punctuation, spacing and grammar, including regional email habits. ([100 languages](https://wisprflow.ai/research/supporting-languages), 19 Jan 2026) [read 1 Jan 2027]
- [Third-party claim] Formatting and the Polish feature send text to OpenAI, Anthropic or Cerebras; audio goes to Baseten. ([Voibe](https://www.getvoibe.com/resources/is-wispr-flow-safe/), [Routines](https://getroutines.ai/transparency/wispr-flow), 2026) [Search summary, page not read]
- [Official] Personalisation plan, listed as a problem to solve: capture edits on-device, decide which should not recur and in which contexts, learn a local RL policy for the user's style, train an LLM to follow it. LLMs are described as strong on recall but very low on precision here. ([Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025) [read 1 Jan 2027]
- [Official] Intended ASR inputs beyond audio: app context, topics the user talks about, their names and terms, and an embedding of their voice. ([Recognition challenges](https://wisprflow.ai/post/speech-recognition-challenges), 17 Sep 2025) [read 1 Jan 2027]
- [Official] In June 2026 Wispr was still "building toward" personalised speech models, and said all users run on the same model. ([What's new](https://wisprflow.ai/whats-new), 4 and 17 June 2026) [read 1 Jan 2027]
- [Official] ML Scientist ad: personalising speech models, training speech models, fine-tuning and RL on LLMs. ([Ashby](https://jobs.ashbyhq.com/wispr-flow/ea87a981-d2f1-4150-9572-d62af2ed34d0), undated) [Search summary, page not read]
- [Official] Auto Cleanup has four levels (None, Light, Medium, High) and replaced the Smart Formatting toggle. ([What's new](https://wisprflow.ai/whats-new), 2026) [read 1 Jan 2027]
- [Official] Styles (Formal, Casual, Very Casual, Excited) are set per app category and alter only capitals, punctuation and spacing. ([Personalised style](https://wisprflow.ai/post/personalized-style), undated) [Search summary, page not read]
- [Official] An over-aggressive Auto Cleanup setting was the biggest driver of accuracy complaints. Rollback tested 4 June 2026, reported fixed 9 July 2026. ([What's new](https://wisprflow.ai/whats-new)) [read 1 Jan 2027]
- [Third-party claim] Responses carry raw and formatted text separately, a formatting-skipped reason, and fields for external ASR and external LLM time. ([az9713 teardown](https://github.com/az9713/wispr-flow-rea-teardown), 11 Oct 2026)

### Inferences
- [Inference] Use the raw transcript itself as the draft for speculative decoding. Wispr's result makes this the first optimisation to try.
- [Inference] The "external" timing fields suggest third-party providers sit alongside self-hosted models. That fits the subprocessor list and qualifies Garg's claim to host every model.
- [Inference] Always keep the raw transcript and allow "undo AI edit". Wispr's own rollback shows that over-editing is a main quality risk.

### Gaps
- Llama version and size, prompts, GPU type, tokens per second, batch settings, current formatter model.
- Whether per-user RL or per-user adapters ever shipped. The June 2026 statement that all users run on the same model suggests not for speech at that time.

## 5. What is the client stack on each platform?

### Takeaway
Desktop is an Electron app plus a native helper per OS: Swift on macOS, C#/.NET on Windows, Rust on Linux. iOS is Swift and Android is Kotlin. The price of Electron is memory: about 0.9 to 1.8 GB in competitors' tests.

### Cited Findings

| Platform | Stack | Evidence |
|---|---|---|
| macOS | Electron + Swift helper (CGEventTap for keys) | [Third-party verified] [Linux helper README](https://github.com/wispr-flow-linux/helper), 2026, and [Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation), v1.4.752, 4 Apr 2026 [read 1 Jan 2027] |
| Windows | Electron + C#/.NET helper compiled ahead of time; keyboard hook, UI Automation, clipboard paste | [Third-party verified] [Linux helper README](https://github.com/wispr-flow-linux/helper), 2026, and [az9713 teardown](https://github.com/az9713/wispr-flow-rea-teardown), 11 Oct 2026 |
| Linux | New native layer in Rust for hotkey, audio capture and text input; IBus or fcitx5 input methods; X11 and Wayland | [Official] [Flow for Linux](https://wisprflow.ai/post/flow-on-linux), late 2026, and [docs](https://docs.wisprflow.ai/articles/6478598909-using-flow-with-linux-wsl-and-terminal-applications) [Search summary, page not read] |
| iOS | Swift; custom keyboard; agentic work across Watch and CarPlay | [Official] [iOS++ ad](https://jobs.ashbyhq.com/wispr-flow/1e0fb608-a760-4996-b457-12566eaedd67), 2026 [Search summary, page not read] |
| Android | Kotlin; floating bubble using Accessibility + Display over other apps | [Official] [Android ad](https://jobs.av.vc/companies/wispr-ai-2/jobs/50325091-android-engineer-kotlin), closed, and [set-up doc](https://docs.wisprflow.ai/articles/8858845757-setup-wispr-flow-on-android-android-settings), undated [Search summary, page not read] |
| Backend | FastAPI services; separating compute from storage; global availability work | [Official] [Platform Engineer, Infrastructure ad](https://freehire.me/jobs/platform-engineer-infrastructure-wispr-flow-rynjlpzf), aggregator copy, 2026 [Search summary, page not read] |

- [Official] The Windows staff ad says prior Electron experience is not required. The macOS staff ad centres on a shared "screen-context engine", accessibility, native integration and background behaviour. ([Windows](https://jobs.ashbyhq.com/wispr-flow/79a9cca9-89e4-47b9-ab94-2d812bb6d2d4), [macOS](https://jobs.ashbyhq.com/wispr-flow/b29f509a-0aad-42bd-9300-7af1700b855d), c. Sep 2026) [Search summary, page not read]
- [Official] Windows on ARM is not supported. ([requirements](https://docs.wisprflow.ai/articles/1036674442-supported-devices-and-system-requirements), 2026) [Search summary, page not read]
- [Official] iOS: leaving the keyboard ends the session; in Lockdown Mode recording happens in the Flow app. Android: 5-minute cap; bubble hidden in password, phone and number fields and recognised banking apps. ([docs](https://docs.wisprflow.ai/articles/5906198129-starting-your-first-dictation-on-android) and related articles, undated) [Search summary, page not read]
- [Third-party claim] Local history is a SQLite database that can hold audio, transcripts, field contents, accessibility data and URLs: 694 MB on one machine, about 198 MB of it audio. ([Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation), 4 Apr 2026) [read 1 Jan 2027]
- [Third-party claim] A stuck modifier key made the app swallow 145 space presses in under 10 minutes. The author suspects a race between the key tap and its queues; a stale-key clean-up existed but missed the stuck key. Every keypress was sent to Electron. ([Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation), 4 Apr 2026) [read 1 Jan 2027]
- [Third-party claim, competitor] Memory: 1,698 to 1,761 MB idle over 12 processes, past 2.02 GB in long runs; 624 MB on disk; one local TCP listener. Aqua Voice used 1,312 MB and Typeless 1,099 MB in the same run. ([OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow), 17 Dec 2026) [read 1 Jan 2027]
- [Third-party claim] The history database file is readable by any local user and the app is not sandboxed. ([OnType](https://getontype.app/blog/superwhisper-vs-wispr-flow); [Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation)) [read 1 Jan 2027]
- [Third-party claim] Context reading walks the accessibility tree: about 194 to 214 elements, depth 9, in 0.05 to 0.11 s for a Chrome page. ([Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation), 4 Apr 2026) [read 1 Jan 2027]
- [Official] Bluetooth microphones often clip the start and end of speech, and a low macOS input volume quietly ruins accuracy. ([Transcription quality](https://wisprflow.ai/post/transcription-quality), 14 Jan 2026) [read 1 Jan 2027]
- [Official] Ranked microphone list with automatic fallback mid-dictation, and a switch to an external mic when the lid closes. ([What's new](https://wisprflow.ai/whats-new), 9 July 2026) [read 1 Jan 2027]

### Inferences
- [Inference] The clearest way to beat Flow is a fully native client with a much smaller memory footprint.
- [Inference] If a helper process is used, decide key state inside the helper, never across IPC, and check real key state periodically to clear missed key-ups.

### Gaps
- Nothing official that I could find names Electron as the current desktop stack. The evidence is third-party plus job-ad hints.
- No sign of a native Mac or Windows rewrite in release notes.
- iOS background microphone mechanism is not documented.

## 6. What do the subprocessor list, data flow and API reveal?

### Takeaway
Audio, text context and account data go to US cloud services. Counts of subprocessors conflict, and the authoritative list (DPA Annex 2) is under NDA. The partner API shows exactly what context improves dictation, but it is closed to new customers.

### Cited Findings

**Subprocessors**
- [Official] Public trust centre names AWS, Baseten, Vercel, OpenAI and Supabase, with recent additions Crustdata and Meta (Muse). ([Trust centre](https://trust.wispr.ai/), late 2026) [Search summary, page not read]
- [Third-party claim] Annex 2 lists 34 entities, all US, including AWS, OpenAI, Anthropic, Google, Baseten, OpenPipe, Fireworks AI, Cerebras, ElevenLabs and Modal. The public tab showed 24 on one day and 29 on another. Google and Foundry Technologies (Mithril) are described as used for model training. ([Routines](https://getroutines.ai/transparency/wispr-flow), 2026) [Search summary, page not read]
- [Third-party claim] Storage on AWS S3 in us-east-1. Single-source detail; the summary did not say which site. ([candidate: Kintal](https://kintal.co/thinking/what-wispr-flow-actually-does), 2026) [Search summary, page not read]
- [Third-party claim] Telemetry to PostHog, Sentry, Segment and Datadog. With data sharing off, hourly uploads continued but carried metadata only (IDs, app names, URLs, durations). April 2026 build; controls have since changed. ([Wensen Wu](https://www.wensenwu.com/thoughts/wispr-flow-investigation), 4 Apr 2026) [read 1 Jan 2027]

**Data controls**
- [Official] Two switches: one for model training, one for dictation cloud storage. Both off gives zero retention of dictation data. AI providers are under zero-retention agreements. Older articles treating "Privacy Mode" as one switch are out of date. ([Data controls](https://wisprflow.ai/data-controls), 2026) [Search summary, page not read]
- [Official] With Context Awareness off, surrounding text stays local and is used only for capitals, spacing and punctuation. App and website names, account and device details, dictionary and writing preferences are still sent. ([Wispr security article and docs](https://wisprflow.ai/dictation-blogs/is-wispr-flow-safe-security-and-privacy), 2026) [Search summary, page not read]
- [Third-party claim] v1.6.1102 had a screenshot field in the protocol but sent it empty. OCR words and accessibility text were sent. ([az9713 teardown](https://github.com/az9713/wispr-flow-rea-teardown), 11 Oct 2026)
- [Third-party claim] The same teardown reports an inference API key embedded in the client. Lesson: use short-lived per-user tokens and a gateway. ([az9713 teardown](https://github.com/az9713/wispr-flow-rea-teardown), 11 Oct 2026)
- [Official] Dictation uses *.wisprflow.com on TCP 443. Bypassing TLS inspection there fixes slow dictation. ([network doc](https://docs.wisprflow.ai/articles/2021284475-configure-your-network-for-wispr-flow), 2026) [Search summary, page not read]

**Partner API (Voice Interface API)**
- [Official] "We currently aren't offering the API service"; existing partners only. Do not plan to build on it. ([Introduction](https://api-docs.wisprflow.ai/introduction), c. Feb 2026) [Search summary, page not read]

| `context` field | Purpose |
|---|---|
| `app` (name, type: email / ai / other) | Writing style. `ai` means talking to a chatbot, not a person |
| `textbox_contents` (before, selected, after) | Casing, spacing and punctuation at the cursor |
| `dictionary_context` | Uncommon names and words |
| `user_identifier` | User's ID in that app, such as their email address |
| `user_first_name`, `user_last_name` | Spell the speaker's own name correctly |
| `conversation` (id, participants, ordered messages with role user / human / assistant) | Spelling of participants' names, and names and topics mentioned |
| `content_text`, `content_html` | Page content; text is described as more efficient than a screenshot, HTML as richer |
| `screenshot` | For when the user refers to something on screen |

- [Official] Source for the table. Audio is the only required field. An older flat `properties` object is deprecated and ignored if `context` is sent. ([Request schema](https://api-docs.wisprflow.ai/request_schema), updated 29 Aug 2025) [read 1 Jan 2027]
- [Official] `language` is a list. One entry forces that language; leaving it out auto-detects and is documented as less accurate. ([Request schema](https://api-docs.wisprflow.ai/request_schema)) [read 1 Jan 2027]
- [Official] REST limit 25 MB or 6 minutes. Returns id, text, detected_language, total_time (example 432 ms), generated_tokens. Documented as slower than WebSocket. ([REST](https://api-docs.wisprflow.ai/rest_api_transcribe), undated) [Search summary, page not read]
- [Official] Warm-up call at dictation start: completes TLS and TCP, loads server resources, readies connection pools. Keep-alive of 60 s recommended, then warm again. ([Warm up](https://api-docs.wisprflow.ai/warm_up_rest_api), undated) [read 1 Jan 2027]
- [Official] Client tokens are short-lived, revocable JWTs made with the organisation's key, so clients connect directly and avoid a proxy hop. ([Client auth](https://api-docs.wisprflow.ai/client_side_auth_basics), undated) [read 1 Jan 2027]

### Inferences
- [Inference] The context schema is the clearest public evidence of what drives Flow's quality: app type, cursor text, dictionary and conversation. We should define our own equivalent from day one.
- [Inference] Send context as a separate message after audio starts, so slow accessibility reads never delay capture.

### Gaps
- Annex 2 itself (NDA). Exact role of OpenPipe, Fireworks, Modal and ElevenLabs.

## 7. What engineering challenges do the founders describe?

### Takeaway
The recurring themes are tail latency, context that helps without over-correcting, quiet speech, multilingual mixing, privacy limits on personalisation, and reliability at scale.

### Cited Findings
- [Official] Whispered speech raises error rates and is too quiet even for expert labelling. ([Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025) [read 1 Jan 2027]
- [Official] Most personalisation data must stay on the device, which limits how history and context can reach the models within the latency budget. ([Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025) [read 1 Jan 2027]
- [Official] Scale then: 1 billion words a month, 10x growth expected in six months, 99.99% uptime goal. Old figures. ([Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025) [read 1 Jan 2027]
- [Official] May to June 2026 outages: vendor failures plus their own scaling changes, rollout faster than planned, failover that did not hold. First round of redundancy was not enough. Fixes: more vendors, heavy work isolated on its own system, monitoring, on-call, stronger model evaluations. ([What's new](https://wisprflow.ai/whats-new), 4 to 17 June 2026) [read 1 Jan 2027]
- [Official] Trusting context is the hard part: "Barry" in the dictionary can replace a spoken "berry". ([Canto](https://wisprflow.ai/canto), 17 Sep 2026) [read 1 Jan 2027]
- [Official] Very large dictionaries (hundreds or thousands of words) can hurt accuracy. ([Transcription quality](https://wisprflow.ai/post/transcription-quality), 14 Jan 2026) [read 1 Jan 2027]
- [Official] On their hardest sets, general models improving from 3% to 2% English WER "hardly made a dent", because the audio is ambiguous without context. ([Recognition challenges](https://wisprflow.ai/post/speech-recognition-challenges), 17 Sep 2025) [read 1 Jan 2027]
- [Official] North-star metric is Dictation Edit Rate: share of dictations edited after insertion. Down 13% on desktop after Canto-1, with 7% more words dictated per day. ([Canto-1 results](https://wisprflow.ai/canto-1-results), 9 Nov 2026) [read 1 Jan 2027]
- [Official] Showing uncertainty: they want to tell users when and what to check. Listed as unsolved. ([Technical challenges](https://wisprflow.ai/post/technical-challenges), 11 Sep 2025) [read 1 Jan 2027]
- [Official] Accents can make a model think the language changed. Hindi-English mixes two scripts. Picking the specific language beats auto-detect. ([Supporting 100 languages](https://wisprflow.ai/research/supporting-languages) and related Wispr posts, undated) [read 1 Jan 2027]
- [Official] Ambiguity (homophones, accents) is discussed alongside dataset construction and offline and online evaluation. ([SE Radio 715](https://se-radio.net/2026/04/se-radio-715-sahaj-garg-on-designing-for-ambiguity-in-human-input/), 8 Apr 2026) [Search summary, page not read]
- [Official] Kothari discusses in-house model training and sub-second latency. ([Generative Now](https://podcasts.apple.com/us/podcast/tanay-kothari-creating-a-post-keyboard-future/id1709773028?i=1000732120024), date not seen) [Search summary, page not read]
- [Third-party claim] An AI-generated summary of that episode lists a custom networking stack, GPU kernel work, a custom shortcut handler, 100% cloud inference and incremental training from existing baselines. Not checked against audio. ([Podcosmos](https://www.podcosmos.com/lightspeed-ventures/generative-now/tanay-kothari-creating-a-post-keyboard-future), undated) [Search summary, page not read]

### Inferences
- [Inference] **Recommended design for our version:**
  1. Native clients with an in-process key tap and a pre-warmed connection.
  2. 16 kHz mono Opus in 20 ms packets, streamed from key-down over WebSocket or gRPC, with the full recording kept for a racing retry.
  3. Start with two commercial ASR APIs behind one interface, chosen by testing on our own recordings. Do not train ASR at first.
  4. A small fine-tunable open LLM, co-located with ASR, using speculative decoding, with several editing levels and a "None" level that skips the LLM.
  5. Our own context object: app type, cursor text, a short relevant slice of the dictionary, conversation. Gathered while the user is still speaking and streamed in as it arrives, never blocking audio.
  6. Two inference providers from day one, automatic failover, and no provider credentials in the client.
  7. Gate releases on dictation edit rate, false-flip rate, and share of dictations over one second, alongside p50 and p95.
- [Inference] An optional on-device model for offline use is a real gap in Flow that we could fill.

### Gaps
- SE Radio 715's page has show notes only, no transcript. Dev Interrupted and Generative Now were not read.
- reddit.com is refused by the search tool. The GitHub API refused shepetal PR 6.

### Blocked pages worth reading
Ranked by value. Not read directly. The first is the one that settles an open conflict.
1. https://voicearena.com/dictation-bench
2. https://getroutines.ai/transparency/wispr-flow
3. https://jobs.ashbyhq.com/wispr-flow/b29f509a-0aad-42bd-9300-7af1700b855d
4. https://jobs.ashbyhq.com/wispr-flow/79a9cca9-89e4-47b9-ab94-2d812bb6d2d4
5. https://trust.wispr.ai/
6. https://github.com/backant-io/shepetal/pull/6
