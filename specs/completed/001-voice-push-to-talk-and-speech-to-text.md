# 001: Voice push-to-talk and speech-to-text

| Field | Value |
|---|---|
| Status | Completed |
| Platforms | All (brain); macOS app; `freedive run --voice` on macOS and Windows |
| Inventory IDs | VOI-01, VOI-02, VOI-03, VOI-04, VOI-05, VOI-06, VOI-07, VOI-08, VOI-09, VOI-10, VOI-11, VOI-12, VOI-13, CLI-04, CLI-13, MAC-23, MAC-38, MAC-39, MAC-40 |
| Related specs | 002-live-full-duplex-voice, 005-decider-fast-decision-model, 010-providers-and-model-selection, 012-brain-server-protocol-and-owner-token, 015-macos-onboarding, 016-macos-settings-and-popover |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

The user holds a shortcut (default ⌃Space) and speaks. The client streams 24 kHz mono PCM16 to the brain. The brain detects the utterance with an energy VAD, transcribes it with the configured speech-to-text (STT) backend, checks that the speech is addressed to the agent, and starts a task. STT can be hosted, a loopback whisper.cpp server, or an on-device ONNX model. Replies can be spoken back (`say` lines) by the client. The CLI offers the same pipeline through `freedive run --voice` / `--voice-file`.

## 2. Business requirements

- BR-1: Talking must be as fast as typing a request; work starts before the user finishes talking where possible.
- BR-2: Users can keep their voice on their own computer (loopback whisper or on-device model).
- BR-3: The microphone is open only while the user holds the talk shortcut (push-to-talk).
- BR-4: Silence, coughs and background talk never start a task.
- BR-5: Failures (no key, no server, broken microphone) are reported plainly and once, and listening continues.

## 3. Functional requirements

| ID | Requirement | Source | Inventory ID |
|---|---|---|---|
| FR-1 | Audio sources: paced or fast 16-bit WAV files, live microphone (`voice` extra), PCM16 resampling; incomplete PCM or WAV frames are rejected | `audio/sources.py` | VOI-01 |
| FR-2 | Energy VAD: adaptive noise floor (`margin_db` 12, `min_db` -45), opens after 90 ms of speech, closes after `hangover_ms` 500 ms of silence, steady-noise escape after 750 ms (`noise_escape_db` 10, `noise_steady_db` 6), max utterance 20 s | `audio/vad.py` (`EnergyVAD`) | VOI-02 |
| FR-3 | Voice pipeline emits partial transcripts and an "addressed to agent" decision, so the task can start before the utterance ends; a cancelled or late partial cannot start a request | `audio/voice.py` | VOI-03 |
| FR-4 | Early transcription in the end-of-speech pause: `stt_early` = `auto`/`on`/`off`; `auto` is on only when speech stays on this computer; speaking again discards the early transcript; a failed early run falls back to the full transcription | `audio/early.py` | VOI-04 |
| FR-5 | Utterance checks: silence is never transcribed; non-speech tags (noise, cough) are dropped; stop words stop a running task | `audio/utterance.py`, `audio/voice.py` | VOI-05 |
| FR-6 | STT specs from `make_stt`: `openai:`, `groq:`, `openai-compatible:`, `gemini:`, `deepseek:asr`, `whisper-local[:model]`, on-device specs, `off`, `fake:`; unknown spec raises | `audio/stt.py` (`make_stt`) | VOI-06 |
| FR-7 | `whisper-local`: loopback URL only (default `http://127.0.0.1:8178/v1`), no redirects, no proxy, no key; the cleartext override never lets it leave the computer; Live is refused while voice stays local (`voice_stays_local`) | `audio/stt.py` (`LocalWhisper`, `loopback_url`, `voice_stays_local`) | VOI-07 |
| FR-8 | On-device models `parakeet:v3` (default), `canary:180m-flash`, `whisper:small`, `whisper:turbo` through ONNX Runtime; downloaded once from Hugging Face at a pinned revision, each file SHA-256 checked; reuses a verified copy from Handy's model folder on macOS; preloaded at `serve` | `audio/local_speech.py` (`MODELS`, `DEFAULT`) | VOI-08 |
| FR-9 | Spoken language `stt_language` / `--stt-language` (ISO 639-1 such as `es`, `pt-BR`, or `auto`) is normalized, sent to STT and named in the planner prompt; commands stay English | `audio/stt.py` (`normalize_language`), `brain/prompt.py` | VOI-09 |
| FR-10 | Push-to-talk over the session: binary `audio_in` frames (kind 2), `input.audio.end` starts transcription; at most 120 s buffered; `audio_busy`, `audio_empty`, `audio` errors; a stop cancels the planner first; stale audio cannot start a task; speech fallback to a downloaded on-device model or `speech_fallback: true` so the app may transcribe | `server/session.py` | VOI-10 |
| FR-11 | Missing STT key: keeps listening, reports each failure once, points to `--stt`/`--decider`; `run --voice` refuses before recording when the cloud STT key is missing | `audio/stt.py` (`missing_key`), `cli.py` | VOI-11 |
| FR-12 | Spoken replies: `say "..."` lines are sent to the client as `say` events; the `voice.out` capability marks a client that speaks; TTS runs in the client | `commands.py`, `app/Sources/FreediveClient/Speech.swift` | VOI-12 |
| FR-13 | A microphone failure is reported once before retrying; listening continues | `audio/voice.py`, `audio/sources.py` | VOI-13 |
| FR-14 | `freedive run --voice` / `--voice-file WAV` with `--stt`, `--stt-language`; exit 3 when transcription or a decision failed before an accepted request, exit 1 for silence or background speech alone; a blank `--voice-file` path exits 2 | `cli.py` (`_voice_start`) | CLI-04 |
| FR-15 | `freedive speech-model install/status/remove [model]` with line output the app parses (`progress 0.42`, `ready`, `error <why>`, `missing`, `unavailable`, `needs-runtime`); SIGTERM cancels and deletes the partial file | `cli.py` (`cmd_speech_model`) | CLI-13 |
| FR-16 | Mac global talk hotkey: hold to listen, release to stop; microphone open only while held; holding also silences spoken replies; default ⌃Space, moved once to ⌃⇧Space when ⌃Space switches input sources | `app/Sources/FreediveApp/main.swift` (`Hotkey`), `FreediveClient/Audio.swift`, `FreediveCore/Shortcuts.swift` | MAC-23 |
| FR-17 | Mac microphone capture at the hardware rate converted to 24 kHz mono, 40 ms chunks; device choice (`companion.microphoneUID`); discrete mics keep the first input channel; Apple on-device speech fallback (only when the brain asked, only on-device) | `FreediveClient/Audio.swift`, `FreediveClient/OnDeviceSpeech.swift` | MAC-38 |
| FR-18 | Mac speech model download and install state, driven through the brain's `speech-model` command: nothing downloads until picked, progress, cancel, hash mismatch is a retryable failure | `FreediveCore/SpeechInstall.swift`, `FreediveApp/SpeechModel.swift` | MAC-39 |
| FR-19 | Mac spoken replies with the system voice or the OpenAI voice (`voiceEngine` `system`/`openai`; cloud only with a saved OpenAI key) | `FreediveClient/Speech.swift` | MAC-40 |
| FR-20 | A "no audio" watch warns once when push-to-talk or Live delivers no PCM and clears on recovery; it never answers a pending confirmation | `FreediveApp/AppState.swift` | MAC-23 |

## 4. Non-functional requirements

| Item | Requirement |
|---|---|
| Latency | Partial transcripts and the addressed decision start work before end of speech (FR-3); early STT runs in the 500 ms hangover (FR-4) |
| Audio format | Wire PCM16 little endian, 24 kHz mono; odd byte counts invalid; brain STT input 16 kHz |
| Limits | Push-to-talk buffer 120 s; VAD utterance 20 s; DeepSeek STT refuses audio over its cap before sending |
| Offline tests | All tests use fixture WAVs (`tests/fixtures/voice/`), fake STT and mocked HTTP; no network, no real microphone |
| Error text | Short failure reasons; never the provider response body, the key or the local server's full address |

## 5. User journeys

1. Mac push-to-talk: hold ⌃Space → orange dot and "Listening" → speak "scroll down" → release → brain transcribes → task starts → reply spoken if `voiceOn`.
2. Local voice: Settings > Voice "Voice stays on this Mac" or pick an on-device model → brain restarts → speech never leaves the Mac; Live toggle refused.
3. CLI: `freedive run --voice-file request.wav --stt parakeet:v3` → dry-run plan printed; silent WAV exits 1.
4. Missing key: `freedive run --voice` with `openai:` STT and no `OPENAI_API_KEY` → refused before recording with advice to set `--stt`.
5. Model install: Settings > Voice > Download Parakeet v3 → "Downloading N%" → "Use" → "In use".

## 6. UI requirements

- Popover mic button: accessibility label "Talk" / "Stop listening"; tooltip names the talk shortcut; talk hint "Hold [keycap] to talk from any app".
- Settings > Voice: microphone picker ("System default", device list, "Not connected (system default)"); read-only format "24 kHz mono, 40 ms chunks"; "Voice stays on this Mac"; Language picker; "Understand speech with"; Models on this Mac (Download, progress, Cancel, Remove, "In use"); Spoken replies ("Speak replies", engine "On this Mac" / "OpenAI (cloud)", voice, rate, **Play a test reply**).
- Companion notices: "No microphone audio", "Microphone stopped: no sound", "Microphone unavailable".
- Onboarding voice page: see 015.

## 7. API requirements

- CLI: `freedive run --voice | --voice-file WAV [--stt SPEC] [--stt-language CODE]`; exit codes 0/1/2/3/130 per `docs/features/cli-reference.md`.
- CLI: `freedive speech-model {install,status,remove} [parakeet:v3|canary:180m-flash|whisper:small|whisper:turbo]`.
- Wire: binary media kind 2 `audio_in`; `input.audio.end`; `input.text.append` with `spoken: true` (app's on-device transcript; a stop word stops; cannot combine with `replay`); `error` codes `audio`, `audio_busy`, `audio_empty` (with `speech_fallback`); `say {text}`; `session.created.voice_local`, `session.created.stt`.
- Config/env: `stt` (built-in `openai:gpt-4o-mini-transcribe`), `stt_language`, `stt_early`; `FREEDIVE_STT`, `FREEDIVE_STT_LANGUAGE`, `FREEDIVE_STT_EARLY`; base URLs from `[base_urls]` or `FREEDIVE_<VENDOR>_BASE_URL` (dashes become underscores, so `FREEDIVE_WHISPER_LOCAL_BASE_URL`; default `http://127.0.0.1:8178/v1`).

## 8. Data requirements

- On-device models stored under the brain data folder; partial files deleted on failure or cancel; a model is "ready" only after every file's SHA-256 matches.
- UserDefaults: `voiceLocal`, `voiceLanguage`, `speechModel`, `voiceOn`, `voiceEngine`, `voiceName`, `voiceRate`, `companion.microphoneUID`, `talkMovedOffControlSpace`.
- Audio is never written to disk by the brain; invalid PCM never replaces an existing WAV (test helper path).

## 9. Security requirements

- SEC-1: `whisper-local` traffic stays on loopback; redirects refused; no key sent.
- SEC-2: The on-device path installs no Python packages at runtime; downloads only pinned revisions with SHA-256 verification.
- SEC-3: Apple on-device fallback never sends audio to a server (`requiresOnDeviceRecognition`).
- SEC-4: STT errors pass through redaction; never carry the key or the response body.
- SEC-5: Microphone is opened only while the talk shortcut is held (or Live is on).

## 10. Acceptance criteria

| ID | Criterion | Covers FR |
|---|---|---|
| AC-1 | Incomplete PCM16 or WAV data is rejected; resampling keeps sample prefixes | FR-1 |
| AC-2 | VAD finds one utterance in a spoken fixture; silence ends after the hangover; a fan after speech ends the utterance; softer speech is not taken for noise | FR-2 |
| AC-3 | The pipeline acts before the utterance ends; a cancelled or late partial cannot start a request | FR-3 |
| AC-4 | A pause then release uses the early transcript; speaking again discards it; `auto` is on only when speech stays local; an unknown setting is a config error | FR-4 |
| AC-5 | Silence is not speech; noise tags are not a request; stop words are recognized | FR-5 |
| AC-6 | Each hosted STT backend (OpenAI language field, Gemini, OpenAI-compatible with and without key, DeepSeek with cap) builds the right request against a mocked server | FR-6 |
| AC-7 | `whisper-local` URL must be loopback; redirects refused; no key sent; cleartext override cannot move it off the computer | FR-7 |
| AC-8 | Live mode is refused while voice stays local and the refusal names the speech model | FR-7 |
| AC-9 | Install downloads a pinned revision with progress; a wrong download never looks installed; a verified copy is reused; local speech needs no key | FR-8 |
| AC-10 | Language codes normalize and junk is rejected; the planner prompt names the language and keeps commands English | FR-9 |
| AC-11 | A quick tap without audio is not `bad_event`; talking while transcribing reports busy without leaking audio; stop cancels the planner first; a late partial cannot emit an intent after final | FR-10 |
| AC-12 | Speech fallback: the configured STT comes first, a downloaded model answers when it fails, otherwise the app is told it may use its own; silence never asks for a fallback | FR-10 |
| AC-13 | Cloud STT without a key is reported missing and `--voice` refuses before recording; keyless backends never miss a key | FR-11 |
| AC-14 | The macOS client renders a `say` reply with the on-device voice | FR-12, FR-19 |
| AC-15 | A microphone failure is reported before retry and listening continues | FR-13 |
| AC-16 | A `--voice-file` with failed transcriptions reports a failure (exit 3 path) and silent WAV is no utterance; a later working utterance still runs the task | FR-14 |
| AC-17 | `speech-model` command prints the parseable lines; remove does not claim success if files remain; an absent model is a success | FR-15 |
| AC-18 | Talk shortcut defaults: ⌃Space kept with one keyboard, moved once to ⌃⇧Space with several input sources | FR-16 |
| AC-19 | Mic tap uses the input hardware format and converts to 24 kHz mono; a discrete mic keeps the first channel | FR-17 |
| AC-20 | Apple on-device fallback runs only when the brain asked and only on-device; locale follows `voiceLanguage` | FR-17 |
| AC-21 | App speech install: nothing downloads until picked; progress then ready; hash mismatch fails and can be retried; cancel leaves the model missing | FR-18 |
| AC-22 | The no-audio watch warns once, recovers when audio returns, and never answers a pending confirmation | FR-20 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | tests/test_wav_truncation.py; tests/test_audio_resample.py | `test_read_wav_rejects_missing_pcm_bytes`, `test_read_wav_rejects_an_incomplete_final_frame`; `test_downsample_pcm16_prefixes`, `test_downsample_rejects_incomplete_pcm16` | Python |
| AC-2 | tests/test_audio_cli.py; tests/test_vad_noise_escape.py; tests/test_vad_empty_frame.py | `test_vad_finds_one_utterance`; `test_silence_still_ends_after_the_hangover`, `test_a_fan_after_speech_ends_the_utterance`, `test_softer_speech_is_not_taken_for_noise`; `test_empty_frame_does_not_reset_speech_onset_or_repeat_partial` | Python |
| AC-3 | tests/test_audio_cli.py; tests/test_voice_partial_cancel.py | `test_voice_pipeline_acts_before_utterance_ends`, `test_voice_pipeline_ignores_background_talk`; `test_cancelled_partial_cannot_start_a_request` | Python |
| AC-4 | tests/test_early_stt.py | `test_pause_then_release_uses_the_early_transcript`, `test_speaking_again_after_the_pause_discards_the_early_transcript`, `test_auto_is_on_only_when_speech_stays_on_this_computer`, `test_an_unknown_setting_is_a_config_error_naming_the_choices` | Python |
| AC-5 | tests/test_voice_e2e.py | `test_silence_is_not_speech_but_a_cough_and_a_word_are`, `test_noise_tags_are_not_a_request`, `test_stop_words`, `test_not_stop_words` | Python |
| AC-6 | tests/test_audio_cli.py | `test_openai_transcription_language`, `test_gemini_stt_mocked`, `test_openai_compatible_stt_works_without_a_key`, `test_openai_compatible_stt_sends_a_key_when_set`, `test_deepseek_stt_mocked`, `test_deepseek_stt_refuses_audio_over_its_cap_before_sending` | Python |
| AC-7 | tests/test_voice_local.py | `test_local_stt_url_must_be_loopback`, `test_local_transcription_refuses_redirects`, `test_local_transcription_sends_language_and_16k_audio_and_no_key`, `test_cleartext_override_never_lets_local_stt_leave_the_mac` | Python |
| AC-8 | tests/test_voice_local.py | `test_live_mode_is_refused_while_voice_stays_on_the_mac`, `test_live_refusal_names_the_speech_model_in_use` | Python |
| AC-9 | tests/test_local_speech.py | `test_install_downloads_a_pinned_revision_and_reports_progress`, `test_a_wrong_or_failed_download_never_looks_installed`, `test_install_reuses_a_verified_copy`, `test_local_speech_needs_no_key` | Python |
| AC-10 | tests/test_voice_local.py | `test_language_codes_normalize_and_reject_junk`, `test_planner_prompt_names_the_language_and_keeps_commands_english` | Python |
| AC-11 | tests/test_issue264_ptt.py; tests/test_session_audio_stop.py; tests/test_stale_voice.py | `test_quick_tap_without_audio_is_not_a_bad_event`, `test_talk_while_transcribing_is_reported_and_does_not_leak_audio`; `test_stop_cancels_the_planner_before_waiting_for_speech_cleanup`; `test_late_partial_cannot_emit_an_intent_after_final` | Python |
| AC-12 | tests/test_speech_fallback.py | `test_the_configured_speech_comes_first`, `test_a_downloaded_model_on_this_computer_answers_when_the_configured_one_cannot`, `test_with_nothing_on_this_computer_the_app_is_told_it_may_use_its_own`, `test_silence_never_asks_for_a_fallback` | Python |
| AC-13 | tests/test_voice_missing_key.py | `test_cloud_speech_to_text_without_a_key_is_missing_one`, `test_voice_without_a_key_refuses_before_recording`, `test_keyless_and_scripted_backends_never_miss_a_key` | Python |
| AC-14 | app/Tests/FreediveClientTests/SpokenReplyTests.swift | `onDeviceVoiceRendersTheReply` | Swift |
| AC-15 | tests/test_mic_feedback.py | `test_mic_reports_failure_before_retry_and_keeps_listening` | Python |
| AC-16 | tests/test_voice_file_stt_errors.py; tests/test_voice_startup.py | `test_every_utterance_failing_is_reported_once_with_the_count`, `test_a_silent_wav_is_still_no_utterance`, `test_a_later_utterance_that_works_still_runs_the_task`; `test_voice_file_with_failed_transcription_reports_an_error` | Python |
| AC-17 | tests/test_local_speech.py; tests/test_speech_model_storage.py | `test_speech_model_command`; `test_remove_does_not_claim_success_if_files_remain`, `test_already_absent_model_is_a_success` | Python |
| AC-18 | app/Tests/FreediveCoreTests/SystemShortcutsTests.swift | `oneKeyboardKeepsControlSpace`, `severalKeyboardsMoveTheDefaultTalkShortcut`, `aSavedControlSpaceMovesOnceAndSaysSo` | Swift |
| AC-19 | app/Tests/FreediveClientTests/MicTapFormatTests.swift; app/Tests/FreediveClientTests/DiscreteMicrophoneTests.swift; app/Tests/FreediveClientTests/OnDeviceSpeechTests.swift | `theTapUsesTheInputHardwareFormat`, `theConverterTakesTheHardwareRate`; `discreteMicKeepsTheFirstInputChannel`; `pushToTalkPCMBecomesA24kMonoBuffer` | Swift |
| AC-20 | app/Tests/FreediveClientTests/OnDeviceSpeechTests.swift | `appleIsChosenOnlyWhenTheBrainAskedAndItRunsOnDevice`, `theRealRequestIsAlwaysOnDevice`, `theLocaleIsTheVoiceLanguageElseTheMacs` | Swift |
| AC-21 | app/Tests/FreediveCoreTests/SpeechInstallTests.swift; app/Tests/FreediveAppTests/SpeechModelsTests.swift | `nothingDownloadsUntilPickedThenProgressThenReady`, `aHashMismatchFailsAndCanBeRetried`, `cancelLeavesTheModelMissing`; `installReportsProgressAndHandsBackTheReadyModel` | Swift |
| AC-22 | app/Tests/FreediveAppTests/ListeningAudioWatchTests.swift | `watchWarnsOnceAfterNoAudioAndRecoversWhenAudioReturns`, `theFirstWarningNeverAnswersAPendingConfirmation` | Swift |

## 12. Implementation status

- Status: Completed. Shipped. Every AC above is mapped to an automated test; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: VOI-01, VOI-02, VOI-03, VOI-04, VOI-05, VOI-06, VOI-07, VOI-08, VOI-09, VOI-10, VOI-11, VOI-12, VOI-13, CLI-04, CLI-13, MAC-23, MAC-38, MAC-39, MAC-40.
- Date: 2026-12-19.
- Known gaps (not ACs):
  - Round trips to real hosted STT services with real keys are not exercised by the suite; they are tracked under 010-providers-and-model-selection.
  - The schema defines `input.audio.end` data as empty, but the Mac app sends `pointer` with it (open question in `docs/api/protocol.md`).
  - `DEEPGRAM_API_KEY` is listed by `doctor` but no STT backend uses it.
