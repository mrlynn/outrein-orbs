# Plan: a supported connection between Orbs and Outrein

Status: decided on 30 December 2026. The first piece, asking questions, is being built in Outrein. This describes Orbs as of 30 December 2026 and Outrein's `main` branch at 0.7.0.

## In short

Outrein gets one new command, `outrein companion`. Orbs starts it, sends it questions, and gets back text and sound. Orbs then stops looking inside Outrein's folders and running Outrein's engine itself.

## The problem

Orbs works today because it knows things that Outrein never promised to keep:

| Orbs relies on | Breaks when |
| --- | --- |
| Outrein being in `/Applications` | Someone keeps it elsewhere |
| `llama-server` inside Outrein's app | The engine is renamed, moved or replaced |
| Model files in Outrein's `llm/models` folder | The folder layout changes |
| Kokoro's two exact file names | The voice is updated |
| The engine's own options and its `/tts` address | llama.cpp changes them |

Orbs also loads its own copy of the chat model. With Outrein open, the same model can be in memory twice, at about 8 GB each for Gemma 4 12B.

## The proposal

Orbs finds Outrein by its app id, `com.outrein.app`, then runs `outrein companion` and keeps it open. They talk through the command's input and output, one JSON message per line, the way `--jsonl` already works.

Why a command and not a local web address:

- There is no port to open and no password to share. Other programs can't join in.
- When Orbs quits or crashes, the input closes and the command stops.
- Outrein already runs its other commands from the same program, so the connection always matches the installed version.

### Messages

Orbs sends:

| Message | Meaning |
| --- | --- |
| `hello` | The version of this connection that Orbs speaks |
| `list` | Which assistants are there, and which local model would answer? (Voices join with `say`.) |
| `warm` | Load the model and the voice, because someone started talking |
| `ask` | A question for one assistant, with the bird's job, and whether to think first |
| `say` | Turn this sentence into sound |
| `stop` | Stop one answer or one sound |

Outrein sends `hello`, `ready`, `text`, `sound`, `done` and `problem`. A `problem` has a fixed code, such as `no-model` or `no-voice`, so Orbs can say what to do next.

An example:

```json
{"id":1,"type":"hello","version":1}
{"id":1,"type":"hello","version":1,"outrein":"0.8.0"}
{"id":2,"type":"ask","assistant":"Wren","job":"Help write and edit text.","text":"Fix this sentence...","think":false}
{"id":2,"type":"text","text":"Tom and I are "}
{"id":2,"type":"done"}
```

Within version 1, messages may gain fields but never lose or change them. If the versions don't match, Orbs says which app to update.

### Rules Outrein enforces

- **Only models on this Mac.** The command never uses a cloud model, even if an assistant is set to one. Orbs has no way to ask for one.
- **Talk only.** No files, tools, web or connected apps, and no approvals. A spoken "yes" can't approve anything, as in Talk with Pip.
- **No microphone.** Orbs listens with Apple's on-device recognizer and sends only the words.
- **Saving is up to you.** Chats with the birds show up in Outrein. A switch in Orbs turns that off, and then a chat never touches the disk.

## Sharing one model

This comes second, because the command is useful without it.

1. **At first,** the command runs an engine of its own, as Orbs does now. Outrein has a setting for a second engine beside the app's (`OUTREIN_SIDE_ENGINE`).
2. **Then,** if Outrein is open, the command passes questions to it through a private file socket in Outrein's data folder, and the app's loaded model answers. If Outrein is closed, step 1 still applies.

Orbs' messages stay the same in both steps. Two things need care:

- The engine answers one question at a time, so a bird has to wait while Outrein is busy.
- It also holds one model at a time, so the birds should use the model that is already loaded when it is a local chat model. Otherwise each app would keep unloading the other's.

## The work, in order

| # | Where | What | Done when |
| --- | --- | --- | --- |
| 1 | Outrein | `outrein companion` with `hello`, `list`, `warm`, `ask` and `stop` | Tests cover each message, a cloud assistant is refused a cloud model, and the command stops when its input closes |
| 2 | Outrein | `say`, with the natural voice | A sentence comes back as sound, and `no-voice` when Kokoro isn't there |
| 3 | Orbs | Use the command, and remove the code that looks inside Outrein | Speaking still starts within about 3 seconds, and no Outrein path is left in the code |
| 4 | Orbs | First-time setup | Clear steps when Outrein, a model or the voice is missing or too old, tried on a second Mac |
| 5 | Outrein | Share the app's loaded model | With both open, the chat model is in memory once |
| 6 | Orbs | Signed and notarized download, updates, Homebrew | It opens on a clean Mac with no warning |
| 7 | Outrein | **Add Orbs** in Settings, and a docs page | It opens the Orbs download, and says Orbs needs macOS 26 |

Each row is one pull request or a few small ones. Orbs keeps working as it does now until row 3 is ready.

## Who can use it

- **macOS 26 or later.** Orbs uses its glass look and its speech recognizer. Outrein itself supports macOS 13.
- **Apple Silicon only at first.** That is all Orbs has been tried on.
- **Smaller Macs need testing.** Orbs has only run with 48 GB of memory. On less, it would pick a smaller model, and in one quick test Qwen3.5 4B got a simple puzzle wrong.
- **English voices only.** Kokoro in Outrein speaks English. Other languages would use the Mac's voices.

## What Michael decided

1. **Chats with the birds appear in Outrein.** Orbs gets a switch to turn that off.
2. **The command ships in the release after the next one.** The next one brings the natural voice, which Orbs needs anyway.
3. **Orbs is the quick helper.** You talk to it over any app, for things that take under a minute and need only talking. Talk with Pip is for longer conversations inside Outrein, and for anything that needs your files, your apps or your yes. Birds that discuss an idea together may come later.
