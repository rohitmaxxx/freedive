# Environment variables

Every environment variable Freedive reads, sets for a child process, or references in CI. Freedive is based on Freefall (MIT), so these names and behaviours come from that code with the brand prefix renamed (`FREEFALL_` to `FREEDIVE_`).

Conventions:

- **Default** is the value used when the variable is unset. "unset" means the feature is off or the code falls back as described.
- **Test-only** means the variable is read only in `tests/`, `app/Tests/`, Rust `tests/` targets, or test harness scripts. Do not set it in production.
- **Sets** means Freedive writes the variable into a child process's environment; it does not read it from yours.
- Paths are repo-relative.

## 1. How configuration and `.env` are loaded

| Question | Answer | Source |
|---|---|---|
| Does the brain load a `.env` file? | **No.** Nothing in `src/freedive/` imports `dotenv` or parses `.env`. `.env.example` is a list of names: copy it to `.env` and load it yourself ("with your shell or a secret manager"). `python-dotenv` appears in `pyproject.toml` only as a pinned dependency (see open questions). | `.env.example`, `pyproject.toml` |
| Config lookup order | Built-in defaults, then `~/.config/freedive/config.toml`, then `./freedive.toml` (working directory), then `FREEDIVE_*` environment variables, then CLI flags. Later wins. | `src/freedive/config.py` (module docstring, `load_config`) |
| Trust of `./freedive.toml` | The working-directory file may not set keys, endpoints, deciders, safety settings, `codex_bin`, `data_dir`, and so on (`CWD_CONFIG_UNTRUSTED`). Environment variables are **not** restricted this way. | `src/freedive/config.py` |
| Where keys live | Never in config. Config names the environment variable that holds each key; the value is read from the environment at call time. | `src/freedive/config.py` (`Config.api_key`) |
| Mac app keys | Stored in the login Keychain (service `ai.freedive.app`, account = env var name) and passed only to the brain the app starts, as that process's environment. | `src/freedive/cli.py` (`APP_ID`), `app/Sources/FreediveCore/BrainLaunch.swift` |

`.env.example` lists: `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `OPENROUTER_API_KEY`, `DEEPSEEK_API_KEY`, `AI_GATEWAY_API_KEY`, `OPENAI_COMPATIBLE_API_KEY`, `TYPESAFE_API_KEY`, and commented examples `FREEDIVE_POINTER`, `FREEDIVE_DEXTER_URL`, `FREEDIVE_DEXTER_KEY`, `FREEDIVE_PROVIDER`, `FREEDIVE_DECIDER`, `FREEDIVE_MAX_TURNS`, `FREEDIVE_OLLAMA_BASE_URL`.

## 2. Brain core config: `FREEDIVE_<FIELD>` (dynamic)

`load_config` in `src/freedive/config.py` loops over every field of the `Config` dataclass and reads `FREEDIVE_<FIELD.upper()>`. Dict fields (`ollama`, `key_envs`, `base_urls`) and internal fields (`named`, `kept_local`, `provider_note`) are skipped.

Coercion (`_coerce`):

- **bool**: true only for `1`, `true`, `yes`, `on` (any case). Any other value, **including an empty string**, is false.
- **int / float**: parsed. A bad value is a `ConfigError`. Floats must be finite.
- **list**: comma-separated, items trimmed, empty items dropped.
- **str**: as is.

The generic loop applies a variable that is set but empty (`raw is not None`). Validation after loading rejects a blank `data_dir`/`runs_dir`, `ring_size < 1`, `max_turns < 0`, `frames_per_turn < 1`, and `stt_early` not in `auto|on|off`.

Every variable below is read in `src/freedive/config.py`.

| Variable | Type | Default | Purpose |
|---|---|---|---|
| `FREEDIVE_PROVIDER` | str | `openrouter:anthropic/claude-haiku-5.5` | Planner model spec (`vendor:model`). |
| `FREEDIVE_DECIDER` | str | `openai:gpt-6-luna` | Safety risk-check (decider) model spec. The Mac app also reads it to disclose the decider (`app/Sources/FreediveCore/Disclosure.swift`). |
| `FREEDIVE_DRY_RUN` | bool | `true` | Dry-run mode: plan without acting. **Any value other than 1/true/yes/on turns dry run off.** |
| `FREEDIVE_MAX_EDGE` | int | `1280` | Longest edge of captured frames, in pixels. |
| `FREEDIVE_FPS` | float | `4.0` | Capture frame rate. |
| `FREEDIVE_JPEG_QUALITY` | int | `70` | Frame JPEG quality. |
| `FREEDIVE_CHANGE_THRESHOLD` | float | `1.5` | Mean abs diff (0..255) on a gray thumbnail that counts as a change. |
| `FREEDIVE_HEARTBEAT_S` | float | `2.0` | Keep a frame at least this often. |
| `FREEDIVE_RING_SIZE` | int | `8` | Frame ring buffer size (must be >= 1). |
| `FREEDIVE_DISPLAY` | int | `0` | Display to capture: 0 = under the cursor, else 1-based index. |
| `FREEDIVE_EXCLUDE_BUNDLE_IDS` | list | empty | macOS bundle IDs hidden from capture. |
| `FREEDIVE_MAX_TURNS` | int | `0` | Turn limit; 0 = mode default (6, or 10 in Drive). |
| `FREEDIVE_MAX_SECONDS` | float | `120.0` | Wall-clock limit per task. |
| `FREEDIVE_MAX_TOKENS` | int | `600` | Planner max output tokens. |
| `FREEDIVE_FRAMES_PER_TURN` | int | `1` | Frames sent per planner turn (>= 1). |
| `FREEDIVE_APP_RESPONSE_TIMEOUT_S` | float | `1.5` | Wait for the client app's reply. |
| `FREEDIVE_COORDINATE_SPACE` | str | `auto` | How the planner writes X Y: `auto`, `pixels`, `norm1000`. |
| `FREEDIVE_RISK_THRESHOLD` | float | `0.6` | Risk (0..1) at or above which an action needs confirmation. **Safety.** |
| `FREEDIVE_RISK_TIMEOUT_S` | float | `2.5` | Decider timeout. **Safety.** |
| `FREEDIVE_RISK_CHECK` | str | `mutating` | `mutating` or `off`. **`off` disables the risk check.** |
| `FREEDIVE_RISK_FAST_PATH` | bool | `true` | Skip the decider for simple text-field presses/types. **Safety.** |
| `FREEDIVE_CONFIRMATIONS` | bool | `true` | Ask before irreversible high-risk actions. **False (or empty) turns confirmations off** except quit/close; deny rules still apply. |
| `FREEDIVE_ALLOWED_PROVIDERS` | list | empty | Extra providers an MCP caller or client may pick (`src/freedive/safety/egress.py`). |
| `FREEDIVE_ALLOWED_DECIDERS` | list | empty | Extra deciders an MCP caller or client may pick. |
| `FREEDIVE_DRIVE_ALLOWED` | bool | `false` | Allow Drive mode (real mouse/keyboard) for clients other than the app that started the brain. **Safety.** |
| `FREEDIVE_POINTER` | str | empty | Pointer lane: empty, `dexter`, or `dexter:ws://host:port/ws`. |
| `FREEDIVE_DEXTER_URL` | str | empty | Dexter pointer server URL. |
| `FREEDIVE_POINTER_MAX_SECONDS` | float | `20.0` | Pointer action time limit. |
| `FREEDIVE_POINTER_MAX_PRESSES` | int | `2` | Max retries of a pointer press. |
| `FREEDIVE_POINTER_GUARD_BOX` | str | empty | `x0,y0,x1,y1`: refuse frames lit outside this box (benches/tests). |
| `FREEDIVE_DEXTER_ALLOW_CLEARTEXT` | bool | `false` | Allow `ws://` to a non-local Dexter host. **Weakens transport security.** |
| `FREEDIVE_STT` | str | `openai:gpt-4o-mini-transcribe` | Speech-to-text spec (`whisper-local`, `parakeet:v3`, `off`, ...). |
| `FREEDIVE_STT_LANGUAGE` | str | empty (detect) | ISO 639-1 spoken language. |
| `FREEDIVE_PARTIAL_EVERY_S` | float | `1.0` | Partial transcript interval. |
| `FREEDIVE_STT_EARLY` | str | `auto` | Early transcription: `auto`, `on`, `off`. |
| `FREEDIVE_LIVE_PROVIDER` | str | `gemini-live:gemini-live-1` | Live-mode model (receives screen and mic). |
| `FREEDIVE_GROUNDER` | str | `gemini-computer-use:gemini-3.5-flash-lite` | Grounding model for screen crops; empty = AX only. |
| `FREEDIVE_LIVE_SILENCE_MS` | int | `300` | End-of-speech silence in Live mode. |
| `FREEDIVE_CODEX_BIN` | str | empty | Absolute path to the user's Codex CLI for the `chatgpt:` provider. Also read directly (see section 5). **Chooses a program to run.** |
| `FREEDIVE_CODEX_EFFORT` | str | `low` | Codex reasoning effort per turn. |
| `FREEDIVE_REASONING_EFFORT` | str | empty (not sent) | `reasoning_effort` for OpenAI-compatible servers. |
| `FREEDIVE_RUNS_DIR` | str | `runs` (relative to CWD) | Run records and session logs. |
| `FREEDIVE_LOG_SESSIONS` | bool | `false` | Write one JSONL timing log per app session. |
| `FREEDIVE_DATA_DIR` | str | `~/.freedive` | Data folder (notes, tasks, catalog). Must not be blank. |
| `FREEDIVE_APP_NOTES` | bool | `true` | Send per-app notes to the planner. |

Second pass (`FREEDIVE_ENVS` dict in `src/freedive/config.py`): `FREEDIVE_POINTER`, `FREEDIVE_DEXTER_URL`, `FREEDIVE_POINTER_GUARD_BOX`, `FREEDIVE_DEXTER_ALLOW_CLEARTEXT` are applied again only when non-empty. Same names as above; not extra variables.

Not settable from the environment: `ollama` (thinking settings), `key_envs`, `base_urls` (use the variables in section 3/4 instead), and the internal `named`, `kept_local`, `provider_note`. `tests/test_local_planner_keeps_jobs_local_1220.py` checks that `FREEDIVE_NAMED` and `FREEDIVE_KEPT_LOCAL` are ignored.

## 3. Endpoints: `FREEDIVE_<VENDOR>_BASE_URL` (dynamic)

`Config.base_url_unchecked` in `src/freedive/config.py` reads `f"FREEDIVE_{vendor.upper().replace('-', '_')}_BASE_URL"` before the `[base_urls]` config table. `check_base_url` rejects URLs with credentials, non-http(s) schemes, and cleartext `http://` to a non-loopback host. The same name pattern is rebuilt in `app/Sources/FreediveCore/Disclosure.swift` (`baseURL`, used by `app/Sources/FreediveApp/AppState.swift`) and `clients/core/src/disclosure.rs` (`env_base_url`) to tell the user where data goes.

| Variable | Default | Used by |
|---|---|---|
| `FREEDIVE_OPENAI_BASE_URL` | `https://api.openai.com/v1` | OpenAI providers, decider, Live, STT |
| `FREEDIVE_ANTHROPIC_BASE_URL` | `https://api.anthropic.com/v1` | `src/freedive/providers/anthropic.py` |
| `FREEDIVE_GEMINI_BASE_URL` | `https://generativelanguage.googleapis.com/v1beta` | Gemini provider, decider, Live, computer-use, STT |
| `FREEDIVE_OPENROUTER_BASE_URL` | `https://openrouter.ai/api/v1` | `src/freedive/providers/openrouter.py`, `src/freedive/decide/jev.py` |
| `FREEDIVE_DEEPSEEK_BASE_URL` | `https://api.deepseek.com` | `src/freedive/providers/deepseek.py`, STT |
| `FREEDIVE_VERCEL_BASE_URL` | `https://ai-gateway.vercel.sh/v1` | `src/freedive/providers/vercel.py` |
| `FREEDIVE_OLLAMA_BASE_URL` | `http://localhost:11434/v1` | `src/freedive/providers/openai_compatible.py`; Mac app disclosure |
| `FREEDIVE_LMSTUDIO_BASE_URL` | `http://localhost:1234/v1` | `src/freedive/providers/openai_compatible.py` |
| `FREEDIVE_VLLM_BASE_URL` | `http://localhost:8000/v1` | `src/freedive/providers/openai_compatible.py` |
| `FREEDIVE_OPENAI_COMPATIBLE_BASE_URL` | `http://localhost:8000/v1` | `src/freedive/providers/openai_compatible.py`, STT |
| `FREEDIVE_WHISPER_LOCAL_BASE_URL` | `http://127.0.0.1:8178/v1` | Local Whisper STT; loopback only (`src/freedive/audio/stt.py`) |
| `FREEDIVE_TYPESAFE_BASE_URL` | `https://api.typesafe.ai/v1` (fallback in code) | `src/freedive/decide/jev.py` |
| `FREEDIVE_NEMOTRON_BASE_URL` | `http://127.0.0.1:8000/v1` (fallback in code) | `src/freedive/decide/nemotron.py` |
| `FREEDIVE_DASHSCOPE_BASE_URL` | `https://dashscope-intl.aliyuncs.com/api-ws/v1` (fallback in code) | `src/freedive/live/qwen.py` |
| `FREEDIVE_GROQ_BASE_URL` | none | `src/freedive/audio/stt.py` (`groq:` STT vendor) |

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL` | unset | `1` allows `http://` base URLs to non-loopback hosts. **Keys and screenshots then travel unencrypted.** | `src/freedive/config.py`; `app/Sources/FreediveApp/OnboardingAgentStep.swift`; `app/Sources/FreediveCore/KeyCheck.swift` (doc) |

## 4. Providers and API keys

### 4.1 Key table (`DEFAULT_KEY_ENVS`, dynamic)

`src/freedive/config.py` maps each vendor to env var names tried in order. `Config.api_key(vendor)` returns the first non-empty one. Users can add names with `--key-env VENDOR=ENV_NAME` (`src/freedive/cli.py`, `_apply_key_envs`) or a `[keys]` table in the user config (`set_key_env`), so **any** variable name can become a key source.

| Variable | Vendor | Default | Notes / extra direct reads |
|---|---|---|---|
| `OPENAI_API_KEY` | openai | unset | Also read directly in `src/freedive/decide/openai_decisions.py`, `src/freedive/providers/openai_realtime.py`, `src/freedive/providers/openai_responses.py`; `--tts openai` in `app/Sources/freedive-client/Connect.swift`. The Mac app always passes it to its brain (voice). |
| `ANTHROPIC_API_KEY` | anthropic | unset | First choice. |
| `CLAUDE_API_KEY` | anthropic | unset | Fallback after `ANTHROPIC_API_KEY`. |
| `GEMINI_API_KEY` | gemini | unset | Also read directly in `src/freedive/decide/gemini_decisions.py`. |
| `GOOGLE_API_KEY` | gemini | unset | Fallback after `GEMINI_API_KEY`. |
| `OPENROUTER_API_KEY` | openrouter | unset | Also read directly in `src/freedive/decide/jev.py`. Default planner vendor. |
| `DEEPSEEK_API_KEY` | deepseek | unset | |
| `AI_GATEWAY_API_KEY` | vercel | unset | `src/freedive/providers/vercel.py` (`KEY_ENV`). |
| `OPENAI_COMPATIBLE_API_KEY` | openai-compatible | unset | Also used for `lmstudio`/`vllm` (not in the key table, so `create()` falls back to `openai-compatible`, `src/freedive/providers/openai_compatible.py`). |
| `OLLAMA_API_KEY` | ollama | unset | Optional Bearer key for authenticated Ollama gateways. |
| `DEEPGRAM_API_KEY` | deepgram | unset | Only shown in the key report (`src/freedive/cli.py`); no provider reads it. |
| `TYPESAFE_API_KEY` | typesafe | unset | Also read directly in `src/freedive/decide/jev.py`. |
| `DASHSCOPE_API_KEY` | dashscope | unset | Qwen Live (`src/freedive/live/qwen.py`). |
| `FREEDIVE_DEXTER_KEY` | dexter | unset | Bearer key for a dexter-server started with `DEXTER_SERVER_KEY` (that variable belongs to the external server; Freedive does not read it). |

The `groq` and `nemotron` vendors have no key names, so they get no key unless one is added with `--key-env` or `[keys]`.

`KEY_ENV_FOR` in `src/freedive/cli.py` (openai, anthropic, gemini, openrouter, deepseek, vercel) names the variable in "missing key" messages. `src/freedive/server/dispatch.py` writes per-platform fix hints (`setx` on Windows, `export` on Linux).

### 4.2 Secret redaction (dynamic)

`src/freedive/redact.py` treats as secret every name in `DEFAULT_KEY_ENVS`, every name added via `--key-env`/`[keys]`, and **every variable in the environment whose name ends in `_API_KEY`, `_KEY`, `_TOKEN` or `_SECRET`**. Values of 8+ characters are scrubbed from provider errors. Proxy passwords from `*_PROXY` variables (via `urllib.request.getproxies()`) are also scrubbed.

## 5. Brain process, app hand-off and MCP

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_APP_KEYS` | unset | Comma list of key env var **names** the Mac app supplied from the Keychain. Present = the app started this brain (changes error messages and key-source notes). | Read: `src/freedive/cli.py` (`APP_KEYS_ENV`), `src/freedive/server/dispatch.py`. Set: `app/Sources/FreediveCore/BrainLaunch.swift` |
| `FREEDIVE_EXIT_WITH_APP` | unset | `1`: brain exits when its stdin closes (parent app/client died). | Read: `src/freedive/cli.py`. Set: `app/Sources/FreediveCore/BrainLaunch.swift`, `clients/windows/src/brain.rs` |
| `FREEDIVE_OWNER_TOKEN` | unset | Random token (>= 32 chars) proving which client started the brain. The brain reads it once and **removes it from its environment** (`os.environ.pop`). | Read: `src/freedive/server/__init__.py` (`take_owner_token`), `clients/core/src/owner.rs`. Set: `BrainLaunch.swift`, `clients/windows/src/brain.rs`, `clients/linux/packaging/AppRun`, `clients/windows/packaging/freedive.cmd` |
| `FREEDIVE_KEYCHAIN_SERVICE` | `ai.freedive.app` | Keychain service holding the app's keys. Tests point it at a throwaway service. | `src/freedive/cli.py` (`app_keychain_service`), `app/Sources/FreediveClient/KeychainWrite.swift`; `app/scripts/test.sh` sets default `ai.freedive.tests` |
| `FREEDIVE_MCP_TOKEN` | unset (required for HTTP MCP) | Bearer token for the MCP streamable-HTTP server; 32+ printable ASCII chars, no spaces, else startup fails. | `src/freedive/mcp/__init__.py` |
| `FREEDIVE_PORT` | `8765` | Brain port used to locate the control socket `~/.freedive/control-<port>.sock`. Not read by `freedive serve` itself (that uses `--port`). | `src/freedive/mcp/__init__.py`, `app/scripts/brain_ctl.py` |
| `FREEDIVE_CODEX_BIN` | unset | Absolute path to a trusted `codex`; if set, nothing else is searched. | `src/freedive/providers/chatgpt.py` (`find_codex`), `app/Sources/FreediveApp/ChatGPTPlanOption.swift`, `app/Sources/FreediveCore/AgentAccounts.swift`, `app/Sources/FreediveCore/ChatGPTPlan.swift` |
| `PATH` | system | Absolute PATH entries are searched for `codex`, `claude`, `agy` (relative, empty and CWD entries skipped). | `src/freedive/providers/chatgpt.py`, `src/freedive/accounts.py`, Swift `ChatGPTPlanOption.swift`, `AgentAccounts.swift` |
| `TERM_PROGRAM` | unset | Names the terminal app that owns macOS permissions in hints. | `src/freedive/cli.py` (`_host_app`) |
| `CLAUDE_CONFIG_DIR` | unset | Passed through to the Claude CLI when checking its sign-in status. | `src/freedive/accounts.py` (`_CONFIG_VARS`) |
| `HOME` / `USERPROFILE` | OS | Implicitly via `Path.home()` for `~/.freedive`, `~/.config/freedive`, the Codex search folders. | `src/freedive/config.py`, `src/freedive/server/__init__.py`, others |

Codex/agent CLI child environment (`_ENV_KEEP` in `src/freedive/providers/chatgpt.py`, mirrored in `app/Sources/FreediveCore/ChatGPTPlan.swift`): only `HOME`, `USER`, `LOGNAME`, `SHELL`, `TMPDIR`, `LANG`, `TERM`, `CODEX_HOME`, `SSL_CERT_FILE`, `SSL_CERT_DIR`, `HTTPS_PROXY`, `HTTP_PROXY`, `NO_PROXY`, `ALL_PROXY`, their lowercase forms, `__CF_USER_TEXT_ENCODING` and `LC_*` pass through; `PATH` is rebuilt from trusted folders. No API keys.

Proxies: `src/freedive/redact.py` reads `*_PROXY` via `urllib.request.getproxies()`. HTTP clients in `src/freedive/audio/stt.py` and `src/freedive/catalog.py` use `trust_env=False` (ignore proxy env and `~/.netrc`). `ws_proxy` in `src/freedive/config.py` disables proxies for loopback WebSocket hosts and uses the system proxy otherwise. Tests also use `SOCKS_PROXY`.

## 6. Speech / STT

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_MODELS_DIR` | macOS: `~/Library/Application Support/Freedive/models`; else `~/.freedive/models` | Folder for downloaded on-device speech models. `tests/conftest.py` sets it per test. | `src/freedive/audio/local_speech.py` (`models_root`) |
| `FREEDIVE_SPEECH_LANGUAGE` | unset | Preferred language for the on-device model, checked before macOS preferred languages and `LANG`. | `src/freedive/audio/local_speech.py` (`language`) |
| `LANG` | OS | Last fallback for the on-device model's language. | `src/freedive/audio/local_speech.py` |

See also `FREEDIVE_STT`, `FREEDIVE_STT_LANGUAGE`, `FREEDIVE_STT_EARLY`, `FREEDIVE_PARTIAL_EVERY_S` (section 2) and `FREEDIVE_WHISPER_LOCAL_BASE_URL`, `FREEDIVE_GROQ_BASE_URL` (section 3).

## 7. Safety / decider

Covered by section 2. Variables that weaken or bypass safety checks:

| Variable | Effect |
|---|---|
| `FREEDIVE_RISK_CHECK=off` | No risk check before mutating actions. |
| `FREEDIVE_CONFIRMATIONS` (false or empty) | No confirmation before high-risk actions (deny rules stay). |
| `FREEDIVE_RISK_THRESHOLD`, `FREEDIVE_RISK_TIMEOUT_S`, `FREEDIVE_RISK_FAST_PATH` | Tune when confirmation is needed. |
| `FREEDIVE_DRY_RUN` (any non-truthy value) | Leaves dry-run mode. |
| `FREEDIVE_DRIVE_ALLOWED=1` | Lets non-owner clients use Drive mode. |
| `FREEDIVE_ALLOWED_PROVIDERS`, `FREEDIVE_ALLOWED_DECIDERS` | Widen which hosted services an MCP caller or client may send data to. |
| `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL=1`, `FREEDIVE_DEXTER_ALLOW_CLEARTEXT=1` | Allow unencrypted transport off the machine. |
| `FREEDIVE_CODEX_BIN` | Picks an executable to run (must still pass `trusted_executable`). |

Strings like `$env:windir`, `%COMSPEC%`, `${env:ComSpec}` in `src/freedive/safety/gate.py` and `clients/brain/gate/` are patterns the command gate matches in planned commands. They are not environment reads.

## 8. Fake providers and deciders (offline runs, benchmarks)

Read in `src/` but only take effect with `fake:` providers or the `fake` decider.

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_FAKE_SCRIPT_FILE` | unset | UTF-8 file of scripted planner replies separated by `\n---\n`. | `src/freedive/providers/fake.py`; set by `app/scripts/e2e_guide.sh`, Swift/Rust e2e tests |
| `FREEDIVE_FAKE_UNRELIABLE` | unset | Integer seed: repeat, reorder and delay streamed chunks. | `src/freedive/providers/fake.py` |
| `FREEDIVE_FAKE_CHUNK_MS` | `0` | Delay between streamed chunks. | `src/freedive/providers/fake.py` |
| `FREEDIVE_FAKE_TTFT_MS` | `0` | Time to first token. | `src/freedive/providers/fake.py` |
| `FREEDIVE_FAKE_ANSWERS` | `{}` | JSON map question name -> answer for the fake decider. | `src/freedive/decide/fake.py` |
| `FREEDIVE_FAKE_DECIDE_MS` | `0` | Simulated decider latency. | `src/freedive/decide/fake.py` |

## 9. Updater

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_UPDATE_TEST_FEED` | unset (real GitHub feed) | Test-only fake GitHub; must be `http://127.0.0.1:PORT` (loopback), else `UpdateError`. | `src/freedive/update.py` (`TEST_FEED_ENV`); set by `app/scripts/e2e_update.sh` |
| `FREEDIVE_UPDATE_TEST_KEYS` | unset (shipped `update_keys.json`) | Test-only signing-key file; honoured only together with a loopback test feed. | `src/freedive/update.py` (`TEST_KEYS_ENV`); set by `app/scripts/e2e_update.sh` |
| `FREEDIVE_UPDATE_PROFILE` | `~/Library/Application Support/Freedive` | Absolute path to the updater's profile folder, so dev/test runs never touch the real one. | `app/Sources/FreediveApp/UpdateController.swift` |

The release feed repo is a constant, not an env var: `FEED_REPO = "rohitmaxxx/freedive"` in `src/freedive/update.py`. `tests/test_update.py` sets `GITHUB_TOKEN` to check it is **never** sent.

## 10. macOS app (Swift)

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_KEYCHAIN_SERVICE` | `ai.freedive.app` | Keychain service (see section 5). | `app/Sources/FreediveClient/KeychainWrite.swift` |
| `FREEDIVE_UPDATE_PROFILE` | see section 9 | Updater profile folder. | `app/Sources/FreediveApp/UpdateController.swift` |
| `FREEDIVE_CODEX_BIN`, `PATH` | see section 5 | Find the user's `codex`/agent CLIs. | `app/Sources/FreediveApp/ChatGPTPlanOption.swift`, `app/Sources/FreediveCore/AgentAccounts.swift` |
| `FREEDIVE_ALLOW_CLEARTEXT_BASE_URL` | unset | Onboarding accepts cleartext remote base URLs. | `app/Sources/FreediveApp/OnboardingAgentStep.swift` |
| `FREEDIVE_DECIDER` | unset | Disclosure of the brain's decider. | `app/Sources/FreediveCore/Disclosure.swift` via `AppState.swift` |
| `FREEDIVE_<VENDOR>_BASE_URL` | unset | Disclosure of where data goes (same pattern as section 3). | `app/Sources/FreediveCore/Disclosure.swift`, `app/Sources/FreediveApp/AppState.swift` |
| `FREEDIVE_SOLID` | unset | `1`: solid (non-translucent) floating surfaces. | `app/Sources/FreediveClient/UI/Theme.swift` |
| `OPENAI_API_KEY` | unset | `freedive-client connect --tts openai` speech key. | `app/Sources/freedive-client/Connect.swift` |
| `FREEDIVE_ICON_PREVIEW` | unset | Build tool: keep a 512 px icon preview at this path. | `app/scripts/make_icon.swift` |

Brain child environment built by `BrainLaunch.childEnvironment` (`app/Sources/FreediveCore/BrainLaunch.swift`, used by `app/Sources/FreediveClient/BrainProcess.swift`):

- **Removes** every inherited variable ending in `_API_KEY` and every Keychain account name (`OPENROUTER_API_KEY`, `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `DEEPSEEK_API_KEY`), plus any inherited `FREEDIVE_OWNER_TOKEN`.
- **Sets** the Keychain keys as env vars, `FREEDIVE_OWNER_TOKEN`, `FREEDIVE_APP_KEYS`, `FREEDIVE_EXIT_WITH_APP=1`, `PYTHONUNBUFFERED=1`.
- `app/Sources/FreediveCore/UpdateCheck.swift` also sets `PYTHONUNBUFFERED=1` for the brain's update commands.

Test fixture app (test-only, `app/Sources/FixtureApp/main.swift`): `FIXTURE_ACTIVATE` (`1` = activate on launch), `FIXTURE_SCENARIO` (`popover` or `menu`), `FIXTURE_LOG` (`1` = log input events to stderr).

## 11. Rust clients (Windows, Linux) and owner proof

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_OWNER_TOKEN` | unset | Owner token (>= 32 chars). The client uses it only when `FREEDIVE_OWNER_BRAIN` equals the brain URL it connects to. | `clients/core/src/owner.rs` (`TOKEN_ENV`, `from_env`) |
| `FREEDIVE_OWNER_BRAIN` | unset | Brain URL the token belongs to; launchers set `ws://127.0.0.1:8765/v1/session`. | `clients/core/src/owner.rs` (`BRAIN_ENV`) |
| `FREEDIVE_<VENDOR>_BASE_URL` | unset | Disclosure of where data goes. | `clients/core/src/disclosure.rs` (`env_base_url`), used by `clients/core/src/runner.rs` |
| `HOME`, `USERPROFILE` | OS | Locate `~/.freedive/client-consent.json`. Windows tries `USERPROFILE` first; others try `HOME` first. | `clients/core/src/consent.rs` |
| `FREEDIVE_APP_ID` | `ai.freedive.app` | Linux: app id registered with the xdg-desktop-portal before binding the stop shortcut. Must match an installed `.desktop` file. | `clients/linux/src/portal_dbus.rs`, `clients/linux/src/monitor.rs` |
| `XDG_SESSION_TYPE` | unset | Linux: `wayland` or `x11` picks the display backend. | `clients/linux/src/display.rs` (via `clients/linux/src/lib.rs`) |
| `WAYLAND_DISPLAY` | unset | Linux: non-empty means Wayland. | `clients/linux/src/display.rs` |
| `DISPLAY` | unset | Linux: non-empty means X11 (checked after Wayland). | `clients/linux/src/display.rs` |

The Windows client starts the brain with `python -I -B -m freedive.cli serve --only-named-hosted` and sets `FREEDIVE_EXIT_WITH_APP=1` and `FREEDIVE_OWNER_TOKEN` (`clients/windows/src/brain.rs`).

Compile-time Cargo variables (`env!`): `CARGO_PKG_VERSION`, `CARGO_PKG_VERSION_MAJOR`, `CARGO_PKG_VERSION_MINOR` (`clients/linux/src/lib.rs`, `clients/windows/src/lib.rs`); `CARGO_MANIFEST_DIR`, `CARGO_BIN_EXE_freedive-linux`, `CARGO_BIN_EXE_freedive-windows`, `CARGO_BIN_EXE_freedive-fixture` (tests only).

## 12. Installers and packaging

### 12.1 One-line installer: `docs/install.sh`

| Variable | Default | Purpose |
|---|---|---|
| `FREEDIVE_INSTALL_DIR` | macOS: `/Applications` (or `~/Applications` if not writable); Linux: `~/.local/bin` | Install destination. |
| `FREEDIVE_NO_OPEN` | `0` | `1`: do not open the app when done. |
| `FREEDIVE_RELEASE_URL` | `https://github.com/rohitmaxxx/freedive/releases/latest/download` | Mirror for release files (`https://` or `file://`). Checksums are still verified against `SHA256SUMS` from the same base. |
| `FREEDIVE_OS` | `$(uname -s)` | Override OS detection (tests). |
| `FREEDIVE_ARCH` | `$(uname -m)` | Override arch detection (tests). |
| `TMPDIR` | `/tmp` | Download scratch folder. |
| `HOME` | OS | `~/Applications`, `~/.local/bin`. |

The repo is hard-coded: `REPO='rohitmaxxx/freedive'`. The script fails if `REPO` still contains `{{`, which is a template guard.

### 12.2 Source install and app bundle

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_SIGNING` | `adhoc` in `bundle.sh`; `stable` in `scripts/install.sh` | `adhoc` or `stable` (local identity, keeps macOS permissions across rebuilds). Anything else exits 2. | `app/scripts/bundle.sh`, `scripts/install.sh`, `Makefile` |
| `FREEDIVE_LOCAL_SIGN` | `0` | Legacy: `1` = `FREEDIVE_SIGNING=stable`. | `app/scripts/bundle.sh` |
| `FREEDIVE_SIGN_ID` | unset | `Developer ID Application: Name (TEAMID)`: hardened runtime + timestamp, ready to notarize. | `app/scripts/bundle.sh`, `scripts/dmg_brain.py` (`plan`), `scripts/build_dmg.sh` |
| `FREEDIVE_CONFIG` | `release` | Swift build config (`debug` for faster builds). `scripts/install.sh --debug` exports it. | `app/scripts/bundle.sh`, `scripts/install.sh` |
| `HOME` | OS | Local signing keychain `~/Library/Keychains/freedive-signing.keychain-db`. | `app/scripts/bundle.sh`, `app/scripts/local-identity.sh`, `scripts/install.sh`, `Makefile` |
| `SWIFT_VERSION` | (derived) | Set internally from `swift --version`; not an input. | `scripts/install.sh` |

### 12.3 DMG build and check

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_DMG_WORK` | `build/dmg` | Intermediate files. | `scripts/build_dmg.sh` |
| `FREEDIVE_DMG_DIST` | `dist` | Output folder (`Freedive.dmg`, `SHA256SUMS`). | `scripts/build_dmg.sh` |
| `FREEDIVE_SIGN_ID` | unset | Without it: ad-hoc signature, no notarization. | `scripts/dmg_brain.py` |
| `FREEDIVE_NOTARY_PROFILE` | unset | `notarytool` keychain profile name. | `scripts/dmg_brain.py`, `scripts/build_dmg.sh` |
| `FREEDIVE_NOTARY_KEY` | unset | Path to App Store Connect API key (`.p8`). All three of KEY/KEY_ID/ISSUER, or none. | `scripts/dmg_brain.py` |
| `FREEDIVE_NOTARY_KEY_ID` | unset | App Store Connect key ID. | `scripts/dmg_brain.py` |
| `FREEDIVE_NOTARY_ISSUER` | unset | App Store Connect issuer ID. | `scripts/dmg_brain.py` |
| `FREEDIVE_CHECK_OUT` | `build/dmg/check` | Output root for `check_dmg.sh` runs. | `scripts/check_dmg.sh` |
| `HOME`, `USER`, `LOGNAME` | OS | Leak check for the home path; passed to the app's `--self-test` under `env -i`. | `scripts/check_dmg.sh` |
| `HOME` | OS | Home-path leak needles; minimal env for the smoke test. | `scripts/dmg_brain.py` |

`scripts/dmg_brain.py` also strips inherited `PIP_*` and `PYTHON*` variables and sets `PIP_CONFIG_FILE=/dev/null`, `PIP_NO_INPUT=1`, `TMPDIR`, `UV_CONFIG_FILE=/dev/null`, `UV_NO_CONFIG=1` for its child processes.

### 12.4 Linux AppImage

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `FREEDIVE_OS_RELEASE` | `/etc/os-release` | File read to suggest the PipeWire install command. | `clients/linux/packaging/AppRun` |
| `FREEDIVE_OWNER_TOKEN`, `FREEDIVE_OWNER_BRAIN` | n/a | **Unset** on entry, then set to a fresh token and `ws://127.0.0.1:8765/v1/session` when AppRun starts the brain. | `clients/linux/packaging/AppRun` |
| `PYTHONNOUSERSITE` | n/a | Sets `1`. | `clients/linux/packaging/AppRun` |
| `CARGO_HOME` | `$HOME/.cargo` | Remapped out of the binary. | `clients/linux/packaging/build-appimage.sh` |
| `HOME` | OS | Remapped out of the binary; leak check. | `clients/linux/packaging/build-appimage.sh` |
| `RUSTFLAGS`, `CARGO_TARGET_DIR` | n/a | Sets them (path remapping; own target dir). | `clients/linux/packaging/build-appimage.sh` |

### 12.5 Windows MSI and launchers

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `CARGO_HOME` | `$HOME\.cargo` | Remapped out of the binary. | `clients/windows/packaging/build-msi.ps1` |
| `RUSTFLAGS` | inherited | Saved, replaced with `crt-static` + path remaps for the build, then restored. | `clients/windows/packaging/build-msi.ps1` |
| `PIP_*` | inherited | All removed; then `PIP_CONFIG_FILE=nul`, `PIP_NO_INPUT=1` set. | `clients/windows/packaging/build-msi.ps1` |
| `ProgramFiles`, `ProgramData`, `TEMP`, `Path` | OS | Installed-MSI checks (install dir, Start-menu shortcut, clean PATH). | `clients/windows/packaging/check-msi.ps1` |
| `FREEDIVE_OWNER_TOKEN`, `FREEDIVE_OWNER_BRAIN` | n/a | Cleared, then set when the launcher starts the brain. | `clients/windows/packaging/freedive.cmd` |
| `ERRORLEVEL` | n/a | Cleared so a stale variable cannot mask exit codes. | `clients/windows/packaging/freedive.cmd` |

`build-msi.ps1` takes parameters (`-PythonVersion`, `-PythonSha256`, `-HostPython`, `-Version`, `-WixVersion`), not env vars. `tests/test_windows_msi_python.py` checks that `FREEDIVE_PY_URL` and `FREEDIVE_PY_SHA256` do **not** appear in the launchers.

## 13. Makefile and build tooling

| Variable | Default | Purpose | Source |
|---|---|---|---|
| `HOME` | OS | `make forget-signing` removes the local signing keychain and its password file. | `Makefile` |
| `RUSTUP` | `command -v rustup` or `/opt/homebrew/opt/rustup/bin/rustup` | Overridable (`?=`) rustup path for the Linux cross-check. | `Makefile` |
| `FREEDIVE_PYTHON` | n/a | Sets it to `.venv/bin/python` for `cargo test` and `clients/linux/scripts/e2e.sh`. | `Makefile` |
| `FREEDIVE_SIGNING` | n/a | Sets `stable` (`make app`, `app-debug`) or `adhoc` (`app-adhoc`). | `Makefile` |
| `RUSTFLAGS`, `RUSTC`, `CARGO_TARGET_DIR`, `PATH` | n/a | Sets them for pinned-toolchain cargo runs. | `Makefile` |
| `PYTHON` | `python3` | Interpreter for the tools venv when `uv` is absent. | `scripts/ci/tools.sh` |

## 14. Dev, benchmark and e2e scripts

| Variable | Default | Purpose | Source | Scope |
|---|---|---|---|---|
| `FREEDIVE_PORT` | `8765` | Brain port for the control socket. | `app/scripts/brain_ctl.py` | dev |
| `FREEDIVE_CTL_TIMEOUT` | `120` | Control socket timeout (s). | `app/scripts/brain_ctl.py` | dev |
| `FREEDIVE_CLIENT` | `app/.build/debug/freedive-client` | Client binary for the pointer bench. (In the e2e shell scripts it is a local variable, not an input.) | `app/scripts/bench_pointer.py` | bench |
| `BENCH_APP` | `FixtureApp` | Target app name. | `app/scripts/bench_pointer.py` | bench |
| `BENCH_VARIANTS` | unset | Variant selection. | `app/scripts/bench_pointer.py` | bench |
| `BENCH_RECTS` | unset | JSON element rects override. | `app/scripts/bench_pointer.py` | bench |
| `BENCH_CODEX_START_MS` | `0` | Simulated Codex start-up delay in the generated stub. The script also deletes every `*_API_KEY` from its own environment. | `scripts/bench_speed.py` | bench |
| `PYTHON` | `python3` (background) / `.venv/bin/python` (guide, update) | Brain interpreter. | `app/scripts/e2e_background.sh`, `app/scripts/e2e_guide.sh`, `app/scripts/e2e_update.sh` | test |
| `E2E_LOG` | `.scratch/e2e`, `.scratch/e2e-guide` | Log folder. | `app/scripts/e2e_background.sh`, `app/scripts/e2e_guide.sh` | test |
| `E2E_PORT` | `8799` | Brain port for the guide e2e. | `app/scripts/e2e_guide.sh` | test |
| `FIXTURE_PYTHON` | `/usr/bin/python3` | Python with PyGObject for GTK fixtures. | `clients/linux/scripts/e2e.sh` | test |
| `FREEDIVE_E2E_INNER` | unset | Re-exec guard inside `dbus-run-session`. | `clients/linux/scripts/e2e.sh` | test |

`clients/linux/scripts/e2e.sh` sets `DISPLAY`, `NO_AT_BRIDGE=0`, `GTK_A11Y=atspi`, `FREEDIVE_LINUX_E2E=1`, `FREEDIVE_FIXTURE_STATUS`, `FREEDIVE_OTHER_STATUS`. The e2e scripts set `PYTHONPATH=src` and `FREEDIVE_FAKE_SCRIPT_FILE`. `app/scripts/e2e_update.sh` sets `FREEDIVE_UPDATE_TEST_FEED` and `FREEDIVE_UPDATE_TEST_KEYS`. `CLIENTPID`, `BRAINPID` and `SERVER` are internal.

## 15. Tests (all test-only)

### 15.1 Rust tests

| Variable | Purpose | Source |
|---|---|---|
| `FREEDIVE_PYTHON` | Python with the brain installed. If unset, brain e2e tests skip. | `clients/core/tests/brain_e2e.rs`, `clients/linux/tests/xvfb_e2e.rs`, `clients/windows/tests/brain_platform.rs`, `clients/windows/tests/e2e_windows.rs` |
| `FREEDIVE_LINUX_E2E` | `1` runs the Xvfb e2e. | `clients/linux/tests/xvfb_e2e.rs` |
| `FREEDIVE_WINDOWS_E2E` | `1` runs the desktop e2e (CI sets it). | `clients/windows/tests/e2e_windows.rs` |
| `FREEDIVE_FIXTURE_STATUS`, `FREEDIVE_OTHER_STATUS` | JSON status files written by the GTK fixtures. | `clients/linux/tests/xvfb_e2e.rs` |

These tests remove `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `OPENROUTER_API_KEY` and `FREEDIVE_OWNER_TOKEN` from the brain they spawn. `clients/linux/tests/bare_launch.rs` removes `DISPLAY` and `WAYLAND_DISPLAY`.

### 15.2 Swift tests (`app/Tests/`)

| Variable | Purpose | Source |
|---|---|---|
| `FREEDIVE_E2E_GUIDE` | `1` runs the Guide e2e. | `app/Tests/FreediveClientTests/GuideEndToEndTests.swift` |
| `FREEDIVE_E2E_KEYS` | `1` runs the Keychain-keys e2e (also needs `OPENROUTER_API_KEY`). | `app/Tests/FreediveClientTests/KeysEndToEndTests.swift` |
| `FREEDIVE_E2E_TRANSIENT` | `1` runs the transient-targets e2e. | `app/Tests/FreediveClientTests/TransientTargetsEndToEndTests.swift` |
| `FREEDIVE_KEYCHAIN_TESTS` | `1` allows tests that write and delete login Keychain items. | `app/Tests/FreediveClientTests/BrainProcessTests.swift` |
| `FREEDIVE_LIVE_AX` | `1` runs real Accessibility tests (needs AX permission). | `app/Tests/FreediveClientTests/SecureFieldMaskLiveTests.swift` |
| `FREEDIVE_REPLY_WAV` | Path to also write spoken-reply audio to. | `app/Tests/FreediveClientTests/SpokenReplyTests.swift` |
| `FREEDIVE_KEYCHAIN_SERVICE` | Defaults to `ai.freedive.tests` under `app/scripts/test.sh`. | `app/scripts/test.sh` |

### 15.3 Python tests (`tests/`)

| Variable | Purpose | Source |
|---|---|---|
| `CODEX_STUB_MODE`, `CODEX_STUB_START_MS`, `CODEX_STUB_LOG`, `CODEX_STUB_LINES` | Behaviour of the fake Codex CLI. | `tests/codex_stub.py` |
| `TEST_APPDIR`, `TEST_STARTUP`, `TEST_EXIT` | Fake brain/client for AppRun signal tests. | `tests/test_linux_appimage_signals.py` |
| `TEST_DIR` | Fake AppImage dir for the PipeWire check. | `tests/test_linux_appimage_pipewire.py` |
| `FREEDIVE_MODELS_DIR` | Set per test to an empty temp folder (autouse fixture). | `tests/conftest.py` |
| `FREEDIVE_NAMED`, `FREEDIVE_KEPT_LOCAL` | Set to prove they are ignored. | `tests/test_local_planner_keeps_jobs_local_1220.py` |
| `FREEDIVE_NEMOTRON_API_KEY` | Set to prove no key is sent to Nemotron. `src/` never reads it. | `tests/test_nemotron_decider.py` |
| `GITHUB_TOKEN` | Set to prove the updater never sends it. | `tests/test_update.py` |
| `FREEDIVE_TEST_TOKEN`, `TEST_PROXY_TOKEN`, `CUSTOM_OLLAMA_KEY`, `MY_CLAUDE`, `TEST_A`, `TEST_G`, `TEST_GEMINI_KEY`, `TEST_OPENAI_KEY` | Arbitrary names for redaction and `--key-env` tests. | various `tests/test_*.py` |
| `SOCKS_PROXY`, `HTTP_PROXY`, `HTTPS_PROXY`, `ALL_PROXY`, `http_proxy` | Proxy-password redaction and proxy bypass tests. | `tests/test_redact.py`, `tests/test_live.py`, `tests/test_task_failure_messages.py` |
| `COLUMNS` | Terminal width for report wrapping. | `tests/test_report_width.py` |
| `FREEDIVE_OS`, `FREEDIVE_ARCH`, `FREEDIVE_INSTALL_DIR`, `FREEDIVE_NO_OPEN`, `FREEDIVE_RELEASE_URL` | Drive `docs/install.sh` against a local release. | `tests/test_install_script.py` |
| `FREEDIVE_OS_RELEASE` | Drive AppRun's distro detection. | `tests/test_linux_appimage_pipewire.py` |
| `FREEDIVE_SIGNING` | Bad value must exit 2. | `tests/test_bundle_signing.py` |

Many other tests set the production variables above (`FREEDIVE_PROVIDER`, `FREEDIVE_*_BASE_URL`, API keys, `HOME`, `USERPROFILE`, `PATH`).

## 16. CI and release (`.github/workflows/`)

Only names are listed here, never values. No workflow uses `vars.*`.

### `ci.yml`

| Name | Kind | Where | Purpose |
|---|---|---|---|
| `RUST_TOOLCHAIN` | workflow `env` | top level (`"1.98.1"`) | Pinned Rust toolchain. |
| `PYTHONDONTWRITEBYTECODE` | workflow `env` | top level (`"1"`) | No `.pyc` files. |
| `CARGO_TERM_COLOR` | workflow `env` | top level (`never`) | Plain cargo output. |
| `FREEDIVE_WINDOWS_E2E` | step `env` | Windows e2e step (`"1"`) | Enables `clients/windows/tests/e2e_windows.rs`. |
| `FREEDIVE_PYTHON` | written to `$GITHUB_ENV` | Windows client step, linux-e2e job | Python with the brain installed. |
| `GITHUB_ENV` | GitHub-provided | as above | Pass variables to later steps. |

No secrets are referenced in `ci.yml`.

### `release.yml`

| Name | Kind | Where | Purpose |
|---|---|---|---|
| `RUST_TOOLCHAIN` | workflow `env` | top level | Pinned toolchain. |
| `HAS_SIGNING` | job `env` (dmg) | from `secrets.MACOS_CERT_P12`, `secrets.MACOS_CERT_PASSWORD` | Signing secrets present. |
| `HAS_NOTARY` | job `env` (dmg) | from `secrets.NOTARY_KEY`, `secrets.NOTARY_KEY_ID`, `secrets.NOTARY_ISSUER` | Notary secrets present. |
| `SET_CERT_P12`, `SET_CERT_PASSWORD`, `SET_NOTARY_KEY`, `SET_NOTARY_KEY_ID`, `SET_NOTARY_ISSUER` | step `env` (booleans) | "all set or all absent" check | Refuse a half-configured release environment. |
| `CERT_P12`, `CERT_PASSWORD`, `SIGN_ID` | step `env` | keychain step, from `secrets.MACOS_CERT_P12`, `secrets.MACOS_CERT_PASSWORD`, `secrets.MACOS_SIGN_ID` | Import the Developer ID certificate into a temp keychain. |
| `FREEDIVE_SIGN_ID` | written to `$GITHUB_ENV` | keychain step | Consumed by `scripts/build_dmg.sh`. |
| `NOTARY_KEY` | step `env` | from `secrets.NOTARY_KEY` | Written to `$RUNNER_TEMP/notary.p8`. |
| `FREEDIVE_NOTARY_KEY` | written to `$GITHUB_ENV` | notary step | Path of the `.p8` file. |
| `FREEDIVE_NOTARY_KEY_ID`, `FREEDIVE_NOTARY_ISSUER` | step `env` | DMG build, from `secrets.NOTARY_KEY_ID`, `secrets.NOTARY_ISSUER` (only if `HAS_NOTARY`) | Notarization. |
| `TAG` | step `env` | from `github.ref_name` | Version checks, cask, draft release. |
| `GH_TOKEN` | step `env` | from `github.token` | `gh api` (SBOM) and `gh release` (draft upload). |
| `GITHUB_REF_NAME`, `GITHUB_REPOSITORY`, `GITHUB_ENV`, `GITHUB_OUTPUT`, `GITHUB_STEP_SUMMARY`, `RUNNER_TEMP` | GitHub-provided | various | Tag check, SBOM endpoint, step I/O, temp files. |

Secrets referenced (names only): `MACOS_CERT_P12`, `MACOS_CERT_PASSWORD`, `MACOS_SIGN_ID`, `NOTARY_KEY`, `NOTARY_KEY_ID`, `NOTARY_ISSUER`, plus the built-in `github.token`. The dmg job runs in the GitHub Environment `release`, which holds the signing and notary secrets. Without them the DMG is ad-hoc signed and not notarized.

### `codeql.yml`, `scorecard.yml`

No `env:` entries and no secrets. `scorecard.yml` requests `id-token: write` to sign results for the public Scorecard API.

## 17. Unverified / open questions

1. **FastMCP settings may read `.env`.** `src/freedive/mcp/__init__.py` subclasses `FastMCP` from the `mcp` package, and `pydantic-settings` and `python-dotenv` are pinned in `pyproject.toml`. In upstream `mcp`, FastMCP settings typically use `env_prefix="FASTMCP_"` and `env_file=".env"`, so `FASTMCP_*` variables (and a `.env` in the working directory) may affect the MCP server. No installed `mcp` package was available to confirm this for the pinned version.
2. **Third-party library env reads are not listed.** Examples: `httpx` proxy and SSL variables where `trust_env` is not disabled, `websockets` proxy handling, `SSL_CERT_FILE` via OpenSSL, Hugging Face or model-runtime variables in on-device speech dependencies, and `PYTHON*` interpreter variables (the launchers use `python -I`, which ignores most of them).
3. **`FREEDIVE_GROQ_BASE_URL` has no default** and `groq` has no key names, so the `groq:` STT vendor seems to need both set by the user. The behaviour with an empty base URL was not traced.
4. **`DEEPGRAM_API_KEY`** is in the key table and the key report, but no provider or STT path reads it. It may be reserved or left over.
5. **Owner-proof HMAC labels contain the brand** (`b"freedive owner app\n"`, `b"freedive owner brain\n"` in `src/freedive/server/__init__.py`, matched in `app/Sources/FreediveCore/BrainLaunch.swift` and `clients/core/src/owner.rs`). They are not env vars, but the brain, Mac app and Rust clients must all use the same renamed label, or the owner proof fails across components.
6. `clients/core/src/disclosure.rs` says "the public export renames the prefix". That suggests upstream generates the public tree from a private one with a prefix rename. Whether the Freedive rename touched every place the prefix is built at runtime (Python f-string, Swift string interpolation, Rust `format!`) was not checked here.
