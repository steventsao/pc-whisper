# PC Whisper

A macOS app that records your voice with Whisper and rewrites "i dont like that idea at all" into "thank you" using Apple Intelligence or OpenRouter.

Requires macOS 26+, Xcode 26+, and Homebrew.

```sh
brew install whisper-cpp xcodegen && ./scripts/build-app.sh && open dist/PCWhisper.app
```

On first launch, download the Whisper model and allow microphone access. Audio is transcribed locally. Rewriting stays local with Apple Intelligence, or sends only the transcript to OpenRouter when you select it.

MIT licensed.
