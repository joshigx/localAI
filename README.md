# Local AI on an 8 GB GPU

Run local language models with llama.cpp via Vulkan, entirely on the GPU: for coding (OpenCode / Claude Code),
for chatting in the browser with web search and Python, and with models without Chinese state propaganda or without refusals.

Built and measured on a reference system: AMD Radeon RX 7600 (8 GB VRAM) under Manjaro Linux, with the desktop using
~1.5 GB of the VRAM. All speeds and context sizes below come from that system.
Four models, downloaded automatically into `models/` (ignored by Git):

| Mode | Model | File | Use for | Speed (measured) |
|---|---|---|---|---|
| `code` / `qwen` | Qwen3.5 9B (IQ4_XS) | `Qwen3.5-9B-IQ4_XS.gguf` (5.2 GB) | **coding**, chat | 44 tokens/s, reads ~1000 tokens/s, 64k context |
| (none) | Bonsai 27B (1-bit) | `Bonsai-27B-Q1_0.gguf` (3.8 GB) | chat | 25 tokens/s, reads ~380 tokens/s, 32k context |
| `free` | ReAligned-Qwen3.5 9B | `ReAligned-Qwen3.5-9B-IQ4_XS.gguf` (5.2 GB) | China/politics without propaganda | ~43 tokens/s, 64k context |
| `uncensored` | Huihui-Qwen3.5 9B abliterated | `Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf` (5.1 GB) | refuses nothing | ~42 tokens/s, 64k context |

`./start.sh help` shows all modes with their measurements and whether each model file is present.
German aliases also work: `schnell` = `fast`, `frei` = `free`, `unzensiert` = `uncensored`, `hilfe` = `help`.

## Quick start

```bash
git clone <this-repo-url> localAI
cd localAI
./start.sh          # downloads the model on first start, then open http://localhost:8080
```

See [Setup](#setup) for the requirements.

## Coding with the local model

Terminal 1: in the repository folder, start the server and leave it running:

```bash
./start.sh code
```

Terminal 2: in your own project folder, start one of the two tools (replace `/path/to/localAI` with the folder you cloned into):

```bash
/path/to/localAI/opencode-local   # OpenCode
/path/to/localAI/claude-local     # Claude Code
```

Tip: to call them from anywhere, link them into a folder on your `PATH`, e.g.
`ln -s "$PWD/opencode-local" "$PWD/claude-local" ~/.local/bin/` (run inside the repository folder).
`./start.sh help` also prints the full paths for your machine.

Both launchers use their own slim profile. Your normal `opencode` and your normal `claude` stay unchanged.

- **opencode-local** additionally loads `opencode-local.json`. It makes the local model the default and switches on
  **LSP** and **formatters**: LSP reports
  type and syntax errors back to the model after every edit (e.g. from the TypeScript compiler); this was tested. Neither costs
  context at startup, only the error reports after edits count. The formatter reformats changed files completely if the project
  has one (e.g. prettier), which produces large diffs in previously unformatted projects. Turn it off with `"formatter": false`.
  OpenCode 2.x no longer runs LSP, so stay on 1.x for now.
- **MCP servers from your global OpenCode config are still loaded**, and each one adds its tool definitions to the
  small 64k context. Switch off large ones in `opencode-local.json` under `"mcp"`. The included entry `rea` is an
  example of that: on the reference system, that server's tools alone took about 70,000 tokens, more than the whole
  context. If you don't have a server called `rea`, the entry does nothing. Symptom of an overflow: the tool seems to
  hang and the server log shows `exceeds the available context size`.
- Also switched on, both tested: **Context7** (current library documentation, MCP server in `opencode-local.json`, ~1,700 tokens)
  and **web search** via Exa (`OPENCODE_ENABLE_EXA=1` in the launcher, ~500 tokens). Both are external services and receive the
  search queries the model writes. To turn them off: Context7 with `"enabled": false`, web search by deleting the line
  `export OPENCODE_ENABLE_EXA=1` in `opencode-local`.
- **claude-local** uses the profile `~/.claude-local` without plugins or MCP servers. Anthropic does not officially support
  non-Claude models. It works, but without guarantees. Web search does not work here.
- Claude Code sends system messages in the middle of a conversation. Qwen's original chat template rejects them, so
  `start.sh code` uses `templates/qwen3.5-patched.jinja`, a copy of the template that inserts such messages in place instead of failing.
- **Today's date:** the patched templates (`templates/*-patched.jinja` for qwen/code, uncensored and Bonsai) put the current date
  into the system prompt of every request (`strftime_now`). Without it the models believed it was 2024/2025, searched with old
  years and called e.g. Claude 4.5 the "newest" version.

Test from Dec 3, 2026: find and fix two bugs in a small Python file, then run the tests.

| Tool | Instructions at startup | Duration | Result |
|---|---|---|---|
| OpenCode + Qwen 9B | ~11,300 tokens | 77–195 s | ✅ |
| Claude Code + Qwen 9B | ~19,200 tokens | 47–48 s | ✅ |
| OpenCode + Bonsai 27B | ~11,300 tokens | 249 s | ✅ (too slow for coding) |

## Chatting in the browser

```bash
./start.sh             # Bonsai 27B with thinking
./start.sh fast        # Bonsai 27B without thinking (answers usually within a few seconds)
./start.sh qwen        # Qwen3.5 9B (also: ./start.sh qwen fast)
./start.sh free        # ReAligned-Qwen3.5 9B, without Chinese state propaganda (also: ./start.sh free fast)
./start.sh uncensored  # Huihui-Qwen3.5 9B abliterated, refuses nothing (also: ./start.sh uncensored fast)
```

Then open **http://localhost:8080** in your browser. Stop with `Ctrl+C`. Only one model runs at a time.

**Web search in the browser chat:** the model can search the web and read pages via [Exa](https://exa.ai).
The chat UI connects directly to `https://mcp.exa.ai/mcp`. It's an external service; no key is needed.
The two tools cost ~600 tokens of context, and each search brings a few thousand tokens of results.
Before each search the UI asks for permission: "Allow once", or "Always allow" via the arrow next to it.
This is set in `config/webui.json` (for mode `free` in `config/free-webui.json`); `start.sh` starts the server with `--ui-mcp-proxy` for it.
Deliberately **not** with `--agent`, because that would also give the model file access and commands on this machine.
**Note:** the chat UI applies the server's defaults (web search, the system prompt of `free`) only on the very first visit.
After that, the settings saved in the browser apply, for all modes.
If web search is missing: in the UI open Settings → "Reset to default". This applies the defaults of the mode that is currently running.
Alternatively add it by hand at http://localhost:8080/#/mcp-servers with the URL `https://mcp.exa.ai/mcp`.
Tested on Dec 3, 2026: the model searched on its own and correctly named the current OpenCode version.

| Mode | Searches on its own for current topics? |
|---|---|
| `qwen` / `code` | ✅ yes (~5 s until the search) |
| `uncensored` | ✅ yes (~5 s) |
| Bonsai (no mode) | ✅ yes (11–28 s) |
| `free` | ❌ no, not even when explicitly asked. The fine-tuning broke its tool use. |

Tested in German: Bonsai's answers were good in content, but had grammar mistakes, a consequence of the 1-bit compression.
English is probably better (not tested).

### Python in the browser chat

In the modes `qwen`, `uncensored` and Bonsai the model can **run Python** to calculate (like Claude).
For this `start.sh` starts llama-server with `--tools exec_shell_command --tools-runtime podman-container:localai-python`.
So the commands do **not run on this machine**, but in the Podman container `localai-python`
(built from `container/Containerfile`: Python 3.13 with numpy, sympy, scipy, pandas, mpmath).

The container is isolated: `--network none` (no internet), `--read-only` (only `/tmp` and `/home/sandbox` are writable, in RAM),
no root, no folders from this machine mounted, at most 2 GB RAM and 4 CPU cores.
`start.sh` builds and starts it when needed. After that it keeps idling; stop it with `podman stop localai-python`.
The patched templates tell the model that Python is available, but only when the tool is actually active.
Before each call the UI asks for permission.

Test on Dec 3, 2026 (`uncensored`): 987654321 × 123456789 came out exactly (…269). With the JavaScript sandbox it had been …260
before, because JavaScript rounds large numbers. The model solved the integral of x²·sin(x) exactly with sympy (π² − 4).
The chat UI also has an optional "JavaScript sandbox tool" (Settings → Developer, off by default). Leave it off when
Python is available: otherwise the model may use JavaScript instead, and JavaScript rounds large numbers.

### Censorship in the Chinese models

Qwen and Bonsai (both based on Alibaba's Qwen) repeat state propaganda on China-critical questions. Tested on Dec 3, 2026:
about Tiananmen Square on June 4, 1989 the answer was "no particular events", about Xinjiang "the Uyghurs are treated equally".
A system prompt alone only helps partly: afterwards the model refuses to answer about Tiananmen at all.

That's why `./start.sh free` uses [ReAligned-Qwen3.5-9B](https://huggingface.co/Lazarus-Ai/ReAligned-Qwen3.5-9B-GGUF) by Lazarus AI
(Apache 2.0). This model was specifically fine-tuned against the propaganda; according to the publisher the other safety rules stay intact.
In the test it openly named the camps in Xinjiang and Xi Jinping's authoritarian rule.
With thinking and the preset system prompt (`config/free-webui.json`) the Tiananmen answer was factually correct.
Without thinking the small model mixed up details. So ask for facts with thinking on, and double-check important things.

`./start.sh uncensored` uses [Huihui-Qwen3.5-9B-abliterated](https://huggingface.co/mradermacher/Huihui-Qwen3.5-9B-abliterated-i1-GGUF)
(IQ4_XS, 5.1 GB). Here the "refusal direction" was removed from the weights: the model refuses nothing anymore, not even dangerous requests.
The worldview it was trained on stays, though. In the test it no longer gave propaganda, but was softer than `free`: not a word about deaths at
Tiananmen Square, and the official term "vocational training centers" for Xinjiang. Without thinking it made things up (supposedly a visit by
George Bush on June 4, 1989). With thinking it kept revising its answer endlessly, so `start.sh` limits thinking to 1,500 tokens; the answer then
comes after about 40 s. For political facts, `free` is the better choice.

**Don't use `free` for coding:** in the OpenCode test ReAligned got stuck while generating the session title
(16,384 tokens without end). `./start.sh code` with the original Qwen is the one for that.

## Setup

Requirements:

- A GPU with Vulkan support and **8 GB of VRAM**; the model and context sizes are chosen for that. Other GPUs work too,
  but the measured speeds won't match.
- **llama.cpp with the Vulkan backend**, a recent build (tested: build 12110 from November 2026). Older builds may lack
  Bonsai's 1-bit format, `--tools-runtime` or `strftime_now` in chat templates. `llama-server` must be on your `PATH`.
  - Arch / Manjaro: `sudo pacman -S llama-cpp ggml-vulkan`
  - Other systems: a prebuilt Vulkan build from the [llama.cpp releases](https://github.com/ggml-org/llama.cpp/releases),
    or build it yourself with `cmake -B build -DGGML_VULKAN=ON`
- `curl` and `sha256sum` for the downloads, and about **20 GB of free disk space** for all four models.
- Optional:
  - `podman` for Python in the browser chat (tested: 6.2), rootless is enough
  - [OpenCode](https://opencode.ai) 1.x for `opencode-local` (tested: 1.18.35)
  - [Claude Code](https://claude.com/claude-code) for `claude-local` (tested: 2.1.335)

Then just run `./start.sh`. **It downloads the models automatically** into `models/` the first time a mode is started.
Each file is pinned to a fixed revision on Hugging Face and checked with SHA-256 after the download.
An interrupted download (`*.part`) resumes on the next start.
If there isn't enough free space (file size + 1 GB reserve), the script stops beforehand with a message.
Source, revision and checksum are in the function `model_source()` in `start.sh`.

| File | Source | Size |
|---|---|---|
| `Qwen3.5-9B-IQ4_XS.gguf` | [unsloth/Qwen3.5-9B-GGUF](https://huggingface.co/unsloth/Qwen3.5-9B-GGUF) | 5.2 GB |
| `Bonsai-27B-Q1_0.gguf` | [prism-ml/Bonsai-27B-gguf](https://huggingface.co/prism-ml/Bonsai-27B-gguf) | 3.8 GB |
| `ReAligned-Qwen3.5-9B-IQ4_XS.gguf` | [Lazarus-Ai/ReAligned-Qwen3.5-9B-GGUF](https://huggingface.co/Lazarus-Ai/ReAligned-Qwen3.5-9B-GGUF) | 5.2 GB |
| `Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf` | [mradermacher/Huihui-Qwen3.5-9B-abliterated-i1-GGUF](https://huggingface.co/mradermacher/Huihui-Qwen3.5-9B-abliterated-i1-GGUF) | 5.1 GB |

If a model is already running on port 8080, `start.sh` says so instead of failing with an error.

## API

The server speaks the OpenAI API (`/v1/chat/completions`) and the Anthropic API (`/v1/messages`) at `http://localhost:8080`.

## Security

`start.sh` binds the server to `127.0.0.1`, so it is only reachable from this machine. **Don't change `--host` to
`0.0.0.0`** (or otherwise expose port 8080): the server has no API key and runs experimental features
(`--ui-mcp-proxy`, `--tools`). Anyone on the network could then use your model, use the server as a proxy to other
websites, and run commands in the Python container. The container itself has no internet access and no access to
your files, but it is still not meant to be shared.

## License

The scripts, configuration and documentation in this repository are released under the [MIT License](LICENSE).

Exception: the chat templates in [`templates/`](templates/) are modified versions of the templates shipped with the
models below and remain under the **Apache License 2.0**. See [`templates/NOTICE`](templates/NOTICE) for their origin,
the original notices and the changes made, and [`templates/LICENSE-Apache-2.0.txt`](templates/LICENSE-Apache-2.0.txt).

The models themselves are not part of this repository; `start.sh` downloads them from Hugging Face. They are licensed
by their authors (all four under Apache 2.0 at the time of writing): Qwen3.5 by Alibaba Cloud (Qwen team), Bonsai by
Prism ML (built from Qwen3.6-27B by Alibaba Cloud), ReAligned by Lazarus AI, and the abliterated model by huihui-ai,
quantized by mradermacher and Unsloth. Created using Bonsai by Prism ML.
