# Promotion Changelog

Generiert eine Markdown-Änderungsliste für QA- und Prod-Promotionen. Die drei Abschnitte **Anwendung und Infrastruktur**, **Daten** und **ETL** werden unabhängig voneinander anhand ihrer bisherigen und neuen Versionen erstellt.

## 1. Schnellstart 

Alle Befehle werden aus dem Repository-Hauptverzeichnis ausgeführt. Benötigt werden Bash (4+), Git, jq und für den API-Modus curl. Die erforderlichen Git-Referenzen und Data-Tags müssen lokal vorhanden sein.

```bash
# Bei Bedarf lokale Git-Referenzen und Tags aktualisieren
git fetch origin --tags

# Zugangsdaten für die lokale Sitzung vorbereiten
read -rsp "GitLab token: " GL_TOKEN
printf '\n'
CI_API_V4_URL="https://gitlab.kilab-platform.de/api/v4"
CI_PROJECT_ID="renate%2Fdigibro-monorepo"
export GL_TOKEN CI_API_V4_URL CI_PROJECT_ID

# Funktionen in der aktuellen Bash-Sitzung verfügbar machen
source .gitlab/ci/scripts/release/promotion-changelog.sh
```

Der Token benötigt Leserechte für die verwendeten GitLab-API-Endpunkte. Keine Zugangsdaten im Skript, in Fixtures oder im Repository speichern. In GitLab CI werden `CI_API_V4_URL` und `CI_PROJECT_ID` automatisch bereitgestellt; die Bereitstellung und Berechtigungen von `GL_TOKEN` müssen für die spätere Integration geklärt werden.

Nach Änderungen am Skript erneut `source` ausführen. Für einen direkten Aufruf über `bash` müssen die Konfigurationsvariablen exportiert sein.

## 2. Aufrufsyntax – wichtigste Funktionen

**Konvention:** `<argument>` ist erforderlich, `[argument]` ist optional. Diese Platzhalter dienen nur der Dokumentation und werden nicht wörtlich in der Shell eingegeben. Die Versionsreihenfolge ist immer **alt → neu**.

| Funktion                       | Argumente in der richtigen Reihenfolge                                        |
| ------------------------------ | ----------------------------------------------------------------------------- |
| `generate_changelog`           | `<old_app> <new_app> <old_data> <new_data> <old_etl> <new_etl> [fixture_dir]` |
| `generate_changelog_from_pins` | `<old_ref> <new_ref> <environment> [fixture_dir]`                             |
| `generate_app_section`         | `<old_app> <new_app> [fixture_dir]`                                           |
| `generate_data_section`        | `<old_data> <new_data>`                                                       |
| `generate_etl_section`         | `<old_etl> <new_etl> [fixture_dir]`                                           |
| `read_pin`                     | `<ref> <environment>`                                                         |
| `get_pin_value`                | `<yaml_content> <key>`                                                        |

### 2.1 `generate_changelog` – alle drei Abschnitte anhand expliziter Versionen

**Syntax:**

```text
CHANGELOG_MODE=api generate_changelog <old_app> <new_app> <old_data> <new_data> <old_etl> <new_etl> [fixture_dir]
```

| Position | Argument      | Beispiel              | Bedeutung                                      |
| -------: | ------------- | --------------------- | ---------------------------------------------- |
|        1 | `old_app`     | `3.75.1`              | Bisherige Anwendungsversion (Git-Tag ohne `v`) |
|        2 | `new_app`     | `3.75.3`              | Neue Anwendungsversion                         |
|        3 | `old_data`    | `v3.65.4-data.1`      | Bisheriges Data-Artefakt                       |
|        4 | `new_data`    | `v3.75.3-data.1`      | Neues Data-Artefakt                            |
|        5 | `old_etl`     | `v3.63.0`             | Bisherige ETL-Version                          |
|        6 | `new_etl`     | `v3.70.0`             | Neue ETL-Version                               |
|        7 | `fixture_dir` | Pfad zu JSON-Fixtures | Im API-Modus nicht erforderlich                |

**Beispiel – Prod-Promotion !1442:**

```bash
CHANGELOG_MODE=api generate_changelog \
    "3.75.1" "3.75.3" \
    "v3.65.4-data.1" "v3.75.3-data.1" \
    "v3.63.0" "v3.70.0"
```

Die Funktion benötigt keine Pin-Dateien zur Ermittlung der Versionen. Data-Änderungen werden weiterhin über lokale Git-Tags ermittelt. Existiert für eine Komponente keine Versionsänderung, wird `unverändert` mit der entsprechenden Version ausgegeben. Für diese Komponente erfolgt keine Änderungsabfrage.

### 2.2 `generate_changelog_from_pins` – Vergleich zweier Konfigurationsstände

**Syntax:**

```text
CHANGELOG_MODE=api generate_changelog_from_pins <old_ref> <new_ref> <environment> [fixture_dir]
```

| Position | Argument      | Bedeutung                                        |
| -------: | ------------- | ------------------------------------------------ |
|        1 | `old_ref`     | Git-Referenz des bisherigen Konfigurationsstands |
|        2 | `new_ref`     | Git-Referenz des neuen Konfigurationsstands      |
|        3 | `environment` | Zielumgebung, z. B. `qa` oder `prod`             |
|        4 | `fixture_dir` | Optional im API-Modus                            |

```bash
CHANGELOG_MODE=api generate_changelog_from_pins \
    3.74.1 origin/main prod
```

Die Funktion liest `deployments/<environment>/version.yaml` aus **beiden** Git-Referenzen und extrahiert `version`, `data_artifact_version` und `etl_version`. Anschließend ruft sie `generate_changelog` mit diesen sechs Werten auf.

**Wichtig:** Git-Referenzen in diesem Aufruf bezeichnen Konfigurations-Snapshots, nicht zwingend die darin gepinnten Anwendungsversionen. Der Vergleich beschreibt den gepinnten Sollzustand und überprüft nicht die tatsächlich laufende AWS-Deployment-Version. `origin/main` ist der lokal bekannte Stand des Remote-Branches.

### 2.3 Einzelne Abschnitte generieren

**Anwendung und Infrastruktur**

```text
CHANGELOG_MODE=api generate_app_section <old_app> <new_app> [fixture_dir]
```

```bash
CHANGELOG_MODE=api generate_app_section "3.74.1" "3.75.1"
```

**Daten** – ausschließlich lokales Git; kein API-Modus und kein Fixture-Verzeichnis notwendig.

```text
generate_data_section <old_data> <new_data>
```

```bash
generate_data_section "v3.65.4-data.1" "v3.75.3-data.1"
```

**ETL**

```text
CHANGELOG_MODE=api generate_etl_section <old_etl> <new_etl> [fixture_dir]
```

```bash
CHANGELOG_MODE=api generate_etl_section "v3.63.0" "v3.70.0"
```

### 2.4 Pin-Dateien und einzelne Versionen abfragen

```bash
read_pin origin/main prod
read_pin origin/main qa

pin=$(read_pin origin/main prod)
get_pin_value "$pin" version
get_pin_value "$pin" data_artifact_version
get_pin_value "$pin" etl_version
```

`get_pin_value` erhält den YAML-Inhalt, nicht den Dateipfad.

## 3. Direkte Skriptausführung (ohne source)

**Syntax:**

```text
CHANGELOG_MODE=api bash .gitlab/ci/scripts/release/promotion-changelog.sh <old_ref> <new_ref> <environment> [fixture_dir]
```

```bash
CHANGELOG_MODE=api bash \
    .gitlab/ci/scripts/release/promotion-changelog.sh \
    3.74.1 origin/main prod
```

`main()` prüft die Argumentanzahl und delegiert an `generate_changelog_from_pins`. Bei direkter Ausführung werden drei oder vier Argumente akzeptiert. Beim Sourcen wird `main()` nicht ausgeführt.

Ausgabe als Markdown-Datei speichern:

```bash
CHANGELOG_MODE=api bash \
    .gitlab/ci/scripts/release/promotion-changelog.sh \
    3.74.1 origin/main prod > changelog.md

echo $?
```

Exitcode `0` bedeutet erfolgreiche Ausführung, ein anderer Wert einen Fehler. Fehlermeldungen erfolgen über stderr. Bei einem Fehler in einem Abschnitt gibt der vollständige Generator keine partielle Markdown-Änderungsliste aus. Die Shell-Umleitung `>` kann dennoch eine leere Datei erstellen oder eine vorhandene Datei überschreiben.

## 4. Datenquellen und Verarbeitungslogik

| Abschnitt                   | Datenquelle im API-Modus                 | Verarbeitung                                                                                                  |
| --------------------------- | ---------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| Anwendung und Infrastruktur | GitLab Compare- und MR-API               | Bot-Commits ausschließen, gemergte MRs zuordnen, nach IID deduplizieren, Commit-Titel als Fallback            |
| Daten                       | Lokales `git diff --name-status`         | XML-/Markdown-Quelldokumente unter `cdk/seed-data/source/`; A/M/D als neu/geändert/entfernt                   |
| ETL                         | GitLab Compare-, Commit-Diff- und MR-API | Version normalisieren, Bot-Commits ausschließen, relevante Dateipfade filtern, MRs zuordnen und deduplizieren |

ETL-relevante Pfade: `backend/src/etl/` und `backend/src/bm25_shared/`. Sowohl alte als auch neue Dateipfade werden geprüft. Data-Artefakt `v3.75.3-data.1` wird für den Git-Vergleich zu `3.75.3`, ETL-Version `v3.70.0` zu `3.70.0` normalisiert. Bot-Filter: `chore(version):` und `chore(deploy):`.

### Retrieval-Funktionen (für Debugging)

| Dispatcher                                           | API-Implementierung                        | Rückgabe     |
| ---------------------------------------------------- | ------------------------------------------ | ------------ |
| `compare_versions <old_tag> <new_tag> [fixture_dir]` | `api_compare_versions <old_tag> <new_tag>` | Compare-JSON |
| `get_commit_mrs <sha> [fixture_dir]`                 | `api_get_commit_mrs <sha>`                 | MR-JSON      |
| `get_commit_diff <sha> [fixture_dir]`                | `api_get_commit_diff <sha>`                | Diff-JSON    |

```bash
response=$(CHANGELOG_MODE=api compare_versions "3.75.1" "3.75.3")
parse_compare_response "$response"

response=$(CHANGELOG_MODE=api get_commit_mrs \
    "a8b229e137f1bc470824cf86b3f3400d016ce343")
parse_mr_response "$response"

response=$(CHANGELOG_MODE=api get_commit_diff \
    "e207b325e727436063ad9915480fcaa602ac6536")
is_etl_relevant "$response"
```

Die Dispatcher wählen anhand von `CHANGELOG_MODE` zwischen API- und Fixture-Implementierung. Die Verarbeitung erhält in beiden Fällen dieselbe Art von JSON. `api_get` übernimmt die authentifizierte HTTP-Abfrage mit curl und gibt die Antwort unverarbeitet aus. Die verwendeten Endpunkte sind `repository/compare`, `repository/commits/:sha/merge_requests` und `repository/commits/:sha/diff`.

## 5. Fixture-Modus – ohne Netzwerk

| Modus                            | Bedeutung                                   |
| -------------------------------- | ------------------------------------------- |
| `CHANGELOG_MODE=api`             | Echte GitLab-Abfragen für Anwendung und ETL |
| `CHANGELOG_MODE=fixture`         | Lokale JSON-Testdaten                       |
| Variable nicht gesetzt oder leer | Standard: `fixture`                         |

Ein nicht unterstützter Modus wird bei einer Dispatcher-Abfrage abgelehnt. Im Fixture-Modus ist ein Fixture-Verzeichnis erforderlich, sobald tatsächlich Vergleichs-, MR- oder Diff-Daten abgerufen werden müssen. Identische Versionen benötigen keine solche Abfrage.

```bash
fixture_dir=".gitlab/ci/scripts/tests/release/fixtures/promotion-changelog"

CHANGELOG_MODE=fixture generate_app_section \
    "3.75.1" "3.75.3" "$fixture_dir"
```

Die ursprünglichen JSON-Fixtures sind synthetische, reduzierte Beispiele und keine aufgezeichneten API-Antworten. Die erwarteten Anwendungs-MR-Titel und IIDs orientieren sich am Ticket. SHA-Werte und zusätzliche Test-Commits sind fiktiv.

| Datei / Pfad relativ zum Fixture-Verzeichnis | Zweck                                                                                            |
| -------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| `compare/3.75.1..3.75.3.json`                | Simulierter Anwendungsvergleich                                                                  |
| `merge_requests/<sha>.json`                  | Simulierte MR-Zuordnung (auch leere Listen für Fallback)                                         |
| `commit_diff/<sha>.json`                     | Simulierte Dateipfade für ETL-Filter, sofern im Fixture-Satz vorhanden                           |
| `expected.md`                                | Erwartete Markdown-Ausgabe des ursprünglichen Fixture-Satzes; bei Formatänderungen aktualisieren |

Für Bot-Commits sind keine MR-Dateien erforderlich, da diese vor der MR-Abfrage herausgefiltert werden. Der vollständige Bats-Test erzeugt eigene temporäre Fixtures und Git-Snapshots.

## 6. Automatisierte Tests

```bash
# Bash-Syntax prüfen
bash -n .gitlab/ci/scripts/release/promotion-changelog.sh

# Offline-Regressionstests mit Fehlerausgabe
CHANGELOG_MODE=fixture bats --print-output-on-failure \
    .gitlab/ci/scripts/tests/release/promotion-changelog.bats

# Einzelnen Test ausführen
CHANGELOG_MODE=fixture bats --print-output-on-failure \
    --filter "map commits to associated MRs" \
    .gitlab/ci/scripts/tests/release/promotion-changelog.bats

# Statische Analyse (falls ShellCheck installiert)
shellcheck .gitlab/ci/scripts/release/promotion-changelog.sh
```

Ziel für den bestehenden Testumfang: `27 tests, 0 failures`. Bei einer beabsichtigten Formatänderung müssen auch die erwarteten Markdown-Ausgaben (z. B. `expected_app`) angepasst werden. Die Fixture-Tests benötigen keinen echten Token. Automatisierte Tests der API-Retrieval-Schicht mit einem curl-Stub sind noch zu ergänzen.

## 7. Fehlerdiagnose und aktueller Stand

| Symptom                                          | Prüfung                                                          |
| ------------------------------------------------ | ---------------------------------------------------------------- |
| `GL_TOKEN is required.`                          | Token gesetzt und bei direktem Skriptaufruf exportiert?          |
| `Fixture directory is required in fixture mode.` | Modus korrekt gewählt oder Fixture-Verzeichnis angegeben?        |
| `cat: ... No such file or directory`             | Passende Fixture-Datei und korrekten Dispatcher prüfen           |
| Git meldet unbekannte Referenz                   | Lokale Tags bzw. Remote-Tracking-Referenzen prüfen               |
| Bats: `$status` ungleich 0                       | Ausführung fehlgeschlagen; `--print-output-on-failure` verwenden |
| Bats: `$output` ungleich erwarteter Ausgabe      | Inhalt, Formatierung und Reihenfolge vergleichen                 |

**Stand:** Eigenständiger Generator mit API- und Fixture-Modus; echte API-Abfragen und vollständige Ausgabe für !1442 wurden manuell demonstriert. Die Integration in `promote-mr.sh` ist noch nicht abgeschlossen. Zu prüfen bzw. zu ergänzen sind insbesondere API-Fehlerbehandlung ohne Abbruch der Promotion, Vollständigkeit der Antworten (Pagination, Vergleichstimeouts), Rollback-Verhalten, CI-Zugriffsrechte, veraltete Beschreibungen bei nachträglichen Pin-Änderungen sowie die vollständige Abnahme aller drei Beispiel-Promotionen.
