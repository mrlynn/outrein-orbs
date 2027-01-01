# Outrein Orbs

A glowing orb that floats over your other windows. Click it to meet Outrein's birds, press Talk, and ask a question. A model that runs on your Mac answers, and the bird reads the answer out loud. It works by itself, and uses [Outrein](https://github.com/mrlynn/outrein) when you have it. In the app and in this guide it's called Orbs for short.

## Install it

You need a Mac with Apple silicon (M1 or newer), macOS 26, and 8 to 12 GB of free disk space. 16 GB of memory or more is best.

1. Open `Outrein-Orbs.dmg` and drag **Outrein Orbs** to **Applications**.
2. Open **Outrein Orbs**. The first time, the orb appears in the bottom right corner, and a setup window opens if something is missing. After that it comes back where you left it.
3. Press the button on each line that has one. A tick appears when it's done:

| Line | What happens |
|---|---|
| Answers and voices | If Outrein is ready, Orbs uses it. If not, Orbs suggests one model for your Mac and downloads it with the voices |
| Speech recognition | Most Macs have this already. If not, your Mac downloads it from Apple |
| Microphone | Your Mac asks if Outrein Orbs may use it |

You can pause the download, close the window, or quit. It goes on from where it stopped. **Set Up Orbs…** in Settings, on the Outrein pane, opens the window again.

## Use it

| To do this | Do this |
|---|---|
| Show or hide the birds | Click the orb |
| Call Orbs from any app | Press **⌃⇧Space**. The panel opens and the question field is ready. Press it again to put the panel away. This needs no extra permission. You can change the shortcut, or turn it off, in Settings |
| Choose who answers | Click a bird, or press **Talk** and start with its name: "Wren, help me write a thank you note" |
| Say hello to a bird | Press **Talk** and say only its name |
| Move things | Drag the orb, or drag any part of the panel. They move together. Orbs remembers the place |
| Ask something | Click the orb, press **Talk** once, and speak. The bird answers when you pause, then listens again |
| Type a question | Click the field that says **Ask, or press Talk**, type, and press **Return**. The same bird answers. You can mix typing and talking in one chat |
| Hear what waits for you | Ask "What needs me?", by voice or by typing. See [What needs me?](#what-needs-me) |
| Copy an answer | Press **Copy** beside a finished answer, then paste it into another app |
| Finish the chat | Say "thanks", or just say nothing |
| Stop an answer, or the voice | Press **Stop** |
| Put the panel away | Press **Escape**, or click the orb |
| Turn the voices off or on | Open **Settings…**, then **Voice**, and switch **Mute Voices** |
| Change other choices | Open **Settings…**, or press **⌘,** while Orbs is in front |
| Use the menu | Click the small round bird icon at the top of your screen |

The menu has these choices:

- **Show Faces** opens the birds. It says **Hide Faces** while they are open. The menu shows **⌃⇧Space** beside it, unless you chose another shortcut or turned it off. If another app already uses that shortcut, a quiet line in the menu says so, and Orbs still works.
- **Hide Orb** puts everything away. It then says **Show Orb**, which brings it back.
- **Move Orb** makes the orb follow your pointer. Click once to drop it. The place is remembered.
- **Back to Corner** returns it to the bottom right. That place is remembered too.
- **Settings…** opens the Settings window. The same window opens with **⌘,**.
- **About Outrein Orbs** shows the version you have.
- **Quit Orbs** closes the app.

Settings has four panes:

- **General.** The summon shortcut, using the same recorder as before: click the field and press a new shortcut, or press **Turn Off**. **Use Default** puts **⌃⇧Space** back. If the new shortcut cannot be used, Orbs keeps the previous one and says so quietly. This pane also shows where the orb is, with **Show Faces**, **Move Orb** and **Back to Corner**, and **Open at Login**.
- **Voice.** **Mute Voices** keeps the birds quiet. Answers still appear in the panel. **Hands-Free Chat** is on while the birds listen again by themselves. Without it, you press **Talk** and **Done** for each question. Each bird's current voice is listed. **Change Colors and Birds…** shows the file to edit. See below. Orbs remembers mute and hands-free.
- **Privacy.** What stays on this Mac, when the microphone is on, and **Show Chats in Outrein**. That switch is on while your chats with the birds are kept in Outrein, under Recents. Turn it off, and new chats are never saved. Chats already in Outrein stay there until you delete them. The next question starts a new chat. While Orbs is answering with its own engine, chats are never saved, and the pane says so.
- **Outrein.** Whether Orbs is connected, whether your Outrein or Orbs' own engine is answering, the model in use, and **Set Up Orbs…**.

Orbs remembers mute, hands-free chat, chat saving, the shortcut, and the orb's place. Choices from an earlier copy of Orbs are kept.

The first time you open Orbs, the orb starts in the corner. After you move it, it comes back to the same place, even after a restart. If that display is gone, it returns to the corner, and it stays on screen when displays change. Its glow is green at rest and amber while an answer is on the way.

**⌃⇧Space** calls Orbs from any app, including a full-screen one. It stays clear of Option-Space, Option-Shift-Space, Spotlight, Finder search, input-source keys, VoiceOver, and the screenshot shortcuts. It does not need Accessibility or Input Monitoring. The panel shows the shortcut, and the words still stay on this Mac.

## The first time you press Talk

Your Mac asks if Outrein Orbs may use the microphone. Click **Allow**. If you clicked Don't Allow by mistake, open System Settings, then Privacy & Security, then Microphone, and switch Outrein Orbs on.

Your voice is turned into words on this Mac. The app uses Apple's on-device recognizer, which has no online mode. If your language isn't available on the Mac, Orbs tells you and doesn't listen. Hiding the panel turns the microphone off, and what you were saying is dropped.

## Hands-free chat

Open the panel, press **Talk** once, and then just talk:

- When you pause for about a second and a half, the bird answers. You don't need to press **Done**, but you can.
- When the bird has finished speaking, it listens again. You can start with another bird's name to switch.
- To finish, say "thanks" or "that's all", or say nothing for about eight seconds. Hiding the panel or pressing **Stop** ends it straight away.

The microphone is only ever on after you press **Talk** or after a bird has spoken to you, and only while the panel is open. The panel says when it is listening, and your Mac shows its orange microphone dot. Other people's voices, or a television, can be taken for yours, so turn **Hands-Free Chat** off in Settings, on the Voice pane, when the room is noisy. If the voices are muted, the bird doesn't listen again.

You can type instead of talking, or type a follow-up after a spoken question. Typing while the panel is listening turns the microphone off and drops what was heard. After a typed question the bird does not start listening by itself: type the next question, or press **Talk**. Return sends the text. Empty text is not sent. Shift and Return starts a new line. The words go to the same model on this Mac as a spoken question, and nothing leaves the Mac. When Outrein is answering and **Show Chats in Outrein** is on, the chat is kept there, the same as a spoken one. That choice is in Settings, on the Privacy pane.

**Copy** appears beside an answer once it is complete. It copies the plain answer text and says **Copied** for a moment.

## What needs me?

Ask any bird "What needs me?" or "Is anything waiting for me?", and it tells you what waits across your assistants: Outrein itself, Claude Code, Codex, your pull requests, and everything else that Roost shows in Outrein. You hear how many things wait, for which assistant, and what the first three are called. Then you can ask "Which one is first?"

- It needs a version of Outrein that knows the question. An older one lets its model answer, and a model can't see what waits, so update Outrein if the answer makes no sense.
- Outrein's window can be open or closed. With it closed, only the tools you turned on in Roost are checked, at the moment you ask. If one doesn't answer, the bird says so.
- It has to be the whole question, with or without the bird's name. Inside a longer sentence, it's answered like any other.
- No model is involved. What an assistant is asking you isn't read out, only the name of the work. Answer it in that assistant, or in Roost.
- If you turned on pull requests in Roost, Outrein asks GitHub about them. Nothing else goes online.
- Without Outrein, the bird can't see your other assistants. An engine that knows the question says so.

## The birds

| Bird | Job | Voice | If that isn't available |
|---|---|---|---|
| Pip | Everyday questions, planning, what to do next | Heart | Samantha |
| Wren | Writing and editing | Emma | Moira |
| Rook | Looking for problems in plans, ideas and code | George | Daniel |
| Scout | Explaining how things work | Puck | Karen |

The voices are [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), a small open model that runs on your Mac, so nothing you hear goes online. Orbs' setup downloads it with the model. When Outrein answers, its copy is used: in Outrein, open Settings, then General, and press **Get it** beside **Pip's natural voice**. If it's missing or fails, the birds use the Mac's own voices, which sound more robotic. The voice takes about half a gigabyte of memory, which is freed after ten quiet minutes.

Hiding the panel stops the voice, and the answer stays in the panel.

**If the wrong bird answers.** Short names are easy to mishear, and Rook is the hardest: your Mac may hear "Look" or "Well". Pause briefly after the name, or say "Hey Rook". The bird that was heard lights up while you talk. If your Mac keeps hearing the same wrong word, add that word to the bird's `soundsLike` list in `panel.html`. Clicking a bird always works.

Orbs only listens after you press Talk or, in a hands-free chat, after a bird has answered you. It doesn't wait for a name in the background.

## How answers work

Orbs looks for something to answer each time it wakes up:

1. **Your Outrein,** if it's version 0.8.0 or newer, has been opened before, and has a model. It doesn't have to be open now. Each bird is an Outrein assistant: Wren, Rook and Scout follow the instructions they have there, plus the job in `panel.html`, and use the assistant's model or the one you last chatted with. Your chats appear in Outrein.
2. **Orbs' own engine,** if not. This is a copy of Outrein's engine inside the app, with one model:

| Your Mac | Model | Download with voices | Memory while in use |
|---|---|---|---|
| Less than 32 GB of memory | Qwen3.5 4B | 3.0 GB | About 5 GB |
| 32 GB or more | Gemma 4 12B, which writes better | 7.2 GB | About 10 GB |

Orbs picks the smaller one if the disk is short of space. The files are in `~/Library/Application Support/Outrein Orbs/engine`. Delete that folder to free the space. Without Outrein, chats are never saved.

- **It stays on your Mac.** Neither way ever uses a cloud model. The only downloads are the ones in the setup window.
- **It only talks.** It can't open files, search the web or use your other apps, so Scout can't look things up and Rook can't open your code from here. The one exception is [What needs me?](#what-needs-me), which Outrein answers itself.
- **It remembers the chat.** You can ask follow-up questions. After ten quiet minutes, or when you reopen Orbs, it starts a new chat.
- **Answers start quickly.** In testing the bird began speaking about 1 to 3 seconds after the question. Pressing Talk starts loading the model, which takes about 2 seconds, or up to about 20 the first time after your Mac starts.
- **Ask for more thought when you need it.** To be quick, the birds answer without thinking first, so they can slip on tricky questions. Say "think hard about this" and the bird takes up to about half a minute before it answers.
- **It gives the memory back.** After ten quiet minutes Orbs closes the connection, which frees all of it. If Outrein is open and using the same model, it is in memory twice.

## Change the colors, faces, voices and jobs

1. Choose **Change Colors and Birds…** in Settings, on the Voice pane. Finder shows a file called `panel.html`. Open it with a text editor, such as TextEdit.

   If TextEdit shows a finished page instead of code, open TextEdit's Settings, choose Open and Save, tick "Display HTML files as HTML code instead of formatted text", then open the file again.
2. Find **1. COLORS AND SIZES** or **2. WHO IS IN THE PANEL** and change a value. For example, change `binoculars` to `can` to give Scout a watering can. Colors come in pairs, for light mode and dark mode. Each bird's `voice` and `job` are here too, with a list of the voices you can choose. A changed job is used from that bird's next new chat.
3. Save with Command and S. If the panel is open, it changes within a second.

This is your own copy, in `~/Library/Application Support/Outrein Orbs`, so updating Orbs leaves it alone. Delete it to go back to the original look. If you build Orbs yourself, the `panel.html` beside `Outrein Orbs.app` is used instead. The `art` folder holds the drawings and the title font, copied from Outrein. The orb's picture is `art/orb.png`; its glow is set in `Sources/OrbView.swift`, which does need a rebuild.

The earlier robot look is saved as `panel-robots.html`.

## Build it yourself

You need Xcode's command line tools. This takes a few seconds, then restarts the app. If Outrein 0.8.1 or newer is in Applications, its engine is copied into Orbs.

To run the tests for typing, Copy, the shortcut, changing it, the remembered place, and Settings:

```bash
swift test
```

```bash
~/code/orbs/build.sh
```

To make the installer for other people, run `release.sh`. It signs `dist/Outrein-Orbs.dmg` and has Apple check it, and it never publishes anything. The top of the file says what to set up first. The words for the download page are in `release-notes.md`.

To try Orbs with another copy of Outrein, such as one you built yourself, quit Orbs and start it with that copy's program:

```bash
ORBS_OUTREIN=~/path/to/outrein "$HOME/code/orbs/Outrein Orbs.app/Contents/MacOS/Outrein Orbs"
```

## How it was built, one piece at a time

1. **The orb.** A Mac window is normally a box with a title bar. This one has no box, a clear background, and a setting that keeps it above other windows. Pip's portrait is painted on it, shaded to look like a glass ball. The place is stored as a screen and a corner offset. *Files: `OrbView.swift`, `OrbController.swift`, `OrbPlace.swift`*
2. **The panel.** This is a second clear window. The Mac supplies the glass, and a small built-in web page supplies everything on it. That page is `panel.html`. The app blocks the page from using the internet. *File: `PanelController.swift`*
3. **Dragging.** If the pointer moves more than a few dots while pressed, it is a drag. Otherwise it is a click. *File: `Windows.swift`*
4. **The menu bar icon.** Each menu choice calls the same code as clicking or dragging. **⌃⇧Space** is registered with the Mac as a global shortcut. **Settings…** holds the choices that used to fill the menu. *Files: `MenuBar.swift`, `CarryMode.swift`, `Shortcut.swift`, `ShortcutRecorder.swift`, `Settings.swift`, `SettingsWindow.swift`*
5. **The Talk button.** The page tells the app the button was pressed. The app passes microphone sound to the recognizer and sends the words back to the page. A typed question takes the same path, without the microphone. *Files: `Listener.swift`, `Conversation.swift`, `PanelInput.swift`*
6. **The answers.** When you finish speaking, the app sends your words to Outrein, or to its own copy of Outrein's engine, and shows the reply as it arrives. The two swap short messages through a private line that closes when either one stops. *Files: `Outrein.swift`, `Assistant.swift`, `Conversation.swift`*
7. **Voices, jobs and names.** The page tells the app each bird's voice, job and name. The app reads out each sentence as soon as it is complete, and checks whether your first word was a bird's name. *Files: `Speaker.swift`, `Birds.swift`*
8. **Natural voices.** Outrein turns each sentence into sound, and the app plays the sounds in order. While one sentence plays, the next is being made. The voice runs on the main processor, so it doesn't slow down the chat model on the graphics chip. *File: `NaturalVoice.swift`*
9. **The setup window.** It checks what is missing, suggests a model, and downloads it. Each file is checked against a known fingerprint before it is used. *Files: `Setup.swift`, `Engine.swift`*

10. **Settings.** A toolbar-tab window, like other Mac Settings windows, holds the choices. The app stays AppKit, and the panes are SwiftUI, the same way the setup window is built. Choices live in one typed store over the same `UserDefaults` keys as before. *Files: `Settings.swift`, `SettingsWindow.swift`*

`main.swift` connects the pieces, `Info.plist` tells the Mac the app's name and why it wants the microphone, and `build.sh` turns it all into an app.
