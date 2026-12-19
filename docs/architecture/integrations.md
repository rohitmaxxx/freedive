# External integrations

This page lists every external system the brain talks to: what it is, which module does it, how it is authenticated, which hosts it contacts, how to configure it, and what happens without credentials.

Every adapter uses `httpx` or `websockets` directly; none uses a vendor SDK (`providers/base.py`). Keys are read from env vars when a call is made (`Config.api_key`). They never come from config values and are never written to disk (`config.py`). Paths are under `src/freedive/`.

## How specs and keys work

- A model is named by a spec, `vendor:model`, for example `openrouter:anthropic/claude-haiku-5.5`. `config.split_spec` splits it.
- `providers.get_provider` maps the vendor alias to a module (`providers/__init__.py` `VENDORS`).
- `decide.get_decider` does the same for deciders (`DECIDERS`).
- `audio.stt.make_stt` does it for speech-to-text.
- `live.make_backend` does it for Live mode (`LIVE_VENDORS`).

### Default key env vars (`config.DEFAULT_KEY_ENVS`)

Each vendor's variables are tried in order. `[keys] vendor = "ENV"` or `--key-env vendor=ENV` puts another name first.

| Vendor | Env vars |
|---|---|
| openai | `OPENAI_API_KEY` |
| anthropic | `ANTHROPIC_API_KEY`, `CLAUDE_API_KEY` |
| gemini | `GEMINI_API_KEY`, `GOOGLE_API_KEY` |
| openrouter | `OPENROUTER_API_KEY` |
| deepseek | `DEEPSEEK_API_KEY` |
| vercel | `AI_GATEWAY_API_KEY` |
| openai-compatible | `OPENAI_COMPATIBLE_API_KEY` |
| ollama | `OLLAMA_API_KEY` (optional, for gateways) |
| deepgram | `DEEPGRAM_API_KEY` (only listed by `doctor`) |
| typesafe | `TYPESAFE_API_KEY` |
| dashscope | `DASHSCOPE_API_KEY` |
| dexter | `FREEDIVE_DEXTER_KEY` |

### Default base URLs (`config.DEFAULT_BASE_URLS`)

Override with `[base_urls] vendor = "…"` in a trusted config, or with `FREEDIVE_<VENDOR>_BASE_URL`.

| Vendor | Base URL |
|---|---|
| openai | `https://api.openai.com/v1` |
| anthropic | `https://api.anthropic.com/v1` |
| gemini | `https://generativelanguage.googleapis.com/v1beta` |
| openrouter | `https://openrouter.ai/api/v1` |
| deepseek | `https://api.deepseek.com` |
| vercel | `https://ai-gateway.vercel.sh/v1` |
| ollama | `http://localhost:11434/v1` |
| lmstudio | `http://localhost:1234/v1` |
| vllm | `http://localhost:8000/v1` |
| openai-compatible | `http://localhost:8000/v1` |
| whisper-local | `http://127.0.0.1:8178/v1` |

### Rules that apply to every vendor

- `check_base_url` refuses a base URL with embedded credentials, and refuses cleartext `http://` to a non-loopback host unless `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1`.
- Loopback servers get a 300 s read timeout instead of 60 s (`providers/_http.py`).
- Loopback connections bypass proxies.

## Planner providers (`providers/`)

| Spec vendor(s) | Module | Key env | Endpoint contacted | Notes |
|---|---|---|---|---|
| `openai`, `openai-responses` | `openai_responses.py` | `OPENAI_API_KEY` | `POST {openai}/responses` (SSE) | Default model `gpt-6-luna`. With no key: `ProviderError("no OpenAI API key …")`. |
| `openai-realtime`, `realtime` | `openai_realtime.py` | `OPENAI_API_KEY` | `wss://api.openai.com/v1/realtime?model=…` | One explicit turn per WebSocket. Audio in at 24 kHz. Default `gpt-realtime-2.1`. |
| `anthropic`, `claude` | `anthropic.py` | `ANTHROPIC_API_KEY` / `CLAUDE_API_KEY` | `POST {anthropic}/messages` (SSE), headers `x-api-key`, `anthropic-version: 2023-06-01` | Raises without a key. |
| `gemini`, `google` | `gemini.py` | `GEMINI_API_KEY` / `GOOGLE_API_KEY` | `{gemini}/models/<model>:streamGenerateContent` (SSE), header `x-goog-api-key` | Picks the lowest thinking setting for each model family. |
| `gemini-computer-use` | `gemini_computer_use.py` | Gemini key | Same host, with the native `computerUse` tool (`ENVIRONMENT_DESKTOP`) | Default `gemini-4-neon`. Maps the 0–999 grid to pixels. Unsupported actions become `say` lines. Also the default Live `grounder`. |
| `gemini-live` | `gemini_live.py` | Gemini key | `wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent` | Bidirectional audio and video (at most 1 fps). Session resumption and context compression. |
| `openrouter` | `openrouter.py` (subclass of OpenAI-compatible) | `OPENROUTER_API_KEY` | `POST https://openrouter.ai/api/v1/chat/completions`, header `x-title: Freedive` | Reasoning is off by default. On "Reasoning is mandatory" it retries once with `effort: low` and 2,048 more tokens. Raises without a key. |
| `deepseek` | `deepseek.py` | `DEEPSEEK_API_KEY` | `POST https://api.deepseek.com/chat/completions` | Uses the 0–1000 coordinate grid. Raises without a key. |
| `vercel` | `vercel.py` | `AI_GATEWAY_API_KEY` | `POST https://ai-gateway.vercel.sh/v1/chat/completions` | The spec must name a model. Tools are sent as OpenAI function tools, and each tool call becomes one command line. Raises without a key. |
| `openai-compatible`, `ollama`, `lmstudio`, `vllm` | `openai_compatible.py` | Optional: `OPENAI_COMPATIBLE_API_KEY`; Ollama uses `OLLAMA_API_KEY` only; `lmstudio`/`vllm` use the openai-compatible key | `POST {base}/chat/completions` | Without a key, no `Authorization` header is sent. For Ollama (the `ollama:` spec, or port 11434 on loopback), thinking is off (`reasoning_effort: none`, `think: false`) unless `[ollama] think` turns it on. `reasoning_effort` from config is sent when set. |
| `chatgpt`, `codex` | `chatgpt.py` | None. Uses the user's own Codex CLI sign-in. | Spawns the local `codex` in app-server mode (JSON-RPC over stdio). Codex itself talks to OpenAI. | See below. |
| `fake` | `fake.py` | None | None | A scripted demo (`fake:demo`). Dry-run, Guide, or Background with a target app only (`DryRunOnly`). Test knobs: `FREEDIVE_FAKE_SCRIPT_FILE`, `FREEDIVE_FAKE_TTFT_MS`, `FREEDIVE_FAKE_CHUNK_MS`, `FREEDIVE_FAKE_UNRELIABLE`, `FREEDIVE_FAKE_ANSWERS`, `FREEDIVE_FAKE_DECIDE_MS`. |

All HTTP adapters share a pooled client (`providers/_http.py`, `User-Agent: freedive/0.1`) and `aclose_all()`.

### Without a key

| Context | What happens |
|---|---|
| `serve` | The session checks before planning: `Session.require_key` raises `MissingKey`, and the client gets `error {code:"missing_key"}`. The message depends on platform: "Paste it in Settings > Models" for the app, `setx` on Windows, `export` on Linux. At startup, `serve_notes` prints that tasks will fail. |
| `run` | The adapter raises `ProviderError` on the first call. The run ends with status `error`, and `doctor` lists the fix. |

### ChatGPT plan (`providers/chatgpt.py`)

- **Finding the binary.** It finds `codex` in the usual install folders, then in absolute `PATH` entries. Or `codex_bin` / `FREEDIVE_CODEX_BIN` must name an absolute path. The file and its folder must be owned by root or the user and not writable by others (`trusted_executable`). The brain never installs Codex.
- **Locked down.**
  - The shell, apps, plugins, browser, computer use, image tools, sub-agents and web search are disabled.
  - Every configured MCP server is disabled, and this is checked after launch.
  - The sandbox is read-only and approvals are never granted.
  - Threads are ephemeral and the working directory is empty.
  - The environment is trimmed so no API keys pass through.
- **One tool.** The model gets a single tool, `freedive_commands` (at most 24 lines per call, 2,000 characters per line). Any other tool call fails the turn.
- **Sign-in check.** Sign-in state is classified from `account/read` or `codex login status`, never printed. The brain never reads the credential files.
- **Without Codex or sign-in:** `ProviderError` with `INSTALL_HINT` or `SIGN_IN_HINT`. `doctor` reports it.
- **Warm-up.** `Session.warm_provider` starts the app-server when the session is created.

## Deciders (`decide/`)

| Spec | Module | Key | Endpoint | Without a key or server |
|---|---|---|---|---|
| `local`, `heuristic`, `none` | `local.py` | none | none (offline regexes) | always available; the gate's fallback |
| `openai[:model]`, `openai-decisions`, `decisions` | `openai_decisions.py` | `OPENAI_API_KEY` | `POST {openai}/decisions` | `run`/`serve` fall back to `local` at startup |
| `gemini-decision[:model]`, `gemini:gemini-decision-2` | `gemini_decisions.py` | Gemini key | `POST {gemini}/decisions` | as above; a malformed reply raises `MalformedDecision`, so the gate asks |
| `structured:<provider spec>` | `structured.py` | the wrapped provider's key | the wrapped provider's endpoint | as above |
| `jev[:model]`, `typesafe` | `jev.py` | `TYPESAFE_API_KEY` | `POST https://api.typesafe.ai/v1/systemone` | as above |
| `jev:openrouter:<model>` | `jev.py` | `OPENROUTER_API_KEY` | `POST https://openrouter.ai/api/v1/decisions` | as above |
| `nemotron[:model]` | `nemotron.py` | none | `POST {nemotron base, default http://127.0.0.1:8000/v1}/systemone` | text only: no frames are sent; `text_only` keeps the offline score as a floor |
| `fake` | `fake.py` | none | none | tests |

## Speech-to-text (`audio/stt.py`, `audio/local_speech.py`)

| Spec | Key | Endpoint | Notes |
|---|---|---|---|
| `openai:<model>` (default `openai:gpt-4o-mini-transcribe`) | `OPENAI_API_KEY` | `POST {openai}/audio/transcriptions` | WAV upload; `language` sent when set |
| `groq:<model>` | needs `[keys] groq` and `[base_urls] groq` (not in the defaults) | `{base}/audio/transcriptions` | any OpenAI-compatible transcription API |
| `openai-compatible:<model>` | optional | `{base}/audio/transcriptions` | counts as local when the base is loopback |
| `gemini:<model>` | Gemini key | `{gemini}/models/<model>:generateContent` with inline WAV | |
| `deepseek:asr` | `DEEPSEEK_API_KEY` | `POST https://api.deepseek.com/v1/tools/asr` | at most 120 s per request (`AudioTooLong`); chosen automatically only when DeepSeek is the planner and the configured speech-to-text has no key (`cli.serve_notes`) |
| `whisper-local[:model]` | none | `http://127.0.0.1:8178/v1/audio/transcriptions` (loopback enforced by `loopback_url`) | a whisper.cpp or faster-whisper server the user runs; Live mode is refused while this is set |
| `parakeet:v3`, `canary:180m-flash`, `whisper:small`, `whisper:turbo` | none | none at runtime; install downloads from `https://huggingface.co/<repo>/resolve/<revision>/<file>` | ONNX Runtime on the CPU; needs the `local-stt` extra and Python 3.12 or 3.13 |
| `off` | none | none | push to talk is disabled; the session sends `error audio` with `speech_fallback: true` |
| `fake:<text>` | none | none | tests |

When speech-to-text is missing or fails:

- `serve_notes` switches an unkeyed `stt` to `off` (or to `deepseek:asr`, see above).
- At transcription time, `Session.transcribe` tries any downloaded on-device model. If that also fails, the error carries `speech_fallback: true`, and the macOS app may transcribe on device itself, sending the result as `input.text.append {spoken:true}`.
- The CLI refuses `--voice` before recording when the key is missing.

## Live mode backends (`live/`)

| Spec vendor | Module | Key | Endpoint |
|---|---|---|---|
| `gemini-live`, `gemini` (default `gemini-live:gemini-live-1`; fallback `gemini-4-live`) | `live/gemini.py` on top of `providers/gemini_live.py` | Gemini key | BidiGenerateContent WebSocket |
| `gemini-duplex` (`gemini-live-duplex-1`) | `live/interactions.py` | Gemini key | `wss://generativelanguage.googleapis.com/v1beta/interactions/live` |
| `openai-realtime`, `realtime`, `openai` | `live/openai.py` | `OPENAI_API_KEY` | `wss://api.openai.com/v1/realtime?model=gpt-realtime-2.1` |
| `qwen`, `qwen-omni`, `dashscope` | `live/qwen.py` (experimental, untested, CLI config only) | `DASHSCOPE_API_KEY` | `wss://dashscope-intl.aliyuncs.com/api-ws/v1/realtime` |
| `fake` | `live/fake.py` | none | none |

- Live start fails without a key. The client gets `live.state {on:false, error}`, with the reason passed through `redact()`.
- Targets are resolved by `live/resolve.py`: first the client's accessibility tree, then the `grounder` model with the newest frame.

## Pointer lane: Dexter (`point/`)

- **What it does.** The planner writes `point "Click the Apply button"`. `DexterPointer` streams the target app's frames and a virtual cursor to a dexter-server, receives mouse steps, and turns them into `move`, `click`, `drag` and `scroll` lines. Each line then goes through the normal gate (`point/dexter.py`, `point/gestures.py`).
- **Wire.** msgpack maps over one WebSocket, protocol version 106 (`point/wire.py`).
- **Config.**
  - `pointer = "dexter"` with `dexter_url`, or `pointer = "dexter:ws://host:port/ws"`.
  - Env: `FREEDIVE_POINTER`, `FREEDIVE_DEXTER_URL`.
  - Example server: `dexter-server serve --host 127.0.0.1 --port 8770 --device mlx` (from `cli.pointer_check`).
- **Auth.** An optional bearer key in `FREEDIVE_DEXTER_KEY`, for a server started with `DEXTER_SERVER_KEY`.
- **Safety.**
  - `ws://` to a non-loopback host is refused unless `dexter_allow_cleartext`.
  - Only a Private-capture session gets a pointer.
  - Never used in Guide.
  - Optional `pointer_guard_box` refuses frames lit outside a box.
  - Time and press caps come from `pointer_max_seconds` and `pointer_max_presses`.
- **Without config.** `point` lines are refused (no pointer is built). `doctor` shows the lane as "off".

## Model catalogs (`catalog.py`)

- **Request.** `freedive models --provider openrouter|vercel` sends `GET {base_url}/models` with `User-Agent: freedive-catalog/1`. No key, no cookie, no prompt.
- **Cache.** Stored at `data_dir/catalog/<vendor>.json` for 24 h.
- **Tested flag.** `tested_models.json` marks models as "tested with Freedive". Its lists are currently empty.

## GitHub releases (`update.py`)

- **Hosts.** `api.github.com` (releases list), then `github.com/rohitmaxxx/freedive/releases/download/<tag>/…`, with redirects allowed only to `objects.githubusercontent.com` or `release-assets.githubusercontent.com`.
- **Auth.** None. `User-Agent: Freedive-update-check`.
- **Trust.** An Ed25519 signature on `freedive-update.json`, checked with the keys in `update_keys.json`.
- **Without keys** (as shipped): `check` returns `no_key` without any network call, and `download` fails. See [backend-architecture.md](backend-architecture.md#update-mechanism).

## MCP (`mcp/__init__.py`)

- **Library.** The `mcp` 1.30.0 SDK (FastMCP).
- **Transports.** stdio, or HTTP on `127.0.0.1:<port>/mcp` with `Authorization: Bearer $FREEDIVE_MCP_TOKEN` (at least 32 characters).
- **Example host setups** (README): `claude mcp add freedive -- freedive mcp`; Codex `[mcp_servers.freedive]`; Cursor `.cursor/mcp.json`.
- **Without a running brain.** A local dry-run session is used.
- Tools are listed in [../api/protocol.md](../api/protocol.md#mcp-tools).

## Local agent CLIs (`accounts.py`)

`doctor` runs these status commands, each with a deadline and a trimmed environment:

- `codex login status`
- `claude auth status`
- `agy login --status`

The output is reduced to a category (signed in, API key, signed out, unknown) and discarded. Only the Codex sign-in can be used as a model (`chatgpt:`).

## Local model servers probed by `doctor`

`cli._local_servers` sends `GET {base}/models` to Ollama, LM Studio and vLLM:

- 0.5 s timeout;
- the system proxy is bypassed for loopback hosts;
- each vendor's own key is sent only to that vendor's configured address.

## OS integrations (CLI and local capture only)

| Integration | Module | Permission |
|---|---|---|
| ScreenCaptureKit / mss capture | `capture/backends.py` | Screen Recording (macOS) |
| Quartz CGEvent input, tagged with `OUR_TAG` | `act/quartz.py` | Accessibility / Post events |
| SendInput (Windows) | `act/windows.py` | none; elevated targets need admin |
| CGEventTap / WH_KEYBOARD_LL + WH_MOUSE_LL monitor | `act/interrupt.py`, `act/interrupt_win.py` | Input Monitoring (macOS) |
| AX element reads | `act/ax.py` | Accessibility |
| `lsappinfo`, `/usr/bin/open -b` | `act/focus.py` | none |
| `defaults read`, `security find-generic-password` (attributes only) | `cli.app_selection` | none |

## Unverified / open questions

- `deepgram` has a key entry and appears in `doctor`, but no speech-to-text or provider adapter for Deepgram was found in `audio/stt.py` or `providers/`.
- `groq` speech-to-text has no default base URL or key env. Without `[base_urls] groq` and `[keys] groq`, the request URL is relative and the key is empty. These docs did not check how that fails in practice.
- These docs did not check whether the `gemini-decision` backend's `POST /decisions` path is a public Google API. The module docstring cites `aistudio.google.com/docs/decisions-api`.
