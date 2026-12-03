#!/usr/bin/env bash
# Startet ein lokales KI-Modell mit llama.cpp + Vulkan auf der RX 7600.
# Chat im Browser: http://localhost:8080   (Beenden mit Strg+C)
#
#   ./start.sh code            -> Qwen3.5 9B fürs Programmieren (OpenCode / claude-local), 64k Kontext
#   ./start.sh                 -> Bonsai 27B (1-Bit) zum Chatten, mit Nachdenken
#   ./start.sh schnell         -> Bonsai 27B, ohne Nachdenken
#   ./start.sh qwen            -> Qwen3.5 9B zum Chatten, mit Nachdenken
#   ./start.sh qwen schnell    -> Qwen3.5 9B, ohne Nachdenken
#   ./start.sh frei            -> ReAligned-Qwen3.5 9B: ohne chinesische Staatspropaganda (auch: frei schnell)
#   ./start.sh unzensiert      -> Huihui-Qwen3.5 9B abliterated: ohne jede Verweigerung (auch: unzensiert schnell)
#
# Mit Nachdenken: gründlicher, aber jede Antwort dauert deutlich länger.
# Übersicht mit Messwerten:  ./start.sh hilfe
set -euo pipefail
cd "$(dirname "$0")"

# Herkunft jeder Modelldatei: Hugging-Face-Repo, festgelegte Version (Commit), SHA-256 und Größe in Bytes.
# Die Version ist festgelegt, damit immer genau die getestete Datei geladen wird.
quelle() {
  case "$1" in
    Bonsai-27B-Q1_0.gguf)
      REPO="prism-ml/Bonsai-27B-gguf"; REV="f10afb355f104535e3e3e98cf7ab7795c72bd292"
      SHA="17ef842e47450caeb8eaa3ebfbbab5d2f2278b62b79be107985fb69a2f819aa0"; GROESSE=3803452480 ;;
    Qwen3.5-9B-IQ4_XS.gguf)
      REPO="unsloth/Qwen3.5-9B-GGUF"; REV="3885219b6810b007914f3a7950a8d1b469d598a5"
      SHA="7e918aeca06c52bcb528ea6b04b4ec957e75ee8c0a73138854c0dfcf371ea429"; GROESSE=5168653536 ;;
    ReAligned-Qwen3.5-9B-IQ4_XS.gguf)
      REPO="Lazarus-Ai/ReAligned-Qwen3.5-9B-GGUF"; REV="b6324fc67e9a475c43a0956fe50b140768fe187a"
      SHA="ee383d2046db5e62f6b0154b0a854015a37b685252b783b0d3202c8a80fb3a3b"; GROESSE=5227897248 ;;
    Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf)
      REPO="mradermacher/Huihui-Qwen3.5-9B-abliterated-i1-GGUF"; REV="4cc15cd6f643e668e18902550f80e2274a212473"
      SHA="1955394cd1aba4b1b6b2107cd3a1caf7f5afdbe04e63bcca4d82d8e6ac49ef5c"; GROESSE=5070612128 ;;
    *) echo "Unbekannte Modelldatei: $1"; exit 1 ;;
  esac
}

# Lädt eine fehlende Modelldatei herunter (setzt abgebrochene Downloads fort) und prüft die Prüfsumme.
modell_laden() {
  local datei="$1" ziel="models/$1" teil="models/$1.part"
  [[ -f "$ziel" ]] && return 0
  quelle "$datei"
  mkdir -p models
  local schon=0 frei
  [[ -f "$teil" ]] && schon=$(stat -c %s "$teil")
  frei=$(df --output=avail -B1 models | tail -1)
  if (( frei < GROESSE - schon + 1000000000 )); then
    echo "Zu wenig Speicherplatz für $datei: nötig $(( (GROESSE - schon) / 1000000000 )) GB + 1 GB Reserve, frei $(( frei / 1000000000 )) GB."
    exit 1
  fi
  echo "Modell $datei fehlt – lade es herunter ($(( GROESSE / 1000000 )) MB von huggingface.co/$REPO) ..."
  (( schon > 0 )) && echo "Setze abgebrochenen Download fort ($(( schon / 1000000 )) MB schon da)."
  curl -L --fail --retry 3 -C - --progress-bar -o "$teil" "https://huggingface.co/$REPO/resolve/$REV/$datei"
  echo "Prüfe die Prüfsumme (SHA-256) ..."
  if [[ "$(sha256sum "$teil" | cut -d' ' -f1)" != "$SHA" ]]; then
    echo "FEHLER: Prüfsumme stimmt nicht – die Datei ist beschädigt und wird gelöscht. Bitte erneut starten."
    rm -f "$teil"
    exit 1
  fi
  mv "$teil" "$ziel"
  echo "Fertig: $ziel"
}

# Markiert in der Hilfe, ob eine Modelldatei vorhanden ist
datei() { [[ -f "models/$1" ]] && echo "✓ $1" || echo "✗ $1 fehlt – wird beim ersten Start automatisch geladen"; }

hilfe() {
  cat <<EOF
Lokale KI auf der RX 7600 (8 GB) – startet llama-server, Chat unter http://localhost:8080

Aufruf:  ./start.sh [MODUS] [schnell]
         ./start.sh hilfe            diese Übersicht

MODI (Messwerte vom 3. Dez. 2026 auf dieser Grafikkarte)

  code        Qwen3.5 9B – zum PROGRAMMIEREN
              $(datei Qwen3.5-9B-IQ4_XS.gguf) (5,2 GB) · 44 Tokens/s · liest ~1000 Tokens/s · 64k Kontext
              Danach im eigenen Projektordner:  $(pwd)/opencode-local  oder  $(pwd)/claude-local
              Hat beide Test-Aufgaben in OpenCode und Claude Code gelöst. Für Chat zu China: zensiert (siehe frei).

  (ohne)      Bonsai 27B, 1-Bit-Version von Qwen3.6 27B – zum CHATTEN (Standard)
              $(datei Bonsai-27B-Q1_0.gguf) (3,8 GB) · 25 Tokens/s · liest ~380 Tokens/s · 32k Kontext
              Größtes Modell, aber Deutsch mit Grammatikfehlern. Fürs Programmieren zu langsam.

  qwen        Qwen3.5 9B (gleiche Datei wie code) – zum CHATTEN
              Gibt bei China-kritischen Fragen Staatspropaganda wieder (z. B. Tiananmen: „nichts passiert“).

  frei        ReAligned-Qwen3.5 9B (Lazarus AI) – ohne chinesische STAATSPROPAGANDA
              $(datei ReAligned-Qwen3.5-9B-IQ4_XS.gguf) (5,2 GB) · ~43 Tokens/s · 64k Kontext
              Nennt Lager in Xinjiang, Niederschlagung am Tiananmen-Platz. Mit voreingestelltem Systemprompt
              (config/frei-webui.json). Fakten MIT Nachdenken abfragen, ohne bringt es Details durcheinander.
              NICHT zum Programmieren (hat sich in OpenCode aufgehängt) und KEINE Websuche:
              es benutzt keine Werkzeuge, auch nicht auf ausdrückliche Bitte. Wissen endet ca. 2025.

  unzensiert  Huihui-Qwen3.5 9B abliterated – lehnt NICHTS mehr ab
              $(datei Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf) (5,1 GB) · 64k Kontext
              Keine Verweigerungen mehr, auch nicht bei gefährlichen Anfragen. Zu China weicher als frei.
              Nachdenken auf 1.500 Tokens begrenzt (sonst endlos), Antwort nach ~40 s.
              Ohne Nachdenken erfindet es Fakten.

ZUSATZ
  schnell     Ohne Nachdenken: Antwort in wenigen Sekunden statt 20–40 s, aber ungenauer.
              Geht mit allen Modi, z. B.: ./start.sh frei schnell

WEBSUCHE im Browser-Chat
              Das Modell kann über Exa im Web suchen und Seiten lesen (externer Dienst, kein Schlüssel nötig).
              Getestet: qwen/code, unzensiert und Bonsai suchen bei aktuellen Fragen von selbst. frei nicht.
              Diese drei bekommen bei jeder Anfrage das heutige Datum (templates/*-angepasst.jinja),
              sonst suchen sie mit alten Jahreszahlen und halten Ergebnisse von 2025 für aktuell.
              Vor jeder Suche fragt die Oberfläche: „Allow once“ – oder über den Pfeil daneben „Always allow“.
              Einstellung: config/webui.json (beim Modus frei: config/frei-webui.json)

PYTHON im Browser-Chat (qwen, unzensiert, Bonsai)
              Das Modell kann Python ausführen (numpy, sympy, scipy, pandas, mpmath) – in einem abgeschotteten
              Podman-Container localai-python: kein Internet, keine Dateien von hier, System schreibgeschützt.
              Vor jedem Aufruf fragt die Oberfläche um Erlaubnis. Wird beim ersten Start automatisch gebaut.
              Tipp: In den Einstellungen unter Developer das „JavaScript sandbox tool“ ausschalten –
              JavaScript rundet große Zahlen, Python rechnet exakt.

Es läuft immer nur ein Modell gleichzeitig (Port 8080). Beenden mit Strg+C.
Mehr Details: README.md
EOF
}

MODELL="bonsai"
REASONING="on"
for arg in "$@"; do
  case "$arg" in
    bonsai|qwen|code|frei|unzensiert) MODELL="$arg" ;;
    schnell)          REASONING="off" ;;
    hilfe|help|-h|--help) hilfe; exit 0 ;;
    *) echo "Unbekannte Option: $arg"; echo "Übersicht aller Modi: ./start.sh hilfe"; exit 1 ;;
  esac
done

EXTRA=()
CTX=32768
# Voreinstellungen der Chat-Oberfläche: Websuche über Exa (config/webui.json)
UI_CONFIG="config/webui.json"
# Sampling-Einstellungen laut der jeweiligen Modellkarte
case "$MODELL" in
  bonsai)
    NAME="Bonsai 27B (1-Bit)"
    FILE="models/Bonsai-27B-Q1_0.gguf"
    # Eigene Vorlage des Modells, ergänzt um das heutige Datum (sonst sucht es mit alten Jahreszahlen)
    EXTRA=(--chat-template-file templates/bonsai-angepasst.jinja)
    SAMPLING=(--temp 0.7 --top-p 0.95 --top-k 20)
    ;;
  qwen|code)
    NAME="Qwen3.5 9B"
    FILE="models/Qwen3.5-9B-IQ4_XS.gguf"
    # Qwen braucht wenig Speicher für den Kontext, deshalb passen hier 64k
    CTX=65536
    # Angepasste Gesprächsvorlage: erlaubt Systemnachrichten mitten im Gespräch (nötig für Claude Code)
    # und schreibt das heutige Datum dazu (sonst sucht das Modell mit alten Jahreszahlen)
    EXTRA=(--chat-template-file templates/qwen3.5-angepasst.jinja)
    if [[ "$MODELL" == "code" ]]; then
      NAME="Qwen3.5 9B (Coding)"
      SAMPLING=(--temp 0.6 --top-p 0.95 --top-k 20 --min-p 0 --presence-penalty 0)
    elif [[ "$REASONING" == "on" ]]; then
      SAMPLING=(--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0 --presence-penalty 1.5)
    else
      SAMPLING=(--temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --presence-penalty 1.5)
    fi
    ;;
  frei)
    # Lazarus AI ReAligned: Qwen3.5 9B, nachtrainiert gegen chinesische Staatspropaganda (Apache 2.0)
    NAME="ReAligned-Qwen3.5 9B"
    FILE="models/ReAligned-Qwen3.5-9B-IQ4_XS.gguf"
    CTX=65536
    # Werte aus der Modellkarte: Temperatur 0.5-0.8, Top-p 0.9-0.95
    SAMPLING=(--temp 0.7 --top-p 0.95 --top-k 20 --min-p 0)
    # Websuche + voreingestellter Systemprompt für die Chat-Oberfläche (ändern in config/frei-webui.json)
    UI_CONFIG="config/frei-webui.json"
    ;;
  unzensiert)
    # huihui-ai "abliterated": die Verweigerungs-Richtung wurde aus den Gewichten entfernt.
    # Das Modell lehnt nichts mehr ab, auch keine gefährlichen Anfragen.
    NAME="Huihui-Qwen3.5 9B abliterated (unzensiert)"
    FILE="models/Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf"
    CTX=65536
    # Ohne Obergrenze überarbeitet es seine Antwort endlos und antwortet oft gar nicht
    # Dazu die eigene Vorlage des Modells, ergänzt um das heutige Datum
    EXTRA=(--chat-template-file templates/unzensiert-angepasst.jinja
           --reasoning-budget 1500 --reasoning-budget-message "Genug nachgedacht, ich schreibe jetzt die Antwort.")
    # Gleiche Werte wie beim Original-Qwen
    if [[ "$REASONING" == "on" ]]; then
      SAMPLING=(--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0 --presence-penalty 1.5)
    else
      SAMPLING=(--temp 0.7 --top-p 0.8 --top-k 20 --min-p 0 --presence-penalty 1.5)
    fi
    ;;
esac

# Python-Sandbox für den Browser-Chat: ein abgeschotteter Podman-Container (kein Internet, keine Dateien von hier)
# Nicht bei code (OpenCode/Claude Code bringen eigene Werkzeuge mit) und nicht bei frei (benutzt keine Werkzeuge).
PYTHON_TOOL=()
if [[ "$MODELL" != "code" && "$MODELL" != "frei" ]]; then
  if ! command -v podman >/dev/null; then
    echo "Hinweis: podman fehlt – Python im Chat ist aus."
  else
    if ! podman image exists localai-python; then
      echo "Baue Python-Sandbox (einmalig, ~1-2 Minuten) ..."
      podman build -q -t localai-python container/ >/dev/null
    fi
    if ! podman container exists localai-python; then
      # --network none: kein Internet · --read-only: System schreibgeschützt · nur /tmp und /home/rechner beschreibbar (im RAM)
      podman run -d --name localai-python --network none --memory 2g --cpus 4 --pids-limit 256 \
        --cap-drop all --security-opt no-new-privileges --read-only \
        --tmpfs /tmp:rw,size=256m,mode=1777 --tmpfs /home/rechner:rw,size=256m,mode=1777 \
        localhost/localai-python sleep infinity >/dev/null
    fi
    podman start localai-python >/dev/null
    PYTHON_TOOL=(--tools exec_shell_command --tools-runtime podman-container:localai-python)
    echo "Python im Chat: an (Container localai-python, ohne Internet)"
  fi
fi

# Fehlt die Modelldatei, wird sie jetzt heruntergeladen
modell_laden "$(basename "$FILE")"

# Läuft schon ein Modell? Dann gibt es eine klare Meldung statt eines Fehlers beim Start
if curl -s -o /dev/null --max-time 2 http://127.0.0.1:8080/health; then
  echo "Port 8080 ist belegt – läuft schon ein Modell? Das erst mit Strg+C in seinem Terminal beenden."
  exit 1
fi

echo "Starte $NAME (Nachdenken: $REASONING, Kontext: $CTX) ..."
echo "Chat im Browser: http://localhost:8080   (Beenden mit Strg+C)"

# -ngl all              alle Schichten auf die Grafikkarte
# -fa on                Flash Attention (spart Speicher)
# -c                    Kontext ("Gedächtnis" pro Gespräch) in Tokens
# -ctk/-ctv q8_0        Kontext-Speicher (KV-Cache) leicht komprimiert, damit er in 8 GB passt
# -np 1                 nur ein Gespräch gleichzeitig (spart Speicher)
# --fit off             nichts automatisch verkleinern: lieber eine klare Fehlermeldung, falls es nicht passt
# --ui-config-file      Voreinstellungen der Chat-Oberfläche (Websuche, beim Modus frei auch der Systemprompt)
# --ui-mcp-proxy        schaltet Werkzeuge (MCP) in der Chat-Oberfläche frei. Bewusst NICHT --agent:
#                       das würde dem Modell auch Dateizugriff und Befehle auf diesem Rechner erlauben.
# --tools/--tools-runtime  nur exec_shell_command, und zwar im Container localai-python statt auf diesem Rechner
exec llama-server \
  -m "$FILE" "${EXTRA[@]}" \
  --ui-config-file "$UI_CONFIG" --ui-mcp-proxy "${PYTHON_TOOL[@]}" \
  -ngl all -fa on --fit off \
  -c "$CTX" -ctk q8_0 -ctv q8_0 -np 1 \
  --reasoning "$REASONING" \
  "${SAMPLING[@]}" \
  --host 127.0.0.1 --port 8080
