# MockingJay: start here on the Mac

Paste this whole page into a new Claude Code session on the Mac.

---

You are helping me get MockingJay, my own voice dictation app, running on this Mac for the first time. I hold a key, speak, let go, and tidy text should appear where my cursor is. It was built and tested on GitHub's Macs, but it has never run on this one.

- **Repository:** https://github.com/jay31300/ChatterBox (the app was renamed, the address was not)
- **Branch:** `claude/bold-einstein-9h8bif`. All the work is here. `main` is nearly empty.

Take me through the parts below **one step at a time**. Use plain language, give me one thing to do, and wait for my result. Do anything you can do yourself. I have to make the changes in System Settings and grant permissions.

## Where things stand

Already done, so do not repeat it:

- The app is built and its tests pass on GitHub's Macs, on macOS 26 and 27. An independent review was done and nearly all its findings are fixed.
- The full test passes: download the models, hear a 19-second recording, and hand over every word. An earlier run lost the ending because the test itself stopped too early.
- The clean-up models were compared on 159 test sentences. After the app's safety check, Spokenly Cleanup 1 got 132 right with 6 serious mistakes, and Gemma 4 E2B got 142 right with 5. **Spokenly is the default** because it needs about a quarter of the processing. This does not need running again here.

Still open:

- Whether clean-up finishes in time. On GitHub's shared Mac, without its graphics chip, the full test ran out of time and used the simple rules. A real Mac should be much quicker, but nobody has checked.
- Everything that needs a real Mac: speed, microphone, keys, permissions and pasting. That is what this session is for.

## Part 1: get your bearings (you)

1. Clone the repository if it is not on this Mac, and switch to the branch above. If there is already a copy, check for unsaved changes before you update it.
2. Read "Where things stand" below and `docs/agent-rules.md`. Only open the full specification, `docs/MockingJay engineering requirements.md`, when you need a detail.
3. Check that the newest **mac** and **models** runs under Actions passed for this branch. If **models** failed, tell me before I install the main app.
4. Check the Mac: macOS version (the exact number matters, such as 27.3), chip, memory, free disk space, and whether Xcode is installed.

## Part 2: the permission test (me, with your help)

Do this before the main app. Dictation cannot work unless macOS lets an app notice its key and paste text, and macOS 27.3 changed those permissions.

1. Open the newest green **mac** run in the browser, signed in to GitHub, and download **MockingJay-Probe** from the bottom of the page.
2. Unzip it and drag the app to **Applications**.
3. Open it. macOS will refuse, because it has no developer signature. Go to **System Settings > Privacy & Security**, scroll down and press **Open Anyway**.
4. Work down its window. Allow the microphone, turn on the permissions it lists, try the keys in another app, then run the typing tests. Use an **empty document**, never a chat that could be sent.
5. If macOS offers "Choose Apps", note it. That choice looks right but is expected to stop the key and the paste from working.
6. Press **Copy report** and paste it into this session.

Then you: explain what the report means, and say whether the main app should work. If a permission blocks it, work out the fix before going on.

## Part 3: install MockingJay

**Use the version we build here**, because macOS then remembers its permissions between updates. The downloaded one loses them every time it is replaced.

1. Xcode 26 or later is needed. If it is missing, I install it from the App Store. It is a big download, so check the disk space first.
2. I open Xcode once, then go to **Settings > Accounts**, add my Apple Account, and choose **Manage Certificates > + > Apple Development**. This is free.
3. You run this in the repository folder:

   ```sh
   LSUIELEMENT=1 scripts/make-app.sh MockingJay mockingjay.app "MockingJay"
   ```

   It should end by saying it was signed with an Apple Development certificate. The app is in `dist/`.
4. I drag it to **Applications**, open it and follow its set-up: microphone, permissions, key, models, practice.

If Xcode is a problem, download **MockingJay-app** from the same GitHub page instead and open it the same way as the probe.

MockingJay lives in the **menu bar**, not the Dock. Leave every cloud option off for now.

## Part 4: try it for real

Time a few of these and keep a simple table: app, what I said, what appeared, roughly how long it took, and whether it landed in the right place.

1. A short sentence in Notes.
2. "Let's meet at two, actually three, tomorrow afternoon." It should keep only three.
3. Something with names, a date and a dollar amount.
4. About 20 seconds of speech. **Check the last sentence is there.**
5. An email, a chat app (do not send), a browser text box and a code editor.
6. A very quick tap of the key, which should do nothing.
7. Copy some text, dictate, then paste. The copied text should still be on the clipboard.
8. The internet off, which should still work.

The target is text within about 1.5 seconds of letting go. Nobody has measured it on a real Mac. If it is slow, find out which part is slow before changing anything. Then compare the two clean-up models in Settings, and clean-up switched off, and say whether Gemma is quick enough to use here.

## Part 5: fix what we find

1. List the problems with the worst first, and recommend what to fix.
2. Fix them on the same branch. Run `swift test` before each push.
3. Once a fix is pushed, I choose **Update MockingJay** in its menu and try again. See "Update it" in `README.md`.

## Rules

- Do not merge to `main`, open a pull request, force-push, or change who can see the repository unless I ask.
- The repository is **public**. Never commit my dictations, recordings, keys, name or anything else personal. The probe report lists app names, so keep it out too.
- Every commit and pull request shows me as the author. Use my GitHub private (noreply) email, and do not add a line naming Claude as co-author.
- Follow the clean-room rule in `docs/agent-rules.md`: no code from other dictation apps.
- Say plainly what is proven and what is a guess.

Start with Part 1 now.
