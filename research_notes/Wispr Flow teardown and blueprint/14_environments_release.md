# Environments, backend and release engineering for MockingJay

Checked 1 January 2027. Nothing was built, signed, deployed or measured. Latency figures are estimates unless stated.

**Evidence tags.** Untagged links were opened directly (GitHub and Cloudflare documentation was read from its public source repository). `[Search summary, page not read]` means only a search result was seen. `[Notes NN]` points to a sibling file in this folder. Items under "Inferences" are my recommendations or calculations.

**Currency.** AUD 1 = USD 0.649, so USD 1 = about AUD 1.54 (RBA, 31 December 2026, [RBA](https://www.rba.gov.au/) [Search summary, page not read], rate carried over from Notes 08). AUD figures exclude GST and card fees.

**The decisions in one place**

| Question | Decision |
|---|---|
| Environments on day one | Three: Dev app, Eval bench, Stable app. CI supports them but is not a place the app runs |
| Environments if distributed | Add Beta and an optional Gateway (staging and production Workers) |
| Backend in v1 | No. Call providers directly with the user's own keys from Keychain; local mode needs no keys |
| Backend trigger | The first time another person uses keys the user pays for |
| Backend shape | Small TypeScript Cloudflare Worker: issues short-lived Deepgram tokens, proxies clean-up text only, serves signed config. Audio never passes through it |
| Mac bundle IDs | Separate ID for Dev. Beta and Stable share one ID and use Sparkle channels |
| Signing | Apple Development certificate for Dev; Developer ID for Stable as soon as it is the daily driver |
| CI | Linux for most jobs, GitHub macOS runner for build and unit tests, a local script on the user's Mac for anything touching permissions, hotkeys or real audio |
| Main testing gap | The GitHub Xcode 27 image runs macOS 27.0.1, so it cannot test the 27.3 permission change |

## 1. Which environments are right, and when?

### Takeaway
Use three environments on day one: **Dev, Eval and Stable**. Add Beta only when a second person installs the app, and Gateway staging/production only when a gateway exists. A classic four-stage server pipeline would be waste for a personal local app.

### Cited Findings
- FreeFlow, a comparable MIT-licensed app, builds a separate dev app by default: name "FreeFlow Dev", bundle ID ending `.dev`, its own icon and a stable named signing identity. | Source: [FreeFlow Makefile](https://github.com/zachlatta/freeflow/blob/27d82a67668f4e43f9862907647da3222b5c92bb/Makefile)
- Groq recommends separate projects and keys for development, staging and production. Each project has its own keys, usage records and rate limits. | Source: [Groq Projects](https://console.groq.com/docs/projects), [Groq security](https://console.groq.com/docs/production-readiness/security-onboarding)
- Groq projects can be restricted to an allow-list of models; blocked models return a 403. | Source: [Groq model permissions](https://console.groq.com/docs/model-permissions)
- Cerebras also offers projects with their own limits, but only on paid accounts. Its keys do not expire and deletion is immediate. | Source: [Cerebras API keys](https://inference-docs.cerebras.ai/console/api-keys.md)
- Deepgram keys belong to a project and can carry a role, an expiry date and a tag. | Source: [Deepgram API keys](https://developers.deepgram.com/docs/create-additional-api-keys)
- Deepgram keeps request data for model improvement by default. `mip_opt_out=true` must be sent on each request, and in-region handling needs both that flag and the regional endpoint. | Source: [Deepgram data](https://developers.deepgram.com/trust-security/your-data)

### Inferences

**Recommended environment table**

Bundle IDs are placeholders. Choose a reverse-DNS prefix the user controls before the first signed build, because changing it later resets permissions.

| | Dev | CI | Eval bench | Beta | Production ("Stable") |
|---|---|---|---|---|---|
| **When** | Day one | Week one | Day one, small | First outside tester | Day one, as the daily driver |
| **Purpose** | Build and break things | Prove each commit builds and logic passes | Decide whether a model, prompt or setting is better | Real use by others before general release | The app relied on every day |
| **Runs on** | The user's Mac | GitHub-hosted Linux and macOS | The user's Mac; small subset in CI | Testers' Macs; TestFlight for iPhone | The user's Mac, later the public |
| **Bundle ID** | `<prefix>.mockingjay.dev` | Dev ID, never installed | Command-line tool, no app identity | Same as production | `<prefix>.mockingjay` |
| **Signing** | Apple Development | None or ad hoc | Not relevant | Developer ID, notarised | Developer ID; notarise once shared |
| **Models** | Local by default; fakes selectable; cloud by switch | Fakes and recorded replies; one small local subset | Every candidate, versions pinned | Same as next production set | Approved set only, with local fallback |
| **Data** | Synthetic or throwaway; own database | Synthetic fixtures only | Consented recordings kept outside Git; synthetic subset in Git | Tester's device only | User's device only |
| **Secrets** | Dev keys, low limits, own Keychain service | No provider keys on pull requests | Eval keys with a spend cap | Gateway tokens, not raw keys | The user's own keys, or gateway tokens |
| **Flags** | All on, debug menu | Fixed defaults | Explicit per run, saved with results | Beta flags on | Conservative, last good config cached |
| **Deployed by** | Xcode or `make run-dev` | Automatic on push | `make eval` | Tagged build, one manual command | The user, one manual command |
| **Gate to next stage** | Tests pass locally | Green build | No golden-set regression | 7 days with no blocking fault | n/a |

**Day one versus only if distributed**

| Need on day one | Only if distributed |
|---|---|
| Dev and Stable apps with different IDs | Beta channel and release notes |
| One signing certificate used consistently | Notarisation, Sparkle, appcast hosting |
| Keys in Keychain, with provider spend limits | Gateway, accounts, per-device quotas |
| Local logs and timings | Opt-in crash reports and aggregate metrics |
| 30 to 50 golden clips, growing to 200 | Consent process for other people's recordings |
| Config file shipped inside the app | Signed remote config and kill switch |
| Private Git remote plus Time Machine | Privacy policy, support route, incident process |

**Rules that stop environments damaging each other**
- Dev and Stable need separate databases, preferences, Keychain service names and log subsystems. Share only the downloaded model folder, read-only and checked by hash, to avoid storing gigabytes twice.
- Give Dev a different default hotkey, a different icon and a coloured pill. Two running copies on the same hotkey would both record and paste. Dev should also refuse to start recording while Stable is recording.
- "Production" for a solo developer means a tagged build that is not replaced in the middle of a working day. Keep the previous two builds for rollback.
- Do not create a staging copy of Ollama or Parakeet. Pin model name, file hash and runtime version in one manifest used by every environment.

**Promotion gate from Dev to Stable**
1. Unit, integration and fixture replay tests pass.
2. Golden set: no clip gains a critical error (changed number, name, negation, or an answer instead of a transcription). Overall word error rate and zero-edit rate are no worse than the accepted baseline by more than the agreed margin.
3. p95 key release to inserted text stays within budget on the user's Mac, with warm and cold starts recorded separately.
4. Ten-minute manual permission and insertion checklist passes on the current macOS release.
5. Network-off test: local mode still works and sends nothing.

### Gaps
- Golden-set margins cannot be set until the first baseline shows how much results vary between repeat runs.
- The bundle ID prefix is undecided. Whether "MockingJay" is free to use as a public product name was not checked.

## 2. How should macOS and iPhone identity, permissions and releases work?

### Takeaway
macOS ties a permission grant to the app's code identity, so stable bundle IDs and certificates matter more than almost any other release choice. Keep Dev separate. Let Beta and Stable share an ID and certificate so testers keep their permissions and test the real upgrade path.

### Cited Findings

**Identity and permissions**
- macOS records an app's designated requirement when permission is granted, then checks later versions against it. Ad hoc signatures are tied to one build, so prompts repeat after each change. | Source: [Apple TN3127](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements)
- Apple Development and Developer ID builds have different requirements. Apple says the second **will** prompt again even for the same app. | Source: [Apple TN3127](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements)
- The Developer ID requirement checks the Team ID and bundle ID. The Apple Development requirement checks the certificate's common name. Mac App Store and Developer ID versions made with Xcode can share grants. | Source: [Apple TN3127](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements)
- `tccutil reset All <bundle ID>` clears one app's grants for onboarding tests. | Source: [Apple](https://developer.apple.com/documentation/xcode/resetting-access-to-protected-resources-in-macos)
- Hex's change of Mac identity forced users to grant permissions again. | Source: [Hex](https://github.com/anomalyco/hex), via Notes 09

**macOS 27.3**
- 27.3 splits the old permission into "System & App Protection Override" and "Accessibility", adds per-app choices and an ask-every-time option, and keeps existing grants. | Source: [Apple news, 16 November 2026](https://developer.apple.com/news/?id=oqng0zjk), [27.3 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes)
- Apple says apps that use "the new Accessibility settings to provide assistive technologies" can request an entitlement for the pre-27.3 experience on new installations. Details are still to come. Known apps are currently unaffected. | Source: [27.3 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27_3-release-notes)
- The limited "Choose Apps" grant still looks trusted to the usual API but breaks the modifier hotkey and posted keys. | Source: Notes 06, section 0

**Signing, notarisation and cost**
- Apple Developer Program: USD 99 a year (about AUD 153; Apple charges local currency where available), checked 1 January 2027. | Source: [Apple](https://developer.apple.com/programs/whats-included/)
- Free accounts: provisioning profiles expire after 7 days, with up to 3 devices. | Source: [Apple comparison](https://developer.apple.com/support/compare-memberships/)
- Notarisation needs a Developer ID certificate, Hardened Runtime, a secure timestamp and no debug entitlement. It is an automated check, not App Review. | Source: [Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- Only the Account Holder can create Developer ID certificates, with up to five application certificates. Cloud-managed ones can be delegated. | Source: [Apple](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/)
- Xcode 27.3 needs macOS 26.6 or later and includes Swift 6.4. | Source: [Xcode 27.3 notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_3-release-notes)

**Sparkle (latest stable tag seen: 2.11.2)**
- Updates on a named channel, such as `beta`, are seen only by apps that opt in. Everyone still sees the default channel. Sparkle says channels are for builds that later return to the default channel. | Source: [Sparkle publishing](https://sparkle-project.org/documentation/publishing/#channels)
- Phased rollout uses seven groups at a chosen interval. Critical updates and manual checks skip it. | Source: [Sparkle publishing](https://sparkle-project.org/documentation/publishing/)
- Archives are signed with EdDSA. Keep that private key off the web server. With Developer ID as well, either key can be rotated, but not both in one update. | Source: [Sparkle documentation](https://sparkle-project.org/documentation/)
- `SUVerifyUpdateBeforeExtraction`, `SURequireSignedFeed` (2.9+) and `SURequireFeedBundleIdentifier` (2.11+) add checks. All default to off. | Source: [Sparkle customisation](https://sparkle-project.org/documentation/customization/)

**iPhone**
- TestFlight allows up to 100 internal and 10,000 external testers. External testing needs beta review information. | Source: [Apple TestFlight](https://developer.apple.com/testflight/)
- A TestFlight build works for up to 90 days. | Source: [App Store Connect Help](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview)

### Inferences
- **Recommendation: buy the Apple membership when Stable becomes the daily driver, or when iPhone work starts, whichever is first.** Developer ID gives a Team ID based identity, so a renewed certificate should keep its grants. For week-one prototypes a free Apple Development certificate is enough.
- Moving Stable from Apple Development to Developer ID costs one round of permission grants. Do it once and early.
- Watch for the new entitlement. MockingJay has a fair assistive case, but approval is not assured, so do not design around it. This is another reason to have paid membership.
- Once distributing, turn on all three Sparkle checks and keep an encrypted offline copy of the key. With a required signed feed, losing that key delays updates.
- Notarise through an App Store Connect API key, not an Apple ID password.
- For iPhone: one App ID for the app, one for the keyboard extension, one shared app group, with `.dev` versions of each. Internal TestFlight is the beta; do not create a third set.

**Release steps for a Mac build**
1. Tag a commit that passed CI. Build number only ever rises.
2. Run `make release` on the user's Mac: clean archive, sign, notarise, staple.
3. Run the promotion gate against that exact signed app, not a rebuilt copy.
4. Once distributed, publish to `beta`, wait seven days, then promote the same archive by removing its channel tag and re-signing the feed.
5. Roll back by releasing the older code with a higher build number. Also pause the faulty item in the feed.

### Gaps
- No source states how a self-signed certificate behaves under 27.3 permissions.
- Entitlement name, criteria and approval time are unpublished.
- Permission survival across Developer ID renewal follows from Apple's documented rule but was not tested on 27.3.

## 3. What should CI do, and what can it not test?

### Takeaway
Hosted CI can build, run unit tests and replay audio files through the real pipeline. It cannot prove that permissions, the Fn key, a real microphone or insertion work on macOS 27.3. Cover those with one local command and a short checklist, not a permanent self-hosted runner.

### Cited Findings

**Runners and prices, 1 January 2027**

| Runner | Label | Hardware | System | USD/min (AUD) |
|---|---|---|---|---|
| macOS, Xcode 27 | `xcode-27` | 3-core M1, 7 GB RAM, 14 GB disk | macOS 27.0.1; Xcode 27.0, 27.1 default, 27.2, and 27.3 (listed as the Release Candidate app) | 0.062 (0.095) |
| macOS 26 | `macos-26`, `macos-latest` | Same | macOS 26.7.3, Xcode 26.0 to 26.6 | 0.062 (0.095) |
| Linux | `ubuntu-latest` | 2-core | Ubuntu 26.04 | 0.006 (0.009) |
| Linux slim | `ubuntu-slim` | 1-core, 15-minute limit | Container | 0.002 (0.003) |

- Sources: [image list](https://github.com/actions/runner-images), [Xcode 27 image](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md), [macOS 26 image](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md), [hardware](https://docs.github.com/en/actions/reference/runners/github-hosted-runners), [prices](https://docs.github.com/en/billing/reference/actions-runner-pricing)
- Private repositories now get a monthly **dollar allowance, not a minute allowance**: USD 12 on Free (AUD 18), USD 18 on Pro (AUD 28). Each job rounds up to a whole minute. | Source: [Included usage](https://docs.github.com/en/billing/reference/product-usage-included), [pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing)
- Standard hosted runners are free for public repositories, and self-hosted runners are free to use. | Source: [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions), [self-hosted runners](https://docs.github.com/en/actions/concepts/runners/self-hosted-runners)
- Apple's Xcode Cloud includes 25 compute hours a month with membership. | Source: [Apple Xcode Cloud](https://developer.apple.com/xcode-cloud/)
- On private repositories, required reviewers are unavailable on Free, Pro and Team. Environment secrets for private repositories need at least Pro. | Source: [GitHub environments](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments)

**What hosted Macs can do**
- FluidAudio runs real Parakeet benchmarks on a GitHub `macos-15` runner for pull requests, using 25 clips per main subset and cached models. | Source: [FluidAudio workflow](https://github.com/FluidInference/FluidAudio/blob/07346bf506b60968f88054d58d21e2e0fd66417a/.github/workflows/asr-benchmark.yml)
- FluidAudio keeps short WAV fixtures for both speech and vocabulary regressions. | Source: [FluidAudio repository](https://github.com/FluidInference/FluidAudio/tree/07346bf506b60968f88054d58d21e2e0fd66417a/Tests/FluidAudioTests/ASR/Parakeet/SlidingWindow/Fixtures)
- GitHub's macOS images pre-grant Accessibility, microphone and posted-event rights to shells and the runner agent by editing the permission database. The list does not include arbitrary test apps. | Source: [runner image script](https://github.com/actions/runner-images/blob/main/images/macos/scripts/build/configure-tccdb-macos.sh)
- Developers report no clear supported way to pre-grant user permissions on macOS 27 virtual machines. | Source: [Apple forum 834560](https://developer.apple.com/forums/thread/834560) [Search summary, page not read]
- One CircleCI user reported a Mac with microphone permission but no usable input device. | Source: [CircleCI forum](https://discuss.circleci.com/t/microphone-permissions-on-macos/44786) [Search summary, page not read]

**Self-hosted runner risk**
- GitHub warns that self-hosted runners do not guarantee a clean machine and can be persistently compromised by untrusted workflow code. They should almost never serve public repositories, and need care on private ones. | Source: [GitHub secure use](https://docs.github.com/en/actions/reference/security/secure-use)

### Inferences

**Budget.** USD 12 buys about 193 standard macOS minutes, or about 24 eight-minute jobs a month. Pro buys about 290 minutes, or 36 jobs. An eight-minute job costs about USD 0.50 (AUD 0.76). The free allowance therefore suits builds on merge, not on every push.

- **Must use:** Linux for formatting, text rules, TypeScript and secret scanning.
- **Good use:** one macOS build and test on each pull request that changes Swift.
- **Avoid:** macOS matrices, full model benchmarks on every commit, and paid usage without a hard budget.

**Test split**

| Test | Hosted Linux | Hosted Mac | The user's Mac |
|---|---|---|---|
| Text rules, prompts, config schema, gateway | Yes | Yes | Yes |
| Swift state machine with fake clock, microphone and inserter | Only if the package avoids Apple frameworks | Yes | Yes |
| Recorded audio fed into the capture interface | No | Yes | Yes |
| Small Parakeet fixture run | No | Yes, 5 to 10 clips | Yes, full set |
| Local clean-up model | No | Not by default: 7 GB RAM and virtual GPU limits | Yes |
| Latency pass or fail | No | No: shared hardware, trend only | Yes |
| Pill screenshots | No | Yes | Yes |
| First-run prompts, 27.3 grant states | No | No: image is 27.0.1 | Yes, manual |
| Fn key, Secure Input, sleep and wake | No | No | Yes |
| Real microphone, AirPods, device switching | No | No | Yes |
| Insertion into TextEdit, browser, Slack, Terminal, editor | No | Unreliable | Yes, part automated |

**Fixture replay design**
- Put microphone input behind a protocol. Tests feed a WAV at real speed for latency tests, or faster for logic tests.
- Record provider replies as scrubbed files: normal partials, final, late final, disconnect, 401, 429, 5xx and malformed output. Pull requests then need no provider keys.
- Assert on order and recovery: one final insert, no duplicate after retry, audio kept until insert is confirmed.
- Keep golden truth in layers: audio, verbatim text, expected clean text, allowed variants, critical tokens, app context.

**Golden set**
- Start with 30 to 50 clips from the user's real speech patterns and grow to about 200. Include Australian names, numbers, dates, corrections, quiet speech, background noise, short commands, long dictations and "do not answer this" prompts.
- Keep private recordings in an encrypted folder outside Git, with a manifest of hashes. Commit only synthetic or public clips.
- Run the synthetic subset in CI, the full local suite before promotion, and the cloud suite weekly or when a model, prompt or provider changes. Weekly runs catch silent provider changes.
- Save model, prompt hash, runtime, settings, region header and timings with every result.

**Self-hosted verdict: no runner on day one.** The user's Mac holds personal files, keys and the live microphone. `make gate` gives the same evidence without accepting remote jobs. If automation becomes worthwhile, use a spare Mac or a separate standard account, private repository only, manual trigger, no fork jobs and no signing secrets.

**Workflows to create**

| File | Trigger | Work |
|---|---|---|
| `check.yml` | Every push | Linux: format, schema, text tests, TypeScript tests, secret scan |
| `mac.yml` | Pull request touching Swift; merge to main | Select Xcode 27.3 explicitly, build, unit and fixture tests |
| `eval.yml` | Manual or weekly | Synthetic subset, post a comparison report |
| `release.yml` | Later, tag only | Build and create a draft. Publishing stays manual |

Pin third-party actions to commit hashes, give tokens read-only rights by default, and do not expose secrets to pull requests.

### Gaps
- No primary source confirms whether a virtual microphone works on the current hosted images.
- Hosted macOS 27.3 timing is unknown.
- Model runtime and memory fit on the 7 GB runner need a trial.

## 4. Does v1 need a backend?

### Takeaway
**No.** For one user, direct calls with the user's own keys are faster, cheaper and more private. If others later use keys the user pays for, add a thin Cloudflare Worker. It should mint Deepgram tokens and proxy clean-up text, never audio.

### Cited Findings

**Deepgram short-lived tokens remove the need to proxy audio**
- A server calls `/v1/auth/grant` with a Member-level key and receives a token. Default life is 30 seconds and the maximum is 3,600 seconds. | Source: [Deepgram token guide](https://developers.deepgram.com/guides/fundamentals/token-based-authentication)
- The token needs to be valid only when the WebSocket opens. The stream can continue after it expires. | Source: [Deepgram token guide](https://developers.deepgram.com/guides/fundamentals/token-based-authentication)
- Tokens carry `usage::write` for core voice APIs and cannot use management APIs. | Source: [Grant reference](https://developers.deepgram.com/reference/auth/tokens/grant)
- Australian endpoint: `api.au.deepgram.com`, covering speech to text. | Source: [Deepgram endpoints](https://developers.deepgram.com/reference/custom-endpoints)

**Clean-up providers need a server if the developer's key is used**
- Cerebras says not to put an API key in client code such as browsers or mobile apps. Keys are static and do not expire. | Source: [Authentication](https://inference-docs.cerebras.ai/api-reference/authentication.md), [API keys](https://inference-docs.cerebras.ai/console/api-keys.md)
- Groq says client-side use should go through a trusted proxy. | Source: [Groq security](https://console.groq.com/docs/production-readiness/security-onboarding)
- I found no short-lived client token on the pages read for either provider.
- Groq does not retain inference data by default, but may log for reliability or abuse for up to 30 days. Zero retention can be switched on. Retained data sits in the US. | Source: [Groq data](https://console.groq.com/docs/your-data)

**Cloudflare Workers**
- Free: 100,000 requests a day and 10 ms CPU per invocation. Paid: minimum USD 5 a month (AUD 7.70), including 10 million requests and 30 million CPU ms. No egress charge. Checked 1 January 2027. | Source: [Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/)
- WebSocket proxying works. Only the opening request is charged as a request; messages are not. | Source: [Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/), [WebSockets](https://developers.cloudflare.com/workers/runtime-apis/websockets/)
- There is no fixed duration limit while the client stays connected, but a runtime update gives existing connections up to 20 minutes to finish. | Source: [Workers limits](https://developers.cloudflare.com/workers/platform/limits/)
- Placement can be hinted towards a cloud region such as an AWS region. | Source: [Placement](https://developers.cloudflare.com/workers/configuration/placement/)
- User reports say some free-plan Australian traffic is served from overseas. Cloudflare says free traffic uses spare capacity across its network. No current official rule for Sydney or Melbourne was found. | Source: [2017 account](https://medium.com/@SimonEast/the-declining-value-of-cloudflare-in-australia-6588910e4781), [community report](https://www.answeroverflow.com/m/1419452924266025040) [Search summary, page not read]
- Cloudflare AI Gateway supports Deepgram WebSockets and can keep metadata without request or response bodies. | Source: [Deepgram through AI Gateway](https://developers.cloudflare.com/ai-gateway/usage/providers/deepgram/), [logging](https://developers.cloudflare.com/ai-gateway/observability/logging/)

**AWS and Fly.io**
- API Gateway WebSockets: about USD 1.00 per million messages and USD 0.25 per million connection minutes. Messages are metered in 32 KB units. These are base rates that appear to be US ones; the Sydney rate was not confirmed. | Source: [AWS pricing](https://aws.amazon.com/api-gateway/pricing/) [Search summary, page not read]
- Limits: 10 minutes idle, 2 hours per connection, 29 seconds per integration call. | Source: [AWS quotas](https://docs.aws.amazon.com/apigateway/latest/developerguide/apigateway-execution-service-websocket-limits-table.html) [Search summary, page not read]
- Fly.io smallest shared machine with 256 MB: USD 2.19 a month in Ashburn. | Source: [Fly pricing update](https://fly.io/pricing-update/) [Search summary, page not read]. A third party puts Sydney about 27% higher. | Source: [Beam](https://www.beam.cloud/blog/fly-io-pricing) [Search summary, page not read]
- Network reference: Sydney to Melbourne about 14 ms round trip; Sydney to Oregon about 145 ms; Sydney to Virginia about 201 ms. | Source: Notes 07, one third-party source [Search summary, page not read]

### Inferences

**Options compared**

| Option | Infrastructure a month | Added delay per dictation | Key protection | Work | Verdict |
|---|---|---|---|---|---|
| **No backend, own keys** | USD 0 | None | Strong against strangers; exposed if the Mac is compromised | Lowest | **Use for v1** |
| **Worker: tokens plus text proxy** | USD 0 on Free, or USD 5 (AUD 7.70) | Audio: 0 if the token is ready. Clean-up: about 5 to 30 ms if locally routed; possibly 150 ms or more if routed overseas | Strong | Low, about 300 to 600 lines | **First choice if distributed** |
| Worker proxying audio | Same | About 5 to 30 ms local plus another failure point; worse if misrouted | Strong | Medium | Avoid |
| AWS Sydney: API Gateway and Lambda | Cents at personal scale, plus logs | About 20 to 80 ms warm; cold starts extra | Strong | Higher | Only if a strict Australian region is required |
| AWS Melbourne | Not priced | Near the user, but Deepgram's Australian service is in Sydney | Strong | Higher | No clear benefit |
| Fly.io Sydney container | About USD 2.78 (AUD 4.30) for one always-on machine, excluding traffic | About 5 to 25 ms when always on | Strong | Medium; one machine is a single point of failure | Good alternative if audio must be proxied |

Delay figures are estimates for an Australian user, not measurements.

- **API Gateway plus Lambda is a poor audio proxy.** Each message triggers an integration call, while a live upstream WebSocket needs a process that stays alive. At one chunk every 100 ms, 11 hours a month is about 396,000 messages.
- **Token flow without delay:** fetch a token at app launch and refresh before expiry, or fetch on hotkey press while audio buffers locally. Do not wait for a token before recording.
- **Token choice:** use 30 to 60 seconds when issued per dictation. Longer life hides gateway delay but extends misuse. A token is not limited to one model or a spend cap, so the gateway must limit how many each device can request.
- **Cerebras is the preferred clean-up host and Groq the alternate** (Notes 08, because Groq labels Qwen 3.8 27B as preview). Both are static-key services, so both follow the same rule: user's key direct in v1, gateway later.
- A bring-your-own-key app still uses a key on a client. That is acceptable when the key belongs to that user and is stored in their Keychain. It is not acceptable to ship the developer's key inside the app.
- If US-hosted clean-up is used, an Australian gateway does not keep text in Australia. Show this plainly to the user.

**Minimum gateway, when triggered**

| Route | Function |
|---|---|
| `POST /v1/speech-token` | Check device, enforce quota, return a short Deepgram token |
| `POST /v1/clean` | Check size, call Cerebras or Groq with a strict timeout, stream back, no body logging |
| `GET /v1/config` | Return signed config with an expiry |
| `GET /health` | Basic status |

- Use a per-device random credential in Keychain for friends. Add proper accounts only with payments or public sign-up. Apple's device checks can help on iPhone but do not replace quotas.
- Set limits by request count, text size, audio time and daily spend. Use separate provider projects for staging and production.
- If the gateway is down, go straight to local mode.

**When to revisit the decision:** another person uses the user's paid keys; iPhone and Mac need shared server features; provider routing must change without an app update; or abuse limits are needed. Wanting neat architecture is not a trigger.

### Gaps
- Whether the grant endpoint works on the Australian Deepgram host is not stated on the pages read. Test it. If it runs only globally, token data leaves Australia but audio need not.
- Actual Cloudflare routing from the user's home and mobile networks. Read `cf-ray` or `/cdn-cgi/trace` during a test.
- Current Sydney prices for AWS and Fly.io, including traffic.

## 5. How should secrets, configuration and kill switches work?

### Takeaway
Store provider keys only in Keychain, read them once at launch, and set provider-side spend limits. Ship a bundled config on day one. Add a signed remote config only when distributed, and let it turn things off or choose from approved options, never run new code or weaken privacy.

### Cited Findings
- Apple recommends `SecItem` with the data protection keychain. On macOS this needs access-group entitlements authorised by a provisioning profile. The older file-based keychain is heading towards deprecation. | Source: [Apple TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains)
- VoiceInk found 134 to 185 Keychain lookups per dictation were part of a slow start. | Source: [VoiceInk #1066](https://github.com/Beingpax/VoiceInk/issues/1066), via Notes 06
- Groq spend limits block all organisation keys at the cap, with 10 to 15 minutes of tracking delay. They need a paid account and apply across the organisation. | Source: [Groq spend limits](https://console.groq.com/docs/spend-limits)
- Groq retired several model IDs in 2026, including two common Llama models with about 60 days' notice. Calls to retired IDs return errors, and preview models may go at short notice. | Source: [Groq deprecations](https://console.groq.com/docs/deprecations)
- Cloudflare Worker secrets are encrypted bindings. Workers KV Free includes 100,000 reads and 1,000 writes a day. | Source: [Worker secrets](https://developers.cloudflare.com/workers/configuration/secrets/), [KV pricing](https://developers.cloudflare.com/workers/platform/pricing/#workers-kv)
- Wrangler environments create separate named Workers, such as staging and production. | Source: [Wrangler environments](https://developers.cloudflare.com/workers/wrangler/environments/)
- Hex imports its signing certificate into a temporary CI keychain and uses an App Store Connect key for notarisation. | Source: [Hex release script](https://github.com/anomalyco/hex/blob/7c3c0e2298e47d438eba61ae413ba1beb3980997/.github/release/macos-credentials.sh)

### Inferences

**Where each secret lives**

| Secret | Day one | If distributed |
|---|---|---|
| Deepgram, Cerebras and Groq keys | Keychain, one item per provider and environment | Worker secret; user-supplied keys stay in Keychain |
| Dev and eval keys | Separate provider keys, loaded from Keychain by scripts | Same |
| Developer ID private key | Login Keychain plus encrypted offline copy | Same; move to CI only if manual release becomes a burden |
| Sparkle private key | Not needed | Login Keychain plus separate encrypted offline copy; never on the update host |
| Notarisation key | Not needed until sharing | Keychain profile on release Mac |
| Gateway device credential | Not needed | Keychain, individually revocable |

- No secrets in `.env`, app defaults, build settings, crash files or command arguments. Settings shows only the last four characters and a "test key" button.
- Free-account or self-signed prototypes may have to use the file-based keychain. Put this behind one small interface and move to the data protection keychain with the paid profile.
- Cache keys in memory for the session. Clear them on sign-out or key change.
- Rotate quarterly, and immediately after any suspected leak. Give Deepgram keys an expiry date and a calendar reminder.

**Configuration layers, lowest to highest priority**
1. Safe defaults inside the app.
2. Approved model catalogue inside the app: ID, host, prompt version, timeout and capabilities.
3. Signed remote config, if present and unexpired.
4. User choices. "Local only" always wins; no other layer can override it.

Example fields: schema version, issue and expiry time, minimum supported app version, disabled model IDs, ordered provider list, timeouts, rollout percentage and message. Sign the exact bytes with a key separate from Sparkle's, and embed the public key. Reject unknown models, new hosts, older versions and bad signatures.

**Kill switch behaviour**

| Fault | Automatic local action | Remote action later |
|---|---|---|
| Provider 401 or 403 | Stop retrying, use local, tell the user | None |
| Retired model or repeated 4xx | Use next approved model | Disable ID |
| Slow or 5xx | Short circuit-break, use local or raw text | Change order |
| Clean-up changes meaning | User sets "Raw" for that app | Turn off prompt version |
| Bad app release | Keep old build | Pull appcast item, issue higher build |
| Config host unavailable | Use last valid config, then bundled defaults | None |

Poll remote config at launch and every few hours, never in the dictation path. On day one there is no remote switch: the circuit breaker and a settings toggle are enough.

### Gaps
- Exact Keychain behaviour when Dev, self-signed and Developer ID builds share a service name was not tested. Use separate names.
- Per-project hard spend caps for Cerebras and Deepgram were not confirmed.

## 6. How can problems be observed without storing dictations?

### Takeaway
Record timings, counts and error categories, never words, audio, window titles or field contents. Keep this on the Mac in v1. For distribution, add opt-in crash reports and daily aggregates.

### Cited Findings
- Apple's logging API can mark values private or sensitive. Apple notes that people can access an app's log messages. | Source: [OSLogPrivacy](https://developer.apple.com/documentation/os/oslogprivacy)
- MetricKit offers crash diagnostics on macOS 12 and later, including exception data and a call-stack tree. | Source: [MXCrashDiagnostic](https://developer.apple.com/documentation/metrickit/mxcrashdiagnostic)
- Sentry has a free one-user plan, widely reported as 5,000 errors a month. Team is about USD 26 a month on annual billing (AUD 40). | Source: [Sentry pricing](https://sentry.io/pricing/) [Search summary, page not read]
- Workers Logs emits an invocation log for each call by default. It can be switched off, and query strings can be redacted. | Source: [Workers Logs](https://developers.cloudflare.com/workers/observability/logs/workers-logs/)
- Cloudflare AI Gateway has a header that stores metadata while skipping request and response bodies. | Source: [AI Gateway logging](https://developers.cloudflare.com/ai-gateway/observability/logging/)
- Groq advises logging time, endpoint, latency, key ID and error code, and avoiding raw model responses with user information. | Source: [Groq security](https://console.groq.com/docs/production-readiness/security-onboarding)
- An outside Wispr review found a 694 MB local database containing audio, accessibility text and screen context. | Source: Notes 05

### Inferences

**Allowed event fields**

| Keep | Never keep |
|---|---|
| Random dictation ID, app version, macOS version | Audio, raw or cleaned transcript |
| Stage timings: hotkey, first frame, stop, final text, clean-up, insert | Prompts, dictionary terms, selected or nearby text |
| Duration and word-count buckets | Window title, URL, document name, recipient |
| Provider, model ID, prompt version, region | API key, token, request or response body |
| Error class, retry count, fallback used | Raw provider error text, as it may echo input |
| App category, such as browser or terminal | Exact app bundle ID in uploaded data |

- Make this an allow-list with typed event fields. A free-form `message` field will eventually leak a dictation.
- Add a "canary" test: dictate a unique phrase through success, timeout, malformed reply and crash paths, then search logs, metrics, temporary files and crash output for it. Any hit fails the release.
- Do not hash transcripts or names for tracking. Short text can be guessed from a hash.
- **Day one:** local structured log for 7 days, a simple latency screen, and a manual diagnostic export with preview.
- **Distributed:** opt-in crash reporting. Start with MetricKit. If Sentry is chosen, disable breadcrumbs, request bodies, screenshots, user details and local variables, and scrub before sending.
- Crash reports can include memory-derived strings or exception reasons. Never put user text in assertions or exceptions.
- Keep detailed timing for p50, p95 and failure rate by version, model and network type. Suggested alerts: p95 above budget for a day, fallback over 5%, or any duplicate insert.

**History and backup**

| Data | Default |
|---|---|
| Failed audio | Encrypted local retry file, deleted after success or 24 hours |
| Successful audio | Delete after confirmed insertion |
| Transcript history | On only if chosen; retention setting; excluded from diagnostics |
| Dictionary, styles and settings | Local, with an export file |
| Keys | Not exported |
| Models and caches | Exclude from backup; download again by hash |
| Source and prompts | Private Git remote plus Time Machine |
| Signing keys | Two encrypted offline copies in separate places |
| Golden recordings | Encrypted backup separate from Git |

Test one restore of source, settings and signing keys before the first shared release.

### Gaps
- Developer ID behaviour and delivery speed for the newest MetricKit API were not confirmed.
- No legal assessment was made of Australian privacy duties for distributed versions.

## 7. What is the threat model for updates, models and providers?

### Takeaway
MockingJay will hold microphone access and broad control of the Mac, so a malicious update is the worst realistic failure. Signed updates, manual publishing and very few dependencies matter more than server security in v1.

### Cited Findings
- Sparkle verifies an EdDSA signature as well as Apple code signing, and can require a signed feed. A signed feed stops a compromised update server directing users to another location. | Source: [Sparkle documentation](https://sparkle-project.org/documentation/)
- Apple can work with a developer to revoke tickets for unauthorised software signed with their key. | Source: [Apple notarisation](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- The Wispr macOS build studied in April 2026 had Hardened Runtime weakened by exceptions for library validation and DYLD variables. | Source: Notes 05

### Inferences

| Threat | Result | Control |
|---|---|---|
| Update host compromised | Bad or misleading update offered | EdDSA archive, signed feed, bundle binding, offline key |
| GitHub account or action compromised | Malicious build | Passkey, protected main branch where the plan allows it, pinned actions, no signing secrets in normal CI, manual publish |
| Signing key stolen | Trusted malware | Keychain, encrypted backup, separate Sparkle key, documented revocation |
| Dependency compromised | Code runs with Mac control | Few packages, lock files, hash checks, review updates |
| Old vulnerable build offered | Downgrade | Rising build number, feed expiry process, minimum version |
| Model file altered | Crash, bad output or parser exploit | Fixed host, file hash, size check, safe formats, no model-supplied code |
| Another local process talks to Ollama | Text exposure or altered replies | Bind to loopback only; treat output as untrusted. Prefer an embedded model for distribution |
| Prompt injection in dictated or screen text | Changed output | Text-only output, no tools, size and similarity checks, raw fallback |
| Config host compromised | Cloud routing or privacy change | Separate signature, approved hosts only, local-only cannot be overridden |
| Keychain theft by malware | Provider spend | Scoped keys, caps, quick rotation |
| Lost Mac | History exposed | FileVault, short retention |

- Avoid library-validation and DYLD exceptions. If a runtime needs one, isolate it in a helper that has no Accessibility or keyboard access.
- Make the app show its version, signing team and last update check.
- Incident order: stop publishing, revoke the affected credential, issue a clean higher version with the unaffected Sparkle or Apple key, tell users, then contact Apple if signing was exposed.

### Gaps
- Sparkle's helper behaviour alongside the 27.3 permission change was not tested. Include one real update in the release checklist.

## 8. What repo layout and infrastructure as code are suitable?

### Takeaway
Use one private repository. Put testable Swift logic in a small package, keep the Mac shell thin, and share cases and schemas as plain files. Add TypeScript only for evaluation or a later gateway. Do not use Terraform in v1.

### Cited Findings
- FreeFlow builds dev and release apps from one Makefile by changing app name, bundle ID and signing identity. | Source: [FreeFlow Makefile](https://github.com/zachlatta/freeflow/blob/27d82a67668f4e43f9862907647da3222b5c92bb/Makefile)
- VoiceInk releases through a local script that signs, notarises, packages and creates a Sparkle feed. | Source: [VoiceInk release script](https://github.com/Beingpax/VoiceInk/blob/403eebfea847f1f4382c85d29434897fc2384047/scripts/release.sh)
- Wrangler configuration defines Worker environments in source control. | Source: [Wrangler environments](https://developers.cloudflare.com/workers/wrangler/environments/)

### Inferences

```text
MockingJay/
  apps/
    mac/                    Xcode app: menu bar, pill, permissions, insertion
    ios/                    later: app, keyboard extension
  packages/
    MockingJayCore/         Swift: session state, text rules, provider protocols
    MockingJaySpeech/       Swift: Parakeet and Deepgram adapters
    MockingJayCleanup/      Swift: local, Cerebras and Groq adapters
    MockingJayTestKit/      fakes, WAV player, recorded replies
  contracts/
    config.schema.json
    evaluation-case.schema.json
    provider-events/        scrubbed replay files
  models/
    catalogue.json          IDs, hashes, hosts, approved status
    prompts/                versioned prompts
  eval/
    cases/public/           synthetic or public only
    runner/                 Swift command for speech and the real pipeline
    report/                 optional TypeScript scoring and HTML comparison
  services/
    gateway/                later: TypeScript Worker and wrangler.jsonc
  config/
    Dev.xcconfig
    Stable.xcconfig
  scripts/                  build, gate, release, restore check
  .github/workflows/
  docs/                     decisions, release checklist, threat model
```

- Keep AppKit, AVFoundation and permission code outside `MockingJayCore`. This makes logic fast to test and gives iPhone a clean shared base.
- Evaluation must call the same Swift pipeline as the app. TypeScript can score results, but a separate TypeScript copy of prompts or rules would drift.
- `Dev.xcconfig` and `Stable.xcconfig` hold names, IDs, hotkey default, database folder and log subsystem. They hold no secrets.
- For the later Worker, `wrangler.jsonc` is enough infrastructure as code: `staging` and `production`, observability settings, bindings and routes. Add Terraform or OpenTofu only when resources span several providers or people.
- Keep provider projects, keys, retention settings and spend limits in a dated checklist, as no account creation should be automated at first.
- Use short-lived branches and tags. Long-lived `develop` or `staging` branches add work without helping one developer.

**Implementation order**
1. Dev and Stable identities, core package, fakes and `make run-dev`.
2. Fixture replay and the first 30 golden clips.
3. Linux checks and one hosted Mac build.
4. Developer ID for Stable and `make release`.
5. iPhone TestFlight when that project starts.
6. Sparkle and Beta when the first outside tester appears.
7. Gateway only when a trigger in section 4 is met.

### Gaps
- Exact package split should follow the final model runtime choice. Fewer packages are fine at the start.

## 9. What should be tested before these decisions are locked?

### Takeaway
Five short experiments remove most remaining uncertainty. None requires a hosted backend unless the Worker route is being considered.

### Cited Findings
- Groq's `x-groq-region` response header names the datacentre that handled a request. | Source: [Groq latency guide](https://console.groq.com/docs/production-readiness/optimizing-latency)
- Deepgram accepts a token that expires after the WebSocket has opened. | Source: [Deepgram token guide](https://developers.deepgram.com/guides/fundamentals/token-based-authentication)

### Inferences
1. Install Dev and Stable together on 27.3.1. Update each three times and confirm that permissions remain and do not cross over.
2. Run a build and ten Parakeet clips on `xcode-27`. Record billed minutes, memory and repeat variation.
3. Compare direct Deepgram Sydney, Cerebras and Groq from home Wi-Fi and a phone hotspot: 100 calls each, p50 and p95, plus region headers where offered.
4. Only if distribution is likely, test token creation and a text proxy through a Worker, recording its serving location.
5. Run the canary privacy test before storing any real dictation history.

### Gaps
**Blocked or unread pages worth opening**
1. [Fly.io pricing](https://fly.io/docs/about/pricing/): Sydney multiplier and traffic price.
2. [AWS API Gateway pricing](https://aws.amazon.com/api-gateway/pricing/): Sydney and Melbourne WebSocket rates.
3. [Apple forum 834560](https://developer.apple.com/forums/thread/834560): permissions on macOS 27 CI machines.
4. [Sentry pricing](https://sentry.io/pricing/): free-plan limits and data controls.
5. [Cloudflare community routing report](https://www.answeroverflow.com/m/1419452924266025040): free-plan routing from Australia.
