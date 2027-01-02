# MockingJay

Voice dictation for the Mac. Hold a key, speak, let go, and tidy text appears where your cursor is.

Speech and clean-up run on your Mac by default. Nothing is sent anywhere unless you add a cloud key and switch it on.

**State:** early test build. See "What has been proven" before relying on it.

## Try it without building

1. On GitHub, open **Actions**, choose the latest green **mac** run, and download **MockingJay-Probe** and **MockingJay-app** from the bottom of the page. You need to be signed in to GitHub.
2. Unzip both and drag the apps to **Applications**.
3. Open **MockingJay Probe** first. macOS will refuse, because this build is not signed by a registered developer. Go to **System Settings > Privacy & Security**, scroll down and press **Open Anyway**.
4. Follow the steps in its window, then press **Copy report**. This shows whether your version of macOS lets a dictation app hear its key and paste text.
5. Then open **MockingJay** the same way and follow its set-up.

These test builds have no certificate, so macOS forgets their permissions each time you replace them with a newer one. If a permission looks on but does not work, remove the app from that list with the minus button and add it again.

## Build it yourself (keeps permissions between builds)

Needs Xcode 26 or later and an Apple Silicon Mac on macOS 15 or later.

1. Open Xcode once. In **Settings > Accounts**, add your Apple Account, then **Manage Certificates > + > Apple Development**. This is free.
2. In Terminal, inside this folder:

```sh
scripts/make-app.sh PermissionProbe mockingjay.probe "MockingJay Probe"
LSUIELEMENT=1 scripts/make-app.sh MockingJay mockingjay.app "MockingJay"
```

The apps appear in `dist/`. Drag them to Applications before opening them.

## Update it

Choose **Update MockingJay** in its menu. It gets the newest code, builds it, swaps the app and opens it again. You can keep dictating while it builds. The first update takes several minutes and later ones are quicker.

An installed version without that menu item needs this once, in Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/jay31300/ChatterBox/claude/bold-einstein-9h8bif/scripts/update-mac.sh | bash
```

- It needs the same Xcode set-up as above.
- It follows the `claude/bold-einstein-9h8bif` branch, and `main` once that contains the branch. Code that was never pushed to GitHub is not included.
- If the new version does not build, or its certificate would lose your permissions, the installed app is left alone. If it closes as soon as it opens, the previous one is put back.
- If macOS does not let Terminal replace the app, allow Terminal in **System Settings > Privacy & Security > App Management** and run it again.

## What has been proven

Checked on GitHub's Macs:

- It builds and its tests pass on macOS 26 and 27, and both apps open and stay running.
- A word corrected in TextEdit after a dictation is noticed, offered and, after a yes, saved to the dictionary.
- The app downloads its own models, recognises a recorded voice, saves encrypted history and hands over the text. That test uses a recording and a stand-in for the text field.

Not proven on a real Mac yet:

- App styles in your own Mail, chat apps and signed-in websites. The rules are tested, and a test page stands in for Gmail and WhatsApp in Chrome.
- Speed, the microphone, the dictation key, and pasting into other apps.
- The permission changes in macOS 27.3. GitHub's Macs are on an earlier version.
- Whether clean-up finishes within the time limit. In the hosted test it did not, so the app used its simple rules.

Clean-up quality, on the 159 public cases in `eval/`, after the app's own check:

| Model | Right | Serious mistakes |
| --- | --- | --- |
| Spokenly Cleanup 1 (default) | 132 | 6 |
| Gemma 4 E2B | 142 | 5 |

To set it up on a Mac with Claude Code, use `docs/start-here-on-mac.md`.

## Where things are

| Folder | What it holds |
| --- | --- |
| `Sources/MockingJayCore` | Dictation session, key gestures, text rules, output check. No Apple-only code |
| `Sources/MockingJayMac` | Keys, microphone, pasting, permissions, the on-screen pill |
| `Sources/MockingJaySpeech` | Parakeet speech recognition through FluidAudio |
| `Sources/MockingJayLocal` | Clean-up models through llama.cpp |
| `Sources/MockingJayCloud` | Optional Deepgram, Cerebras, Groq and Ollama |
| `Sources/MockingJayStore` | Encrypted history, settings and keys |
| `Sources/MockingJayModels` | Checked model downloads |
| `Sources/MockingJay` | The app: menu bar, set-up, settings, history |
| `Sources/PermissionProbe` | The permission test app |
| `eval/` | Clean-up quality test cases and scoring |
| `site/` | The landing page. Open `index.html` through any local web server |
| `docs/` | Engineering requirements and working rules |

## Tests

- `swift test` on a Mac runs everything except the real-model tests.
- `scripts/linux-test.sh` runs the shared logic on Linux with Docker.
- GitHub Actions: **mac** builds and tests on macOS 26 and 27 and packages the apps; **models** downloads the real models and runs a recording through the whole path.
