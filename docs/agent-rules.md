# Working rules for build sessions

1. The specification is `docs/MockingJay engineering requirements.md`. Background facts are in `research_notes/`.
2. Clean room: write our own code. Do not open or copy source from VoiceInk, FluidVoice, VocaPhone, VoiceTypr, Wispr Flow or any other dictation app. Public Apple, provider and library documentation is fine.
3. Swift 6 language mode, macOS 15 minimum, Apple Silicon. No force unwraps outside tests. No third-party packages without agreement.
4. Comments explain why, in one or two lines. UK English, no em-dashes.
5. Never log dictated text, audio, dictionary terms or keys.
6. Shared interfaces are `Sources/MockingJayCore/Providers.swift` and `Platform.swift`. Ask before changing them.
7. Test on Linux with `CB_SLOT=<name> scripts/linux-test.sh --filter <TestTarget>`. Mac-only targets are compiled by GitHub Actions.
