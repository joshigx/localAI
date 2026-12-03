#!/usr/bin/env bash
# Starts a local AI model with llama.cpp + Vulkan on an 8 GB GPU (reference system: AMD RX 7600).
# Chat in the browser: http://localhost:8080   (stop with Ctrl+C)
#
#   ./start.sh code            -> Qwen3.5 9B for coding (OpenCode / claude-local), 64k context
#   ./start.sh                 -> Bonsai 27B (1-bit) for chatting, with thinking
#   ./start.sh fast            -> Bonsai 27B, without thinking
#   ./start.sh qwen            -> Qwen3.5 9B for chatting, with thinking
#   ./start.sh qwen fast       -> Qwen3.5 9B, without thinking
#   ./start.sh free            -> ReAligned-Qwen3.5 9B: without Chinese state propaganda (also: free fast)
#   ./start.sh uncensored      -> Huihui-Qwen3.5 9B abliterated: refuses nothing (also: uncensored fast)
#
# With thinking: more thorough, but every answer takes noticeably longer.
# Overview with measurements:  ./start.sh help
# German aliases also work: schnell = fast, frei = free, unzensiert = uncensored, hilfe = help.
set -euo pipefail
cd "$(dirname "$0")"

# Origin of each model file: Hugging Face repo, pinned revision (commit), SHA-256 and size in bytes.
# The revision is pinned so that exactly the tested file is downloaded.
model_source() {
  case "$1" in
    Bonsai-27B-Q1_0.gguf)
      REPO="prism-ml/Bonsai-27B-gguf"; REV="f10afb355f104535e3e3e98cf7ab7795c72bd292"
      SHA="17ef842e47450caeb8eaa3ebfbbab5d2f2278b62b79be107985fb69a2f819aa0"; SIZE=3803452480 ;;
    Qwen3.5-9B-IQ4_XS.gguf)
      REPO="unsloth/Qwen3.5-9B-GGUF"; REV="3885219b6810b007914f3a7950a8d1b469d598a5"
      SHA="7e918aeca06c52bcb528ea6b04b4ec957e75ee8c0a73138854c0dfcf371ea429"; SIZE=5168653536 ;;
    ReAligned-Qwen3.5-9B-IQ4_XS.gguf)
      REPO="Lazarus-Ai/ReAligned-Qwen3.5-9B-GGUF"; REV="b6324fc67e9a475c43a0956fe50b140768fe187a"
      SHA="ee383d2046db5e62f6b0154b0a854015a37b685252b783b0d3202c8a80fb3a3b"; SIZE=5227897248 ;;
    Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf)
      REPO="mradermacher/Huihui-Qwen3.5-9B-abliterated-i1-GGUF"; REV="4cc15cd6f643e668e18902550f80e2274a212473"
      SHA="1955394cd1aba4b1b6b2107cd3a1caf7f5afdbe04e63bcca4d82d8e6ac49ef5c"; SIZE=5070612128 ;;
    *) echo "Unknown model file: $1"; exit 1 ;;
  esac
}

# Downloads a missing model file (resumes interrupted downloads) and verifies its checksum.
download_model() {
  local file="$1" target="models/$1" part="models/$1.part"
  [[ -f "$target" ]] && return 0
  model_source "$file"
  mkdir -p models
  local have=0 free_bytes
  [[ -f "$part" ]] && have=$(stat -c %s "$part")
  free_bytes=$(df --output=avail -B1 models | tail -1)
  if (( free_bytes < SIZE - have + 1000000000 )); then
    echo "Not enough disk space for $file: needs $(( (SIZE - have) / 1000000000 )) GB + 1 GB reserve, free $(( free_bytes / 1000000000 )) GB."
    exit 1
  fi
  echo "Model $file is missing – downloading it ($(( SIZE / 1000000 )) MB from huggingface.co/$REPO) ..."
  (( have > 0 )) && echo "Resuming interrupted download ($(( have / 1000000 )) MB already there)."
  curl -L --fail --retry 3 -C - --progress-bar -o "$part" "https://huggingface.co/$REPO/resolve/$REV/$file"
  echo "Verifying checksum (SHA-256) ..."
  if [[ "$(sha256sum "$part" | cut -d' ' -f1)" != "$SHA" ]]; then
    echo "ERROR: checksum mismatch – the file is corrupt and will be deleted. Please start again."
    rm -f "$part"
    exit 1
  fi
  mv "$part" "$target"
  echo "Done: $target"
}

# Shows in the help whether a model file is present
model_status() { [[ -f "models/$1" ]] && echo "✓ $1" || echo "✗ $1 missing – downloaded automatically on first start"; }

show_help() {
  cat <<EOF
Local AI on an 8 GB GPU – starts llama-server, chat at http://localhost:8080

Usage:  ./start.sh [MODE] [fast]
        ./start.sh help             this overview

MODES (measured on Dec 3, 2026 on the reference system: AMD RX 7600, 8 GB)

  code        Qwen3.5 9B – for CODING
              $(model_status Qwen3.5-9B-IQ4_XS.gguf) (5.2 GB) · 44 tokens/s · reads ~1000 tokens/s · 64k context
              Then, in your own project folder:  $(pwd)/opencode-local  or  $(pwd)/claude-local
              Solved both test tasks in OpenCode and Claude Code. For chat about China: censored (see free).

  (none)      Bonsai 27B, 1-bit version of Qwen3.6 27B – for CHATTING (default)
              $(model_status Bonsai-27B-Q1_0.gguf) (3.8 GB) · 25 tokens/s · reads ~380 tokens/s · 32k context
              Largest model, but its German has grammar mistakes. Too slow for coding.

  qwen        Qwen3.5 9B (same file as code) – for CHATTING
              Repeats state propaganda on China-critical questions (e.g. Tiananmen: "nothing happened").

  free        ReAligned-Qwen3.5 9B (Lazarus AI) – without Chinese STATE PROPAGANDA      (alias: frei)
              $(model_status ReAligned-Qwen3.5-9B-IQ4_XS.gguf) (5.2 GB) · ~43 tokens/s · 64k context
              Names the camps in Xinjiang and the crackdown at Tiananmen Square. Comes with a preset system prompt
              (config/free-webui.json). Ask for facts WITH thinking; without it the model mixes up details.
              NOT for coding (got stuck in OpenCode) and NO web search:
              it uses no tools, not even when explicitly asked. Knowledge ends around 2025.

  uncensored  Huihui-Qwen3.5 9B abliterated – refuses NOTHING                         (alias: unzensiert)
              $(model_status Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf) (5.1 GB) · ~42 tokens/s · 64k context
              No more refusals, not even for dangerous requests. Softer on China than free.
              Thinking limited to 1,500 tokens (otherwise endless), answer after ~40 s.
              Without thinking it makes up facts.

EXTRA
  fast        Without thinking: answer within a few seconds instead of 20–40 s, but less accurate.  (alias: schnell)
              Works with all modes, e.g.: ./start.sh free fast

WEB SEARCH in the browser chat
              The model can search the web and read pages via Exa (external service, no key needed).
              Tested: qwen/code, uncensored and Bonsai search on their own for current topics. free doesn't.
              These three get today's date with every request (templates/*-patched.jinja);
              otherwise they search with old years and take results from 2025 for current.
              Before each search the UI asks: "Allow once" – or "Always allow" via the arrow next to it.
              Setting: config/webui.json (for mode free: config/free-webui.json)

PYTHON in the browser chat (qwen, uncensored, Bonsai)
              The model can run Python (numpy, sympy, scipy, pandas, mpmath) – in an isolated
              Podman container localai-python: no internet, no files from here, read-only system.
              The UI asks for permission before each call. Built automatically on first start.
              Tip: in Settings → Developer turn off the "JavaScript sandbox tool" –
              JavaScript rounds large numbers, Python calculates exactly.

Only one model runs at a time (port 8080). Stop with Ctrl+C.
More details: README.md
EOF
}

MODE="bonsai"
REASONING="on"
for arg in "$@"; do
  case "$arg" in
    bonsai|qwen|code)          MODE="$arg" ;;
    free|frei)                 MODE="free" ;;
    uncensored|unzensiert)     MODE="uncensored" ;;
    fast|schnell)              REASONING="off" ;;
    help|hilfe|-h|--help)      show_help; exit 0 ;;
    *) echo "Unknown option: $arg"; echo "Overview of all modes: ./start.sh help"; exit 1 ;;
  esac
done

EXTRA=()
CTX=32768
# Chat UI defaults: web search via Exa (config/webui.json)
UI_CONFIG="config/webui.json"
# Sampling settings according to each model card
case "$MODE" in
  bonsai)
    NAME="Bonsai 27B (1-bit)"
    FILE="models/Bonsai-27B-Q1_0.gguf"
    # The model's own template, plus today's date (otherwise it searches with old years)
    EXTRA=(--chat-template-file templates/bonsai-patched.jinja)
    SAMPLING=(--temp 0.7 --top-p 0.95 --top-k 20)
    ;;
  qwen|code)
    NAME="Qwen3.5 9B"
    FILE="models/Qwen3.5-9B-IQ4_XS.gguf"
    # Qwen needs little memory for its context, so 64k fits here
    CTX=65536
    # Patched chat template: allows system messages in the middle of a conversation (needed for Claude Code)
    # and adds today's date (otherwise the model searches with old years)
    EXTRA=(--chat-template-file templates/qwen3.5-patched.jinja)
    if [[ "$MODE" == "code" ]]; then
      NAME="Qwen3.5 9B (coding)"
      SAMPLING=(--temp 0.6 --top-p 0.95 --top-k 20 --min-p 0 --presence-penalty 0)
    elif [[ "$REASONING" == "on" ]]; then
      SAMPLING=(--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0 --presence-penalty 1.5)
    else
      SAMPLING=(--temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --presence-penalty 1.5)
    fi
    ;;
  free)
    # Lazarus AI ReAligned: Qwen3.5 9B, fine-tuned against Chinese state propaganda (Apache 2.0)
    NAME="ReAligned-Qwen3.5 9B"
    FILE="models/ReAligned-Qwen3.5-9B-IQ4_XS.gguf"
    CTX=65536
    # Values from the model card: temperature 0.5-0.8, top-p 0.9-0.95
    SAMPLING=(--temp 0.7 --top-p 0.95 --top-k 20 --min-p 0)
    # Web search + preset system prompt for the chat UI (edit in config/free-webui.json)
    UI_CONFIG="config/free-webui.json"
    ;;
  uncensored)
    # huihui-ai "abliterated": the refusal direction was removed from the weights.
    # The model refuses nothing anymore, not even dangerous requests.
    NAME="Huihui-Qwen3.5 9B abliterated (uncensored)"
    FILE="models/Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf"
    CTX=65536
    # The model's own template plus today's date.
    # Without a limit it keeps revising its answer endlessly and often never answers.
    EXTRA=(--chat-template-file templates/uncensored-patched.jinja
           --reasoning-budget 1500 --reasoning-budget-message "Enough thinking, writing the answer now.")
    # Same values as the original Qwen
    if [[ "$REASONING" == "on" ]]; then
      SAMPLING=(--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0 --presence-penalty 1.5)
    else
      SAMPLING=(--temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --presence-penalty 1.5)
    fi
    ;;
esac

# Python sandbox for the browser chat: an isolated Podman container (no internet, no files from here)
# Not for code (OpenCode/Claude Code bring their own tools) and not for free (uses no tools).
PYTHON_TOOL=()
if [[ "$MODE" != "code" && "$MODE" != "free" ]]; then
  if ! command -v podman >/dev/null; then
    echo "Note: podman is missing – Python in the chat is off."
  else
    if ! podman image exists localai-python; then
      echo "Building the Python sandbox (once, ~1-2 minutes) ..."
      podman build -q -t localai-python container/ >/dev/null
    fi
    if ! podman container exists localai-python; then
      # --network none: no internet · --read-only: read-only system · only /tmp and /home/sandbox are writable (in RAM)
      podman run -d --name localai-python --network none --memory 2g --cpus 4 --pids-limit 256 \
        --cap-drop all --security-opt no-new-privileges --read-only \
        --tmpfs /tmp:rw,size=256m,mode=1777 --tmpfs /home/sandbox:rw,size=256m,mode=1777 \
        localhost/localai-python sleep infinity >/dev/null
    fi
    podman start localai-python >/dev/null
    PYTHON_TOOL=(--tools exec_shell_command --tools-runtime podman-container:localai-python)
    echo "Python in the chat: on (container localai-python, no internet)"
  fi
fi

# If the model file is missing, download it now
download_model "$(basename "$FILE")"

# Is a model already running? Then give a clear message instead of an error at startup
if curl -s -o /dev/null --max-time 2 http://127.0.0.1:8080/health; then
  echo "Port 8080 is in use – is a model already running? Stop it first with Ctrl+C in its terminal."
  exit 1
fi

echo "Starting $NAME (thinking: $REASONING, context: $CTX) ..."
echo "Chat in the browser: http://localhost:8080   (stop with Ctrl+C)"

# -ngl all              all layers on the GPU
# -fa on                Flash Attention (saves memory)
# -c                    context ("memory" per conversation) in tokens
# -ctk/-ctv q8_0        context memory (KV cache) slightly compressed so it fits into 8 GB
# -np 1                 only one conversation at a time (saves memory)
# --fit off             don't shrink anything automatically: rather a clear error if it doesn't fit
# --ui-config-file      chat UI defaults (web search, for mode free also the system prompt)
# --ui-mcp-proxy        enables tools (MCP) in the chat UI. Deliberately NOT --agent:
#                       that would also give the model file access and commands on this machine.
# --tools/--tools-runtime  only exec_shell_command, and inside the container localai-python instead of on this machine
# --host 127.0.0.1      only reachable from this machine. Do NOT change to 0.0.0.0: there is no API key, and anyone on
#                       the network could use the model, the MCP proxy and the Python container (see README, Security).
exec llama-server \
  -m "$FILE" "${EXTRA[@]}" \
  --ui-config-file "$UI_CONFIG" --ui-mcp-proxy "${PYTHON_TOOL[@]}" \
  -ngl all -fa on --fit off \
  -c "$CTX" -ctk q8_0 -ctv q8_0 -np 1 \
  --reasoning "$REASONING" \
  "${SAMPLING[@]}" \
  --host 127.0.0.1 --port 8080
