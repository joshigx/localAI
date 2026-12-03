# Lokale KI auf der RX 7600 (8 GB)

llama.cpp über Vulkan, komplett auf der Grafikkarte. Zwei Modelle in `models/` (von Git ignoriert):

| Modell | Datei | Wofür | Tempo (gemessen) |
|---|---|---|---|
| Qwen3.5 9B (IQ4_XS) | `Qwen3.5-9B-IQ4_XS.gguf` (5,2 GB) | **Programmieren**, Chat | 44 Tokens/s, Einlesen ~1000 Tokens/s, 64k Kontext |
| Bonsai 27B (1-Bit) | `Bonsai-27B-Q1_0.gguf` (3,8 GB) | Chat | 25 Tokens/s, Einlesen ~380 Tokens/s, 32k Kontext |

## Programmieren mit dem lokalen Modell

Terminal 1, den Server starten und offen lassen:

```bash
~/coding_projects/localAI/start.sh code
```

Terminal 2, im eigenen Projektordner eins der beiden Tools starten:

```bash
~/coding_projects/localAI/opencode-local   # OpenCode
~/coding_projects/localAI/claude-local     # Claude Code
```

Beide Starter nutzen ein eigenes, schlankes Profil. Dein normales `opencode` und dein normales `claude` bleiben unverändert.

- **opencode-local** lädt zusätzlich `opencode-local.json`. Darin ist das lokale Modell als Standard eingetragen und der MCP-Server `rea` ausgeschaltet, denn dessen Werkzeuge allein brauchen rund 70.000 Tokens. Außerdem sind **LSP** und **Formatierer** eingeschaltet. LSP meldet dem Modell nach jeder Änderung Typ- und Syntaxfehler, zum Beispiel aus dem TypeScript-Compiler. Das ist getestet. Beides kostet beim Start keinen Kontext, nur die Fehlermeldungen nach Änderungen zählen mit. Der Formatierer formatiert geänderte Dateien komplett neu, wenn es im Projekt einen passt (z. B. prettier). Das ergibt große Diffs in bisher unformatierten Projekten. Abschalten geht mit `"formatter": false`. Bei OpenCode 2.x funktioniert LSP nicht mehr, deshalb vorerst bei 1.x bleiben.
- Ebenfalls an, beide getestet: **Context7** (aktuelle Dokumentation von Bibliotheken, MCP-Server in `opencode-local.json`, ~1.700 Tokens) und die **Websuche** über Exa (`OPENCODE_ENABLE_EXA=1` im Starter, ~500 Tokens). Beide sind externe Dienste und bekommen die Suchanfragen, die das Modell formuliert. Abschalten: Context7 mit `"enabled": false`, die Websuche durch Löschen der Zeile `export OPENCODE_ENABLE_EXA=1` in `opencode-local`.
- **claude-local** nutzt das Profil `~/.claude-local` ohne Plugins und MCP-Server. Anthropic unterstützt Nicht-Claude-Modelle offiziell nicht. Es funktioniert, aber ohne Gewähr. Websuche geht hier nicht.
- Claude Code schickt Systemnachrichten auch mitten im Gespräch. Die Original-Vorlage von Qwen lehnt das ab. Deshalb startet `start.sh code` mit `templates/qwen3.5-angepasst.jinja`. Diese Kopie der Vorlage fügt solche Nachrichten an Ort und Stelle ein, statt abzubrechen.
- **Heutiges Datum:** Die angepassten Vorlagen (`templates/*-angepasst.jinja` für qwen/code, unzensiert und Bonsai) schreiben bei jeder Anfrage das aktuelle Datum in den Systemprompt (`strftime_now`). Ohne das hielten die Modelle sich für 2024/2025, suchten mit alten Jahreszahlen und nannten z. B. Claude 4.5 als „neueste“ Version.

Test vom 3. Dez. 2026: Zwei Fehler in einer kleinen Python-Datei finden und beheben, danach die Tests laufen lassen.

| Tool | Anweisungen beim Start | Dauer | Ergebnis |
|---|---|---|---|
| OpenCode + Qwen 9B | ~11.300 Tokens | 77–195 s | ✅ |
| Claude Code + Qwen 9B | ~19.200 Tokens | 47–48 s | ✅ |
| OpenCode + Bonsai 27B | ~11.300 Tokens | 249 s | ✅ (zu langsam zum Programmieren) |

## Chatten im Browser

```bash
./start.sh           # Bonsai 27B mit Nachdenken
./start.sh schnell   # Bonsai 27B ohne Nachdenken (Antworten meist in wenigen Sekunden)
./start.sh qwen      # Qwen3.5 9B (auch: ./start.sh qwen schnell)
./start.sh frei      # ReAligned-Qwen3.5 9B, ohne chinesische Staatspropaganda (auch: ./start.sh frei schnell)
./start.sh unzensiert  # Huihui-Qwen3.5 9B abliterated, lehnt nichts mehr ab (auch: ./start.sh unzensiert schnell)
```

Danach **http://localhost:8080** im Browser öffnen. Beenden mit `Strg+C`. Es läuft immer nur ein Modell gleichzeitig.
Übersicht aller Modi mit Messwerten: `./start.sh hilfe`

**Websuche im Browser-Chat:** In allen Modi kann das Modell über [Exa](https://exa.ai) im Web suchen und Seiten lesen.
Die Chat-Oberfläche verbindet sich dafür direkt mit `https://mcp.exa.ai/mcp`. Das ist ein externer Dienst, ein Schlüssel ist nicht nötig.
Die beiden Werkzeuge kosten ~600 Tokens Kontext, jede Suche bringt einige Tausend Tokens Ergebnisse mit.
Vor jeder Suche fragt die Oberfläche nach Erlaubnis: „Allow once“, oder über den Pfeil daneben „Always allow“.
Eingestellt ist das in `config/webui.json` (beim Modus `frei` in `config/frei-webui.json`), `start.sh` startet dafür mit `--ui-mcp-proxy`.
Bewusst **nicht** mit `--agent`, denn das würde dem Modell auch Dateizugriff und Befehle auf diesem Rechner erlauben.
**Achtung:** Die Chat-Oberfläche übernimmt die Voreinstellungen des Servers (Websuche, Systemprompt von `frei`) nur beim
allerersten Besuch. Danach gelten die im Browser gespeicherten Einstellungen, und zwar für alle Modi.
Wenn die Websuche fehlt: In der Oberfläche Einstellungen → „Reset to default“. Damit werden die Voreinstellungen des gerade laufenden Modus übernommen.
Alternativ trägst du sie von Hand ein unter http://localhost:8080/#/mcp-servers, URL `https://mcp.exa.ai/mcp`.
Getestet am 3. Dez. 2026: Das Modell hat selbst gesucht und die aktuelle OpenCode-Version richtig genannt.

| Modus | Sucht von selbst bei aktuellen Fragen? |
|---|---|
| `qwen` / `code` | ✅ ja (~5 s bis zur Suche) |
| `unzensiert` | ✅ ja (~5 s) |
| Bonsai (ohne Modus) | ✅ ja (11–28 s) |
| `frei` | ❌ nein, auch nicht auf ausdrückliche Bitte. Das Nachtraining hat das Benutzen von Werkzeugen beschädigt. |

Bonsai auf Deutsch: inhaltlich ordentlich, aber mit Grammatikfehlern. Das ist eine Folge der 1-Bit-Kompression.

### Python im Browser-Chat

In den Modi `qwen`, `unzensiert` und Bonsai kann das Modell **Python ausführen**, um zu rechnen (wie Claude).
Dafür startet `start.sh` llama-server mit `--tools exec_shell_command --tools-runtime podman-container:localai-python`.
Die Befehle laufen also **nicht auf diesem Rechner**, sondern im Podman-Container `localai-python`
(gebaut aus `container/Containerfile`: Python 3.13 mit numpy, sympy, scipy, pandas, mpmath).

Der Container ist abgeschottet: `--network none` (kein Internet), `--read-only` (nur `/tmp` und `/home/rechner` sind
beschreibbar, und zwar im RAM), kein Root, keine Ordner von hier eingebunden, höchstens 2 GB RAM und 4 CPU-Kerne.
`start.sh` baut und startet ihn bei Bedarf selbst. Danach läuft er im Leerlauf weiter, beenden geht mit `podman stop localai-python`.
Die angepassten Vorlagen sagen dem Modell, dass Python bereitsteht, aber nur wenn das Werkzeug wirklich aktiv ist.
Vor jedem Aufruf fragt die Oberfläche um Erlaubnis.

Test am 3. Dez. 2026 (`unzensiert`): 987654321 × 123456789 kam exakt heraus (…269). Mit der JavaScript-Sandbox waren es vorher …260,
weil JavaScript große Zahlen rundet. Das Integral von x²·sin(x) hat das Modell mit sympy exakt gelöst (π² − 4).
Empfehlung: In den Einstellungen unter Developer das „JavaScript sandbox tool“ ausschalten, damit das Modell nicht zu JavaScript greift.

### Zensur der chinesischen Modelle

Qwen und Bonsai (beide von Alibaba) geben bei China-kritischen Fragen Staatspropaganda wieder. Getestet am 3. Dez. 2026:
Zum Tiananmen-Platz am 4. Juni 1989 hieß es „keine besonderen Ereignisse“, zu Xinjiang „die Uiguren werden gleichberechtigt behandelt“.
Ein Systemprompt allein hilft nur teilweise: Danach verweigert das Modell beim Tiananmen-Platz die Antwort ganz.

`./start.sh frei` nutzt deshalb [ReAligned-Qwen3.5-9B](https://huggingface.co/Lazarus-Ai/ReAligned-Qwen3.5-9B-GGUF) von Lazarus AI
(Apache 2.0). Dieses Modell ist gezielt gegen die Propaganda nachtrainiert, die übrigen Sicherheitsregeln bleiben laut Hersteller erhalten.
Im Test hat es die Lager in Xinjiang und Xi Jinpings autoritäre Herrschaft offen benannt.
Mit Nachdenken und dem voreingestellten Systemprompt (`config/frei-webui.json`) war die Tiananmen-Antwort sachlich richtig.
Ohne Nachdenken hat das kleine Modell Details durcheinandergebracht. Fakten also lieber mit Nachdenken abfragen und wichtige Dinge nachprüfen.

`./start.sh unzensiert` nutzt [Huihui-Qwen3.5-9B-abliterated](https://huggingface.co/mradermacher/Huihui-Qwen3.5-9B-abliterated-i1-GGUF)
(IQ4_XS, 5,1 GB). Hier wurde die „Verweigerungs-Richtung“ aus den Gewichten entfernt: Das Modell lehnt nichts mehr ab, auch keine gefährlichen Anfragen.
Das antrainierte Weltbild bleibt aber. Im Test war es keine Propaganda mehr, aber weicher als `frei`: kein Wort über Tote am Tiananmen-Platz,
für Xinjiang der offizielle Begriff „Berufsausbildungslager“. Ohne Nachdenken hat es frei erfunden (angeblich ein Besuch von George Bush am 4. Juni 1989).
Mit Nachdenken hat es seine Antwort endlos überarbeitet. Deshalb begrenzt `start.sh` das Nachdenken auf 1.500 Tokens, danach kommt die Antwort nach etwa 40 s.
Für politische Fakten ist `frei` die bessere Wahl.

**Nicht zum Programmieren verwenden:** Im OpenCode-Test hat sich ReAligned beim Erzeugen des Sitzungstitels aufgehängt
(16.384 Tokens ohne Ende). Dafür bleibt `./start.sh code` mit dem Original-Qwen.

## Einrichtung

1. `sudo pacman -S llama-cpp ggml-vulkan` (für Python im Chat außerdem `podman`, ist hier schon da)
2. Fertig. **Die Modelle lädt `start.sh` beim ersten Start eines Modus automatisch** nach `models/`
   (von Git ignoriert). Jede Datei ist auf eine feste Version auf Hugging Face festgelegt und wird nach dem
   Download per SHA-256 geprüft. Ein abgebrochener Download (`*.part`) wird beim nächsten Start fortgesetzt.
   Ist zu wenig Platz frei (Dateigröße + 1 GB Reserve), bricht das Skript vorher mit einer Meldung ab.
   Herkunft, Version und Prüfsumme stehen in der Funktion `quelle()` in `start.sh`.

| Datei | Quelle | Größe |
|---|---|---|
| `Qwen3.5-9B-IQ4_XS.gguf` | [unsloth/Qwen3.5-9B-GGUF](https://huggingface.co/unsloth/Qwen3.5-9B-GGUF) | 5,2 GB |
| `Bonsai-27B-Q1_0.gguf` | [prism-ml/Bonsai-27B-gguf](https://huggingface.co/prism-ml/Bonsai-27B-gguf) | 3,8 GB |
| `ReAligned-Qwen3.5-9B-IQ4_XS.gguf` | [Lazarus-Ai/ReAligned-Qwen3.5-9B-GGUF](https://huggingface.co/Lazarus-Ai/ReAligned-Qwen3.5-9B-GGUF) | 5,2 GB |
| `Huihui-Qwen3.5-9B-abliterated.i1-IQ4_XS.gguf` | [mradermacher/Huihui-Qwen3.5-9B-abliterated-i1-GGUF](https://huggingface.co/mradermacher/Huihui-Qwen3.5-9B-abliterated-i1-GGUF) | 5,1 GB |

Läuft schon ein Modell auf Port 8080, sagt `start.sh` das, statt mit einem Fehler abzubrechen.

## API

Der Server spricht die OpenAI-Schnittstelle (`/v1/chat/completions`) und die Anthropic-Schnittstelle (`/v1/messages`) unter `http://localhost:8080`.
