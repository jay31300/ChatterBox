# Jev and open decision models as a fast decision layer

Checked 1 January 2027. Nothing was installed, run or signed up for. No latency was measured from Australia.

Labels:
- **[V]** vendor or project author's own claim. **[I]** independent measurement (often one person, small sample). **[C]** own calculation. Anything under "Inferences" is judgement.
- **[S]** Search summary, page not read. No label on access means the GitHub, npm, Hugging Face or arXiv page was read directly.

## Verdict: should ChatterBox use one?

### Takeaway
**Reject hosted Jev in the live path. Trial a local model later, in shadow mode only. Adopt rules plus the clean-up LLM for version 1.** The decisions we need are either free with rules or already made inside the clean-up call, and the best evidence we have shows the remaining ones are not accurate enough without tuning.

| Option | Verdict | Deciding reason |
|---|---|---|
| Hosted Jev in the dictation path | **Reject** | Measured medians of about 230 to 370 ms from outside the US would take a third to a half of a 700 ms budget |
| Hosted Jev in the offline evaluation harness | **Optional trial** | Cheap second opinion on test sets. Use synthetic or consented text only |
| Laya, off the shelf | **Reject as a decision maker** | About 4 ms, but weak without tuning and documented negation failures |
| Small local classifier tuned on our own data (Laya, GLiClass or similar, Core ML) | **Trial after version 1** | Latency is effectively free. It must beat rules on our data first |
| kev-0.6b, kev-0.8b, kev-4b | **Reject for the live path** | Larger and heavier; the small one is weak on new domains, the 4B one competes with the clean-up model for memory |
| Ollama decision models | **Reject as a dependency** | Requires a separate app and a model download of 0.8 to 9.5 GB |
| TypeScript or Node inside the Mac app | **Reject** | Jev is one HTTPS call from Swift, and local models have Swift packages |

### Inferences
- The idea behind the request is right: make cheap decisions before expensive ones. The cheapest decider for dictation is a few regular expressions, not a second model.
- Reopen the hosted verdict if two things happen: TypeSafe's planned Asia-Pacific processing goes live, and a test from the user's own Mac shows p95 under about 100 ms on a warm connection.

## What is Jev exactly?

### Takeaway
A hosted, closed-weight model that reads text plus typed questions and returns probabilities, never prose. It is open to sign-ups, very cheap and quick by LLM standards, but not quick by the standards of a 700 ms pipeline used from Australia.

### Cited Findings
**Inputs, outputs and API**
- One call carries a `state` (string, JSON object or text array) and a map of questions. Three types: `choice` (up to 255 options), `score` (2 to 10 ordered levels), `noul` (probability that a statement is true). Questions are answered in parallel and independently. | Source: [meta-awesome-jev reference](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md) (community digest, 30 September 2026)
- `POST https://api.typesafe.ai/v1/systemone`, bearer key. No streaming, temperature or fine-tuning. | Source: [same](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)
- `choice` and `score` return probabilities plus a confidence derived from them. `noul` has no confidence field. Confidence is not the probability of being correct. | Source: [same](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)

**Version and limits**
- Newest version found: Jev 1.16, released 16 December 2026, with a 24-month support promise. Most independent tests below used 1.13, so they may not describe 1.16. | Source: [MarkTechPost](https://www.marktechpost.com/2026/12/17/typesafe-ai-jev-1-16-decision-model-long-term-support/) [S]
- 64k tokens per request by default, 262k opt-in. | Source: [AlphaSignal](https://alphasignal.ai/news/typesafe-locks-jev-1-16-into-a-two-year-support-window) [S]
- Rate limits conflict: 40 requests a second on 30 September ([digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)), 80 a second in a later report ([Developers Digest](https://www.developersdigest.tech/blog/typesafe-jev-system-one-models-release-guide-2026) [S]). Either is far above one person's use.

**Access and price**
- The waitlist was removed on 20 September 2026, with US$5 starting credit; sign-ups paused briefly around 22 September. | Source: [digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md). Some later pages still mention a waitlist [S], so confirm at sign-up.
- US$0.042 per million input tokens, output free. A half-price promotion ended on 31 December 2026. | Source: [OpenRouter](https://openrouter.ai/typesafe/jev-1.16), [explainx](https://explainx.ai/blog/typesafe-jev-1-16-ltsafe-first-long-term-support-model-24-month-lifespan-50-off-december-2026) [S]
- Each request carries roughly 261 tokens of overhead and Jev counts about twice as many tokens as a GPT tokeniser [I]. | Source: [digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)

**Regions and data**
- The default endpoint chooses a region itself. TypeSafe plans to add EU and Asia-Pacific processing no earlier than 16 January 2027. A US-only endpoint, `api.us.typesafe.ai`, costs 10% more. | Source: [TypeSafe regional endpoints](https://docs.typesafe.ai/api/regional-endpoints), [Jev 1.16 post](https://typesafe.ai/blog/jev-1-16) [S]
- TypeSafe is reported to say it does not train on customer requests. No fixed retention period was found. Zero data retention is reported as an enterprise request. | Source: [Failproof AI](https://befailproof.ai/jev/privacy-data-retention/), [diasso.dev](https://diasso.dev/providers/typesafe.html) [S]
- No SOC 2 or ISO 27001 certificate found in one review of its documents. | Source: [jev101](https://jev101.org/guides/jev-privacy-guide) [S]

**Latency**

| Measured from | Version | Median | p95 | Type | Source |
|---|---|---:|---:|---|---|
| US West laptops | launch | "70 to 500 ms" | none | [V] | [digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md) |
| Location not stated, 40,226 calls | 1.13 alias | 267 to 316 ms | 333 to 570 ms | [I] | [DMB](https://github.com/nibzard/decision-model-benchmark) |
| Location not stated, 9,852 items | 1.13 | 271 ms (mean) | none | [I] | [arXiv 2610.37229](https://arxiv.org/html/2610.37229v1) |
| Germany, 1,500 decisions | 1.14 | 227 ms | 352 ms | [I] | [Benchmark Heaven](https://benchmarkheaven.com/jev-models/jev-1.14.0) [S] |
| Brazil | not stated | 370 ms | none | [I] | [leocavalcante.dev](https://leocavalcante.dev/en/jev-laya-ou-classificador-proprio/) [S] |
| India | not stated | 358 ms | none | [I] | [NavyaAI](https://www.navyaai.com/blog/jev-typesafe-limitations-production) [S] |
| A Mac voice app, warm connection | not stated | about 205 ms, plus about 440 ms for a fresh secure connection | none | [I] | [partway](https://github.com/tostechbr/partway) |
| One dictation app, normal load | 1.13 | 540 ms corrections, 730 ms formatting | none | [I] | [Entune](https://github.com/eandualem/entune/blob/develop/docs/decision-model-results.md) |

- For 1.16, reports range from 107 to 204 ms depending on the tester. | Source: [JevStation](https://jevstation.com/blog/jev-1-16) and others [S]

**Accuracy and calibration**
- 79.2% on a 77-way banking intent test, 88.6% on a 150-way intent test with out-of-scope items. A threshold set for 5% error gave 6.65% on the second test [I]. | Source: [DMB](https://github.com/nibzard/decision-model-benchmark)
- A small trained classifier scored 93.3% at 9 ms on the banking task against 83.2% for Jev in another study [I]. | Source: [evidence digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/evidence.md)
- Documented weak spots, listed by the vendor itself: literal reading of negation, counting and number formats, dates, long irrelevant context, and adversarial text. | Source: [digest of TypeSafe's limitations page](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)
- Calibration is reasonable on familiar short text but degrades elsewhere, and does not transfer between model versions. | Source: [same](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)

**Other hosted options with the same idea**
- OpenAI, Google Gemini, Perplexity, Liquid AI (d1) and others now offer decision endpoints. | Source: [AnyDecisionModel](https://github.com/mattt/AnyDecisionModel), [open-models digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/open-models.md). Switching vendor does not remove the network trip.

### Inferences
- **Planning figure from Sydney: 230 to 370 ms median, 350 to 600 ms p95** on a warm connection. This is an estimate taken from the German, Brazilian and Indian results, not a measurement.
- Cost is not a factor: 150 dictations a day at 600 tokens each is 2.7 million tokens a month, about US$0.11 (A$0.17) [C, at A$1 = US$0.649].
- Hosted Jev would also break an offline-first promise, because the transcript goes to another company.

### Gaps
- No Australian measurement, and no official statement of which country "Asia-Pacific" would mean.
- TypeSafe's own pricing, privacy and regional pages were not read directly.

## Which open equivalents exist, and can Swift call them?

### Takeaway
Calling one from Swift is solved and takes 4 to 20 ms. Accuracy on our kind of task is the problem. Laya is the easiest to embed but needs tuning.

### Cited Findings

| Model | Licence | Size on disk | Apple Silicon speed | Accuracy evidence | Swift route |
|---|---|---|---|---|---|
| **Laya multilingual** (322M) | Apache-2.0 | 448 to 644 MB per length package | 3.7 ms a short question on M5 Pro; 14 ms CPU only | 62.6% over five mixed tasks; 58% on SMS spam [I] | [FluidUse](https://github.com/FluidInference/FluidUse) |
| **Laya English** (421M) | Apache-2.0 | 843 MB weights; 1.7 GB in the Node package | 9 ms on an M5 Max GPU in one port | 73.2% on the same five tasks [I] | [JevCoreML](https://github.com/GodModeAI2025/JevCoreML) |
| **receptron/laya** | MIT code, Apache-2.0 weights | 1.7 GB download, about 2 GB RAM | about 140 ms for three questions on CPU [V] | same model | Node only, so skip |
| **edgejev** | Apache-2.0 | 324 MB int8 | 15.6 ms on a 4-core Intel server; no Mac figure found | int8 lost 1.6 and 5.8 points on two tests [V] | Python; its ONNX file could be reused |
| **kev-0.6b** | Apache-2.0 | 1.1 GB converted | 7.5 ms on M5 Max [V]; up to 18 GB of temporary disk when loaded | older release | [JevCoreML](https://github.com/GodModeAI2025/JevCoreML) |
| **Kev-0.8B** | Apache-2.0 | about 3.5 GB Core ML set | 18 ms for two questions on M5 Pro [V] | 0.648 on unseen sources, Jev 0.857 [V] | [FluidUse](https://github.com/FluidInference/FluidUse) |
| **Kev-4B** | Apache-2.0 | 8.4 GB in memory | 495 ms for three questions on an M5 [V] | 0.817 on unseen sources [V] | Own server, 32 GB Mac advised |
| **Open-Jev** (Zefan-Cai) | [Apache-2.0](https://huggingface.co/ZefanCai/Open-Jev-27B-v1.1) | 27B | not suitable for a laptop path | not assessed | none |
| **GLiClass Edge** (33M) | [Apache-2.0](https://huggingface.co/FluidInference/gliclass-edge-apps-coreml) | 33 to 66 MB | 1.06 ms [V] | tested on games and app tasks, not dictation | [FluidUse](https://github.com/FluidInference/FluidUse) |
| **Nimble, Tev1** through Ollama | Tev1 not checked; Nimble v3 is non-commercial | 9.5 GB, 4.5 GB, or 812 MB for the 0.8B | Nimble 91 ms on an M5 Max [V, S] | 63.5% to 75.7% against Jev 76.0% [S] | HTTP to Ollama 0.35 or later |

Sources for the table: [FluidUse benchmarks](https://github.com/FluidInference/FluidUse/blob/main/Benchmarks.md), [receptron/laya](https://github.com/receptron/laya), [edgejev](https://github.com/yzfly/edgejev), [Kev](https://github.com/jaredpalmer/kev), [Kev-4B card](https://github.com/jaredpalmer/kev/blob/main/docs/model-cards/kev-4b.md), [Open-Jev](https://github.com/Zefan-Cai/Open-Jev), [ModelFit on Ollama](https://modelfit.io/blog/ollama-decision-models-nimble-tev1-mac/) [S], [local-jev-bench](https://github.com/tak-bro/local-jev-bench) for the Nimble v3 licence. Laya weight sizes are from the [Hugging Face file list](https://huggingface.co/convaiinnovations/laya).

- **Neural Engine detail:** in FluidUse's port, a 128-token question takes 3.6 ms on CPU plus Neural Engine, 4.6 ms on CPU plus GPU. At 512 tokens the GPU wins, 8.8 against 27.5 ms. First compile takes 5 to 8.5 seconds. | Source: [FluidUse benchmarks](https://github.com/FluidInference/FluidUse/blob/main/Benchmarks.md)
- A second port reports about 5 ms on an M3 Max, but its fast version is limited to 96 tokens including the question. | Source: [laya-coreml](https://github.com/mizorewww/laya-coreml)
- A third port found the Neural Engine about 40 times slower for its own conversion and pins the GPU. Compute-unit choice must be tested per conversion. | Source: [JevCoreML](https://github.com/GodModeAI2025/JevCoreML)
- **Laya's authors say it is "a fast base to specialise, not a zero-shot decision engine".** Untuned it scored 0.362 on their four-workflow test, below always guessing the commonest answer (0.461). After tuning on that test's training data it scored 0.766. | Source: [Laya README](https://github.com/NandhaKishorM/laya)
- **Negation fails.** In a five-example check, the English model chose "cancel account" for all four requests that said not to cancel; the multilingual one did so for two, once at 0.9998 probability. | Source: [Laya README](https://github.com/NandhaKishorM/laya)
- `AnyDecisionModel` is a Swift package covering Jev, Ollama, OpenAI, Gemini, MLX, Core AI and llama.cpp. It needs macOS 26 and Swift 6.2. | Source: [AnyDecisionModel](https://github.com/mattt/AnyDecisionModel)
- `jev-mcp` packages are tools for coding agents, not an app runtime. One accepts a custom server address. | Source: [jkudish/jev-mcp](https://github.com/jkudish/jev-mcp)

### Inferences
- **Preferred Swift route: Core ML through FluidUse**, or our own Core ML conversion of a tuned model. FluidUse already builds on FluidAudio, the library recommended for Parakeet in note 07. ONNX Runtime and llama.cpp would work but add a second inference runtime.
- Model load and compile must happen at app launch, never on the first dictation.
- Laya's speed on an M1 or M2 is unknown. Even the 14 ms CPU-only figure would be affordable.

### Gaps
- No decision-model speed test on M1, M2 or M4 was found for the Swift ports.
- Current state of the ONNX Runtime Swift package could not be read.

## Has anyone tested decision models on dictation?

### Takeaway
Yes, once, and it is the most useful evidence here. Jev was very good at choosing whether a dictionary word fits, poor to fair at paragraphing, and too slow for our target. Laya was quick but made worse choices.

### Cited Findings
- **Entune**, one person's real dictation, 160 test recordings, Parakeet transcripts, 7 October 2026 [I, one judge] | Source: [Entune results](https://github.com/eandualem/entune/blob/develop/docs/decision-model-results.md):

| Method | Wrong dictionary swaps (of 72 traps) | Right swaps (of 47) | Right paragraph or list breaks (of 92) | Unwanted breaks | Median time, corrections / formatting |
|---|---:|---:|---:|---:|---:|
| Replace every match | 72 | 47 | n/a | n/a | n/a |
| Jev 1.13 | 1 | 38 | 35 | 12 | 0.54 / 0.73 s |
| Perplexity | 3 | 43 | 32 | 5 | 0.37 / 0.43 s |
| OpenAI | 8 | 42 | 8 | 1 | 0.34 / 0.58 s |
| Laya, local | 8 | 28 | 5 | 37 | 0.15 / 0.45 s |

- Jev also had two timeouts at a five-second limit during formatting. | Source: [same](https://github.com/eandualem/entune/blob/develop/docs/decision-model-results.md)
- **JevFlow** (native Swift) pastes short, clean takes at once. Jev only decides whether layout is needed and confirms dictionary words; a separate LLM runs only for layout. Its Jev limit is 1.5 seconds. | Source: [README](https://github.com/jorgemdnt/jev-flow), [JevFormat.swift](https://github.com/jorgemdnt/jev-flow/blob/main/Sources/Kept/JevFormat.swift)
- **OpenNotch** uses Jev for voice commands, not for clean-up. Dictation uses a regular expression: under 8 words with no cue phrase skips the LLM, and the rules pass takes under 10 ms [V]. | Source: [README](https://github.com/kjagsadvisors/opennotch)
- **partway** asks Jev about each partial sentence for voice control, and got 13 of 15 test sentences right. | Source: [partway](https://github.com/tostechbr/partway)

### Inferences
- Of the four apps, two use Jev for voice commands and two for dictionary words and layout. OpenNotch keeps "should we call the LLM?" as plain rules. None was found using Jev to judge self-corrections or faithfulness.
- Entune has no comparison with a clean-up LLM given the same dictionary candidates. We should run that one, since our LLM is called for most longer dictations anyway.

### Gaps
- No published test of decision models on detecting self-corrections or on checking dictation clean-up for faithfulness.

## Which decisions would it make in our pipeline?

### Takeaway
None in version 1. Three are worth shadow-testing with a tuned local classifier: skip the LLM, self-correction present, and list or prose.

### Cited Findings
- Rules for fillers, stutters and punctuation run in about 30 microseconds. | Source: [Lexicon issue 11](https://github.com/jparker2006/lexicon/issues/11)
- freeflow's rule skips already-clean dictations of 1 to 12 words and sends fillers, self-corrections and list cues to the model. | Source: [freeflow PR 23](https://github.com/kreshiv9/freeflow/pull/23)
- **Faithfulness check, closest public test:** on 2,675 cases of text unsupported by its source, Jev scored 82.5% balanced accuracy, missed 20.6% of bad outputs and wrongly flagged 14.4% of good ones, at 281 ms. On internal contradictions it scored 69.0%, missing 49% and 81% in the two datasets. | Source: [arXiv 2610.37229](https://arxiv.org/html/2610.37229v1). These were retrieval answers, not dictation.

### Inferences

| Decision | Best method now | Decision model's role |
|---|---|---|
| Skip the LLM for clean text | **Rules:** short, no filler, repeat, correction, list or spoken-punctuation cue | Shadow test local. It may only *add* skips where rules are unsure |
| Contains a self-correction | **Rules for cue phrases** ("scratch that", "no wait", "I mean"); any hit goes to the LLM. The LLM does the repair | Shadow test local for uncued cases ("Tuesday, Wednesday") |
| List or prose | **Clean-up LLM**, in the same call; rules for spoken "bullet point" | Shadow test only. Untuned Laya made 37 unwanted breaks |
| Command or dictation | **A separate hotkey**, no model | Possible later, only for a real voice-command mode |
| App category and style | **Lookup table on bundle ID**, plus the browser's domain when available | None. Could label unknown apps once, in the background, then cache |
| Dictionary word fits context | **Clean-up LLM** with candidates in the prompt; exact rules for unambiguous terms | Strongest published use of Jev. Compare offline, then consider a tuned local model |
| Output faithful: added content, changed number, lost negation, answered the question | **Deterministic checks:** numbers, negation words, names, links, length ratio and word overlap | Not the authority. A tuned local model may add a warning signal |
| Route cloud or local | **Rules:** privacy setting, network state, text length, recent latency; then a deadline | None |
| End of utterance | **Key release** | None for push to talk. Hands-free mode needs an audio voice detector, not a text model |

Numbers need normalising first, so "three thirty" and "3:30" match, and a removed number must be allowed when a correction cue explains it.

**Never let it:** write or edit text, approve a send or delete, override a failed rule check, or hold up the paste.

### Gaps
- What share of the user's own dictation is already clean is unknown. That number decides how much any skip rule is worth.

## Does the call pay for itself in 700 ms?

### Takeaway
Hosted and in sequence: no, unless most dictations skip the LLM. Hosted in parallel: harmless but worth little. Local: yes on time, but rules cost even less.

### Inferences
All figures are calculations [C] using a 450 ms clean-up call. Note 08 estimates about 400 to 550 ms from Sydney for 30 tokens.

**1. In sequence, before the LLM.** Average time saved = (share skipped × 450) − decision time.

| Decider | Decision time | Break-even share | Average effect if 30% skip | If 50% skip |
|---|---:|---:|---:|---:|
| Rules | under 1 ms | under 1% | saves 135 ms | saves 225 ms |
| Local Laya, one question | 5 ms | 1.1% | saves 130 ms | saves 220 ms |
| Local Laya, slow case | 20 ms | 4.4% | saves 115 ms | saves 205 ms |
| Hosted Jev, good case | 230 ms | 51% | **loses 95 ms** | loses 5 ms |
| Hosted Jev, planning case | 300 ms | 67% | **loses 165 ms** | **loses 75 ms** |

- Worst case matters more: with Jev first, a dictation that still needs the LLM takes 300 + 450 = **750 ms before speech recognition or pasting**. That alone misses the target.
- The fair test is *extra* skips beyond rules. If rules already skip 30% and a local model safely adds 10 points, the gain is 0.10 × 450 − 0.70 × 5 = about 41 ms on average. Useful, not transformative.

**2. In parallel with the LLM.** It adds no delay if ignored when late. A "clean" answer at 300 ms saves 150 ms against a 450 ms LLM. At 30% skipped that is 45 ms on average, and we still pay for the LLM call and send the text to a second company.

**3. Speculatively while the key is held.** The wait can fall to zero, but the last words are missing and a correction often comes at the end. The answer is valid only if the final transcript matches. Speculating on the *clean-up itself* is better value, because it hides the whole 450 ms instead of helping to avoid it.

**4. As a check after the LLM.** Hosted adds 281 ms: 450 + 281 = 731 ms, over budget. Local adds about 5 to 20 ms, and text rules under 1 ms.
- Error arithmetic: assume 1,000 dictations with 2% bad outputs. At Jev's published rates it catches about 16 of 20 and wrongly flags about 141 of 980 good ones. Only about 1 flag in 10 would be real.

### Gaps
- All savings depend on the user's own mix of dictation. Log it from the first build.

## Is TypeScript relevant to a native Swift app?

### Takeaway
Not inside the app. It is reasonable, but optional, for the evaluation harness or a small backend.

### Cited Findings
- The official JavaScript SDK needs Node 20 or later. | Source: [npm registry](https://registry.npmjs.org/@typesafe-ai/sdk)
- JevFlow calls Jev from Swift with `URLSession` and no SDK. | Source: [JevFormat.swift](https://github.com/jorgemdnt/jev-flow/blob/main/Sources/Kept/JevFormat.swift)

### Inferences
- **Mac app:** Swift only. Shipping Node would add an extra runtime and a process to manage for one HTTPS request.
- **Evaluation harness:** the natural home. Run raw and cleaned pairs through rules, Jev and local models, then compare. Python is equally good and better for training.
- **Backend gateway:** TypeScript fits if the app later becomes multi-user and must hide API keys. It adds a network hop, so a single-user build should call providers directly with keys in the Keychain.

## Which package names are safe?

### Takeaway
Use `@typesafe-ai/sdk` on npm and `typesafe-sdk` on PyPI. Do not install the npm package called `jev`.

### Cited Findings

| Name | Where | Status |
|---|---|---|
| `@typesafe-ai/sdk` | npm | **Official.** 0.7.0, 14 October 2026, published from `typesafe-ai/typesafe-sdk-js`. This version carries build provenance ([registry](https://registry.npmjs.org/@typesafe-ai/sdk)) |
| `typesafe-sdk` | PyPI | **Official** Python SDK, per the [digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md); PyPI not checked directly |
| `jev` | npm | **Not theirs.** Version 0.0.0, 84 bytes, June 2021, unrelated maintainer ([registry](https://registry.npmjs.org/jev)) |
| `typesafe-sdk` | npm | **Not theirs.** 0.0.0 placeholder, 16 September 2026 ([registry](https://registry.npmjs.org/typesafe-sdk), [digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)) |
| `typesafe-ai` | PyPI | Community package, not the SDK ([digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)) |
| `kev` | PyPI | **Unrelated** database library; the model is installed from source ([Kev README](https://github.com/jaredpalmer/kev)) |
| `@receptron/laya` | npm | Genuine community Node port, 0.2.0 ([registry](https://registry.npmjs.org/@receptron/laya)) |
| `jev-mcp`, `@jkudish/jev-mcp` | npm | Two different community tools; neither is TypeSafe's ([1](https://registry.npmjs.org/jev-mcp), [2](https://registry.npmjs.org/@jkudish/jev-mcp)) |

- The official GitHub organisation is `typesafe-ai`; `TypeSafeAI` is a community one. | Source: [digest](https://github.com/stefanwebb/meta-awesome-jev/blob/main/docs/what-is-jev.md)

### Inferences
- Pin exact package versions, model versions and weight checksums. Changing a model version invalidates its thresholds.

## What should the requirements document say?

### Takeaway
Put a small `DecisionEngine` interface in the design, ship only the rules version, and set a clear bar for anything cleverer.

### Inferences
1. **Version 1:** `RulesDecisionEngine` only. It returns skip, clean-up or raw, with the reason logged locally.
2. **Collect evidence:** label about 500 of the user's own dictations, with consent and stored on the Mac. Include negation, numbers, uncued corrections and spoken questions.
3. **Shadow trial:** run a tuned local classifier beside the rules for two weeks without affecting output. Compare Jev offline on consented or synthetic text.
4. **Proposed bar to adopt** (judgement, not from a source):
   - at least 99% precision when it says "skip", on held-out data;
   - no extra number or negation errors against rules alone;
   - at least 10 percentage points more safe skips than rules;
   - p95 under 20 ms on the oldest supported Mac, and under 500 MB extra memory.
5. **Always:** a 25 ms cut-off for a local model. If it is late, unsure or fails, take the normal clean-up path.
6. If the bar is missed, delete the trial. Speculative clean-up and a warm connection are likely to save more time.

About 500 examples is enough to spot a bad model but not to prove 99% precision tightly: with zero errors in 300 skips, the 95% upper limit on the error rate is still about 1% [C].

### Gaps: blocked pages worth reading
1. https://docs.typesafe.ai/api/regional-endpoints (Asia-Pacific date and location)
2. https://docs.typesafe.ai/models (current limits and price)
3. https://help.typesafe.ai/articles/5974925716-how-is-submitted-data-used-or-retained
4. https://docs.ollama.com/capabilities/decision (current local model list)
5. https://leocavalcante.dev/en/jev-laya-ou-classificador-proprio/ (Jev, Laya and own classifier compared from Brazil)
