# Wispr Flow language intelligence layer: what happens between raw speech and final text

**Snapshot date:** 1 January 2027.

**Evidence labels:** [Official] = Wispr's own docs, site or changelog. **[Official docs, read 1 Jan 2027]** = help-centre page read in full. **[Official blog, read 1 Jan 2027]** = Wispr website or research post read in full. [Review observation] = a named reviewer's use or test. [Third-party claim] = another company, blog, paper or repo. [Inference] = my reasoning. **[Search summary, page not read]** = known only from a search extract. Unmarked GitHub code citations were cloned and read directly (December 2026 commits).

**Access.** docs.wisprflow.ai, wisprflow.ai and arxiv.org were read directly in a second pass. roadmap.wisprflow.ai, review sites, X, Hugging Face and Voice Arena were not.

## Corrections after direct reading

### Takeaway
The pipeline model below holds, with one large exception: **dictation into AI apps and coding-agent terminals skips AI formatting**. Several first-pass limits and claims were wrong or out of date.

### Cited Findings

| First pass said | Current official position | Source |
|---|---|---|
| Cleanup applies everywhere | On desktop, AI apps, coding-agent terminals, Command Mode and "No AI formatting" use unformatted text. This is by design | [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack); [Auto Cleanup](https://docs.wisprflow.ai/articles/4283510616-auto-cleanup-control-how-much-flow-edits-your-dictation-beta) |
| A cue word without a replacement removes nothing | A cue word alone is still not enough, but a **clear cancellation can remove a thought with no replacement** | [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack); [Android article](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting) |
| "em dash" gives the symbol | It may not: Flow avoids inserting em dashes | [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack) |
| Full-stop rule is for messaging apps | The Style rule applies beyond messaging apps. With no style set, only messaging apps drop it, up to two sentences | [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles) |
| "Other" means everything else | Apps recognised as AI assistants, developer tools or plain browser pages do not use the Other style | [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles) |
| Four or six app categories (conflict) | Six recognised categories; only four have user-selectable styles | [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness); [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles) |
| 200-item cap unclear | 200 from **each** of four lists, so up to 800 in theory | [Dictionary](https://docs.wisprflow.ai/articles/4052411709-teach-flow-your-words-with-the-dictionary) |
| A dictionary entry keeps capitals | Plain vocabulary entries cannot force capitals; corrections can change casing. One narrow exception under Cursor-fit | [Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it); [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) |
| Transform limit 1,000 or 3,000 words | 1 to 3,000 words; Mac and Windows only | [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) |
| Eight or nine prompt slots | Eight custom, **in addition to** Polish and Prompt Engineer | [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) |
| Terminals get no filename support | Terminals get "@filename" pasted as text, not an attachment | [IDE article](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides) |
| Tagging needs screen-reader mode | Only variable recognition does | [IDE article](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides) |
| Whispers are as accurate as normal speech | Not in the current page, which says only that Flow works with soft speech and mic position matters. Wispr's engineering post concedes a higher error rate for sub-audible speech | [Microphone guide](https://docs.wisprflow.ai/articles/9192039587-using-wispr-flow-discreetly-microphone-guide); [Technical challenges](https://wisprflow.ai/post/technical-challenges) |
| Language count beyond 100+ unknown | 23 languages can be identified from speech; 33 get full punctuation and capitalisation | [Multiple languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages); [Known limitations](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations) |
| Whether styles change wording was inferred | They only adjust capitalisation, punctuation and spacing | [Personalized style post](https://wisprflow.ai/post/personalized-style) |

All rows: [Official docs, read 1 Jan 2027] or, for the two posts, [Official blog, read 1 Jan 2027].

**Not found in the current pages, so treat as older or unconfirmed:** Command Mode's 500 ms double-press lock, English-only trigger phrases, and app-building commands; the iOS 10 to 3,000 word Transform limit; "language spoken longest is recorded".

**Conflicts that remain inside the official docs**
- Smart Formatting's toggle applies across the account ([Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack)) or per device ([Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it)). [Official docs, read 1 Jan 2027]
- Unrecognised apps use Other ([Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness)) versus Other not being a catch-all ([Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles)). [Official docs, read 1 Jan 2027]
- iOS messaging apps always drop a final full stop ([Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it)) versus Formal keeping it ([Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles)). [Official docs, read 1 Jan 2027]

### Inferences
- [Inference] Skipping formatting for AI apps is sensible: a model tolerates fillers, latency falls, and instructions are not reworded. Copy the default, but still strip fillers with rules and offer a per-app switch.
- [Inference] The remaining doc conflicts are cheap to settle with a ten-minute hands-on test.

### Gaps
- What "unformatted" still includes (dictionary corrections, snippets, cursor fit) in AI apps is not spelt out.

## Pipeline model used in these notes

**The most useful mental model [Inference]:** Flow is not "ASR plus one prompt". It behaves as a pipeline with deterministic rules at both ends and a light LLM edit in the middle:

`audio + language + dictionary + context` -> `ASR` -> `spoken-command parsing` -> `cleanup (filler, backtrack, lists, numbers)` -> `dictionary corrections + snippet expansion` -> `style (caps, commas, final full stop)` -> `cursor fit (first-letter case, leading space)` -> `paste` -> optional `press Enter` -> `watch for user edits`

Evidence for the deterministic parts: line-break commands work even with Smart Formatting off; corrections and snippets have exact whole-word rules; final-period rules have a sentence count; cursor fitting still happens on-device with Context Awareness off (all cited below). The exact order is inferred.

## Auto-edits: fillers, self-correction, punctuation, lists, numbers, emoji, "new line", "press enter", cleanup levels

### Takeaway
Flow's default is **Light** cleanup: remove fillers, resolve explicit self-corrections, fix grammar and punctuation, make lists, convert numbers, and otherwise keep the speaker's words. It is skipped for AI apps and coding-agent terminals. The heaviest level (High) has been withdrawn, which suggests an independent product should ship None / Light / Medium and default to Light.

### Cited Findings

**Cleanup levels** (sources in the bullets below)

| Level | Behaviour | Status |
|---|---|---|
| None | Pastes the raw transcript with fillers, false starts and spoken errors; turns AI formatting off, including for non-English | Available |
| Light | Removes fillers and fixes grammar. Default when nothing is set | Available, default |
| Medium | Light, plus may reword for clarity and concision while preserving meaning | Available |
| High (and "Full") | Older changelog: rewrite for brevity and polish | No longer selectable |

- [Official] The table above; picker lives under Style > Auto Cleanup (Mac and Windows). One level covers every app and follows the account across devices; the old on/off setting migrated to Light or None. [Auto Cleanup](https://docs.wisprflow.ai/articles/4283510616-auto-cleanup-control-how-much-flow-edits-your-dictation-beta) [Official docs, read 1 Jan 2027]
- [Official] **Formatting is skipped** for AI apps, coding-agent terminals, Command Mode and "No AI formatting". If formatting fails, the unformatted transcript is pasted. [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack); [Auto Cleanup](https://docs.wisprflow.ai/articles/4283510616-auto-cleanup-control-how-much-flow-edits-your-dictation-beta) [Official docs, read 1 Jan 2027]
- [Official] In an update note, Wispr blamed "the biggest driver of recent accuracy issues" on an Auto Cleanup setting that was too aggressive for some users. [What's new](https://wisprflow.ai/whats-new) [Official blog, read 1 Jan 2027]
- [Official] Change over time: a simple on/off toggle became four levels (None, Light, Medium, High) under Style ([What's new](https://wisprflow.ai/whats-new)). Later docs withdrew High and Full. A user with a saved High choice sees Medium in the picker but still gets High until they click Medium. [Auto Cleanup](https://docs.wisprflow.ai/articles/4283510616-auto-cleanup-control-how-much-flow-edits-your-dictation-beta) [Official docs, read 1 Jan 2027]
- [Official] "Undo AI edit" on a history entry restores the pre-cleanup text, and "Redo AI edit" reapplies it. It is greyed out unless both versions exist and differ, and is unavailable if local history is disabled by policy. [Auto Cleanup article](https://docs.wisprflow.ai/articles/4283510616-auto-cleanup-control-how-much-flow-edits-your-dictation-beta) Ordinary undo (Cmd/Ctrl+Z) straight after pasting also reverts the pasted text. [Official docs, read 1 Jan 2027]
- [Official] Smart Formatting is a separate switch, on by default: under Personalization > Style on desktop, Settings > Personalization on iOS, none on Android. Desktop formats are Apply AI formatting, Casual messaging and All lowercase. [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack) [Official docs, read 1 Jan 2027]
- [Official] Smart Formatting does not correct misheard words; it only edits after transcription. [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack); [Android article](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting) [Official docs, read 1 Jan 2027]

**Backtrack (self-correction)**

| Spoken | Written | Source type |
|---|---|---|
| "Let's do coffee at 2 actually 3" | Let's do coffee at 3. | [Official] example |
| "I actually enjoyed the movie" | "actually" is kept | [Official] example |
| Clear cancellation, no replacement | The cancelled thought is removed | [Official] rule |
| Cue word alone; unfinished fragment | Fragment stays | [Official] rule |
| Ambiguous replacement | Both versions are kept | [Official] rule |

- [Official] Source for the table. Cues: "scratch that", "never mind", "forget that", "cancel that", "strike that", "actually", "I mean", "no wait", "wait no", or simply restating. The whole abandoned attempt goes, not just the last word, and it is not kept in brackets. A cue word alone is not enough. [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack); [Android article](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting) [Official docs, read 1 Jan 2027]
- [Official] Known issue: Backtrack may remove words you wanted or ignore clear corrections; support asks for reports. [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack) [Official docs, read 1 Jan 2027]

**Spoken commands**

| Say | Get | Notes |
|---|---|---|
| "new line", "next line", "line break", "skip a line" | Line break | Works regardless of Smart Formatting |
| "new paragraph", "start a new paragraph" | Paragraph break | Works regardless of Smart Formatting |
| "period" / "full stop", "comma", "question mark", "exclamation point", "colon", "semicolon" | The symbol | Spoken punctuation beats automatic punctuation |
| "em dash" | May not produce a symbol | Flow avoids inserting em dashes automatically |
| "remove the comma" (talking about the mark) | Words kept | Ambiguous uses favour the symbol |
| "... press enter" at the very end | Phrase removed, then Enter after a successful paste | Opt-in, see below |

- [Official] Source for the punctuation and line-break rows. Line commands work best at a natural pause. [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack) [Official docs, read 1 Jan 2027]
- [Official] The Press Enter command exists as a desktop experimental feature that admins can disable ([Disable Experimental features](https://docs.wisprflow.ai/articles/2234126197-disable-experimental-features-for-your-organization)), and Command Mode does not process it ([Command Mode](https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode)). [Official docs, read 1 Jan 2027]
- [Official] Detail not in the pages I read: off by default, subscription only, end of dictation only, one-time prompt on first detection, and a warning that it can send a message immediately. [Use Flow hands-free](https://docs.wisprflow.ai/articles/6391241694-Use-Flow-hands-free) (an older copy; the current page no longer mentions it) [Search summary, page not read]

**Lists, paragraphs, numbers, other rewrites**
- [Official] Number or sequence words ("one... two...", "first... second...") create a list automatically; spoken markers are removed and the list is set apart. Rich lists on Mac, Windows and iOS. Paragraphs break at topic shifts. [Smart Formatting & Backtrack](https://docs.wisprflow.ai/articles/5373093536-how-do-i-use-smart-formatting-and-backtrack) [Official docs, read 1 Jan 2027]
- [Official] On Android, lists are plain text: bullets start with "- ", numbered items with "1.". [Android article](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting) [Official docs, read 1 Jan 2027]
- [Official] Spoken numbers become digits, with standard units, currency, times, degrees and percentages, in spoken order. Ambiguous ranges keep every spoken value. Documented example: "one two five degrees" -> "125°". Documented for Android. [Android article](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting) [Official docs, read 1 Jan 2027]
- [Official] More Android rules: a dictated spelling replaces the earlier word only if it sounds similar; personal names keep their spelling while product names may be standardised; URLs, emails and file names stay as dictated; a cut-off final sentence gets no ellipsis or full stop; contractions are kept but not created; a sound-alike such as "Kama" can become a comma. [Android article](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting) [Official docs, read 1 Jan 2027]
- [Official] On Android, "gonna" becomes "going to" unless the tone is clearly informal. Repetitions and false starts are removed unless they add clear meaning. First and last words stay unless they are meaningless filler or retracted. [Android article](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting) [Official docs, read 1 Jan 2027]
- [Official] Documented misfires: a leading "so", deliberate repetition, or emphasis may be removed as filler. [Android article](https://docs.wisprflow.ai/articles/6568835559-why-wispr-flow-sometimes-removes-or-changes-words-on-android-smart-formatting) [Official docs, read 1 Jan 2027]
- [Official] Emoji: the docs define how existing emoji affect casing (an inline emoji continues the sentence; an emoji alone or on a new line starts a new capitalised sentence; punctuation-type emoji start a new sentence). [Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it) [Official docs, read 1 Jan 2027]

### Inferences
- [Inference] Implement as three stages:
  1. **Deterministic pre-pass:** line-break commands, a final-position-only parser for "press enter", and a per-app bypass for AI chats and coding agents.
  2. **LLM edit:** fillers, backtrack, lists, numbers, punctuation, in one call at temperature 0.
  3. **Deterministic post-pass:** dictionary, snippets, style, cursor fit.
- [Inference] The backtrack contract should be "cue + plausible replacement of the same type (time for time, name for name) -> replace; explicit cancellation of a complete thought -> remove; otherwise keep both". This matches Flow's documented conservatism and prevents the worst failure, silent loss.
- [Inference] Always store raw and cleaned text together and expose one-key undo. This is what makes an opinionated cleanup default tolerable.
- [Inference] Suggested acceptance cases beyond Flow's own examples: "Tuesday, no wait, Wednesday" -> "Wednesday"; "I said scratch that itch" -> unchanged; "between 5 and 10, maybe 12" -> all values kept; "um yes" -> "Yes."; "um" -> nothing pasted.

### Gaps
- No official statement found of a spoken emoji command (for example "heart emoji"). A Wispr content-creator post mentions [emoji placement](https://wisprflow.ai/post/content-creators-write-faster-using-voice) without a trigger phrase. Workaround: a snippet.
- No list found of spoken quote or bracket commands, or an explicit "bullet point" command.
- Dates on which levels launched and High was withdrawn were not recoverable.

## Styles: tone matching per app category

### Takeaway
Flow Styles change **capitalisation, punctuation and spacing only**, not wording. They are presets per app category, English only on Mac, Windows and Android, with no free-form instructions.

### Cited Findings

| Style | Capitals | Punctuation | Final full stop | Available for |
|---|---|---|---|---|
| Formal | Yes | Full | Always kept | All categories |
| Casual | Yes | Fewer commas, fewer salutation line breaks | Dropped for dictations up to 10 sentences | All categories |
| Very casual | No | Less on desktop; none on iOS and Android | Dropped at effectively any length | Personal only (iOS: everywhere) |
| Excited! | Yes (Android wording) | More exclamation marks | Not stated | Work, Email, Other (iOS: everywhere) |

- [Official] Source for the table. [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles) [Official docs, read 1 Jan 2027]
- [Official] Full-stop detail: only full stops are dropped, never "!" or "?". The stop stays if text is selected, the line already contains . ! or ?, or the sentence allowance is exceeded. With no style set, messaging apps drop it for up to two sentences. [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles) [Official docs, read 1 Jan 2027]
- [Official] Wispr states that styles adjust only capitalisation, punctuation and spacing, not grammar, word choice or phrasing. [Personalized style post](https://wisprflow.ai/post/personalized-style) [Official blog, read 1 Jan 2027]
- [Official] Style categories, sorted automatically: **Personal** (iMessage, WhatsApp, Telegram; on Android also social and dating apps), **Work** (Slack, Teams; on Android also productivity and document apps), **Email** (Gmail, Outlook, Superhuman), **Other**. AI assistants, developer tools and plain browser pages do not take the Other style. [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles); [Personalized style post](https://wisprflow.ai/post/personalized-style) [Official docs, read 1 Jan 2027]
- [Official] Defaults: Mac and Windows start every category at Formal. Android and the iOS category layout start Personal at Casual and the rest at Formal. [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles) [Official docs, read 1 Jan 2027]
- [Official] Styles affect new dictations only. On iOS, "Your default sound" sets one style for all apps; a keyboard pick overrides it until 15 minutes after the last dictation. Mac browser styles need Accessibility permission. [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles) [Official docs, read 1 Jan 2027]
- [Official] Change over time: the October 2025 launch post described Styles as desktop first ([Personalized style post](https://wisprflow.ai/post/personalized-style)). Current help covers Mac, Windows, iOS and Android; "Gen Z" was renamed very casual. [Flow Styles](https://docs.wisprflow.ai/articles/2368263928-how-to-setup-flow-styles) [Official docs, read 1 Jan 2027]
- [Official] Resolved: Flow recognises six categories in priority order, **AI, Email, Work messaging, Personal messaging, Document, Other**; four are styleable. Terminals count as Other, except AI ones such as Warp and Ghostty. Google Chat inside Gmail counts as Email. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Official] Website recognition: 13 Mac browsers including Chrome, Safari, Arc and Firefox; Windows only Chrome, Edge, Firefox, Opera and Brave. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Official] In browsers Flow classifies the website, not the browser; if it cannot identify the site quickly it falls back to the browser name. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Third-party claim] OpenWhispr extends the same four tones to word choice and allows custom style text, with a rule that style may never add or remove information. [toneStyle.ts](https://github.com/OpenWhispr/openwhispr/blob/main/src/config/prompts/toneStyle.ts)

### Inferences
- [Inference] Because these styles are almost wholly mechanical, build them as a **deterministic post-processor**, not extra prompt text. That makes them testable, free and instant, and avoids tone prompts changing meaning. Lowercasing must protect dictionary terms, acronyms, URLs and code.
- [Inference] Worthwhile improvements over Flow: user overrides of app-to-category mapping, a per-app style, and a visible setting for the AI chat / code category, which Flow handles silently.

### Gaps
- Full app-to-category list not found; only examples are published.
- The final-stop rule for Excited! is not stated.

## Personal dictionary

### Takeaway
Two features share one list: **vocabulary** (bias recognition towards a term) and **correction** (replace one known misspelling with another spelling). Up to 200 entries from each of four lists are applied to a dictation, chosen by most recent edit. Auto-learn works by watching the text box Flow pasted into.

### Cited Findings
- [Official] Add a term, or a misspelling plus its correction. Corrections can be created on Mac, Windows and iOS; Android only applies synced ones. Free-form and custom-prompt requests run **without** the dictionary. [Dictionary](https://docs.wisprflow.ai/articles/4052411709-teach-flow-your-words-with-the-dictionary) [Official docs, read 1 Jan 2027]
- [Official] Matching: whole words, any case, longest phrase wins, literal replacement. Documented examples: John -> Bob turns "John's car" into "Bob's car"; Don -> Dawn leaves "don't" alone; "don't" -> "do not" can itself be an entry. [Dictionary](https://docs.wisprflow.ai/articles/4052411709-teach-flow-your-words-with-the-dictionary) [Official docs, read 1 Jan 2027]

| Limit | Value |
|---|---|
| Field length, Mac and Windows | 60 characters per word or correction when typed; imported corrections up to 4,000 |
| Field length, iOS | 59 after trimming |
| Applied per dictation (Mac, Windows) | Up to 200 from **each** list (personal corrections, team corrections, personal snippets, team snippets); most recently edited first |
| Applied per dictation (Android) | 200 most recently modified words as vocabulary |
| Import file | One .csv, one or two columns (misspelling, correction), no header row, up to 3 MB and 1,000 valid new entries |

- [Official] Source for the limits table. [Dictionary](https://docs.wisprflow.ai/articles/4052411709-teach-flow-your-words-with-the-dictionary); [Bulk import](https://docs.wisprflow.ai/articles/8955301725-how-do-i-bulk-import-for-dictionary-and-snippets) [Official docs, read 1 Jan 2027]
- [Official] Corrections apply to later dictations immediately and never alter pasted text. [Dictionary article](https://docs.wisprflow.ai/articles/4052411709-teach-flow-your-words-with-the-dictionary) [Search summary, page not read]
- [Official] Auto-learn: with "Auto-add to Dictionary" on (Settings > Personalization), Flow monitors the text box where it pasted to detect edits to transcribed words; a changed spelling is added automatically. [Data controls](https://wisprflow.ai/data-controls) [Official docs, read 1 Jan 2027]
- [Official] Auto-learn is described for Mac and Windows, and only for "certain corrected words"; users can review and remove learned entries ([Accents and multilingual post](https://wisprflow.ai/dictation-blogs/best-dictation-apps-for-accents-and-multilingual-users)). [Official blog, read 1 Jan 2027] A changelog entry says apostrophe variants are filtered to stop duplicates. [Changelog](https://roadmap.wisprflow.ai/changelog/with-smart-dictionary-beta-flow-now-learns-your-words) [Search summary, page not read]
- [Official] Team sharing: personal entries beat team entries for the same word; team entries stop when team access ends; an organisation can require admin approval, leaving shared words pending. [Dictionary article](https://docs.wisprflow.ai/articles/4052411709-teach-flow-your-words-with-the-dictionary); [View shared words](https://docs.wisprflow.ai/articles/9639977157-view-shared-dictionary-words-and-snippets-in-the-admin-portal) [Official docs, read 1 Jan 2027]
- [Official] If the team dictionary is too large, Flow sends the shared words you use most and most recently. Your name and dictionary terms, including starred ones, are sent even with Context Awareness off. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Official] Model-level biasing (Canto-2 post, 23 November 2026; self-reported). Recall falls as the dictionary grows:

| Test | Hard terms | Easy terms |
|---|---|---|
| Canto-2, each recording's own list | 69.2% (Canto-1: 41%) | 97.0% |
| Canto-2, 1,000 entries | 54.4% | 91.7% |
| Canto-2, 2,000 entries | 46.1% | 87.1% |

- [Official] Wispr tracks a "false-flip rate": swapping in a similar entry that was not spoken, for example "page" becoming "Paige". Two rivals beat it on hard terms with the short list (Gemini 3.5 Transcribe 80.3%, Meta Muse 82.5%, the latter with more false flips), but every system falls as lists grow: Gemini to 48.1% at 1,000 entries, Muse to 65.1% at 500. Canto-2 leads on easy terms with long lists. [Canto-2](https://wisprflow.ai/canto-2) [Official blog, read 1 Jan 2027]
- [Official] Training mixed four cases: correct term present, term withheld, sound-alike distractors, no context. "Entity-GRPO" rewards accuracy and recovered entities and penalises copied ones that were not spoken. [Canto-2](https://wisprflow.ai/canto-2) [Official blog, read 1 Jan 2027]
- [Official] Wispr says it trains on real edits, separating recognition errors from ordinary rewrites and learning only from the former. [Wispr on Voice Arena](https://wisprflow.ai/research/voice-arena) [Official blog, read 1 Jan 2027]

**How open-source apps do it (code read directly)**
- [Third-party claim] OpenWhispr waits about 500 ms after paste, then polls the focused field every 500 ms, aligns old and new words, and keeps only one-for-one substitutions. It rejects: more than 50% of words changed (a rewrite), corrected words under 3 letters, common English words, words already known, and pairs whose normalised edit distance exceeds 0.65. [correctionLearner.js](https://github.com/OpenWhispr/openwhispr/blob/main/src/utils/correctionLearner.js); [textEditMonitor.js](https://github.com/OpenWhispr/openwhispr/blob/main/src/helpers/textEditMonitor.js)
- [Third-party claim] Its changelog records two lessons: learning everyday swaps ("why" for "what") polluted the dictionary; forcing an accessibility flag on Chromium apps broke focus, so monitoring no longer does so. [CHANGELOG](https://github.com/OpenWhispr/openwhispr/blob/main/CHANGELOG.md)
- [Third-party claim] Handy corrects custom words without an LLM: n-grams compared by normalised Levenshtein distance, with a Soundex match scaling the distance to 0.3 of its value, and a length-difference cap of 25% (minimum 2 characters). [text.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/audio_toolkit/text.rs)

### Inferences
- [Inference] Implement three layers: ASR keyword bias (top N terms), exact whole-word replacement, then an optional fuzzy phonetic pass that runs only on low-confidence words.
- [Inference] Auto-learn should require the same correction twice, or show a one-tap "Learned: Siobhan. Undo" toast. Single-edit learning is fast but risks pollution.
- [Inference] Rank the 200 slots by usage and context match, not only by last edit. Last-edit ranking quietly drops old but important names, and Canto-2's own figures show that a shorter, better list beats a long one.

### Gaps
- No total dictionary size limit found. The exact rule for "certain corrected words" is unpublished, although a common-word list is mentioned. What starring does to ranking is only hinted at.

## Snippets

### Takeaway
Snippets are spoken text-expander entries: a trigger of up to 60 characters becomes a saved static block, mid-sentence or alone. There are no dynamic variables.

### Cited Findings
- [Official] Limits: trigger 60 characters (fewer than 60 on iOS); expansion 4,000 characters including formatting on Mac and Windows. iOS and Android have no cap, but entries over 4,000 do not sync. All plans. [Snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets) [Official docs, read 1 Jan 2027]
- [Official] Matching: alone, a trigger ignores punctuation and spacing. Inside a sentence, internal punctuation must match and the trigger cannot touch letters, numbers or underscores. [Snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets) [Official docs, read 1 Jan 2027]
- [Official] Expansions keep their text and casing but may gain a leading space, lose a final . ! or ?, or have the first letter lowercased mid-sentence. [Snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets) [Official docs, read 1 Jan 2027]
- [Official] Up to 200 snippets apply per dictation (most recently edited). Beyond that, a snippet will not expand inside a sentence but still expands when its trigger is spoken on its own. [Create and use snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets) [Official docs, read 1 Jan 2027]
- [Official] Possessives of a trigger expand; triggers inside "n't" contractions do not. Duplicate detection on import ignores case and surrounding whitespace. [Create and use snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets); [Bulk import](https://docs.wisprflow.ai/articles/8955301725-how-do-i-bulk-import-for-dictionary-and-snippets) [Official docs, read 1 Jan 2027]
- [Official] Rich formatting (bold, italic, lists, links) falls back to plain text if the same trigger is used twice, the expansion's words are rewritten, or formatting is added around it. [Snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets); [Partial paste guide](https://docs.wisprflow.ai/articles/4816874402-troubleshooting-guide-for-snippets-pasting-only-part-of-the-text-or-code) [Official docs, read 1 Jan 2027]
- [Official] Snippets are not reapplied when a command or extension supplies the final text. [Create and use snippets](https://docs.wisprflow.ai/articles/5784437944-create-and-use-snippets) [Official docs, read 1 Jan 2027]
- [Official] Snippet import is .json (a list of name and text pairs), 3 MB and 1,000 valid new entries. [Bulk import](https://docs.wisprflow.ai/articles/8955301725-how-do-i-bulk-import-for-dictionary-and-snippets) [Official docs, read 1 Jan 2027]

### Inferences
- [Inference] Illustrative example: trigger "my calendar link"; spoken "grab a slot at my calendar link"; output "Grab a slot at https://cal.example/me."
- [Inference] The docs' mention of expansions being "rewritten" suggests they can be touched by later processing. A safer design replaces the trigger with an opaque placeholder before the LLM, then restores it verbatim, failing to raw text if the placeholder is missing.
- [Inference] Warn on triggers that are common words or a single word. Add variables (date, clipboard, cursor position): Flow has none, so this is a clear improvement.

### Gaps
- Fuzzy or near-miss trigger matching is not documented.

## Command Mode, Transforms and Polish

### Takeaway
There are now two separate features. **Transforms** (Polish is the built-in one) are saved prompts run on selected text by shortcut. **Command Mode** is a spoken instruction on a selection or at the cursor, off by default under Experimental. Keeping both out of ordinary dictation is a key design decision.

### Cited Findings

**Transforms (beta)**
- [Official] Mac and Windows. Select text, then use the wand or a shortcut: Polish Option+1 / Win+Alt+1, Prompt Engineer Option+2 / Win+Alt+2, view changes Option+O / Win+Alt+O. Esc cancels. Undo restores only the latest transform. [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) [Official docs, read 1 Jan 2027]
- [Official] **Limits: 1 to 3,000 words; eight custom prompts in addition to Polish and Prompt Engineer.** Polish has five rules: more concise, reword for clarity, reorder for readability, add structure, maintain your tone. [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) [Official docs, read 1 Jan 2027]
- [Official] With nothing selected, it uses the readable textbox contents, or the last dictation for 60 seconds. **Auto Apply After Dictation** runs a chosen transform before pasting and falls back to the original dictation on failure. [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) [Official docs, read 1 Jan 2027]
- [Official] Writing samples: up to five, 50 to 500 words each. Retry starts from the original text; Re-transform options (Prompt Engineer, Turn to list, Translate to English, Empathize) work on the result. Markdown links may be lost. [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) [Official docs, read 1 Jan 2027]
- [Official] Older extracts gave 1,000 words, a five-rule cap and nine slots. The old shortcuts article now redirects to the current one, so those are superseded. [Transforms](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) [Official docs, read 1 Jan 2027]
- [Official] Organisations can disable Transforms. [Disable Transforms](https://docs.wisprflow.ai/articles/8293663687-disable-transforms-polish-for-your-organization) [Official docs, read 1 Jan 2027]

**Command Mode**
- [Official] Settings > Experimental, off by default, needs a paid plan or active trial, and admins can block it. Mac and Windows. [Command Mode](https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode) [Official docs, read 1 Jan 2027]
- [Official] Hold the shortcut, speak, release. Default: Fn+Ctrl on Mac (Cmd+Ctrl+Option without Fn), Ctrl+Win+Alt on Windows. A selection is replaced; otherwise the result goes in at the cursor. No textbox means a notification plus clipboard. [Command Mode](https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode) [Official docs, read 1 Jan 2027]

| Documented command | State | Result |
|---|---|---|
| "Make this more concise"; "Turn this into bullet points"; "Translate this into Spanish" | Text selected | Selection rewritten |
| "Reply saying I can do Thursday" | Message selected | Drafts a reply |
| "Write a short thank-you note to the team" | Nothing selected | New text at cursor |
| "What time is it in Tokyo right now?" | Any | Opens Perplexity |

- [Official] Source for the table. "Hey Flow" and "ask perplexity" at the start of a dictation run as commands only while Command Mode is on. An edit request with nothing selected and no text around the cursor does nothing. Failed commands are not retried automatically. [Command Mode](https://docs.wisprflow.ai/articles/4816967992-how-to-use-command-mode) [Official docs, read 1 Jan 2027]

### Inferences
- [Inference] Build three distinct entry points with separate prompts and output contracts: Dictate (never follows instructions), Edit selection (instruction applies to the selection only), Ask (shows an answer in a panel, never auto-pastes).
- [Inference] Offer a diff and undo for every selection edit. Cap selection at about 3,000 words, as Flow does.
- [Inference] The Experimental, default-off position may reflect low use or high misfire cost. For a first version, ship saved Transforms before free-form commands.

### Gaps
- No Command Mode selection-length limit found, and no public reason for the default-off position.

## Context awareness

### Takeaway
Flow reads the app or site, text around the cursor, names on screen and identifiers in code editors. It uses these for spelling, casing, spacing and category. Current docs make screenshots a separate, default-off setting used to read names, though past behaviour is disputed.

### Cited Findings

| Input | Detail | Use |
|---|---|---|
| App and site | Domain normally, without "www."; paths kept for meet.google.com, discord.com, zoom.us, zoomgov.com | Category and style |
| Textbox contents | Before, selected, after the cursor | Casing, spacing, continuation |
| On-screen text | Extracted names | Name spelling |
| Coding apps | Variable and file names | Identifier spelling, tagging |
| Conversation | Conversation text and participants (desktop) | Not fully explained |
| Session data | Apps used in the session, account identifier | Sent even with context off |
| Screenshot | Needs Context Awareness **and** a separate screen-capture option, off by default | Reading names |

- [Official] Source for the table. Desktop only, on by default. On Mac it can also include formatting and image descriptions, but not link destinations. Windows cannot read Google Docs textboxes. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Official] Exclusions: standard password fields, sensitive and numeric-only fields, placeholder text, and Flow itself. Custom or web-built password fields may be read on Mac. Android excludes password, number, phone and URL fields, and does not read general on-screen text or website addresses. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness); [Android settings](https://docs.wisprflow.ai/articles/8858845757-setup-wispr-flow-on-android-android-settings) [Official docs, read 1 Jan 2027]
- [Official] Turning it off: on Mac and Windows Flow still reads text right around the cursor **on the device only** to match casing, spacing and punctuation. Dictionary terms, your name, languages, styles and app information are still sent. Only Enterprise admins can enforce it off. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Official] Captured text, extracted names and counts are cleared when the dictation ends, but screenshots and extracted words can remain in local history, and Slack context, coding file names and the last window title can be reused. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Third-party claim] Competitor and blog pages say earlier versions captured active-window screenshots every few seconds and uploaded them; another site says it observed no such capture. Several of these publishers sell rival apps. Treat as disputed history. [MetaWhisp](https://metawhisp.com/blog/wispr-flow-screenshot-capture-privacy/); [SpeakUp](https://getspeakup.app/blog/wispr-flow-screenshots-privacy/); [EmberType](https://embertype.com/blog/the-day-wispr-flow-banned-a-user/) [Search summary, page not read]

**Cursor-fit rules**
- [Official] Only the **current line** matters (or the selection being replaced). After existing text: lowercase the first letter, add a space where needed. "I", all-caps words, German nouns and recognised proper nouns keep capitals. [Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it) [Official docs, read 1 Jan 2027]
- [Official] A one-word dictation keeps its capital only if it matches your name, a dictionary word or a name on screen. [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Official] The dictation's own final . ! or ? is removed when the following text continues the sentence. Replacing a selection that starts in lower case gives a lowercase start. [Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it); [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]
- [Official] No spaces are added around Chinese or Japanese: 今天 + 天气 + 很好 -> 今天天气很好. [Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it) [Official docs, read 1 Jan 2027]
- [Official] Commas, colons, semicolons, dashes, slashes, closing quotes and brackets, inline emoji and URLs continue the sentence. A preceding full stop or opening quote starts a new one. After a newline, no leading space. [Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it) [Official docs, read 1 Jan 2027]
- [Official] If no surrounding text can be read, or the box shows only a placeholder, it is treated as a new sentence. An empty bullet gets no leading space. Some composers trim the pasted leading space and join words. [Capitalisation article](https://docs.wisprflow.ai/articles/4518230910-why-flow-capitalizes-words-mid-sentence-and-how-to-control-it); [Context Awareness](https://docs.wisprflow.ai/articles/4678293671-feature-context-awareness) [Official docs, read 1 Jan 2027]

### Inferences
- [Inference] Worked examples derived from those rules: field "I'll send it" + "tomorrow morning" -> "I'll send it tomorrow morning"; field "Thanks." + "see you then" -> "Thanks. See you then"; field "Ask " + "Siobhan" -> "Ask Siobhan" if known.
- [Inference] Do cursor fit entirely on-device and always. It needs only a little text either side of the cursor and gives much of the "magic".
- [Inference] Send the cloud only a short list of extracted proper nouns and identifiers, not page text. This gives most of the accuracy benefit, less prompt-injection exposure and a better privacy story than Flow. Skip screenshots in version one.
- [Inference] Treat all context as spelling evidence only: it may change how a spoken word is spelt, never add a word that was not spoken.

### Gaps
- How many characters around the cursor are read is not published.

## Developer features

### Takeaway
Two distinct features: **variable recognition** (spell visible identifiers properly) and **file tagging** (turn a spoken filename into an attachment in AI chat). In terminals, recognised filenames are pasted as "@filename" text.

### Cited Findings

| | Variable recognition | File tagging |
|---|---|---|
| Cursor, Windsurf, Devin | Yes | Yes, in AI chat |
| Standard VS Code | Yes | No, including with Copilot |
| VS Code Insiders | No | No |
| Terminal / Claude Code | No | No attachment; "@filename" pasted as text |

- [Official] Source for the table. All plans. [IDE article](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides) [Official docs, read 1 Jan 2027]
- [Official] Variable recognition needs the editor's Screen Reader Optimized mode, uses visible names in the frontmost IDE, and takes at most **20 variable names per code block**. [IDE article](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides) [Official docs, read 1 Jan 2027]
- [Official] Tagging is on by default and does not need that mode. Say the filename ("Check index dot ts for errors." attaches index.ts), or "at" / "tag" plus the base name. Matching tolerates capitals, separators, camelCase and run-together words; longer names win. Slow autocomplete can attach the wrong file. [IDE article](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides) [Official docs, read 1 Jan 2027]
- [Official] Tagging limits: up to 100 recent filenames; names need a dot, must start with a letter, have no spaces and be at most 100 characters, so Makefile, Dockerfile and dotfiles are missed. [IDE article](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides) [Official docs, read 1 Jan 2027]
- [Official] Long dictations go into the Claude Code and Codex command lines in plain-text parts on Mac ([IDE article](https://docs.wisprflow.ai/articles/6434410694-use-flow-with-cursor-vs-code-and-other-ides)). WSL windows, Linux VMs and some remote SSH sessions need Paste Last Transcript ([Terminals](https://docs.wisprflow.ai/articles/6478598909-Using-Flow-with-Linux,-WSL,-and-Terminal-Applications)). [Official docs, read 1 Jan 2027]
- [Third-party claim] FreeFlow's prompt covers useful spoken-syntax cases: "dash dash fix" -> "--fix", and "rename user id to user underscore id" -> "rename user id to user_id", keeping the first phrase as spoken. [PostProcessingService.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/PostProcessingService.swift)

### Inferences
- [Inference] Implementation: harvest identifiers from the accessibility tree, index each by its spoken form (`getUserName` -> "get user name"), and match transcript n-grams against that index, replacing only on exact spoken-form match or a very high phonetic score.
- [Inference] A narrower gap than first thought: Flow already pastes "@filename" in terminals, but from a short list of recent names and without extensionless files. Resolving against the project's own file list and inserting the full `@path/to/file` would be better. Test in the target terminal.

### Gaps
- No official "camel case X" or "snake case X" command found, and no evidence on automatic backticks.

## Languages

### Takeaway
Flow markets 100+ languages, but picks **one language per dictation**. Hinglish is a manually chosen option, and British English is a manual variant.

### Cited Findings
- [Official] 100+ languages (picker shows 99). Auto-detect on Mac, Windows and iOS. Detection is per dictation, not per word. [Multiple languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages) [Official docs, read 1 Jan 2027]
- [Official] **23 languages can be identified from speech:** Arabic, Cantonese, Chinese (Simplified), Danish, Dutch, English, Finnish, French, German, Hindi, Indonesian, Italian, Japanese, Korean, Polish, Portuguese, Russian, Spanish, Swedish, Tagalog, Thai, Turkish, Vietnamese. Others must be selected, one at a time. [Multiple languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages) [Official docs, read 1 Jan 2027]
- [Official] Full punctuation and capitalisation covers 33 languages. [Known limitations](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations) [Official docs, read 1 Jan 2027]
- [Official] Flow adds a language itself after at least 10 dictations of five or more words in seven days that make up 25% or more of use. [Multiple languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages) [Official docs, read 1 Jan 2027]
- [Official] Selecting one or a few languages improves identification. Similar pairs can be confused, such as Slovak as Czech or Malay as Indonesian. [Multiple languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages) [Official docs, read 1 Jan 2027]
- [Official] English options are mutually exclusive: English, English - British and, on desktop only, English - Canadian. No Australian option. German - Swiss uses ss for ß. [Multiple languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages) [Official docs, read 1 Jan 2027]
- [Official] Hinglish must be selected; auto-detect never produces it. Output is Hindi in Latin letters and the blend is preserved, not translated. [Multiple languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages) [Official docs, read 1 Jan 2027]
- [Official] Chinese defaults to Simplified. Traditional uses corner quotation marks in mostly Chinese sentences. [Multiple languages](https://docs.wisprflow.ai/articles/3191899797-use-flow-with-multiple-languages) [Official docs, read 1 Jan 2027]
- [Official] Wispr says almost no speech models handle mixed-language speech well ([Technical challenges](https://wisprflow.ai/post/technical-challenges)). Canto-2's 14-language average error fell from 9.9% to 6.3%; Hindi, the hardest mixed case, is 11.8%. Self-reported. [Canto-2](https://wisprflow.ai/canto-2) [Official blog, read 1 Jan 2027]
- [Third-party claim] OpenWhispr adds a British instruction covering date format, pounds and "full stop". [cleanupPromptProfiles.ts](https://github.com/OpenWhispr/openwhispr/blob/main/src/config/cleanupPromptProfiles.ts)
- [Third-party claim] Handy language-gates its filler list because "um" is a real word in Portuguese and German, and skips the gated removals when the language is unknown. [text.rs](https://github.com/cjpais/Handy/blob/main/src-tauri/src/audio_toolkit/text.rs)

### Inferences
- [Inference] British and Australian spelling is best done with a deterministic word map after cleanup, with protected spans for names, code and URLs. "English (Australia)" would be a small, real improvement on Flow: UK-style spelling, day-month dates and $ currency.

### Gaps
- One search summary mentioned a reviewer who found Hinglish problematic, but it could not be attributed.

## Whispering, noise and accents

### Takeaway
Wispr claims soft speech works if the microphone is close, but does not claim parity with normal speech. Independent evidence is thin, and contradictory for noisy rooms.

### Cited Findings
- [Official] Flow works with soft speech, but microphone position matters. Built-in or wired beats Bluetooth; earbuds can sit too far from the mouth. Close podcast, lavalier, boom or gooseneck mics are best. [Microphone guide](https://docs.wisprflow.ai/articles/9192039587-using-wispr-flow-discreetly-microphone-guide) [Official docs, read 1 Jan 2027]
- [Official] Wispr's engineers concede that sub-audible speech has a higher error rate. [Technical challenges](https://wisprflow.ai/post/technical-challenges) [Official blog, read 1 Jan 2027]
- [Official] Recordings under about three seconds can return empty text. [Accuracy troubleshooting](https://docs.wisprflow.ai/articles/6901148133-transcription-suddenly-got-worse-or-feels-less-accurate) [Official docs, read 1 Jan 2027]
- [Official] Built-in mic is recommended over AirPods, which can start slowly and cause errors. [Accuracy troubleshooting](https://docs.wisprflow.ai/articles/6901148133-transcription-suddenly-got-worse-or-feels-less-accurate) [Official docs, read 1 Jan 2027]
- [Review observation] Voice List (May 2026): about 97% word accuracy with simulated cafe noise, but using synthetic speech through a virtual cable, which it says understates real errors. [Voice List](https://voice-list.com/reviews/wispr-flow/) [Search summary, page not read]
- [Review observation] TeqVolt and AI Tool Clouds: roughly 88% in a cafe versus 96 to 97% in a quiet room, with no formal protocol. [TeqVolt](https://teqvolt.com/reviews/wispr-flow-review-15-voice-app-eyeing-2b-valuation); [AI Tool Clouds](https://aitoolclouds.com/wispr-flow-review-2025-voice-dictation-vs-keyboard/) [Search summary, page not read]
- [Third-party claim] Estimated 10 to 15% drop for strong non-native accents; no method seen. [Revnu](https://revnu.partners/blog/wispr-flow) [Search summary, page not read]

### Inferences
- [Inference] Whisper and noise performance is an ASR and microphone problem. The text layer should only (a) discard empty or noise-only audio via voice activity detection before the LLM, and (b) avoid "repairing" low-confidence words into confident wrong ones.

### Gaps
- No controlled independent whisper test found.

## Failure modes, and how builders prevent them

### Takeaway
For Flow itself, the supported complaints are **over-editing and dropped words**. I found **no** public report of Flow answering a dictated question, although that failure is well documented in other LLM-based dictation apps. Prompt wording alone is not reliable: use a narrow contract, an output check and raw-text fallback.

### Cited Findings

**Flow**
- [Review observation] A G2 reviewer says cleanup sometimes rewrites what they meant and edits filler words they wanted kept, so they check by hand. [G2](https://www.g2.com/products/wispr-flow/reviews) [Search summary, page not read]
- [Review observation] Android Authority's writer reports randomly dropped words, misplaced commas, and a hyphen in place of a requested em dash. [Android Authority](https://www.androidauthority.com/ai-dictation-replaced-keyboard-3630287/) [Search summary, page not read]
- [Review observation] Voice List's scripted test lists a dropped figure mid-sentence and a homophone slip. [Voice List](https://voice-list.com/reviews/wispr-flow/) [Search summary, page not read]
- [Third-party claim] Spokenly (a competitor) says reviewers see it "improving" wording, especially first-person or unusual phrasing. [Spokenly](https://spokenly.app/blog/wispr-flow-review) [Search summary, page not read]
- [Third-party claim] Mintavocado relays user complaints of accuracy falling after updates; unverified. [Mintavocado](https://mintavocado.com/en/wispr-flow-my-complete-review-after-3-months-of-daily-use-2026/) [Search summary, page not read]

**Wispr's own engineering view**
- [Official] Latency target: text within 700 ms of stopping, split as under 200 ms speech recognition, under 200 ms LLM and up to 200 ms network. [Technical challenges](https://wisprflow.ai/post/technical-challenges) [Official blog, read 1 Jan 2027]
- [Official] Before Canto-1, Flow ran several recognisers on each dictation and kept the best result; one model replaced them. Dictations taking over a second fell 54% on desktop. [Canto-1](https://wisprflow.ai/canto-1-results) [Official blog, read 1 Jan 2027]
- [Official] Wispr calls LLMs strong at recall but very low in precision, and wants token-level control of formatting. [Technical challenges](https://wisprflow.ai/post/technical-challenges) [Official blog, read 1 Jan 2027]
- [Official] Words are deliberately **not** streamed on screen: streaming is distracting, so Flow waits, then processes the whole utterance with LLMs. [Voice interface design](https://wisprflow.ai/post/designing-a-natural-and-useful-voice-interface) [Official blog, read 1 Jan 2027]

**The same class of failure elsewhere** [Search summary, page not read: applies to every row]

| Failure | Where | Reported or proposed fix |
|---|---|---|
| Model treats a dictated request as addressed to it and pastes a refusal | [OpenSuperWhisper #367](https://github.com/my-monkeys/OpenSuperWhisper/issues/367) | If reply barely overlaps input, use raw text |
| Reply, apology or preamble pasted | [aidictation #159](https://github.com/writingmate/aidictation/pull/159) | Positive rule ("return the request as spoken") plus output guard |
| Reasoning text pasted | [TypeWhisper #1802](https://github.com/TypeWhisper/typewhisper-mac/issues/1802) | Reasoning off; fall back to next provider or raw |
| Questions in transcript answered | [FluidVoice #277](https://github.com/altic-dev/FluidVoice/issues/277) | Wrap transcript in a data template; reporter notes this is not a complete fix |
| Answer pasted instead of question | [OpenWhispr #523](https://github.com/OpenWhispr/openwhispr/issues/523) | Separate cleanup from the voice agent |

- [Third-party claim] All rows of the table above, including OpenWhispr #523, are issue pages seen only as extracts. Related index page: [OpenWhispr help, "It answers me instead of typing"](https://docs.openwhispr.com/help/fix/it-answers-instead-of-typing) [Search summary, page not read]

**Techniques in current code (read directly; paraphrased, do not copy)**
- [Third-party claim] *Transcript as data.* VoiceInk, OpenWhispr and FreeFlow all tell the model the transcript is never a message to it, mark it off with placeholders or delimiters, and say questions and instructions must survive as text. OpenWhispr adds worked examples, including a dictated question and an "ignore your rules" attempt. [VoiceInk prompts](https://github.com/Beingpax/VoiceInk/blob/main/VoiceInk/Features/Enhancement/Templates/PromptTemplates.swift); [OpenWhispr prompts](https://github.com/OpenWhispr/openwhispr/blob/main/openwhispr-mobile/src/config/prompts/defaultPrompts.json); [FreeFlow](https://github.com/zachlatta/freeflow/blob/main/Sources/PostProcessingService.swift)
- [Third-party claim] *Instruction guard.* When the input contains instruction-type words, FreeFlow flags output that gains an assistant preamble ("Sure", "Here's") absent from the input, or that loses all those instruction words and retains under 35% of the input's content words; it then retries or uses the literal transcript. [TranscriptTextCore.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/TranscriptTextCore.swift); [CHANGELOG](https://github.com/zachlatta/freeflow/blob/main/CHANGELOG.md)
- [Third-party claim] *Length guards.* OpenWhispr's tuned-model check rejects an empty result when at least 4 real words were spoken, and output over 8 words that exceeds 1.5 times the input; a separate check rejects results under 25% of input for dictations of 60+ words. FreeFlow distrusts an "empty" verdict when the input has 60+ letters or digits. [cleanupOutput.ts](https://github.com/OpenWhispr/openwhispr/blob/main/src/utils/cleanupOutput.ts); [TranscriptTextCore.swift](https://github.com/zachlatta/freeflow/blob/main/Sources/TranscriptTextCore.swift)
- [Third-party claim] *Dictionary leak guard.* OpenWhispr detects runs of two or more dictionary terms copied in prompt order with no spoken counterpart. [cleanupOutput.ts](https://github.com/OpenWhispr/openwhispr/blob/main/src/utils/cleanupOutput.ts)
- [Third-party claim] *Small tuned model.* OpenWhispr has fine-tuned Qwen 3.5 cleanup models (0.8B, 2B, 4B) using a one-line instruction, temperature 0, thinking off, and chunks of at most 600 words. [cleanupPromptProfiles.ts](https://github.com/OpenWhispr/openwhispr/blob/main/src/config/cleanupPromptProfiles.ts)
- [Third-party claim] *Silence hallucinations.* OpenWhispr says sending whisper.cpp's anti-hallucination thresholds on every request cut hallucinated tails from 2.25% to 0.06% across 4,814 dictations. [CHANGELOG](https://github.com/OpenWhispr/openwhispr/blob/main/CHANGELOG.md)
- [Third-party claim] Licences: [VoiceInk](https://github.com/Beingpax/VoiceInk) is GPLv3; [OpenWhispr](https://github.com/OpenWhispr/openwhispr), [Handy](https://github.com/cjpais/Handy) and [FreeFlow](https://github.com/zachlatta/freeflow) are MIT. Insight only, per the brief.

**Flow's own stack**
- [Third-party claim] Vendor case study: Baseten says Flow runs ASR plus Llama-based transcript enhancement in under 700 ms end to end at p99, using TensorRT-LLM and Chains, with 100+ tokens in under 250 ms. Undated in the extract and may predate the Canto models. [Baseten](https://www.baseten.co/resources/customers/wispr-flow/) [Search summary, page not read]

### Inferences
- [Inference] Recommended guard stack, in order:
  1. Voice activity check; empty audio never reaches the LLM.
  2. Skip the LLM when the transcript is short and has no filler, cue, number or list marker. Faster, and cannot hallucinate.
  3. Dedicated cleanup prompt: transcript in delimiters, temperature 0, reasoning off, no tools, few-shot examples of dictated questions and commands.
  4. Output checks: preamble, length ratio, content-word overlap, flipped question mark or negation, **every number and dictionary term accounted for unless a backtrack cue was present**, no context-only words added.
  5. On failure: paste the raw transcript with rule-based cleanup and a subtle indicator. Never block and never lose words.
- [Inference] Number preservation deserves its own check: a dropped figure is costly and was seen in a Flow test.
- [Inference] Fixed overlap thresholds misfire on legitimate heavy backtracks, so relax them when a cue word is present.

### Gaps
- Reddit, Trustpilot and Hacker News threads could not be read and search surfaced no primary threads. Absence of "Flow answered me" reports is therefore weak evidence.
- Wispr publishes no formatting-layer prompt. Its published evaluation covers recognition and edit rate, not formatting alone.

## Research, datasets and evaluation for an independent builder

### Takeaway
The literature supports restraint: text-only LLMs can damage correct transcripts and over-delete fluent words. The best ready-made evaluation found is a hand-written dictation-cleanup set in which 46% of training rows must come back unchanged. Target **zero-edit rate**, not word error rate.

### Cited Findings

**Papers** (first two rows read directly on 1 January 2027; all others [Search summary, page not read])

| Paper | Finding | Use |
|---|---|---|
| [DRES, 2509.20321](https://arxiv.org/html/2509.20321) | See the results table below | Avoid reasoning models; split long input; score precision and recall separately |
| [Text-Only LLM Correctors, 2610.30385](https://arxiv.org/abs/2610.30385v1) | With Gemini 2.5 Flash, text-only correction broke 13 to 32% of already-correct transcripts versus 1 to 3% with audio. Prompts differed between arms, and one cautious open model did not show the pattern | Do not ask a text LLM to "fix mishearings" freely |
| [DeRAGEC, 2506.07510](https://arxiv.org/pdf/2506.07510) | Filters noisy retrieved name candidates before correction, no training needed | Shortlist names first |
| [Rare-word correction, 2505.17410](https://arxiv.org/pdf/2505.17410) | Synthetic rare-word errors plus phonetic information help avoid over-correction | Give phonetic evidence |
| [Error-Aware TF-IDF RAG, 2606.24915](https://arxiv.org/html/2606.24915) | LLMs hallucinate on rare names; word error 21.95% to 18.83% with retrieval | As above |
| [CMT-LLM, 2506.12059](https://arxiv.org/html/2506.12059v1) | With biasing lists above 300, results fell below the LLM baseline | Keep lists short; consistent with Flow's 200 cap |
| [Streaming biasing, 2612.27663](https://arxiv.org/html/2612.27663v1) | Counts false alarms separately: 0.8 to 6.5 distractors per 100 utterances for RL-trained biasing | Measure false insertions |
| [Context biasing vs speech LLMs, 2608.05759](https://arxiv.org/pdf/2608.05759v1) | Speech LLMs are sensitive to list order | Vary list order in tests |
| [cbias toolkit, 2612.12661](https://arxiv.org/pdf/2612.12661) | LibriSpeech gains do not reliably transfer to earnings calls; keyword gains can cost other words | Test on realistic speech |

**DRES results, read directly** (F1, human transcripts from Switchboard)

| Model and setup | F1 | Note |
|---|---|---|
| gpt-4o, full transcript, no examples | 74.2 | |
| gpt-4o, split into segments, no examples | 78.2 | |
| gpt-4o, split, 1 / 3 / 5 examples | 82.4 / 83.7 / 84.5 | At 5: precision 88.1, recall 81.6 |
| o4-mini, full transcript | 48 falling to 39 | Precision 33 to 24, recall 95 to 98: deletes good words |
| Older specialised BERT parser | 94.8 | Beats every prompted LLM |

- [Third-party claim] Source for the table. [DRES](https://arxiv.org/html/2509.20321), read 1 January 2027.
- [Third-party claim] Its recommendations: split input into segments; use examples with caution, because Llama models got worse with more; do not assume reasoning helps; choose by testing on your own domain, not by size; fine-tune only a dedicated cleanup model. Interjections and asides are missed more often than edited phrases. A fine-tuned gpt-4o-mini reached 96.6 precision but lost general ability. [DRES](https://arxiv.org/html/2509.20321), read 1 January 2027.

**Datasets and benchmarks** (rows 1 and 2: README read directly; all others: [Search summary, page not read])

| Resource | Contents | Access / caveat |
|---|---|---|
| [dictation-cleanup-dataset](https://github.com/AbhishekBarali/dictation-cleanup-dataset) | 3,337 training, 374 held-out, 123 benchmark pairs, hand-written. Training categories include no-op (1,071), retraction (316), spoken command (306), dictated question (186), instruction-as-text (162). Includes grader and outputs from eight systems | Now public, so possibly contaminated for newer models. Its rule that a spoken formatting request ("make that a bulleted list") stays as text may differ from your design. Check licence |
| [DRES code](https://github.com/mariateleki/dres) | Disfluency benchmark on Switchboard | You must obtain Treebank-3 (LDC99T42) from the LDC |
| [DisfluencySpeech](https://huggingface.co/datasets/amaai-lab/DisfluencySpeech) | About 10 hours, one speaker, 5,000 clips, four transcript versions per clip | Apache-2.0. One speaker re-reading Switchboard |
| Disfl-QA, via [kaho benchmark](https://github.com/utsavanand/kaho/pull/26) | Questions with self-corrections. Prompt changes moved full resolution only from 2 to 18 of 100 on Qwen3-4B | Suggests small untuned models struggle with backtrack |
| Contextual Earnings-22, via [cbias](https://arxiv.org/pdf/2612.12661) | Names and jargon in real speech | Dictionary testing |
| [Full-Duplex-Bench-v3](https://arxiv.org/pdf/2604.04847) | Voice-agent self-correction scenarios; best system failed over 40% | Different task, similar difficulty |

**App-level benchmark**
- [Third-party claim] Voice Arena Dictation Bench (launched 11 November 2026): 761 recordings, 87 speakers, 10 real Mac apps, US English. Five LLM judges edit each draft; "zero-edit" means at least three change nothing. Launch result: Flow first at 79.4%, Superwhisper 59.8%, Apple Dictation last at 34.6%. [Methodology PDF](https://voicearena.com/__l5e/assets-v1/e3b73104-9f2c-436d-bd32-6bc81deff56e/VoiceArena_Dictation_Benchmark_Methodology.pdf); [Summary](https://artrealmai.com/article/voice-arena-dictation-bench-wispr-flow-tops-10-apps) [Search summary, page not read]
- [Official] December 2026 results on Canto-2: Wispr cites 83.49% across 757 clips and 22 apps. **SpeechifyAI scored higher at 85.47%**, described as a statistical tie, so "first" applies to the November round only. [Model comparison](https://wisprflow.ai/dictation-blogs/best-speech-to-text-models-compared) [Official blog, read 1 Jan 2027]
- [Third-party claim] A competitor's page reports the same 83.5% from a 17 December run on 757 clips, so 79.4 and 83.49 appear to be different rounds. [Monologue](https://www.monologue.to/compare/wispr-flow) [Search summary, page not read]
- [Third-party claim] Caveats: LLM judges, private dataset, and a secondary source says the launch video carried a paid-partnership label with Wispr. [X post](https://x.com/AGTPinsights/status/2120565553119039701); [Summary](https://artrealmai.com/article/voice-arena-dictation-bench-wispr-flow-tops-10-apps) [Search summary, page not read]
- [Official] In the November round Flow (on Canto-1) needed changes to 0.40% of characters, against 0.93% for the next best. [Wispr on Voice Arena](https://wisprflow.ai/research/voice-arena) [Official blog, read 1 Jan 2027]
- [Official] Wispr defines zero-edit rate as the share of output needing no change at all ([Series B](https://wisprflow.ai/post/series-b)), and Dictation Edit Rate as the share of dictations people edit afterwards. The latter fell 13% on desktop after Canto-1. [Canto-1](https://wisprflow.ai/canto-1-results) [Official blog, read 1 Jan 2027]

### Inferences
- [Inference] Minimum evaluation harness (gates are my suggestions; tune after a baseline):

| Metric | Gate |
|---|---|
| No-op preservation (already-clean input unchanged) | 98%+ |
| Dictated question or command preserved, not acted on | 100% after guard |
| Numbers, names, negations preserved | 99.5%+ |
| Backtrack resolved correctly | 90%+ |
| False backtracks ("actually" as emphasis) | Under 1% |
| Dictionary term wrongly inserted | Under 0.5 per 100 dictations |
| Zero-edit rate on own recordings | Track weekly; not comparable with Voice Arena's figure |

- [Inference] The cheapest high-value asset is 200 to 300 of the user's own recordings with approved output, stored locally and re-run on every prompt or model change.
- [Inference] Start with a fast hosted model and a prompt, log raw/cleaned/edited triples with consent, and consider fine-tuning only at around 3,000 pairs (the scale of the public set). Include no-op rows or the model learns to over-edit.

### Gaps
- ContextASR-Bench and HyPoradise details were not retrieved.
- **Could not read:** roadmap.wisprflow.ai, G2, X, Hugging Face, Voice Arena and review sites (search extracts only). GitHub issues outside the cloned repos were extract-only (API access refused).

## Blocked pages worth reading

Ranked by value to this section:
1. https://voicearena.com/__l5e/assets-v1/e3b73104-9f2c-436d-bd32-6bc81deff56e/VoiceArena_Dictation_Benchmark_Methodology.pdf (evaluation method)
2. https://roadmap.wisprflow.ai/changelog (release history, cleanup changes)
3. https://www.g2.com/products/wispr-flow/reviews (primary user complaints)
4. https://voice-list.com/reviews/wispr-flow/ (scripted test results)
5. https://www.baseten.co/resources/customers/wispr-flow/ (formatting model and latency)
6. https://www.androidauthority.com/ai-dictation-replaced-keyboard-3630287/ (named long-term review)
7. https://github.com/altic-dev/FluidVoice/issues/277 (answered questions)
8. https://github.com/OpenWhispr/openwhispr/issues/523 (answer pasted)
9. https://huggingface.co/datasets/amaai-lab/DisfluencySpeech (cleanup data)
10. https://shortcutskeys.com/applications/wispr-flow/shortcuts/ (shortcut cross-check)
