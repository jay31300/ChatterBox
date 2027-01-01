# ChatterBox

Voice dictation for the Mac. Hold a key, speak, let go, and tidy text appears where your cursor is.

Speech and clean-up run on your Mac by default. Nothing is sent anywhere unless you add a cloud key and switch it on.

**State:** early test build. See "What has been proven" before relying on it.

## Try it without building

1. On GitHub, open **Actions**, choose the latest green **mac** run, and download **ChatterBox-Probe** and **ChatterBox-app** from the bottom of the page. You need to be signed in to GitHub.
2. Unzip both and drag the apps to **Applications**.
3. Open **ChatterBox Probe** first. macOS will refuse, because this build is not signed by a registered developer. Go to **System Settings > Privacy & Security**, scroll down and press **Open Anyway**.
4. Follow the steps in its window, then press **Copy report**. This shows whether your version of macOS lets a dictation app hear its key and paste text.
5. Then open **ChatterBox** the same way and follow its set-up.

These test builds have no certificate, so macOS forgets their permissions each time you replace them with a newer one. If a permission looks on but does not work, remove the app from that list with the minus button and add it again.

## Build it yourself (keeps permissions between builds)

Needs Xcode 26 or later and an Apple Silicon Mac on macOS 15 or later.

1. Open Xcode once. In **Settings > Accounts**, add your Apple Account, then **Manage Certificates > + > Apple Development**. This is free.
2. In Terminal, inside this folder:

```sh
scripts/make-app.sh PermissionProbe chatterbox.probe "ChatterBox Probe"
LSUIELEMENT=1 scripts/make-app.sh ChatterBox chatterbox.app "ChatterBox"
```

The apps appear in `dist/`. Drag them to Applications before opening them.

## Where things are

| Folder | What it holds |
| --- | --- |
| `Sources/ChatterBoxCore` | Dictation session, key gestures, text rules, output check. No Apple-only code |
| `Sources/ChatterBoxMac` | Keys, microphone, pasting, permissions, the on-screen pill |
| `Sources/ChatterBoxSpeech` | Parakeet speech recognition through FluidAudio |
| `Sources/ChatterBoxLocal` | Clean-up models through llama.cpp |
| `Sources/ChatterBoxCloud` | Optional Deepgram, Cerebras, Groq and Ollama |
| `Sources/ChatterBoxStore` | Encrypted history, settings and keys |
| `Sources/ChatterBoxModels` | Checked model downloads |
| `Sources/ChatterBox` | The app: menu bar, set-up, settings, history |
| `Sources/PermissionProbe` | The permission test app |
| `eval/` | Clean-up quality test cases and scoring |
| `docs/` | Engineering requirements and working rules |

## Tests

- `swift test` on a Mac runs everything except the real-model tests.
- `scripts/linux-test.sh` runs the shared logic on Linux with Docker.
- GitHub Actions: **mac** builds and tests on macOS 26 and 27 and packages the apps; **models** downloads the real models and runs a recording through the whole path.
