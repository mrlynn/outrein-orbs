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
| Say hello to a bird | Press **Talk**, say only its name, and press **Done** |
| Move things | Drag the orb, or drag any part of the panel. They move together |
| Ask something | Click the orb, press **Talk**, and speak. Press **Done** to get an answer |
| Stop an answer, or the voice | Press **Stop** |
| Turn the voices off or on | Click the bird icon at the top of your screen, then **Mute Voices** or **Unmute Voices** |
| Use the menu | Click the small round bird icon at the top of your screen |

The menu has these choices:

- **Show Faces** opens the birds. It says **Hide Faces** while they are open.
- **Hide Orb** puts everything away. It then says **Show Orb**, which brings it back.
- **Move Orb** makes the orb follow your pointer. Click once to drop it.
- **Back to Corner** returns it to the bottom right.
- **Mute Voices** keeps the birds quiet. Answers still appear in the panel. Orbs remembers this choice.
- **Quit Orbs** closes the app.

The orb starts in the corner each time you open the app. Its glow is green at rest and amber while an answer is on the way.

## The first time you press Talk

Your Mac asks if Orbs may use the microphone. Click **Allow**. If you clicked Don't Allow by mistake, open System Settings, then Privacy & Security, then Microphone, and switch Orbs on.

Your voice is turned into words on this Mac. The app uses Apple's on-device recognizer, which has no online mode. If your language isn't available on the Mac, Orbs tells you and doesn't listen. Hiding the panel turns the microphone off, and what you were saying is dropped.

## The birds

| Bird | Job | Voice | If that isn't available |
|---|---|---|---|
| Pip | Everyday questions, planning, what to do next | Heart | Samantha |
| Wren | Writing and editing | Emma | Moira |
| Rook | Looking for problems in plans, ideas and code | George | Daniel |
| Scout | Explaining how things work | Puck | Karen |

The voices are [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), a small open model that runs on your Mac, so nothing you hear goes online. Outrein downloads it: in Outrein, open Settings, then General, and press **Get it** beside **Pip's natural voice**. It is already there on this Mac. If it's missing or fails, the birds use the Mac's own voices, which sound more robotic. Orbs uses about half a gigabyte of memory for the voice and frees it after ten quiet minutes.

Hiding the panel stops the voice, and the answer stays in the panel.

**If the wrong bird answers.** Short names are easy to mishear, and Rook is the hardest: your Mac may hear "Look" or "Well". Pause briefly after the name, or say "Hey Rook". The bird that was heard lights up while you talk. If your Mac keeps hearing the same wrong word, add that word to the bird's `soundsLike` list in `panel.html`. Clicking a bird always works.

Orbs only listens after you press Talk. It doesn't wait for a name in the background.

## How answers work

Orbs uses a chat model and a small program that come with Outrein, which must be in your Applications folder. Outrein itself doesn't have to be open.

- **Each bird is an Outrein assistant.** Wren, Rook and Scout follow the instructions they have in Outrein, plus the job above. Pip is plain Outrein with a job. Each has their own chat. If Outrein has no assistant with a bird's name, plain Outrein answers.
- **It stays on your Mac.** Orbs only uses model files that Outrein has downloaded to this Mac. It picks the largest one that fits comfortably in memory. If there isn't one, it says so and doesn't use the cloud.
- **It only talks.** It can't open files, search the web or use your other apps, so Scout can't look things up and Rook can't open your code from here.
- **It remembers the chat.** You can ask follow-up questions. After ten quiet minutes, or when you reopen Orbs, it starts a new chat.
- **Your questions are not saved.** Orbs remembers them only while it is open, and they no longer appear in Outrein's chat list. Outrein's own memory isn't used either.
- **Answers start quickly.** In testing the bird began speaking about 1 to 3 seconds after the question, or about 4 seconds if the model still had to load. Pressing Talk starts loading it, so it is usually ready by the time you finish speaking.
- **Ask for more thought when you need it.** To be quick, the birds answer without thinking first, so they can slip on tricky questions. Say "think hard about this" and the bird takes up to about half a minute before it answers.
- **It uses memory.** The model takes about 8 GB while loaded. After ten quiet minutes it lets go of that, and it takes about a second to come back.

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

## How it was built, one piece at a time

1. **The orb.** A Mac window is normally a box with a title bar. This one has no box, a clear background, and a setting that keeps it above other windows. Pip's portrait is painted on it, shaded to look like a glass ball. *Files: `OrbView.swift`, `OrbController.swift`*
2. **The panel.** This is a second clear window. The Mac supplies the glass, and a small built-in web page supplies everything on it. That page is `panel.html`. The app blocks the page from using the internet. *File: `PanelController.swift`*
3. **Dragging.** If the pointer moves more than a few dots while pressed, it is a drag. Otherwise it is a click. *File: `Windows.swift`*
4. **The menu bar icon.** Each menu choice calls the same code as clicking or dragging. *Files: `MenuBar.swift`, `CarryMode.swift`*
5. **The Talk button.** The page tells the app the button was pressed. The app passes microphone sound to the recognizer and sends the words back to the page. *File: `Listener.swift`*
6. **The answers.** When you press Done, the app gives your words to a model that is already loaded, and shows the reply as it arrives. *Files: `Assistant.swift`, `LocalServer.swift`, `Conversation.swift`*
7. **Voices, jobs and names.** The page tells the app each bird's voice, job and name. The app reads out each sentence as soon as it is complete, and checks whether your first word was a bird's name. *Files: `Speaker.swift`, `Birds.swift`*
8. **Natural voices.** The same small program turns each sentence into sound, and the app plays the sounds in order. While one sentence plays, the next is being made. The voice runs on the main processor, so it doesn't slow down the chat model on the graphics chip. *File: `NaturalVoice.swift`*

`main.swift` connects the pieces, `Info.plist` tells the Mac the app's name and why it wants the microphone, and `build.sh` turns it all into an app.
