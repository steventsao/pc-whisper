# PC Whisper

A privacy-first macOS dictation app. PC Whisper records your voice, transcribes it locally with Whisper, and can rewrite the result without putting a PC Whisper server between you and your chosen model provider.

Requires macOS 26+, Xcode 26+, and Homebrew.

```sh
brew install whisper-cpp xcodegen && ./scripts/build-app.sh && open dist/PCWhisper.app
```

On first launch, download the Whisper model and allow microphone access.

## Data boundary

- Microphone audio is always transcribed locally with `whisper.cpp`.
- Apple Intelligence keeps both audio and transcript on the Mac.
- OpenAI and Anthropic modes send the transcript directly from the app to that provider using your own API key.
- Self-hosted/custom mode talks directly to an OpenAI-compatible endpoint such as Ollama or LM Studio. Localhost may use HTTP; remote endpoints must use HTTPS.
- API keys are stored in the macOS Keychain.
- PC Whisper does not run an account, proxy, telemetry, or inference server.
- Rewriting does not collect screen contents, clipboard contents, active-app context, or prior dictation history.

The app shows the exact rewrite destination and outbound fields before you dictate. Model IDs remain editable so users control cost, latency, and provider compatibility.

This is the first step toward a fully open dictation stack. Context-aware completion should be added later as an explicit, inspectable permission with per-source controls rather than silent screen or clipboard capture.

MIT licensed.
