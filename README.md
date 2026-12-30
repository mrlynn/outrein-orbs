# Orbs

A glowing orb that floats over your other windows. Click it to meet Outrein's birds, press Talk, and ask a question. Outrein answers with a model that runs on your Mac, and the bird reads the answer out loud.

## Start it

1. Open the **Terminal** app: press Command and Space together, type `Terminal`, and press Return.
2. Copy this line, paste it into Terminal, and press Return:

   ```bash
   open ~/code/orbs/Orbs.app
   ```

The orb appears in the bottom right corner. You can also double-click **Orbs** in the `code/orbs` folder in Finder.

## Use it

| To do this | Do this |
|---|---|
| Show or hide the birds | Click the orb |
| Choose who answers | Click a bird, or press **Talk** and start with its name: "Wren, help me write a thank you note" |
| Say hello to a bird | Press **Talk** and say only its name |
| Move things | Drag the orb, or drag any part of the panel. They move together |
| Ask something | Click the orb, press **Talk** once, and speak. The bird answers when you pause, then listens again |
| Finish the chat | Say "thanks", or just say nothing |
| Stop an answer, or the voice | Press **Stop** |
| Turn the voices off or on | Click the bird icon at the top of your screen, then **Mute Voices** or **Unmute Voices** |
| Use the menu | Click the small round bird icon at the top of your screen |

The menu has these choices:

- **Show Faces** opens the birds. It says **Hide Faces** while they are open.
- **Hide Orb** puts everything away. It then says **Show Orb**, which brings it back.
- **Move Orb** makes the orb follow your pointer. Click once to drop it.
- **Back to Corner** returns it to the bottom right.
- **Mute Voices** keeps the birds quiet. Answers still appear in the panel. Orbs remembers this choice.
- **Hands-Free Chat** has a tick while the birds listen again by themselves. Without the tick, you press **Talk** and **Done** for each question. Orbs remembers this choice.
- **Show Chats in Outrein** has a tick while your chats with the birds are kept in Outrein, under Recents. Click it to remove the tick, and new chats are never saved. Chats already in Outrein stay there until you delete them. Orbs remembers this choice, and the next question starts a new chat.
- **Quit Orbs** closes the app.

The orb starts in the corner each time you open the app. Its glow is green at rest and amber while an answer is on the way.

## The first time you press Talk

Your Mac asks if Orbs may use the microphone. Click **Allow**. If you clicked Don't Allow by mistake, open System Settings, then Privacy & Security, then Microphone, and switch Orbs on.

Your voice is turned into words on this Mac. The app uses Apple's on-device recognizer, which has no online mode. If your language isn't available on the Mac, Orbs tells you and doesn't listen. Hiding the panel turns the microphone off, and what you were saying is dropped.

## Hands-free chat

Open the panel, press **Talk** once, and then just talk:

- When you pause for about a second and a half, the bird answers. You don't need to press **Done**, but you can.
- When the bird has finished speaking, it listens again. You can start with another bird's name to switch.
- To finish, say "thanks" or "that's all", or say nothing for about eight seconds. Hiding the panel or pressing **Stop** ends it straight away.

The microphone is only ever on after you press **Talk** or after a bird has spoken to you, and only while the panel is open. The panel says when it is listening, and your Mac shows its orange microphone dot. Other people's voices, or a television, can be taken for yours, so turn **Hands-Free Chat** off in the menu when the room is noisy. If the voices are muted, the bird doesn't listen again.

## The birds

| Bird | Job | Voice | If that isn't available |
|---|---|---|---|
| Pip | Everyday questions, planning, what to do next | Heart | Samantha |
| Wren | Writing and editing | Emma | Moira |
| Rook | Looking for problems in plans, ideas and code | George | Daniel |
| Scout | Explaining how things work | Puck | Karen |

The voices are [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), a small open model that runs on your Mac, so nothing you hear goes online. Outrein downloads it: in Outrein, open Settings, then General, and press **Get it** beside **Pip's natural voice**. If it's missing or fails, the birds use the Mac's own voices, which sound more robotic. The voice takes about half a gigabyte of memory, which is freed after ten quiet minutes.

Hiding the panel stops the voice, and the answer stays in the panel.

**If the wrong bird answers.** Short names are easy to mishear, and Rook is the hardest: your Mac may hear "Look" or "Well". Pause briefly after the name, or say "Hey Rook". The bird that was heard lights up while you talk. If your Mac keeps hearing the same wrong word, add that word to the bird's `soundsLike` list in `panel.html`. Clicking a bird always works.

Orbs only listens after you press Talk or, in a hands-free chat, after a bird has answered you. It doesn't wait for a name in the background.

## How answers work

Orbs asks Outrein, and Outrein answers with a model on your Mac. Outrein has to be installed, but it doesn't have to be open.

**You need an Outrein that has the companion connection.** Version 0.7.0 and older don't have it. If yours is too old, the bird tells you to update it. If your Mac has several copies of Outrein, Orbs uses the newest.

- **Each bird is an Outrein assistant.** Wren, Rook and Scout follow the instructions they have in Outrein, plus the job in `panel.html`. Pip is plain Outrein with a job. Each has their own chat. If Outrein has no assistant with a bird's name, plain Outrein answers.
- **It stays on your Mac.** Outrein never uses a cloud model for Orbs, even if an assistant is set to one. If there is no model on this Mac, the bird says so.
- **Outrein picks the model.** It uses the assistant's own, or else the one you last used in a chat, if it is on this Mac and small enough to be quick.
- **It only talks.** It can't open files, search the web or use your other apps, so Scout can't look things up and Rook can't open your code from here.
- **It remembers the chat.** You can ask follow-up questions. After ten quiet minutes, or when you reopen Orbs, it starts a new chat.
- **Your chats appear in Outrein,** unless you turn off **Show Chats in Outrein** in the menu. The line under each answer says which it was. Outrein's own memory isn't used either way.
- **Answers start quickly.** In testing the bird began speaking about 1 to 3 seconds after the question. Pressing Talk starts loading the model, which takes about 2 seconds, or up to about 20 the first time after your Mac starts.
- **Ask for more thought when you need it.** To be quick, the birds answer without thinking first, so they can slip on tricky questions. Say "think hard about this" and the bird takes up to about half a minute before it answers.
- **It uses memory.** The model takes about 8 GB while loaded. After ten quiet minutes Orbs closes the connection, which frees all of it. If Outrein is open and using the same model, it is in memory twice.

## Change the colors, faces, voices and jobs

1. Open the look in a text editor:

   ```bash
   open -e ~/code/orbs/panel.html
   ```

   If TextEdit shows a finished page instead of code, open TextEdit's Settings, choose Open and Save, tick "Display HTML files as HTML code instead of formatted text", then open the file again.
2. Find **1. COLORS AND SIZES** or **2. WHO IS IN THE PANEL** and change a value. For example, change `binoculars` to `can` to give Scout a watering can. Colors come in pairs, for light mode and dark mode. Each bird's `voice` and `job` are here too, with a list of the voices you can choose. A changed job is used from that bird's next new chat.
3. Save with Command and S. If the panel is open, it changes within a second.

Keep `panel.html` and the `art` folder next to Orbs. The `art` folder holds the drawings and the title font, copied from Outrein. The orb's picture is `art/orb.png`; its glow is set in `Sources/OrbView.swift`, which does need a rebuild.

The earlier robot look is saved as `panel-robots.html`.

## Rebuild it

You only need this after changing a file in `Sources`. It takes a few seconds, then restarts the app.

```bash
~/code/orbs/build.sh
```

To try Orbs with another copy of Outrein, such as one you built yourself, quit Orbs and start it with that copy's program:

```bash
ORBS_OUTREIN=~/path/to/outrein ~/code/orbs/Orbs.app/Contents/MacOS/Orbs
```

## How it was built, one piece at a time

1. **The orb.** A Mac window is normally a box with a title bar. This one has no box, a clear background, and a setting that keeps it above other windows. Pip's portrait is painted on it, shaded to look like a glass ball. *Files: `OrbView.swift`, `OrbController.swift`*
2. **The panel.** This is a second clear window. The Mac supplies the glass, and a small built-in web page supplies everything on it. That page is `panel.html`. The app blocks the page from using the internet. *File: `PanelController.swift`*
3. **Dragging.** If the pointer moves more than a few dots while pressed, it is a drag. Otherwise it is a click. *File: `Windows.swift`*
4. **The menu bar icon.** Each menu choice calls the same code as clicking or dragging. *Files: `MenuBar.swift`, `CarryMode.swift`*
5. **The Talk button.** The page tells the app the button was pressed. The app passes microphone sound to the recognizer and sends the words back to the page. *File: `Listener.swift`*
6. **The answers.** When you press Done, the app sends your words to Outrein and shows the reply as it arrives. The two swap short messages through a private line that closes when either one stops. *Files: `Outrein.swift`, `Assistant.swift`, `Conversation.swift`*
7. **Voices, jobs and names.** The page tells the app each bird's voice, job and name. The app reads out each sentence as soon as it is complete, and checks whether your first word was a bird's name. *Files: `Speaker.swift`, `Birds.swift`*
8. **Natural voices.** Outrein turns each sentence into sound, and the app plays the sounds in order. While one sentence plays, the next is being made. The voice runs on the main processor, so it doesn't slow down the chat model on the graphics chip. *File: `NaturalVoice.swift`*

`main.swift` connects the pieces, `Info.plist` tells the Mac the app's name and why it wants the microphone, and `build.sh` turns it all into an app.
