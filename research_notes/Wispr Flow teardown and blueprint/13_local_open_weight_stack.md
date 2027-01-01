# Fully local, open weight stack for ChatterBox

Checked 1 January 2027. Builds on notes 07 (speech) and 08 (clean-up); their tables are not repeated.

**Evidence labels**
- **[M]** measured by a named project on named hardware. **[V]** claim by the model or runtime vendor. **[E]** my estimate. **[C]** my calculation.
- **[S]** = Search summary, page not read. Unlabelled links were opened: source code, docs or model cards.
- Nothing here was run by us. Ollama facts come from its source at commit `f612236` (31 December 2026).

## Recommendation: bundles and runtime verdict

### Takeaway
Embed the engines in the app: **FluidAudio (Core ML, Neural Engine) for speech and MLX Swift for clean-up**. Support Ollama as an optional provider for people who already run it, not as a requirement. Start with **Parakeet Ultra + Gemma 4 E2B**, but bake off two smaller purpose-built models first, because Gemma 4 E2B alone measured about 0.8 s on an M1 Pro and so **misses the 700 ms target on that Mac**.

### Bundles by memory tier

Latency is key release to text for a dictation of about 40 words with models warm. All latency and app-memory figures in this table are **[E]**. Basis: 50 to 150 ms speech (note 07), a mic tail of up to 150 ms, clean-up evidence below, and 40 ms for guards and paste.

| Mac memory | Speech | Clean-up | Decision model | Model memory in use | Disk | Expected latency |
|---|---|---|---|---:|---:|---|
| **8 GB** | Parakeet Ultra Core ML | Rules first, then **Spokenly Cleanup 1** (Core ML, Neural Engine). Fallback: Apple's model or rules only | None, use rules | about 1 to 1.5 GB | about 1.4 GB | 250 to 500 ms on recent chips; unknown on M1 and M2 |
| **16 GB (default build)** | Parakeet Ultra | **Gemma 4 E2B 4-bit, MLX, with prompt lookup**. Challengers: SimpleWords v3, Cleanup 1 | None by default | about 4.5 GB (about 2.8 GB with SimpleWords) | about 4.2 GB | 450 to 750 ms on M4 class; 750 ms to 1.1 s on M1 and M2 class |
| **24 GB** | Parakeet Ultra | Gemma 4 E2B by default; E4B as opt-in "higher quality" | Optional: clef-text 0.6B on the Neural Engine | about 5 to 7 GB | 4.2 to 11 GB | As above; E4B about twice as slow |
| **32 GB or more** | Parakeet Ultra | Gemma 4 E2B stays the live model. **Gemma 4 26B-A4B 4-bit** loads on demand for "best quality" and command mode | Optional clef-text 0.6B | about 5 GB live, about 21 GB with the large model loaded | about 20 to 21 GB | Live as 16 GB tier; on-demand mode 3 to 8 s plus load |

### Inferences
- **Do not put the large model in the live path.** It breaks the latency target and occupies half of a 32 GB Mac.
- **Apply one rule to choose the 16 GB model:** run Gemma 4 E2B, SimpleWords v3 and Cleanup 1 on the same 200 recordings. Ship the smallest one within 2 points of the best on meaning preservation, with zero answered questions and zero changed numbers.
- A lower memory tier is not a worse product. Purpose-built 0.6B to 2B models are trained on exactly this job; the open question is independent proof.
- Ship rules plus raw-text fallback in every tier. A late or rejected clean-up must never delay the paste past the deadline.

### Gaps
- No public test runs Gemma 4 E2B, SimpleWords v3, S1-mini and Cleanup 1 on one set. This is the most important missing measurement.
- No complete 8 GB test, including browser memory pressure, was found.

## 1. Runtime choice

### Takeaway
MLX Swift is the best primary engine for a native Swift app. Embedded llama.cpp is the sound alternative when a model ships only as GGUF. Ollama is now a capable MLX runtime on Apple Silicon, but adds a second install, an unauthenticated local port and less control over prompt lookup.

### Comparison

| Runtime | Engine on Mac | Warm speed evidence | Idle and cold behaviour | Prefix cache | Speculation | Structured output | Install and licence | Verdict |
|---|---|---|---|---|---|---|---|---|
| **MLX Swift LM** | MLX on GPU, in process | Gemma 4 E2B 780 to 810 ms median, M1 Pro [M] | App controls it. E2B loads in 2.6 to 2.9 s prewarmed [M] | Reusable KV cache | Prompt lookup and MTP built in | Yes, guided generation library | MIT, Swift package, macOS 14+ | **Primary** |
| **llama.cpp embedded** | Metal, in process or child process | Qwen3.5 2B 297 ms median, M4 Pro [M, S] | App controls it | Yes | n-gram, MTP, EAGLE-3 and more | GBNF and JSON schema | MIT, XCFramework | **Second engine** |
| **Ollama** | MLX when the model has an MLX build, otherwise llama.cpp | No Mac dictation figure found | Unloads after 5 min by default | Yes, both engines | Draft and MTP only; no prompt lookup setting found | JSON or JSON schema | MIT, separate app or bundled service | **Optional provider** |
| **LM Studio** | llama.cpp and MLX [S] | E2B 300 ms versus Ollama 948 ms, **on a Windows RTX 5080** [M] | 60 min idle default for on-demand loads [S] | Not checked | Not checked | Not checked | Closed app, free at work [S]; no bundling right found | Supported through OpenAI-compatible endpoint |
| **Apple Foundation Models** | OS managed | 719 ms median, M1 Pro [M] | No download; needs prewarm | OS managed | OS managed | `@Generable` | Free with OS, closed weights | Zero-download fallback |
| **Core ML** | Neural Engine, GPU or CPU | Cleanup 1: 50 to 100 ms for 1 to 2 sentences, M4 Pro [V] | About 8 s first compile, about 0.4 s later [V] | Model-specific | Model-specific | Build it yourself | OS framework | **Speech, and very small clean-up models** |

### Cited Findings

**Does Ollama use MLX on Apple Silicon?** Yes, when the model supports it.
- On Apple Silicon, the order of preference in code is MLX, then llama.cpp, then the older GGML runner. On other platforms llama.cpp is first. | Source: [manifest.go](https://github.com/ollama/ollama/blob/main/manifest/manifest.go)
- The MLX engine runs safetensors models and is on by default in macOS arm64 builds. An ordinary GGUF therefore still goes through llama.cpp. | Source: [development docs](https://github.com/ollama/ollama/blob/main/docs/development.md)
- MLX arrived as a preview in version 0.19 in March 2026. | Source: [S](https://thenewstack.io/ollama-taps-apples-mlx/)
- Newest stable tag seen is v0.40.26, with v0.41.0-rc2 in testing. | Source: [tags](https://github.com/ollama/ollama/tags)
- Ollama claims multi-token prediction makes Gemma 4 nearly 90% faster on Apple Silicon on a coding benchmark. [V] It is not a dictation test. | Source: [S](https://ollama.com/blog/faster-gemma-4-mlx-mtp)

**Can Ollama do speech recognition?** Partly, and not well enough for this app.
- It now has `/v1/audio/transcriptions` and `/v1/audio/speech`. Transcription works through general models that accept audio, with Gemma 4 E2B as the documented example. | Source: [audio docs](https://github.com/ollama/ollama/blob/main/docs/capabilities/audio.mdx)
- It accepts a finished WAV. Output can stream, but audio longer than 30 s is split and processed in pieces. Word timestamps are not supported. | Source: [OpenAI compatibility](https://github.com/ollama/ollama/blob/main/docs/api/openai-compatibility.mdx)
- No Whisper, Parakeet, Qwen3-ASR or Cohere Transcribe implementation was found in a search of Ollama's Go source. | Source: [repository](https://github.com/ollama/ollama)
- **So speech recognition must run elsewhere:** FluidAudio first, WhisperKit or whisper.cpp for wider language coverage.

**Keep-alive and cold start**
- Ollama unloads a model after 5 minutes idle. An empty request preloads it, and `keep_alive: -1` keeps it loaded. The API value overrides `OLLAMA_KEEP_ALIVE`. | Source: [FAQ](https://github.com/ollama/ollama/blob/main/docs/faq.mdx)
- Gemma 4 E2B on an M1 Pro, MLX: cold clean-up 3.44 s median; load after prewarm 2.6 to 2.9 s. That app unloads after 90 s idle because the model holds about 3.7 GB. [M] | Source: [Morse PR 249](https://github.com/minor-inventions/morse/pull/249)

**Prefix caching**
- Ollama's MLX engine keeps conversation state in memory and on disk. `OLLAMA_KV_CACHE_POLICY` can be `balanced`, `lean` or `warm`. Disk entries expire after 24 hours and may use up to 10% of the disk. | Source: [FAQ](https://github.com/ollama/ollama/blob/main/docs/faq.mdx)
- On the llama.cpp path, Ollama sends `cache_prompt: true`. | Source: [llama_server.go](https://github.com/ollama/ollama/blob/main/llm/llama_server.go)

**Speculative and prompt-lookup decoding**
- MLX Swift LM includes prompt lookup. Defaults: up to 4 draft tokens and matches of 1 to 4 tokens, with adaptive back-off. It needs no second model, and the main model checks every guess. | Source: [PromptLookupDecoding.swift](https://github.com/ml-explore/mlx-swift-lm/blob/main/Libraries/MLXLMCommon/PromptLookupDecoding.swift)
- llama.cpp offers the same idea as `--spec-type ngram-simple` and related modes. | Source: [speculative docs](https://github.com/ggml-org/llama.cpp/blob/master/docs/speculative.md)
- Measured gain with llama.cpp n-gram drafting, long recordings only: Gemma 4 E4B on an M1 16 GB fell from 115 to 66 s with the same output; Qwen3.5 4B on an M4 Max fell from 221 to 116 s. Memory rose by 65 MB at most. [M] | Source: [Quill PR 1053](https://github.com/woosublee/quill/pull/1053)
- Ollama's Modelfile exposes `draft_num_predict` for draft and MTP models only. | Source: [Modelfile docs](https://github.com/ollama/ollama/blob/main/docs/modelfile.mdx)

**Ollama regressions are a real risk**
- Scribe measured Gemma 4 E2B at 327 ms on Ollama 0.40.7 and 948 ms on 0.40.21, same PC (RTX 5080, Windows). [M] The Mac MLX path is different, so this shows version risk rather than Mac speed. | Source: [Scribe benchmark](https://github.com/ChrisMcKee1/scribe/blob/main/docs/local-model-benchmark.md)

**Apple's route**
- On macOS 27, `MLXFoundationModels` lets an MLX model sit behind Apple's `LanguageModelSession`, including guided output. It needs the macOS 27 SDK. | Source: [README](https://github.com/ml-explore/mlx-swift-lm/blob/main/Libraries/MLXFoundationModels/README.md)
- Apple says version 26.0.0 is the last release of its adapter toolkit, and that it does not work with macOS 27. Do not plan a custom adapter for Apple's model. | Source: [S](https://developer.apple.com/cn/apple-intelligence/foundation-models-adapter/)

**Security of port 11434**
- Ollama binds to 127.0.0.1:11434 by default. | Source: [FAQ](https://github.com/ollama/ollama/blob/main/docs/faq.mdx)
- Local API access needs no authentication. | Source: [authentication docs](https://github.com/ollama/ollama/blob/main/docs/api/authentication.mdx)
- It checks the Host header on loopback, which limits DNS rebinding, and restricts web origins. | Source: [routes.go](https://github.com/ollama/ollama/blob/main/server/routes.go), [config.go](https://github.com/ollama/ollama/blob/main/envconfig/config.go)
- CVE-2026-7482, an unauthenticated memory leak through `/api/create`, was reported fixed in 0.17.1. CVE-2026-5757 is a second memory disclosure; its fix status was not confirmed. | Source: [S](https://thehackernews.com/2026/05/ollama-out-of-bounds-read-vulnerability.html?hl=en), [S](https://kb.cert.org/vuls/id/518910)
- Ollama also serves cloud models through the same local port, such as `clef:cloud`. `OLLAMA_NO_CLOUD=1` turns cloud features off. | Source: [decision docs](https://github.com/ollama/ollama/blob/main/docs/capabilities/decision.mdx), [FAQ](https://github.com/ollama/ollama/blob/main/docs/faq.mdx)

**Licences:** [MLX Swift LM](https://github.com/ml-explore/mlx-swift-lm/blob/main/LICENSE), [llama.cpp](https://github.com/ggml-org/llama.cpp/blob/master/LICENSE), [Ollama](https://github.com/ollama/ollama/blob/main/LICENSE) and [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift) are MIT. [FluidAudio](https://github.com/FluidInference/FluidAudio/blob/main/LICENSE) is Apache-2.0. All can be bundled if notices are kept.

### Inferences
- "localhost" does not mean "private". Any program running as the user can call Ollama, and another program could occupy the port and receive transcripts. In-process MLX has no port to attack.
- In the Ollama provider: require a minimum version, accept loopback addresses only, reject model names containing `cloud`, and show clearly when a model is not local.
- If the app ever runs its own llama-server, use a random port and a per-launch API key, or a Unix socket.
- On key down, send a preload or a one-token request using the fixed system prompt. Speaking time then hides most of the load. A 3.4 s cold start is still longer than a short dictation.
- Suggested memory policy [E]: keep the cleaner loaded for 10 minutes after use on 16 GB, indefinitely on 32 GB when plugged in, and unload at once on a memory-pressure warning.

### Gaps
- No controlled Mac test compares Ollama MLX, MLX Swift and llama.cpp on the same dictation prompt. Time to first token for E2B on a Mac was not found.
- Idle memory of the Ollama service itself was not found.

## 2. Clean-up models

### Takeaway
Three groups matter: general models (Gemma 4 E2B has the best independent evidence), purpose-built 0.6B to 2B models (fastest and smallest, mostly vendor evidence), and 26B-class models for on-demand work. Qwen 3.8 has no small version, so it is not an option for the live local path.

### General models

| Model | Ollama tag and download | MLX or GGUF size | Licence | Evidence | Use |
|---|---|---:|---|---|---|
| **Gemma 4 E2B** | `gemma4:e2b` 7.2 GB, `gemma4:e2b-it-qat` 4.3 GB, `gemma4:e2b-nvfp4` 6.5 GB [S](https://ollama.com/library/gemma4:e2b) | [MLX 4-bit 3.58 GB](https://huggingface.co/mlx-community/gemma-4-e2b-it-4bit); [GGUF Q4_0 2.84 GB](https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF) | [Apache-2.0](https://huggingface.co/google/gemma-4-E2B-it) | 5 to 6 of 9 self-corrections [M](https://github.com/minor-inventions/morse/pull/249); judged 80 | **Default candidate** |
| **Gemma 4 E4B** | `gemma4:e4b` 9.6 GB, `gemma4:e4b-it-qat` 6.1 GB ([Scribe](https://github.com/ChrisMcKee1/scribe/blob/main/docs/local-model-benchmark.md)) | [MLX 4-bit 5.18 GB](https://huggingface.co/mlx-community/gemma-4-e4b-it-4bit) | Apache-2.0 upstream | Judged 88.5; 1.53 s on M1 Pro | Opt-in |
| **Gemma 4 12B** | `gemma4:12b` 8.0 GB (Scribe) | [MLX 4-bit 6.77 GB](https://huggingface.co/mlx-community/gemma-4-12B-it-4bit) | [Apache-2.0](https://huggingface.co/google/gemma-4-12B-it) | Judged 91.5 | 24 GB on-demand |
| **Gemma 4 26B-A4B** | `gemma4:26b` | [MLX 4-bit 15.37 GB](https://huggingface.co/mlx-community/gemma-4-26b-a4b-it-4bit) | [Apache-2.0](https://huggingface.co/google/gemma-4-26B-A4B-it) | Judged 93.7 to 94.6 in a 3-bit build | **32 GB on-demand** |
| **Qwen3.5 2B** | `qwen3.5:2b`, `qwen3.5:2b-nvfp4` | [MLX 4-bit 1.75 GB](https://huggingface.co/mlx-community/Qwen3.5-2B-4bit) | [Apache-2.0](https://huggingface.co/Qwen/Qwen3.5-2B) | Conflicting when untuned, see note 08 | Fine-tuning base |
| **Qwen3.5 4B** | `qwen3.5:4b` 3.4 GB [S](https://ollama.com/library/qwen3.5:4b) | [MLX 4-bit 3.06 GB](https://huggingface.co/mlx-community/Qwen3.5-4B-4bit) | [Apache-2.0](https://huggingface.co/Qwen/Qwen3.5-4B) | 81.4 versus 91.5 for a tuned 2B, one author | Skip |
| **Qwen3.8 27B** | `qwen3.8:27b` | [MLX 4-bit 16.07 GB](https://huggingface.co/mlx-community/Qwen3.8-27B-4bit) | [Apache-2.0](https://huggingface.co/Qwen/Qwen3.8-27B) | Good cloud evidence in note 08; Scribe 90.0 locally in October | Slower 32 GB option |
| **Qwen4 35B-A3B** | Tag not confirmed | [MLX 4-bit **32.2 GB**](https://huggingface.co/mlx-community/Qwen4-35B-A3B-4bit) | [Apache-2.0](https://huggingface.co/Qwen/Qwen4-35B-A3B) | Released 3 December 2026; no clean-up test found | 48 GB or more only |

Notes
- Ollama tags without a link were seen in Ollama's own source and docs. Sizes should be confirmed on its library page.
- Ollama's default E2B download is about twice the MLX 4-bit one.
- The MLX community copies of E2B and E4B are tagged "gemma" while Google's upstream card says Apache-2.0. Convert from Google's weights yourself to keep the licence trail clean.

**Others, and why not**

| Family | Licence | Evidence | Verdict |
|---|---|---|---|
| Granite 4 3B / 4.2 3B | [Apache-2.0](https://huggingface.co/ibm-granite/granite-4.2-3b) | Judged 78.6 / 69.7. Granite 4 3B was strong on chained corrections: 84.8 versus 38.8 for E2B | Worth one test, Granite 4 rather than 4.2 |
| LFM3 1.7B | [LFM licence](https://huggingface.co/LiquidAI/LFM3-1.7B) | 58.0, with 14 of 75 rewrites rejected | Avoid untuned |
| Phi-4 Mini | [MIT](https://huggingface.co/microsoft/Phi-4-mini-instruct) | 76.1 | No advantage |
| Ministral 3 3B (`ministral-3:3b`) | [Apache-2.0](https://huggingface.co/mistralai/Ministral-3-3B-Instruct-2512) | No clean-up evidence found | Skip |
| SmolLM3 3B | [Apache-2.0](https://huggingface.co/HuggingFaceTB/SmolLM3-3B) | One developer's fine-tune failed (score 0.5 to 0.7, no injection resistance) | Skip |
| Llama 3.2 1B/3B | Llama community licence | The 1B tuned well, the 3B failed in the same test | Skip |

Scores: [Scribe](https://github.com/ChrisMcKee1/scribe/blob/main/docs/local-model-benchmark.md), 25 hard dictations, blind judge, about 5 points of noise [M]. SmolLM3 and Llama results: [BitVoice](https://huggingface.co/dhanr4j/bitvoice-dictation).

### Purpose-built dictation models

| Model | Size | Licence | Speed | Quality claim | Concern |
|---|---:|---|---|---|---|
| **[Spokenly Cleanup 1](https://huggingface.co/spokenly/cleanup-1-coreml)** (Qwen3 0.6B) | Core ML 757 MB; [GGUF 0.64 GB](https://huggingface.co/spokenly/cleanup-1-gguf) | Apache-2.0 | M4 Pro, Neural Engine: 50 to 100 ms for 1 to 2 sentences, 350 ms for 170 words [V] | Card shows examples, **no scores** | About 0.6 GB in memory, up to 1 GB. First compile about 8 s. macOS 15 path is much slower |
| **[SimpleWords v3](https://huggingface.co/ReFyneLabs/simplewords-dictation-cleanup-v3)** (Qwen3.5 2B) | 2.0 GB, MLX 8-bit | Apache-2.0 | None published | 122/122 cross-sentence corrections; 77% on unseen Disfl-QA [V] | One regression, English only, exact prompt required |
| **[S1-mini](https://huggingface.co/superwhisper/s1-mini-GGUF)** (Qwen3 0.6B) | 462 MB GGUF | Apache-2.0 **plus naming clause** | No Mac figure found | 94.8% token accuracy on 7,519 cases [V] | Any use must identify it as "S1-mini" by "Superwhisper", a direct competitor |
| [Utter cleanup](https://huggingface.co/hpal007/utter-dictation-cleanup-GGUF) (Qwen3 1.7B) | 1.42 GB, Q6_K | Apache-2.0 | None | Author admits it sometimes loses or changes a word | 5-bit build turned "should not wait" into "should wait" ([README](https://github.com/hpal007/utter)) |
| [Emberon 1.2B](https://huggingface.co/PromethicLabs/Emberon-1.2B) (LFM2.5) | 697 MB | LFM licence, free under US$10M revenue | About 1.2 s per utterance, Apple Silicon [V] | 493/493 questions not answered; identifiers kept 96.8% [V] | Slow for its size; licence |
| [SpeakoFlow Mini](https://huggingface.co/SpeakoFlow/speakoflow-mini) (Qwen3.5 0.8B) | 833 MB | Apache-2.0 | 2.5 s on a desktop CPU [V] | Edits right only 48.8%; loses a word in 10.7% [V] | Honest card, not good enough |

### Reasoning-off settings
- **Ollama:** send `"think": false`. Query `/api/show` first: models that cannot turn thinking off use their lowest level instead. | Source: [thinking docs](https://github.com/ollama/ollama/blob/main/docs/capabilities/thinking.mdx)
- **llama.cpp, Qwen3 family:** use `--jinja --chat-template-kwargs '{"enable_thinking":false}'`. For S1-mini, `--reasoning-budget 0` is the wrong switch and leaves fillers in. | Source: [S1-mini card](https://huggingface.co/superwhisper/s1-mini-GGUF)
- **MLX:** pass `enable_thinking=False` when applying the chat template. | Source: [SimpleWords v3](https://huggingface.co/ReFyneLabs/simplewords-dictation-cleanup-v3)
- Set temperature 0 explicitly. S1-mini's GGUF file carries a default of 0.6.

### Inferences
- **Cleanup 1 is the most important new find.** It is the only open clean-up model found with published Neural Engine latency that fits well inside 700 ms, and it leaves the GPU free. It needs our own quality test before becoming a default.
- Keep each tuned model's exact prompt in its provider profile. A shared "house prompt" would damage these models.
- Prefer 6-bit or 8-bit for models of 2B and under. Two independent authors report meaning changes or lost skills at 4 or 5 bits.
- Use S1-mini as a benchmark only, unless the user is happy to credit a competitor in the product.

### Gaps
- Exact sizes of several Ollama MLX tags could not be confirmed.

## 3. Local speech models

### Takeaway
Use Parakeet Ultra through FluidAudio. Its licence is clear and its download is small. Keep Cohere Transcribe 2.0 Nano as the accuracy challenger and WhisperKit for languages Parakeet lacks.

### Cited Findings

| Model | Package | Licence | Disk | Memory |
|---|---|---|---:|---|
| **Parakeet Ultra** | FluidAudio (latest tag seen v0.18.8) | [CC-BY-4.0](https://huggingface.co/FluidInference/parakeet-ultra-coreml) | 0.63 GB | No Mac figure found |
| Parakeet TDT v3 / v2 | FluidAudio | [CC-BY-4.0](https://huggingface.co/FluidInference/parakeet-tdt-0.6b-v3-coreml) | about 0.48 GB (note 07) | as above |
| Parakeet Redux | FluidAudio, macOS 15+ | Not checked | [about 0.22 GB](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Models.md) | Smaller, weaker English; compile takes minutes |
| Parakeet Unified (English) | FluidAudio | Core ML repo says [CC-BY-4.0](https://huggingface.co/FluidInference/parakeet-unified-en-0.6b-coreml), upstream says [NVIDIA Open Model](https://huggingface.co/nvidia/parakeet-unified-en-0.6b) | Repo holds many variants | Resolve the licence conflict first |
| Cohere Transcribe 2.0 Nano | FluidAudio | [Apache-2.0](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano) | about 0.5 GB | No Mac figure found |
| Qwen3-ASR 0.6B / 1.7B | MLX ports | [Apache-2.0](https://huggingface.co/Qwen/Qwen3-ASR-1.7B) | 1.9 / 4.7 GB unquantised | GPU, competes with the cleaner |
| Whisper large-v3-turbo | [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift), whisper.cpp | MIT | 0.63 GB compressed | No Mac figure found |

- FluidAudio lists a "clean" transcript mode for Cohere Transcribe 2.0 and Nano, as well as verbatim. | Source: [Models.md](https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Models.md)

### Inferences
- CC-BY-4.0 allows commercial use with credit. Add Moondream, NVIDIA and FluidInference to the acknowledgements screen.
- Speech on the Neural Engine and clean-up on the GPU avoids contention. With Cleanup 1, both use the Neural Engine, but one after the other.
- Cohere's "clean" mode could remove some fillers at no extra model cost. Test it, but always keep the verbatim text for guards.

### Gaps
- No reliable Mac memory figures per speech model. Measure with Instruments on the oldest supported Mac.

## 4. Latency, memory and battery evidence

### Takeaway
Under 700 ms is realistic locally on recent Macs for short and medium dictations. It is not yet shown for Gemma 4 E2B on an M1-class Mac. Battery cost looks small, but no dictation-specific measurement exists.

### Cited Findings

| Evidence | Machine | Result | Type |
|---|---|---|---|
| Gemma 4 E2B, MLX, clean-up only | M1 Pro | 810 ms median, 1,573 ms p95, 3.72 GB peak ([Morse PR 249](https://github.com/minor-inventions/morse/pull/249)) | M |
| Qwen3.5 2B Q4_K_M, llama.cpp, 10 s transcript | M4 Pro 24 GB | 297 ms median ([S](https://github.com/backant-io/shepetal/pull/44), page 404) | M |
| Cleanup 1, Core ML | M4 Pro | 50 to 100 ms short; about 1 s for 260 words ([card](https://huggingface.co/spokenly/cleanup-1-coreml)) | V |
| Gemma 4 E2B raw generation | "MacBook" / M5 Max | about 95 / 158 tokens per second ([S](https://dev.to/akartit/i-tested-every-gemma-4-model-locally-on-my-macbook-what-actually-works-3g2o)) | Community |
| Prompt lookup | M1, M4 Max | Roughly 1.7 to 2.2 times faster on long text ([Quill](https://github.com/woosublee/quill/pull/1053)) | M |

- An M4 Pro study reports 8 to 12 W total system power during sustained inference on 3B to 9B models, and up to 62% less energy per token for 3 to 3.8B models than for 7 to 9B ones. | Source: [GreenBench](https://arxiv.org/abs/2608.28667). Its 0.47 W chip figure looks implausibly low and should not be used.

### Inferences
- 40 words is about 55 output tokens. At 95 to 158 tokens per second that is about 350 to 580 ms before prompt lookup [C].
- **Battery [C]:** assume 20 W for 0.7 s, twice the study's figure as a safety margin. That is 14 J a dictation, so 200 a day use about 0.8 Wh, or roughly 1 to 2% of a 50 to 70 Wh laptop battery. Keeping a model in memory mostly costs memory; repeated cold loads cost extra energy.
- On battery, prefer the Neural Engine model, stop speculative clean-up during speech, and never auto-load the large model.

### Gaps
- No Neural Engine versus GPU energy test for dictation. Use `powermetrics` over 100 dictations.

## 5. Larger models for "best quality" and command mode

### Takeaway
Yes, on 32 GB or more, as an explicit second action. Pick Gemma 4 26B-A4B first. Do not choose Qwen4 35B-A3B on a 32 GB Mac: its 4-bit MLX files alone are 32.2 GB.

### Cited Findings
- Gemma 4 26B-A4B scored 93.7 to 94.6 in Scribe's blind test, against 95.5 for the cloud reference and about 80 for E2B. Tested in a 3-bit build on a Windows GPU. [M] | Source: [Scribe](https://github.com/ChrisMcKee1/scribe/blob/main/docs/local-model-benchmark.md)
- Qwen3.8 27B 4-bit: 31.7 tokens per second on a 48 GB M4 Pro, 36.4 on an M5 Pro. | Source: community tests, [S](https://modelfit.io/bench/?run=qbnkcofp7m)
- Gemma 4 26B-A4B: about 30 to 45 tokens per second on a 24 GB Mac. Guide figure, weak evidence. | Source: [S](https://insiderllm.com/guides/best-local-llms-mac-2026/)

### Inferences
- A 150-token rewrite takes about 5 s on Qwen3.8 27B and 3 to 5 s on Gemma 4 26B-A4B, plus prompt reading and a cold load [C].
- That is acceptable for "rewrite this email" with a progress indicator, not for live dictation. Cloud GPT-6 Luna at about 1.1 s (note 08) is faster if the user allows cloud.
- Load it only when free memory allows, unload after 2 minutes idle, and keep the live cleaner available. 24 GB Macs should use Gemma 4 12B here instead.

### Gaps
- No Mac measurement of these models on selected-text editing.

## 6. Optional local decision model

### Takeaway
Not needed for version 1. Simple rules should choose between raw paste, rules-only and clean-up. If a learned router is wanted later, use a 0.6B Neural Engine model, not a 9B one.

### Cited Findings
- Ollama now serves decision models through `/v1/systemone`. They return probabilities for yes/no, choice and score questions. | Source: [decision docs](https://github.com/ollama/ollama/blob/main/docs/capabilities/decision.mdx)
- **clef-text 0.6B**, Apache-2.0, 1.42 GB, M5 Pro: 29 ms at 256 tokens and 69 ms at 512 on the Neural Engine. It scored 79.1% across test sets against 88.2% for its 9B teacher. [V] | Source: [card](https://huggingface.co/FluidInference/clef-text-0.6b-coreml)
- The 9B class is too slow here: Nimble measured 444 ms median on an M5 Pro. [V] | Source: [S](https://modelfit.io/blog/ollama-decision-models-nimble-tev1-mac/)
- A Core ML build of JEV 9B exists, Apache-2.0, in a 12.6 GB repository. | Source: [card](https://huggingface.co/FluidInference/jev-9b-coreml)

### Inferences
- A router only pays off if it skips enough clean-up calls to cover its own time. With a 50 to 100 ms cleaner it cannot. With Gemma 4 E2B it might.
- Good uses: "is this a command or dictation?" and "did clean-up change the meaning?" Run the second in the background to collect quality data.

### Gaps
- No decision model was found tested on dictation routing.

## 7. Fine-tuning on the user's corrections

### Takeaway
Realistic, but a later step. Collect 1,000 to 1,500 reviewed pairs first, train Qwen3.5 2B with MLX, merge the adapter, then ship an 8-bit model. **Ollama no longer accepts LoRA adapters**, so an unmerged adapter cannot be served there.

### Cited Findings

| Project | Base and data | Training | Result |
|---|---|---|---|
| [VoiceInk tune](https://github.com/hourliert/VoiceInk-Qwen3.5-2B-FT/blob/master/docs/BLOG_POST.md) | Qwen3.5 2B; 1,451 real + 160 synthetic | About 20 min per run on an RTX 4080 Super; about 3 hours for the full pipeline | 91 versus 80 for the untuned 2B, judged by the same AI family that labelled it |
| [Utter](https://github.com/hpal007/utter) | Qwen3 1.7B; 7,783 reviewed pairs | **About 5 hours on an 18 GB Mac** | Good on fillers, weak on lists |
| [SimpleWords v3](https://huggingface.co/ReFyneLabs/simplewords-dictation-cleanup-v3) | Qwen3.5 2B; 52,239 synthetic | 19,590 steps, rank 16 | See section 2 |

- Ollama's create command rejects adapters with "LoRA adapters are no longer supported". | Source: [create.go](https://github.com/ollama/ollama/blob/main/server/create.go)
- mlx-lm trains LoRA and QLoRA and can merge them. Its built-in GGUF export covers only Mistral, Mixtral and Llama-style models, so Qwen needs llama.cpp's converter. | Source: [LORA.md](https://github.com/ml-explore/mlx-lm/blob/main/mlx_lm/LORA.md)
- Merging straight to 4-bit cut one model's self-correction accuracy from 100% to 57.8%. Merging at 16-bit, then quantising to 8-bit, avoided it. | Source: [SimpleWords adapter](https://huggingface.co/ReFyneLabs/simplewords-dictation-cleanup-v3-adapter)
- Training only on the answer text gave the biggest quality gain. | Source: [VoiceInk tune](https://github.com/hourliert/VoiceInk-Qwen3.5-2B-FT/blob/master/docs/BLOG_POST.md)

### Inferences
Plan
1. **Collect, opt-in and local only:** raw transcript, model output, user's final edit, app type. Encrypt it and offer one-tap delete.
2. **Filter:** an edit may be a change of mind, not a correction. Keep only edits close to the transcript, and review them by hand.
3. **Mix:** about 60% real corrections, 25% already-clean text that must not change, 15% hard cases (numbers, negation, dictated questions).
4. **Train:** rank 16, answer-only loss, two epochs. Expect 1 to 5 hours on a 16 GB or larger Apple Silicon Mac, overnight and plugged in [E].
5. **Serve, in order of preference:** merged 8-bit MLX model in MLX Swift; merged GGUF in llama.cpp; the same merged model in Ollama with `FROM /path/model`.
6. **Gate:** ship only if it beats the current model on a frozen set of 200 recordings with no new number or negation errors. Keep the previous version for rollback.

- Most name and jargon errors are better fixed by the dictionary, instantly and with no training. Fine-tune for style and correction patterns only.

### Gaps
- No test isolates the gain from a single user's few hundred corrections.

## 8. Provider interface

### Takeaway
Define one small Swift protocol, with a profile for each model. Engines then become interchangeable without changing the dictation pipeline.

### Proposed design

```swift
enum Locality { case inProcess, loopback, privateNetwork, cloud }

struct CleanupRequest: Sendable {
    let transcript: String
    let vocabulary: [String]
    let appCategory: String
    let maxOutputTokens: Int
    let deadline: ContinuousClock.Instant
}

struct CleanupResult: Sendable {
    let text: String
    let finishedNaturally: Bool          // false = cut off, reject it
    let firstTokenMs: Int?, totalMs: Int
    let providerID: String, modelDigest: String
}

enum Health { case ready, cold(estimatedLoadMs: Int?), unavailable(reason: String) }

protocol CleanupProvider: Sendable {
    var id: String { get }
    var locality: Locality { get }
    var profile: ModelProfile { get }    // prompt, template, thinking switch, stops, context
    func health() async -> Health        // cached, never called after key release
    func prepare() async throws          // key down: load and prefill the fixed prompt
    func clean(_ r: CleanupRequest) async throws -> CleanupResult
    func unload() async
}
```

Use a matching `SpeechProvider` for FluidAudio, WhisperKit and cloud speech. Keep guards and rules **outside** providers, so every engine faces the same checks.

| Provider | Health check | Warm-up | Notes |
|---|---|---|---|
| MLX Swift | Files and checksums present, memory available | Load, prefill prompt | Default |
| Core ML cleaner | Compiled model present | One-token run | Compile during onboarding, not at first use |
| llama.cpp | As MLX | As MLX | GGUF only models |
| Ollama | `GET /api/version`, `/api/tags`, `/api/ps` for loaded models | Empty `/api/chat` with `keep_alive` | Use the native API for `think` and `keep_alive`; loopback only; block cloud models |
| OpenAI-compatible (LM Studio and others) | `GET /v1/models` | One-token request | Key in Keychain; user confirms a non-loopback address |
| Apple model | `SystemLanguageModel` availability | `prewarm` | Query context size at runtime |
| Cloud | Rolling success rate and latency | Open connection on key down | Off in local-only mode |

**Fallback order**
1. Local only: chosen local model → Cleanup 1 or Apple's model if already warm → rules-cleaned text → raw transcript.
2. Hybrid: cloud cleaner → warm local model → rules → raw.

**Rules**
- Choose the provider on key down from cached health. Never probe after key release.
- Allow one fallback at most, and only if its expected time fits the remaining deadline. Otherwise use rules.
- Three failures or timeouts in five minutes pause a provider for two minutes.
- **Never move from local to cloud without permission.** This is a privacy rule, enforced by `locality`.
- Pin models by digest. Re-run the 200-case test before accepting a new runtime or model version, given the Ollama regression in section 1.
- Log timings, provider, model digest and guard result. Do not log transcript text by default.

### Inferences
- On macOS 27, `MLXFoundationModels` could replace part of this. Keep our own protocol, because it also covers older macOS versions, Ollama and deadlines.

### Gaps
- Timeout and pause values are proposals to tune with real logs.

## 9. Blocked pages worth reading

### Takeaway
Five pages would close the most useful gaps.

### Gaps
1. `https://ollama.com/library/gemma4/tags`: exact MLX tags and sizes.
2. `https://ollama.com/blog/faster-gemma-4-mlx-mtp`: test machine and method.
3. `https://spokenly.app/docs/local-model-cleanup`: limits and safety checks for Cleanup 1.
4. `https://dean-baker.com/blog/local-dictation-mac-parakeet-ollama/`: a first-hand Parakeet plus Ollama set-up on a Mac.
5. `https://modelfit.io/bench/`: Mac results for 27B-class models.
