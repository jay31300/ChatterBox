# Speech to text models and APIs for push to talk dictation (as of 1 January 2027)

**How to read these notes**
- GitHub sources were opened and read directly in the first pass. Deepgram docs, AssemblyAI, arXiv and Hugging Face pages marked **[read 1 Jan 2027]** (or ‡ in tables) were read in a second pass. Everything else came from search result summaries because the sites are blocked here. Those facts carry **[Search summary, page not read]**, shortened to **†** inside tables. Verify † prices on the vendor page before committing.
- Exchange rate: RBA mid-point 30 December 2026, AUD 1 = USD 0.6493, so **USD 1 = about AUD 1.54**. [RBA](https://www.rba.gov.au/exchange-rates-overview.html) [Search summary, page not read]. AUD figures are list price x 1.54, excluding GST and card fees.
- "Independent" means not run by the vendor of the model. WER numbers from different benchmarks must not be compared with each other.

## Corrections after direct reading

### Takeaway
**The recommendation does not change:** hybrid, Deepgram Nova-3 en-AU for cloud, Parakeet Ultra for local. Two things are upgraded: AssemblyAI's challenger is now STT 3.7 and its Dictation API is a full arm of the bake-off; Fluid Speech Pro is now the first on-device challenger.

### Cited Findings
- **Deepgram en-AU confirmed.** The dedicated Australian/NZ Nova-3 model launched on 12 November 2026 for batch and streaming, and is selected automatically by `language=en-AU`. ([changelog](https://developers.deepgram.com/changelog/2026/11/12)) [read 1 Jan 2027] The page's `.md` version omits this entry, so use the HTML page.
- **Sydney serving is very likely, not proven.** The AU endpoint supports `/v1/listen` and lists only Whisper as unsupported. Deepgram says `nova-3` audio sent there is processed in Australia, and publishes AU limits for Nova-3. No page names the en-AU model and AU host together. ([regional endpoints](https://developers.deepgram.com/reference/regional-endpoints), [rate limits](https://developers.deepgram.com/reference/api-rate-limits)) [read 1 Jan 2027]
- **Production caveat.** Regional endpoints use the same keys and pricing, but Deepgram asks customers to contact it before moving production traffic there. ([source](https://developers.deepgram.com/reference/regional-endpoints)) [read 1 Jan 2027]
- **Retention confirmed.** By default, audio and transcripts are retained for model improvement, possibly outside Australia. `mip_opt_out=true` on each request gives zero content retention; request metadata stays available for 90 days and summarised usage longer. ([source](https://developers.deepgram.com/trust-security/your-data)) [read 1 Jan 2027] No page read says whether opting out changes the price.
- **AssemblyAI corrected.** Universal-3.6 Pro Realtime is now "previous generation". Current streaming models are STT-3.7-Realtime-Agent at USD 0.45/h (AUD 0.69) and STT-3.7-Realtime at USD 0.30/h (AUD 0.46), keyterms included. ([pricing, updated 11 December 2026](https://www.assemblyai.com/pricing.md)) [read 1 Jan 2027]
- **Dictation API is stronger than first reported.** USD 0.62/h (AUD 0.95), 32 languages, runs on Universal-3.6 Pro, smart clean-up by default, live preview over WebSocket, and zero retention for audio, transcript and rewrite after training opt-out. US and EU only. ([pricing](https://www.assemblyai.com/pricing.md), [quickstart](https://www.assemblyai.com/docs/dictation.md), [retention](https://www.assemblyai.com/docs/data-retention-and-model-training.md)) [read 1 Jan 2027]
- **Australian accent table resolved.** Australian WER: Qwen3-ASR 1.7B 4.7%, Parakeet v3 5.2%, Canary-Qwen 5.2%, Parakeet v2 5.6%, Kyutai 5.9%, Whisper v3 8.1%, Whisper v2 9.3%. Australian English was the easiest of 14 accents on average. ([paper, Table 3](https://arxiv.org/pdf/2604.27543)) [read 1 Jan 2027]
- **Parakeet Ultra licence confirmed:** CC-BY-4.0 for both the [original](https://huggingface.co/moondream/parakeet-ultra) and the [Core ML build](https://huggingface.co/FluidInference/parakeet-ultra-coreml). Commercial use is allowed with attribution. [read 1 Jan 2027]
- **Conflicting Ultra scores explained.** 5.80% is the maker's seven-set average. 6.56% is the nine-set average with two private sets. They are different test mixes. 5.32% is a self-submitted value on the Hub's separate evaluation list. ([model card](https://huggingface.co/moondream/parakeet-ultra), [nine-set table in Cohere's card](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano), [Hub list](https://huggingface.co/api/datasets/hf-audio/open-asr-leaderboard/leaderboard)) [read 1 Jan 2027]
- **Cohere Nano downgraded as default material.** It scores better than Ultra (5.77% versus 6.56%) and is Apache 2.0, but custom vocabulary lists are not supported. ([card](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)) [read 1 Jan 2027]

### Inferences
- The Australian result strengthens the local-first design and the case against Whisper. It is telephone-style call-centre role play, not dictation, and tests no commercial cloud API.
- If one vendor call is preferred over building clean-up, AssemblyAI Dictation is the simplest route to a Wispr-like result. Australian distance remains its main cost.

### Gaps
- Deepgram's pricing page returned HTTP 429 on every attempt. Price remains **[Search summary, page not read]**.
- The live Open ASR results file is not public and the app host is blocked. The best readable snapshot is version 1.18.0, 4 December 2026, reproduced in Cohere's model card.

## Recommendation: cloud, on-device and hybrid

### Takeaway
Build the **hybrid**: on-device Parakeet always produces a result, and a streaming cloud recogniser with an Australian endpoint races it. Start with **Deepgram Nova-3, `language=en-AU`, on `api.au.deepgram.com`** for cloud and **Parakeet Ultra through FluidAudio** for local. Confirm both with a bake-off on the user's own voice, because no public benchmark settles Australian dictation.

### Decision table

| Path | Pick | Accuracy evidence | Release to raw text from Melbourne/Sydney | Price | Why | Main weakness |
|---|---|---|---|---|---|---|
| (a) Cloud | Deepgram Nova-3 en-AU, streaming, Sydney endpoint | Independent: 1.03% pooled semantic WER (Pipecat, Nov 2026, **general English model, not en-AU**); about 4.19% AA-WER Streaming† | Estimate 80 to 130 ms plus mic tail | USD 0.366/h with keyterms (AUD 0.56)† | Only candidate found with a self-serve Sydney endpoint, a dedicated AU/NZ English model, keyterms and opt-out zero retention | Mid-table accuracy. AssemblyAI, ElevenLabs, Zoom and Google score better |
| (a) Accuracy challengers | AssemblyAI STT-3.7-Realtime-Agent; ElevenLabs Scribe v3 Live | Independent: 0.60% and 0.74% pooled semantic WER | Estimate 230 to 330 ms plus mic tail (US round trip) | USD 0.45/h (AUD 0.69)‡; USD 0.22 + 0.08/h (AUD 0.46)† | Roughly 30 to 40% fewer meaningful errors than Nova-3 in the Pipecat test | No Australian region found |
| (b) On-device | Parakeet Ultra (Core ML, FluidAudio) plus CTC vocabulary boosting | Project-run: 2.13% LibriSpeech clean, 3.81% other, 13.5% Earnings-22 hour | Estimate 50 to 150 ms plus mic tail on recent M-series | Free | Fast enough to run as batch after release; works offline; macOS 14+ | English jargon and conversational audio remain harder than best cloud |
| (b) Challengers | **Fluid Speech Pro**; Parakeet Unified (English, punctuated, streaming and batch); Cohere Transcribe 2.0 Nano | See on-device section | Similar | Free | Possibly better accuracy or formatting | Less proven custom vocabulary path |
| (c) Hybrid (recommended) | Both above | Takes the better result when available | Bounded by a local deadline | As cloud | Never fails offline, hides network tail | Two engines to maintain; transcripts may differ |

### Inferences
- **Suggested hybrid rule.** On key down: start local capture, open or reuse the cloud socket, send dictionary keyterms. On release: keep the short adaptive mic tail, send the vendor's finalise message, and run local batch at once. Use the cloud final if it lands within about 300 to 400 ms of release, otherwise use local. Never replace text after it has been pasted. The deadline is a design proposal, to be tuned with logs.
- **Swap rule.** Collect 200 or more real dictations (quiet, noisy, names, code terms, 2 to 30 s). Include AssemblyAI Dictation as a complete recognition plus clean-up arm. If AssemblyAI or Scribe v3 Live makes at least 20% fewer meaningful errors than Nova-3 en-AU, switch the cloud default and accept the extra 150 to 200 ms. If Parakeet is within 10% of the cloud pick, make local the default and cloud optional.
- **Privacy mode.** Offer local only. For cloud mode, turn on vendor opt-outs from day one.
- **Price thresholds for cloud recognition:** excellent value at or below USD 0.20/h (AUD 0.31); reasonable up to USD 0.45/h (AUD 0.69); avoid above USD 0.60/h (AUD 0.92) unless it replaces the clean-up model too. At 11 hours of speech a month, Nova-3 with keyterms is about USD 4.03 (AUD 6.20), so accuracy matters more than price.

### Gaps
- No like-for-like test of these exact picks on Australian push to talk speech was found. The latency estimates are arithmetic from US measurements, not measurements from Australia.

## Cloud candidates

### Takeaway
Several services now return a final within about 250 to 430 ms of speech end when tested near their servers, and about 200 ms of that is the test's own voice detector wait. For an Australian push to talk app, distance and regional endpoints now matter as much as model speed.

### Cited Findings

**Independent accuracy and latency: Pipecat STT benchmark, 23 to 26 November 2026** ([README](https://github.com/pipecat-ai/stt-benchmark), [run record](https://raw.githubusercontent.com/pipecat-ai/stt-benchmark/main/results/2026-11/run.json)). 1,000 single English turns, AWS us-west-2, real-time streaming. TTFS is time from speech end to last transcript segment.

| Service | Pooled semantic WER | Perfect | TTFS median | P95 | P99 |
|---|---|---|---|---|---|
| Google Gemini Transcribe Live 1 | 0.35% | 93.6% | 425 ms | 506 | 562 |
| Zoom scribe-en-pro | 0.43% | 93.4% | 391 | 586 | 675 |
| Zoom scribe-en | 0.48% | 92.2% | 305 | 392 | 436 |
| xAI grok-voice-transcribe-2.0 | 0.58% | 90.7% | 1126 | 1608 | 1948 |
| AssemblyAI 3.7 realtime agent | 0.60% | 91.9% | 289 | 412 | 514 |
| AssemblyAI universal-3-6-pro | 0.62% | 90.5% | 308 | 399 | 440 |
| Cartesia ink-2 | 0.72% | 88.1% | 264 | 285 | 298 |
| Soniox stt-rt-v6 | 0.73% | 87.9% | 287 | 350 | 360 |
| ElevenLabs scribe_v3_live | 0.74% | 89.4% | 280 | 302 | 315 |
| Meta muse-voice-transcribe-1.0 | 0.74% | 88.8% | 360 | 1106 | 1825 |
| Speechmatics linden-1 | 0.84% | 85.4% | 345 | 386 | 404 |
| Deepgram nova-3-general | 1.03% | 83.3% | 271 | 349 | 372 |
| Azure (eastus, cross-country) | 1.03% | 83.0% | 945 | 1134 | 1650 |
| AWS Transcribe | 1.32% | 79.9% | 736 | 1062 | 1392 |
| OpenAI gpt-realtime-whisper | 1.51% | 81.5% | 759 | 934 | 1097 |
| OpenAI gpt-4o-transcribe | 2.05% | 82.4% | 782 | 1058 | 1298 |
| Mistral voxtral realtime 2602 | 2.97% | 76.1% | 616 | 783 | 938 |

- The benchmark says accuracy gaps under about 0.25 points among top services, and median latency gaps under about 15 ms, are not meaningful. ([README](https://github.com/pipecat-ai/stt-benchmark))
- OpenAI's newer gpt-live-transcribe, Deepgram Flux, Gladia, Groq and Inworld are not in this table. ([README](https://github.com/pipecat-ai/stt-benchmark))
- Pipecat's shipped P99 defaults list Groq Whisper at 1.54 s, AssemblyAI Sync at 0.65 s, Gladia at 1.49 s and Deepgram at 0.35 s. ([Pipecat source](https://github.com/pipecat-ai/pipecat/blob/main/src/pipecat/services/stt_latency.py)) These can be older than the November run.

**Price, features, data and regions.** Prices seen in search results dated to December 2026 or the latest captured vendor page.

| Service | Latest and mode | USD per audio hour (approx. AUD) | Biasing | Languages and switching | Data and regions |
|---|---|---|---|---|---|
| Deepgram Nova-3 | Streaming and batch | [0.288 mono, 0.348 multi](https://deepgram.com/pricing)† (0.44, 0.54); keyterms [+0.078](https://www.getmaxim.ai/bifrost/llm-cost-calculator/model/keyterm)† (0.12) | [500 tokens of keyterms per request](https://developers.deepgram.com/docs/keyterm)‡ | [en-AU/en-NZ use a dedicated model](https://developers.deepgram.com/changelog/2026/11/12)‡; [`multi` mode for switching](https://developers.deepgram.com/docs/nova-3-language-prompting)† | [Sydney endpoint, same price](https://deepgram.com/blog/deepgram-australia-endpoint-now-generally-available)†; [retains data by default, `mip_opt_out=true` gives zero content retention](https://developers.deepgram.com/trust-security/your-data)‡ |
| Deepgram Flux (v1.5, Dec 2026) | Turn-based streaming | [0.39](https://deepgram.com/pricing)† (0.60) | Keyterms | English and multilingual variants | [v1.5 not yet on AU endpoint](https://developers.deepgram.com/changelog/2026/12/17)‡ |
| ElevenLabs Scribe v3 Live | Streaming, manual commit | [0.22](https://openrouter.ai/elevenlabs/scribe-v3-live)† (0.34); keyterms about [+0.08](https://freakyjolly.com/elevenlabs-scribe-v3-guide/)†. ElevenLabs' page also shows [0.28 and lower](https://elevenlabs.io/realtime-speech-to-text)†, conflict unresolved | [100 realtime keyterms, 1,000 characters](https://elevenlabs.io/docs/eleven-api/guides/how-to/speech-to-text/batch/keyterm-prompting)†; [library to 10,000](https://elevenlabs.io/docs/overview/models)† | Many; exact count not verified | [US default; EU, India, Singapore isolated environments for enterprise; Zero Retention Mode exists](https://elevenlabs.io/blog/scribe-v3)† |
| AssemblyAI STT-3.7-Realtime-Agent | Streaming, ForceEndpoint | [0.45, keyterms included](https://www.assemblyai.com/pricing.md)‡ (0.69), billed on open socket time. STT-3.7-Realtime is [0.30](https://www.assemblyai.com/pricing.md)‡ (0.46) | [100 keyterms, changeable mid-stream](https://www.assemblyai.com/pricing.md)‡ | Streaming language count not rechecked | [US and EU](https://www.assemblyai.com/docs/streaming/endpoints-and-data-zones.md)‡; [zero retention after training opt-out](https://www.assemblyai.com/docs/data-retention-and-model-training.md)‡ |
| AssemblyAI Dictation API | Upload while recording or WebSocket preview, **includes clean-up** | [0.62](https://www.assemblyai.com/pricing.md)‡ (0.95) | [Keyterms, context prompt and custom instruction](https://www.assemblyai.com/docs/dictation.md)‡ | [32](https://www.assemblyai.com/docs/dictation.md)‡ | [US and EU only](https://www.assemblyai.com/docs/dictation/endpoints-and-data-zones.md)‡; [zero retention after opt-out](https://www.assemblyai.com/docs/data-retention-and-model-training.md)‡ |
| AssemblyAI Sync | One HTTP call, raw transcript | [0.30](https://www.assemblyai.com/pricing.md)‡ (0.46) | Keyterms | Not rechecked | [US and EU; self-hosting for other regions](https://www.assemblyai.com/docs/sync-stt/endpoints-and-data-zones.md)‡; zero retention after opt-out‡ |
| Soniox stt-rt-v6 | Streaming, manual finalise | [0.12](https://soniox.com/pricing)† (0.18) | [8,000 tokens of context and terms](https://docs.soniox.com/stt/concepts/context)† | [Mid-sentence switching](https://soniox.com/blog/soniox-stt-v6)† | [US, EU, Japan, per-project keys](https://soniox.com/docs/data-residency)†; [says audio is memory only](https://soniox.com/speech-to-text/features/language-detection)† |
| Google Gemini Transcribe Live 1 (10 Dec 2026) | Streaming | [about 0.38](https://ai.google.dev/gemini-api/docs/pricing)† (0.59) | [1,000 terms, best under 100](https://ai.google.dev/gemini-api/docs/live-api/live-transcribe)† | [88 on Gemini API](https://ai.google.dev/gemini-api/docs/live-api/live-transcribe)† | [Paid tier not used to improve products](https://ai.google.dev/gemini-api/docs/pricing)†; [cloud multi-regions us, eu](https://docs.cloud.google.com/gemini/platform/models/gemini/transcribe-1)† |
| OpenAI gpt-live-transcribe | Streaming, tunable delay | [1.02](https://developers.openai.com/api/docs/pricing)† (1.57) | [prompt, keywords, languages](https://developers.openai.com/api/docs/guides/realtime-transcription)† | Multiple language hints | [AU host exists; whether audio is processed in AU conflicts between official pages](https://developers.openai.com/api/docs/guides/data-residency)† |
| OpenAI gpt-transcribe | Batch | [0.27](https://developers.openai.com/api/docs/pricing)† (0.42) | Same | Same | [ZDR-eligible](https://developers.openai.com/api/docs/guides/your-data)† |
| Groq whisper-large-v3-turbo | Batch only | [0.04, 10 s minimum per request](https://costperoutput.com/groq-whisper-pricing)† (0.06) | Whisper prompt only | Whisper set | [Sydney site exists](https://www.datacenterdynamics.com/en/news/groq-deploys-ai-infrastructure-in-data-center-in-sydney-australia/)†; [ZDR toggle](https://console.groq.com/docs/your-data)†; Whisper serving from Sydney unconfirmed |
| Speechmatics linden-1 | Streaming | [0.20](https://www.speechmatics.com/pricing)† (0.31); [another capture says 0.30](https://www.usagepricing.com/blueprint/speechmatics)† | [Custom dictionary, but adds latency and setup time](https://docs.speechmatics.com/api-ref/realtime-transcription-websocket)† | Not verified for linden | [AU realtime host](https://docs.speechmatics.com/get-started/authentication)†; linden availability there unconfirmed |
| Zoom Scribe | Streaming | [0.40 Pro](https://www.zoom.com/en/products/ai-services/scribe-api/)† (0.62); [en 0.20](https://www.getmaxim.ai/bifrost/llm-cost-calculator/model/zoom-scribe-en)† (0.30) | Not found | English and multilingual variants | Not found |
| Cartesia Ink-2 | Streaming | [0.39 to 0.70 by plan](https://www.developersdigest.tech/models/speech/cartesia)† (0.60 to 1.08) | [500 keyterms on ink-preview](https://docs.cartesia.ai/build-with-cartesia/stt/latest)† | [5; 44 in preview](https://docs.cartesia.ai/build-with-cartesia/stt/latest)† | [ZDR](https://www.therundown.ai/tools/sonic-3-5-ink-2)† and [AU deployment](https://agenticindex.io/vendors/cartesia)†, enterprise only |
| Mistral Voxtral Realtime 3.1 (21 Dec 2026 preview) | Streaming | [0.48](https://techjournal.org/mistral-voxtral-3-1-audio-models)† (0.74) | Listed for batch models, realtime unconfirmed | Not verified | Not found |
| Gladia Solaria-3 | Streaming | [EUR 0.35](https://www.gladia.io/blog/best-speech-to-text-apis)† to [EUR 0.68](https://www.usagepricing.com/blueprint/activity/gladia-2026-10-15-self-serve-euro-repricing)†, conflicting | Not verified | [Code switching claimed for Solaria-1](https://whipscribe.com/tools/gladia)† | Not found |
| Microsoft MAI-Transcribe-2-Streaming | Preview | [0.54 introductory to end 2026](https://geeknewz.com/microsoft-mai-transcribe-2-streaming-hits-0-54-per-audio-hour/)† (0.83) | [Reported unsupported in streaming](https://www.aistackcurrent.com/models/mai-transcribe-family/)† | Not verified | [Southeast Asia, not Australia East](https://www.therundown.ai/tools/mai-transcribe-2-streaming)† |
| Inworld Realtime STT-1.5 (17 Dec 2026) | Streaming | [0.10](https://inworld.ai/blog/introducing-realtime-stt-1-5)† (0.15) | Not verified | Not verified | Too new, no independent score found |
| NVIDIA Nemotron hosted by Together | Streaming | [0.09](https://voice-ai-newsletter.krisp.ai/p/real-time-speech-to-text-tracker)† (0.14) | Not verified | Not verified | Not found |

- Deepgram's AU endpoint went live 17 June 2026 in AWS Sydney. ([launch post](https://deepgram.com/blog/deepgram-australia-endpoint-now-generally-available)) [Search summary, page not read] Requests fail rather than leave Australia. ([regional endpoints](https://developers.deepgram.com/reference/regional-endpoints)) Full in-region handling also needs `mip_opt_out=true`. ([data page](https://developers.deepgram.com/trust-security/your-data)) [read 1 Jan 2027]
- Nova-3 keyterm changes during a live stream are not yet supported on the AU endpoint, so send keyterms when connecting. ([changelog](https://developers.deepgram.com/changelog/2026/10/2)) [read 1 Jan 2027]
- **Vendor claims only:** AssemblyAI Sync 134 ms p50 for a 2 s clip, excluding any Australian distance ([source](https://www.assemblyai.com/blog/sync-api)); ElevenLabs 150 ms ([source](https://elevenlabs.io/realtime-speech-to-text)); Speechmatics about 250 ms after a force message ([source](https://www.speechmatics.com/company/articles-and-news/you-cant-hurry-love-but-you-can-hurry-final-transcripts)); Inworld 58 ms ([source](https://www.marktechpost.com/2026/12/19/inworld-realtime-stt-1-5-speech-to-text/)). [Search summary, page not read]

### Inferences
- AssemblyAI's Dictation API is the closest off-the-shelf match to Wispr-style output because recognition and clean-up happen in one call. Its US/EU hosting keeps it behind the Sydney option for latency, but it must be tested as a complete alternative to recogniser plus separate clean-up model.
- Soniox v6 is the best value multilingual option. A Japan endpoint should be closer than the US, but access terms and Melbourne latency need testing.
- OpenAI is poor value for live dictation here: about 2.8 times Nova-3 with keyterms, with its tested earlier models slower and less accurate.
- Groq is a cheap fallback. Its 10 s billing minimum erodes the price advantage for short clips, though even a 5 s clip stays cheap.

### Gaps
- No published WER was found for Deepgram's en-AU model. Its presence on the AU host is strongly implied, not stated. Test one en-AU stream there first.
- Groq Whisper from Sydney, Scribe v3 Live self-serve retention, and several retention/region entries remain unconfirmed.
- Current Google Chirp performance was not separately confirmed. Google's `latest-long` scored 2.52% in Pipecat, but that should not be assumed to be Chirp.

## On-device candidates for Apple Silicon

### Takeaway
Parakeet-family models on the Neural Engine are the right default: they finish a dictation after release so quickly that streaming is mainly for visual preview. Whisper is now mainly for language breadth, not speed or English dictation.

### Cited Findings

| Model | Accuracy evidence | Speed | Size / memory | Platform and vocabulary | Licence |
|---|---|---|---|---|---|
| Parakeet TDT v3 (25 European languages) | [2.27% clean, 4.12% other, 16.5% Earnings-22 hour](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md) | 138 to 152x on M5 Pro | About 480 MB download | Core ML, MLX; CTC boosting or direct bias | [CC-BY-4.0](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3)† |
| **Parakeet Ultra** | [2.13%, 3.81%, 13.5% on same sets](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/ASR/ParakeetUltra.md) | 142 to 151x on M5 Pro | About 630 MB | Core ML, macOS 14+; v3 paths apply | [CC-BY-4.0](https://huggingface.co/moondream/parakeet-ultra)‡ |
| **Fluid Speech Pro** (25 languages) | [6.06% nine-set Open ASR average, maker's card](https://huggingface.co/FluidVoice-Labs/fluid-speech-pro)‡ | No Mac latency found | [622 MiB](https://github.com/altic-dev/FluidVoice) | Core ML through FluidAudio, MLX; boosting to test | CC-BY-4.0‡ |
| Parakeet TDT v2 (English) | [2.01% clean, 3.40% other](https://lyonesse.app/blog/parakeet-moss-apple-speech-benchmark.html)† | Similar class | [About 443 MiB](https://github.com/altic-dev/FluidVoice) | Core ML, MLX; CTC boosting | CC-BY-4.0‡ |
| Parakeet Unified 0.6B (English) | [1.68% aggregate batch, 1.79% streaming, clean](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md) | 123x batch, 29x streaming on M5 Pro | Not stated | Core ML; punctuation; 2.08 s streaming latency default | [NVIDIA Open Model License](https://huggingface.co/nvidia/parakeet-unified-en-0.6b)‡ |
| Nemotron Speech Streaming 0.6B (English; multilingual variant) | [2.58 to 2.71% clean](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md) | 24 to 87x | int8 | Core ML; 560 ms to 2.24 s chunks; vocabulary bias | NVIDIA Open Model License‡ (base English checkpoint) |
| Parakeet EOU 120M | [4.88% at 320 ms, 8.23% at 160 ms](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md) | 19x, 6x on M2 | 120M parameters | Preview only | NVIDIA Open Model License‡ (base English checkpoint) |
| Cohere Transcribe 2.0 Nano (14 languages) | [5.77% nine-set Open ASR average](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)‡ | [About 70 ms per 35 s window on ANE](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Models.md) | 505 MB | Core ML; **no custom vocabulary lists**‡ | Apache 2.0‡ |
| Cohere Transcribe 2.0 full | [4.97%, top open model at release](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)‡ | [About 1.3 s per window](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Models.md) | About 4 GB | Too slow for first choice | Apache 2.0‡ |
| Qwen3-ASR 1.7B (30 languages) | [11.86% falling to 9.19 to 10.18% with terms on Earnings-22 keywords](https://github.com/argmaxinc/OpenBench/blob/main/BENCHMARKS.md) | No M-series dictation latency found | [2.03 GiB](https://github.com/altic-dev/FluidVoice) | MLX; native prompt biasing | [Apache 2.0 repository](https://github.com/QwenLM/Qwen3-ASR) |
| Whisper large-v3-turbo | [15.4% on Earnings-22 keywords](https://github.com/argmaxinc/OpenBench/blob/main/BENCHMARKS.md) | [0.64 s median versus Parakeet 0.10 s average, M4 Air; Whisper variant needs checking](https://dev.to/konrad_sierzputowski_c86a/how-i-benchmarked-on-device-speech-to-text-on-apple-silicon-whisper-vs-parakeet-dne)† | [626 MB compressed](https://github.com/argmaxinc/argmax-oss-swift) | Core ML; prompt biasing is risky | [MIT SDK](https://github.com/argmaxinc/argmax-oss-swift) |
| Apple SpeechAnalyzer | [17% on Earnings-22 keywords, names recall 0.39](https://github.com/argmaxinc/OpenBench/blob/main/BENCHMARKS.md); [2.12% clean, 4.56% other](https://lyonesse.app/blog/parakeet-moss-apple-speech-benchmark.html)† | [8 min in about 6 s, M4 Pro](https://www.transcribex.io/models/apple-on-device/)† | OS-managed | See vocabulary finding below | OS framework |
| Voxtral Realtime 4B (Feb 2026 weights) | [2.97% semantic in hosted Pipecat run](https://github.com/pipecat-ai/stt-benchmark) | [Apple GPU called "decently fast", no comparable figure](https://github.com/antirez/voxtral.c) | 4B, heavy | [MLX builds](https://github.com/Blaizzy/mlx-audio) | Apache 2.0‡ |
| Kyutai STT | No comparable current result found | [1B has 0.5 s delay; English 2.6B has 2.5 s](https://github.com/kyutai-labs/delayed-streams-modeling) | 1B / 2.6B | MLX | [CC-BY 4.0 weights](https://github.com/kyutai-labs/delayed-streams-modeling) |
| Moonshine | [Claims better than Whisper Large V3](https://github.com/moonshine-ai/moonshine), project claim | Designed for streaming | From tiny sizes | macOS and iOS; customisation documented | [MIT for most models](https://github.com/moonshine-ai/moonshine) |
| Canary-Qwen 2.5B | [5.94%, Oct 2026 snapshot](https://pinggy.io/blog/best_open_source_self_hosted_speech_to_text_models/)† | Slower class than Parakeet | 2.5B | No clear production Core ML path found | CC-BY-4.0‡ |

- FluidAudio measured a fixed 15 s Parakeet encoder pass at 23.5 ms on the Neural Engine and 17.8 ms on GPU, plus about 17 ms decode, on an unspecified M-series Mac. ([source](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/ASR/EncoderComputePlacement.md))
- Presspeech, a push to talk app, reports about 90 to 150 ms warm inference with Parakeet v3. This is the developer's claim. ([repository](https://github.com/rcourtman/presspeech))
- A full key-release-to-visible-text test in TypeWhisper with Cohere Transcribe 2 Nano on an M5 Pro gave medians of 115 ms (2 s clip), 292 ms (5 s), 286 ms (10 s) and 454 ms (30 s) when speech ran up to release; 96 to 310 ms after a pause. Synthetic clips, five runs per cell, December 2026. ([PR 2170](https://github.com/TypeWhisper/typewhisper-mac/pull/2170))
- FluidAudio lists working memory of about 66 MB for its TDT encoder and 130 MB with CTC boosting, measured on iPhone 17 Pro, not Mac. ([source](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/ASR/CustomVocabulary.md)) Whole-app figures in other tests reach gigabytes, so tool and measure matter. ([example](https://github.com/dparedesi/voxscriber/pull/3)) [Search summary, page not read]
- First Core ML encoder load took 3.4 s cold versus 0.16 s warm on iPhone 16 Pro Max. ([benchmarks](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md))
- Fluid Speech Pro (0.63B, based on Parakeet v3 with Ultra credited) reports 6.06% nine-set average, versus 7.04% for v3 on its snapshot. It is CC-BY-4.0, has a Core ML build for FluidAudio, and includes punctuation. Its clean mode is not yet in Core ML. Maker's card citing leaderboard data. ([card](https://huggingface.co/FluidVoice-Labs/fluid-speech-pro)) [read 1 Jan 2027]

### Inferences
- Preload and warm the model at login. Do not load it on key press.
- Use Parakeet Ultra final text, with optional Parakeet EOU or Unified streaming only for live preview. Streaming preview must not become the final text if batch is better.
- Bake off Fluid Speech Pro against Ultra first: its maker reports 6.06% on the nine-set average versus 6.56% for Ultra, though from different leaderboard snapshots, and it belongs to the same model family. Confirm FluidAudio vocabulary boosting works with it before switching. Then test Parakeet Unified for English-only streaming.

### Gaps
- No trustworthy M1/M2/M3 side-by-side latency and RAM table was found. Measure on the oldest Mac to be supported.
- Licences now checked: Ultra, Parakeet v2, Fluid Speech Pro and Canary-Qwen are CC-BY-4.0; Cohere 2.0 and Nano, Voxtral Realtime 2602 and Qwen3-ASR are Apache 2.0; Parakeet Unified, Nemotron Streaming and EOU use the NVIDIA Open Model License. [read 1 Jan 2027] Have the NVIDIA terms reviewed before shipping those models.

## What independent benchmarks say, and where they mislead

### Takeaway
Independent tests agree that several newer cloud models beat Nova-3 on accuracy, but they disagree on exact order. None represents one Australian speaker holding a key and dictating messages, so use them to build a shortlist, not to choose a winner.

### Cited Findings
- **Artificial Analysis streaming, late December 2026 mirror:** Qwen-Audio-4-ASR-Streaming-Preview 1.87%, Zoom V2.1 Pro Live 2.20%, Gemini Transcribe Live 1 2.43%, Scribe v3 Live 2.66%, Ink-2 2.93%, Nova-3 4.19%, Soniox v6 4.35%. Audio is about 8 hours of agent talk, parliament and earnings calls. ([mirror](https://benchmarklist.com/benchmarks/artificial_analysis_speech_to_text_streaming/)) [Search summary, page not read]
- Another December tracker attributes different values to the same benchmark, including Nova-3 at 6.59% and Scribe v3 Live at 2.86%, and final latency of 42 ms for Flux, 66 ms for Nova-3, 80 ms for Soniox v6 and 81 ms for Scribe v3 Live. ([Krisp tracker](https://voice-ai-newsletter.krisp.ai/p/real-time-speech-to-text-tracker)) [Search summary, page not read]
- **Artificial Analysis non-streaming:** Qwen-Audio-4-ASR leads at 1.58%. ([page](https://artificialanalysis.ai/speech-to-text/non-streaming)) [Search summary, page not read]
- **Open ASR, version 1.18.0, 4 December 2026, nine-set English average:** Zoom Scribe v2.1 Pro 4.87%, Cohere Transcribe 2.0 4.97%, Cohere Nano 5.77%, Qwen3-ASR 1.7B 6.15%, Parakeet Ultra 6.56%, OpenAI gpt-transcribe 6.80%, Parakeet v3 6.95%, Whisper large-v3 8.24%. Reproduced by Cohere from the leaderboard. ([table](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)) [read 1 Jan 2027]
- On that snapshot's private **conversational** set, Cohere Nano scores 12.26%, Ultra 13.03% and Whisper large-v3 15.66%. On its scripted set they score 3.10%, 3.62% and 3.60%. Real conversation is much harder than read speech. ([table](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)) [read 1 Jan 2027]
- The leaderboard was at version 1.23.0 on 31 December 2026, but current scores could not be read. Its private data includes a scripted Australian set. ([app source](https://huggingface.co/spaces/hf-audio/open_asr_leaderboard/raw/main/init.py)) [read 1 Jan 2027]
- **Australian evidence:** AppTek's benchmark has 10 Australian speakers, 58 calls and 9.1 hours. Australian and general American speech tended to score better than Scottish, Singaporean, Chinese-accented and Indian English. ([paper](https://arxiv.org/abs/2604.27543)) [read 1 Jan 2027]
- Australian WER from Table 3, using Silero segmentation: Qwen3-ASR 1.7B **4.7%**, Parakeet v3 **5.2%**, Canary-Qwen 5.2%, Qwen3-ASR 0.6B 5.3%, Phi-4 5.4%, Parakeet v2 5.6%, Kyutai 2.6B 5.9%, Granite 8B 6.2%, Granite 2B 6.4%, Canary-1B v2 6.6%, Whisper v3 8.1%, Whisper v2 9.3%. Mean 6.2%, versus 7.1% for general American. Parakeet Ultra and commercial APIs were not tested. Ten speakers is a small sample. ([paper](https://arxiv.org/pdf/2604.27543)) [read 1 Jan 2027]
- Coval's accent test uses 845 mixed-accent clips including Australian speakers and reports AssemblyAI 3.6 Pro at 2.0%, Scribe v3 Live at 3.0% and Nova-3 at 5.1 to 6.0%. It does not isolate Australian results. ([noisy audio article](https://www.coval.ai/blog/best-speech-to-text-for-noisy-audio/), [dataset](https://benchmarks.coval.ai/datasets/stt-wildasr-accent)) [Search summary, page not read]
- Pipecat's score deliberately ignores punctuation, capitals, fillers, repeated words and number formatting. ([README](https://github.com/pipecat-ai/stt-benchmark))

### Inferences
- Nova-3's weaker accuracy appears in three independent sources. Its en-AU model might close the gap, but there is no evidence yet.
- LibriSpeech is clean read audiobook speech. Parliament, earnings and call-centre audio also differ from close-mic dictation. Pipecat's short turns are the closest format, but dictation also needs correct formatting and names.
- Bake-off metrics should be: meaningful word errors, name recall, false insertions in silence, missing last words, edit time, and release-to-paste P50/P95.

### Gaps
- No vendor-neutral commercial API comparison isolating Australian English was found.

## Batch after release versus streaming while speaking

### Takeaway
For a remote service, streaming with an explicit finalise command is faster, especially for 15 to 30 second dictations. On-device, batch after release is simpler and already quick enough.

### Cited Findings
- Approximate AWS round trips: Sydney to Oregon 145 ms, Sydney to Virginia 201 ms, Melbourne to Oregon 155 ms, Melbourne to Virginia 212 ms, Sydney to Melbourne 14 ms. Single third-party source; home connections add more. ([Sydney-Oregon](https://www.economize.cloud/resources/aws/latency/ap-southeast-2-vs-us-west-2/), [Melbourne-Virginia](https://www.economize.cloud/resources/aws/latency/ap-southeast-4-vs-us-east-1/)) [Search summary, page not read]
- Pipecat measurements use a 200 ms voice-detector stop delay. ([latency source](https://github.com/pipecat-ai/pipecat/blob/main/src/pipecat/services/stt_latency.py)) TTFS starts at actual speech end, so it includes that wait. ([method](https://github.com/pipecat-ai/stt-benchmark))
- Services that signal completion let the app act at the median. Without a signal it must wait near P99. ([method](https://github.com/pipecat-ai/stt-benchmark))
- Explicit end commands exist: Deepgram [`Finalize`](https://developers.deepgram.com/docs/finalize), Soniox [`finalize` with a `<fin>` token](https://soniox.com/docs/stt/rt/manual-finalization), ElevenLabs [manual commit](https://elevenlabs.io/docs/eleven-api/guides/how-to/speech-to-text/realtime/transcripts-and-commit-strategies), Speechmatics [`ForceEndOfUtterance`, outside its default turn mode](https://docs.speechmatics.com/speech-to-text/agent-stt/turn-detection). [Search summary, page not read; Deepgram `Finalize` read 1 Jan 2027] AssemblyAI [`ForceEndpoint` is used by Pipecat](https://github.com/pipecat-ai/pipecat/blob/main/src/pipecat/services/assemblyai/stt.py).
- Deepgram does not guarantee a `from_finalize` response when little audio is buffered, so a client timeout is needed. ([docs](https://developers.deepgram.com/docs/finalize)) [read 1 Jan 2027]
- Nova-3 closes an idle stream after about 12 s without client frames; Deepgram recommends `KeepAlive` every 3 to 5 s. ([docs](https://developers.deepgram.com/docs/keep-alive)) AssemblyAI bills for open socket time, including idle time. ([pricing](https://www.assemblyai.com/pricing.md)) [read 1 Jan 2027]
- AssemblyAI directs push to talk apps to its Dictation API. Its lowest-latency recipe is to call `/warm`, upload while recording, and use the nearest region. ([pricing guide](https://www.assemblyai.com/pricing.md), [latency guide](https://www.assemblyai.com/docs/dictation/uploading-while-recording.md)) [read 1 Jan 2027] It is vendor advice, not an Australian measurement.

### Inferences
**Estimate method:** subtract the 200 ms detector wait from Pipecat TTFS, then add extra network delay. This assumes the service finalises immediately and the original test RTT was small.

| Route | Processing after finalise | Added network | Estimate, excluding mic tail |
|---|---|---|---|
| Nova-3 via Sydney | about 70 ms | 10 to 50 ms | 80 to 120 ms |
| AssemblyAI 3.7 Realtime Agent via US West | about 90 ms | 145 to 200 ms | 235 to 290 ms |
| Scribe v3 Live via US | about 80 ms | 150 to 220 ms | 230 to 300 ms |
| Warm US batch, 5 s compressed clip | service time, 130 to 500 ms or more | 1 to 2 round trips | about 300 to 800 ms |
| Cold US batch, 30 s uncompressed WAV (about 960 KB) | service time | Setup plus several upload round trips | often 1.2 to 2.5 s |
| Local Parakeet, one window | about 45 ms model work in best measured case | 0 | 50 to 150 ms |

- A cold TCP plus TLS 1.3 connection and request needs about three round trips: about 450 ms from Sydney to Oregon, versus about 150 ms when reused. Sydney hosting makes this far less harmful.
- Streaming uploads audio during speech, so latency is mostly independent of clip length. Batch sends the payload after release. If batch is used, upload chunks while recording or send Opus rather than WAV.
- Connect on key down and buffer audio until ready. Keep a recent socket alive only if billing permits.
- Put the clean-up model in the same region as the recogniser, or the app pays the Pacific round trip twice.

### Gaps
- These figures need a real Melbourne/Sydney test over home Wi-Fi and phone hotspot. Record P95 as well as median.

## Contextual biasing for names and jargon

### Takeaway
Use acoustic or native keyterm biasing first, then phonetic correction or clean-up constrained by the dictionary. Keep the active list small and relevant. Do not rely on Whisper prompts.

### Cited Findings
Argmax OpenBench, Earnings-22 names. Most runs December 2025; Qwen August 2026. Argmax sells one of the tested products. ([results](https://github.com/argmaxinc/OpenBench/blob/main/BENCHMARKS.md))

| System | Name recall, no list | Recall, realistic list | WER, no list | WER, realistic list |
|---|---|---|---|---|
| ElevenLabs (then current) | 0.75 | 0.94 | 10.53% | 9.08% |
| Deepgram Nova-3 | 0.61 | 0.83 | 15.34% | 13.85% |
| Parakeet v3, Argmax | 0.45 | 0.80 | 16.89% | 14.73% |
| Parakeet v2, Argmax | 0.47 | 0.82 | 14.69% | 12.57% |
| Qwen3-ASR 1.7B, Argmax | 0.53 | 0.81 | 11.86% | 10.18% |
| AssemblyAI (then current) | 0.55 | 0.68 | 12.58% | 11.80% |
| OpenAI whisper-1 | 0.53 | 0.79 | 20.69% | **28.37%** |
| Apple SFSpeechRecognizer | 0.26 | 0.40 | 28.42% | 27.26% |

- FluidAudio's CTC spotter reports 99.3% precision and 85.2% recall on its Earnings-22 run. It loads a second 97.5 MB English CTC encoder alongside v2/v3 and runs at about 26x real time. ([benchmark](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md), [guide](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/ASR/CustomVocabulary.md))
- Apple documents `contextualStrings` for DictationTranscriber. ([Apple](https://developer.apple.com/documentation/speech/dictationtranscriber)) [Search summary, page not read]
- A macOS 27.2 developer test in December 2026 found that mode gained some terms but lost punctuation, capitals and some ordinary words. ([PR 227](https://github.com/johnny4young/secreteo/pull/227)) The PR's search summary also says SpeechTranscriber ignored the strings; other developers disagree.

### Inferences
- Rank terms by current app, recent use and user stars, then send the top 50 to 100. Keep the full dictionary locally.
- Store "sounds like" aliases for local rescoring. Only replace when both text similarity and audio evidence pass a threshold.
- Give the clean-up model the same shortlist, with an instruction not to insert an unheard term.
- CTC boosting may add real delay. Dividing a 15 s clip by the published 26x rate gives about 580 ms, although short-clip latency was not published. Use FluidAudio's preflight check to skip it when there is no candidate match.

### Gaps
- No Australian names, places or slang biasing benchmark was found.

## Silence hallucination, voice detection and missing last words

### Takeaway
Gate silence before recognition, but never trim aggressively. Keep a short adaptive tail after key release and always retain the original audio locally until insertion succeeds.

### Cited Findings
- A 2025 study found Whisper large-v3 returned text for 40.3% of non-speech inputs. ([paper](https://arxiv.org/pdf/2501.11378)) [Search summary, page not read]
- FluidAudio's Silero VAD v6.2.1 test reached 100% recall and 89.3% precision on a small 50-item set on an M1 Air. ([benchmark](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md))
- FluidAudio documents that long recorded digital silence at a window end can also make Parakeet decode badly, so its long-audio path ends at the last speech frame. In one case, 3 s of trailing digital silence turned a 12 s speech window into an empty transcript; trimming it recovered the text. ([notes](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/ASR/LongTranscription.md))
- TypeWhisper users lost one or two final words with Parakeet v3. The fix records for up to 350 ms after release and stops once the last 150 ms is quiet, or at once if speech had already paused. ([issue 1896](https://github.com/TypeWhisper/typewhisper-mac/issues/1896))
- In 1,120 replayed releases, a 100 ms quiet window lost the last word 37 times versus 11 to 15 with the 150 ms rule. ([PR 2170](https://github.com/TypeWhisper/typewhisper-mac/pull/2170))

### Inferences
- **Implementation defaults to test:** 200 to 300 ms microphone pre-roll; 150 ms quiet window with 350 ms maximum tail; 100 to 200 ms padding around detected speech; reject accidental presses only when both duration and speech probability are low.
- For local Parakeet, trim long trailing silence but keep a short pad. Do not append seconds of digital zeros to protect the last word.
- After the tail, send all audio, then finalise, then wait for the final marker. Do not close the socket first. If no marker arrives by the deadline, use local batch.
- Compare detected speech duration with returned words. Retry locally when speech exists but text is blank or unusually short.
- For Whisper fallback, use voice detection, disable carry-over from prior text, and check confidence and repetition. Do not globally delete "thank you", because users genuinely say it.
- The adaptive tail can cost more than the recogniser. Include it in every release-to-paste metric.

### Gaps
- No reliable rate for silence hallucinations across the recommended cloud models or current Parakeet variants was found. Include silence, typing, fan noise and breathing in the bake-off.

## Could not read

### Takeaway
The main technical claims for the recommended stack are now checked. Deepgram's price and the newest leaderboard scores are not.

### Cited Findings
- [Deepgram pricing](https://deepgram.com/pricing) returned HTTP 429 on every attempt on 1 January 2027. The latest search summary shows USD 0.0048/min for Nova-3 monolingual and USD 0.0013/min for keyterms. [Search summary, page not read]
- [Artificial Analysis](https://artificialanalysis.ai/speech-to-text/streaming) remained blocked when attempted in the first pass. The leaderboard app source on Hugging Face was readable, but its results were not.

### Inferences
- The remaining pages can refine price and ranking. They cannot replace the live Australian test.

### Gaps: Blocked pages worth reading
1. https://deepgram.com/pricing
2. https://artificialanalysis.ai/speech-to-text/streaming
3. https://hf-audio-open-asr-leaderboard.hf.space
4. https://elevenlabs.io/blog/scribe-v3
5. https://elevenlabs.io/docs/overview/models
6. https://www.coval.ai/blog/best-speech-to-text-for-noisy-audio/
7. https://benchmarks.coval.ai/stt
8. https://voice-ai-newsletter.krisp.ai/p/real-time-speech-to-text-tracker
9. https://soniox.com/docs/data-residency
10. https://www.economize.cloud/resources/aws/latency/ap-southeast-4-vs-us-west-2/
