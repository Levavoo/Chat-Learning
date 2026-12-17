# Promotion changelog

Erzeugt eine Markdown-Änderungsliste für Anwendung und Infrastruktur, Daten und ETL. Anwendung und ETL verwenden die GitLab-API; Daten verwenden Git-Snapshots der zugehörigen Release-Tags. Die Tests verwenden synthetische JSON-Antworten direkt im Bats-Skript und benötigen keine externe Fixture-Datei.

## Voraussetzungen

Bash 4+, Git, jq, curl; für Tests zusätzlich Bats. Befehle aus dem Repository-Wurzelverzeichnis ausführen. Für API-Aufrufe müssen die folgenden Variablen gesetzt sein (Beispiel für lokale Entwicklung):

```bash
read -rsp 'GitLab token: ' GL_TOKEN
printf '\n'
export GL_TOKEN
export CI_API_V4_URL='https://gitlab.kilab-platform.de/api/v4'
export CI_PROJECT_ID='renate%2Fdigibro-monorepo'
source .gitlab/ci/scripts/release/promotion-changelog.sh
```

Das Token nicht in Dateien speichern oder in Logs ausgeben. Für Data-Vergleiche wird zusätzlich ein lesbarer Git-Remote `origin` benötigt. Die Git-Authentifizierung ist unabhängig vom HTTP-API-Aufruf.

## Aufrufsyntax

| Funktion | Argumente in der erforderlichen Reihenfolge |
|---|---|
| `generate_changelog` | `old_app new_app old_data new_data old_etl new_etl` |
| `generate_changelog_from_pins` | `old_ref new_ref environment` |
| `generate_app_section` | `old_app new_app` |
| `generate_data_section` | `old_data new_data` |
| `generate_etl_section` | `old_etl new_etl` |
| `generate_changelog_or_fallback` | `old_ref new_ref environment` |
| `read_pin` | `ref environment` |

`CHANGELOG_MODE` und `fixture_dir` sind entfallen. Die produktiven Funktionen verwenden immer die API, sofern ein API-Aufruf für den jeweiligen Vergleich benötigt wird.

### Versionen direkt vergleichen

```bash
generate_changelog \
    3.75.1 3.75.3 \
    v3.65.4-data.1 v3.75.3-data.1 \
    v3.63.0 v3.70.0
```

### Ziel-Pin an zwei Git-Referenzen vergleichen

```bash
generate_changelog_from_pins origin/main HEAD prod
```

Beide Referenzen müssen lokal auflösbar sein. Diese Funktion vergleicht dieselbe Zielumgebung an zwei Git-Snapshots, nicht zwei unterschiedliche Umgebungen. Die Pin-Dateien beschreiben Soll-Versionen, nicht den nachgewiesenen Laufzeitstatus.

### Einzeln aufrufen

```bash
generate_app_section 3.75.1 3.75.3
generate_data_section v3.65.4-data.1 v3.75.3-data.1
generate_etl_section v3.63.0 v3.70.0
```

### Direkt ausführen (ohne source)

```bash
bash .gitlab/ci/scripts/release/promotion-changelog.sh \
    3.74.1 origin/main prod > changelog.md
```

## Data-Tags und Fehlerverhalten

Bei unterschiedlichen Data-Versionen werden die benötigten Tags explizit von `origin` geholt, auch in einem Shallow Clone. Der Vergleich benutzt `refs/tags/<tag>` und verändert den ausgecheckten Branch nicht. Identische Data-Versionen überspringen den Fetch. Bei fehlenden Tags, Authentifizierungsfehlern oder widersprüchlichen lokalen Tags schlägt die Generierung fehl; es erfolgt kein erzwungenes Überschreiben der Tags. Umbenennungen werden als Entfernen und Hinzufügen dargestellt.

Gültige leere API-Listen sind keine Fehler. Eine leere HTTP-Antwort, ungültiges JSON, eine falsche Antwortstruktur oder ein gemeldeter Vergleichs-Timeout führen dagegen zu einem Fehler. Ein Commit ohne passende gemergte MR wird mit seinem Commit-Titel ausgegeben. Ein fehlgeschlagener API-Aufruf wird nicht als fehlende MR interpretiert.

`generate_changelog` gibt bei einem Fehler keinen unvollständigen Markdown-Changelog aus und liefert einen Fehlerstatus. `generate_changelog_or_fallback` ist für die spätere MR-Integration vorgesehen: Bei einem Fehler schreibt die Funktion eine Warnung nach stderr, liefert `Änderungsliste nicht verfügbar` als Markdown und beendet sich erfolgreich. Der Aufrufer muss die bestehende Versionsübersicht separat erhalten.

## Tests

```bash
bash -n .gitlab/ci/scripts/release/promotion-changelog.sh
bats --print-output-on-failure .gitlab/ci/scripts/tests/release/promotion-changelog.bats
```

Die 54 Testfälle ersetzen curl durch ein temporäres Stub-Programm auf PATH und verwenden für Git-Tests temporäre Repositories und einen lokalen Bare-Remote. Sie benötigen weder echte Tokens noch GitLab-Netzwerkzugriff. Testdaten sind synthetisch.

## Abnahme mit echten API-Daten

```bash
# !1429
generate_changelog 3.74.0 3.74.1 v3.65.4-data.1 v3.65.4-data.1 v3.63.0 v3.63.0
# !1436
generate_changelog 3.74.1 3.75.1 v3.65.4-data.1 v3.65.4-data.1 v3.63.0 v3.63.0
# !1442
generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.75.3-data.1 v3.63.0 v3.70.0
```

## Noch offen

- Mehrere gemergte MRs zu einem Commit: derzeit werden alle gemergten Kandidaten ausgegeben. Eine fachliche Relevanzregel (z. B. Backports oder Zielbranch) ist noch festzulegen. Ein Test dokumentiert dieses Verhalten ausdrücklich.
- API-Paginierung und serverseitig begrenzte Commit-Diffs; App-/ETL-Rollback-Semantik; endgültige Sortierung gemäß Ticket.
- Einbau in `lib/promote-mr.sh`, Prüfung der CI-Token-Berechtigungen, Git-Authentifizierung und CI-Integrationstests.
- Aktualisierung der Beschreibung nach manuellen Pin-Änderungen.
