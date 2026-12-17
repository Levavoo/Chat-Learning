#!/usr/bin/env bats
# Offline tests: synthetic JSON is embedded in the curl stub below.
# No GitLab credentials, external JSON files, or network access required.

setup() {
    SCRIPT="$BATS_TEST_DIRNAME/../../release/promotion-changelog.sh"
    source "$SCRIPT"
    export GL_TOKEN=test-token
    export CI_API_V4_URL=https://gitlab.test/api/v4
    export CI_PROJECT_ID=123
    export CURL_LOG="$BATS_TEST_TMPDIR/curl.log"
    : > "$CURL_LOG"
    unset STUB_RESPONSE STUB_FAIL
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
    create_curl_stub
}

# Stub the executable, not the API functions: test real URL construction too.
create_curl_stub() {
    cat > "$BATS_TEST_TMPDIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -eu
url="${@: -1}"
printf '%s\n' "$url" >> "$CURL_LOG"
[[ "$url" == "$CI_API_V4_URL/projects/$CI_PROJECT_ID/"* ]] || exit 22
[[ " $* " == *" --fail "* && " $* " == *" PRIVATE-TOKEN: test-token "* ]] || exit 98
if [[ -n "${STUB_FAIL:-}" ]]; then
    printf 'Simulated API failure: %s\n' "$url" >&2
    exit "$STUB_FAIL"
fi
if [[ ${STUB_RESPONSE+x} ]]; then
    printf '%s' "$STUB_RESPONSE"
    exit 0
fi
case "$url" in
    */"repository/commits/aaaaaaaa/diff")
        response='[{"old_path": "backend/src/etl/loader.py", "new_path": "backend/src/etl/loader.py"}]'
        ;;
    */"repository/commits/bbbbbbbb/diff")
        response='[{"old_path": "drv-frontend/layout.ts", "new_path": "drv-frontend/layout.ts"}]'
        ;;
    */"repository/commits/cccccccc/diff")
        response='[{"old_path": "backend/src/bm25_shared/ranking.py", "new_path": "backend/src/bm25_shared/ranking.py"}]'
        ;;
    */"repository/compare?from=3.63.0&to=3.64.0")
        response='{"commits": [{"id": "bbbbbbbb", "title": "fix: frontend layout"}]}'
        ;;
    */"repository/compare?from=3.63.0&to=3.70.0")
        response='{"commits": [{"id": "aaaaaaaa", "title": "fix: update loader"}, {"id": "bbbbbbbb", "title": "fix: frontend layout"}, {"id": "cccccccc", "title": "feat: improve ranking"}]}'
        ;;
    */"repository/compare?from=3.75.1&to=3.75.3")
        response='{
  "commits": [
    {
      "id": "1111111111111111111111111111111111111111",
      "title": "fix(ci): Aussteller in cert-renew mit ACM-Organisation vergleichen"
    },
    {
      "id": "2222222222222222222222222222222222222222",
      "title": "fix(broschures): Merkblätter V0015 und V0017 vorübergehend zurück (Stand A)"
    },
    {
      "id": "3333333333333333333333333333333333333333",
      "title": "fix(cdk): weitere Träger-Domains für Registrierung in dev freigeben"
    },
    {
      "id": "4444444444444444444444444444444444444444",
      "title": "fix(ci): additional commit in same MR"
    },
    {
      "id": "5555555555555555555555555555555555555555",
      "title": "chore(version): 3.75.3 [skip ci]"
    },
    {
      "id": "6666666666666666666666666666666666666666",
      "title": "chore(deploy): QA Promotion auf 3.75.3"
    }
  ],
  "diffs": [],
  "compare_timeout": false,
  "compare_same_ref": false
}'
        ;;
    */"repository/commits/1111111111111111111111111111111111111111/merge_requests")
        response='[
  {
    "iid": 1438,
    "title": "fix(ci): Aussteller in cert-renew mit ACM-Organisation vergleichen",
    "state": "merged",
    "target_branch": "main"
  },
  {
    "iid": 9999,
    "title": "Synthetic open MR — excluded",
    "state": "opened",
    "target_branch": "main"
  }
]'
        ;;
    */"repository/commits/2222222222222222222222222222222222222222/merge_requests")
        response='[
  {
    "iid": 1439,
    "title": "fix(broschures): Merkblätter V0015 und V0017 vorübergehend zurück (Stand A)",
    "state": "merged",
    "target_branch": "main"
  }
]'
        ;;
    */"repository/commits/3333333333333333333333333333333333333333/merge_requests")
        response='[
  {
    "iid": 1440,
    "title": "fix(cdk): weitere Träger-Domains für Registrierung in dev freigeben",
    "state": "merged",
    "target_branch": "main"
  }
]'
        ;;
    */"repository/commits/4444444444444444444444444444444444444444/merge_requests")
        response='[
  {
    "iid": 1438,
    "title": "fix(ci): Aussteller in cert-renew mit ACM-Organisation vergleichen",
    "state": "merged",
    "target_branch": "main"
  }
]'
        ;;
    */"repository/commits/7777777777777777777777777777777777777777/merge_requests")
        response='[]'
        ;;
    */"repository/commits/aaaaaaaa/merge_requests")
        response='[{"iid": 1395, "title": "fix(etl): update loader", "state": "merged"}]'
        ;;
    */"repository/commits/cccccccc/merge_requests")
        response='[{"iid": 1401, "title": "feat(etl): improve ranking", "state": "merged"}]'
        ;;
    *) printf 'Unexpected API URL: %s\n' "$url" >&2; exit 22 ;;
esac
printf '%s\n' "$response"
STUB
    chmod +x "$BATS_TEST_TMPDIR/bin/curl"
}

# Isolated snapshots: no dependency on the real repository or its tags.
create_git_repo() {
    mkdir -p "$BATS_TEST_TMPDIR/repo"
    cd "$BATS_TEST_TMPDIR/repo"
    git init -q
    git config user.name "Changelog Test"
    git config user.email "test@example.invalid"
    git config commit.gpgsign false
    git config diff.renames false
    mkdir -p cdk/seed-data/source deployments/prod
    printf 'old content\n' > cdk/seed-data/source/300_Rehabilitation_DE.xml
    printf 'removed document\n' > cdk/seed-data/source/501_Reha-Rente_DE.xml
    printf 'version: 3.75.1\ndata_artifact_version: v3.65.4-data.1\netl_version: v3.63.0\n' > deployments/prod/version.yaml
    git add .
    git commit -qm 'test: old snapshot'
    git tag 3.65.4
    git tag old-pin
    printf 'changed content\n' > cdk/seed-data/source/300_Rehabilitation_DE.xml
    rm cdk/seed-data/source/501_Reha-Rente_DE.xml
    printf 'new document\n' > cdk/seed-data/source/604_Altersvorsorge_DE.md
    printf 'ignored file\n' > cdk/seed-data/source/ignore.txt
    printf 'version: 3.75.3\ndata_artifact_version: v3.75.3-data.1\netl_version: v3.70.0\n' > deployments/prod/version.yaml
    git add -A
    git commit -qm 'test: new snapshot'
    git tag 3.75.3
    git tag new-pin
    # A local bare remote simulates origin; no external network is used.
    git clone -q --bare . "$BATS_TEST_TMPDIR/origin.git"
    git remote add origin "$BATS_TEST_TMPDIR/origin.git"
}

# Independent expected Markdown (not generated by the code under test).
expected_app() {
    cat <<'MD'
### Anwendung und Infrastruktur
`3.75.1` → `3.75.3`
- !1438 fix(ci): Aussteller in cert-renew mit ACM-Organisation vergleichen
- !1439 fix(broschures): Merkblätter V0015 und V0017 vorübergehend zurück (Stand A)
- !1440 fix(cdk): weitere Träger-Domains für Registrierung in dev freigeben
MD
}

expected_data() {
    cat <<'MD'
### Daten
`v3.65.4-data.1` → `v3.75.3-data.1`
- geändert: 300 Rehabilitation
- entfernt: 501 Reha-Rente
- neu: 604 Altersvorsorge
MD
}

expected_etl() {
    cat <<'MD'
### ETL
`v3.63.0` → `v3.70.0`
- !1395 fix(etl): update loader
- !1401 feat(etl): improve ranking
MD
}

expected_changelog() {
    printf '## Änderungen\n\n%s\n\n%s\n\n%s\n' \
        "$(expected_app)" "$(expected_data)" "$(expected_etl)"
}

# --- Version processing ---
@test "normalize Data artifact version" {
    run data_version_to_tag v3.75.3-data.1
    [ "$status" -eq 0 ]
    [ "$output" = "3.75.3" ]
}

@test "normalize ETL image version" {
    run etl_version_to_tag v3.70.0
    [ "$status" -eq 0 ]
    [ "$output" = "3.70.0" ]
}

@test "different versions produce a transition" {
    run format_version_transition 3.75.1 3.75.3
    [ "$status" -eq 0 ]
    [ "$output" = '`3.75.1` → `3.75.3`' ]
}

@test "identical versions produce an unchanged statement" {
    run format_version_transition 3.75.1 3.75.1
    [ "$status" -eq 0 ]
    [ "$output" = 'unverändert (`3.75.1`)' ]
}

# --- Commit and MR processing ---

@test "extract commit SHAs and titles" {
    run parse_compare_response '{"commits":[{"id":"abc","title":"fix: one"},{"id":"def","title":"feat: two"}]}'
    [ "$status" -eq 0 ]
    [ "$output" = $'abc fix: one\ndef feat: two' ]
}

@test "exclude version and deployment commits" {
    run filter_bot_commits $'abc chore(version): release\ndef chore(deploy): QA\naaa fix: retain'
    [ "$status" -eq 0 ]
    [ "$output" = 'aaa fix: retain' ]
}

@test "bot-only commit list is successful and empty" {
    run filter_bot_commits $'abc chore(version): release\ndef chore(deploy): QA'
    [ "$status" -eq 0 ]
    [ "$output" = '' ]
}

@test "retain only merged MRs" {
    run parse_mr_response '[{"iid":1,"title":"keep","state":"merged"},{"iid":2,"title":"skip","state":"opened"},{"iid":3,"title":"skip","state":"closed"}]'
    [ "$status" -eq 0 ]
    [ "$output" = '1 keep' ]
}

@test "map commits to associated MRs" {
    run map_commits_to_mrs "aaaaaaaa fix: update loader"
    [ "$status" -eq 0 ]
    [ "$output" = 'MR 1395 fix(etl): update loader' ]
}

@test "fall back to standalone commit subject" {
    run map_commits_to_mrs "7777777777777777777777777777777777777777 fix: standalone"
    [ "$status" -eq 0 ]
    [ "$output" = 'COMMIT 7777777777777777777777777777777777777777 fix: standalone' ]
}

@test "deduplicate by identifier and preserve order" {
    run deduplicate_records $'MR 1 same title\nMR 1 duplicate\nMR 2 same title\nCOMMIT abc standalone\nCOMMIT abc duplicate'
    [ "$status" -eq 0 ]
    [ "$output" = $'MR 1 same title\nMR 2 same title\nCOMMIT abc standalone' ]
}

@test "retain ETL and BM25 commits only" {
    run filter_etl_commits $'aaaaaaaa loader\nbbbbbbbb frontend\ncccccccc ranking'
    [ "$status" -eq 0 ]
    [ "$output" = $'aaaaaaaa loader\ncccccccc ranking' ]
}

# --- Markdown formatting ---

@test "format MR and standalone commit bullets" {
    run format_records $'MR 1438 fix: certificate\nCOMMIT abc fix: standalone'
    [ "$status" -eq 0 ]
    [ "$output" = $'- !1438 fix: certificate\n- fix: standalone' ]
}

@test "format added modified and deleted documents" {
    run format_data_changes $'A\t604_Altersvorsorge_DE.md\nM\t300_Rehabilitation_DE.xml\nD\t501_Reha-Rente_DE.xml'
    [ "$status" -eq 0 ]
    [ "$output" = $'- neu: 604 Altersvorsorge\n- geändert: 300 Rehabilitation\n- entfernt: 501 Reha-Rente' ]
}

@test "reject unsupported document status" {
    run format_data_changes $'X\t604_Altersvorsorge_DE.xml'
    [ "$status" -eq 1 ]
    [ "$output" = 'unbekannt (X)' ]
}

# --- Section generation ---

@test "reproduce ticket example for promotion !1442" {
    run generate_app_section 3.75.1 3.75.3
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_app)" ]
}

@test "unchanged Application skips API retrieval" {
    run generate_app_section 3.75.3 3.75.3
    [ "$status" -eq 0 ]
    [ "$output" = $'### Anwendung und Infrastruktur\nunverändert (`3.75.3`)' ]
    [ ! -s "$CURL_LOG" ]
}

@test "generate Data changes from Git snapshots" {
    create_git_repo
    run generate_data_section v3.65.4-data.1 v3.75.3-data.1
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_data)" ]
}

@test "unchanged Data version" {
    run generate_data_section v3.75.3-data.1 v3.75.3-data.1
    [ "$status" -eq 0 ]
    [ "$output" = $'### Daten\nunverändert (`v3.75.3-data.1`)' ]
}

@test "different Data revision without source changes" {
    create_git_repo
    run generate_data_section v3.75.3-data.1 v3.75.3-data.2
    [ "$status" -eq 0 ]
    [ "$output" = $'### Daten\n`v3.75.3-data.1` → `v3.75.3-data.2`\nKeine Änderungen an den Quelldokumenten.' ]
}

@test "generate ETL section with relevant MRs" {
    run generate_etl_section v3.63.0 v3.70.0
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_etl)" ]
}

@test "unchanged ETL skips API retrieval" {
    run generate_etl_section v3.70.0 v3.70.0
    [ "$status" -eq 0 ]
    [ "$output" = $'### ETL\nunverändert (`v3.70.0`)' ]
    [ ! -s "$CURL_LOG" ]
}

@test "changed ETL version with no relevant commits" {
    run generate_etl_section v3.63.0 v3.64.0
    [ "$status" -eq 0 ]
    [ "$output" = $'### ETL\n`v3.63.0` → `v3.64.0`\nKeine ETL-relevanten Änderungen gefunden.' ]
}

# --- Complete changelog ---

@test "generate all three changed sections" {
    create_git_repo
    run generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.75.3-data.1 v3.63.0 v3.70.0
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_changelog)" ]
}

@test "Application-only promotion" {
    run generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.65.4-data.1 v3.63.0 v3.63.0
    [ "$status" -eq 0 ]
    expected=$(printf '## Änderungen\n\n%s\n\n%s\n\n%s\n' "$(expected_app)" $'### Daten\nunverändert (`v3.65.4-data.1`)' $'### ETL\nunverändert (`v3.63.0`)')
    [ "$output" = "$expected" ]
}

@test "failure produces no partial Markdown on stdout" {
    create_git_repo
    # Redirect stderr separately; Bats run normally combines both streams.
    run generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.75.3-data.1 v1.0.0 v999.0.0
    [ "$status" -eq 1 ]
    [[ "$output" == *'from=1.0.0&to=999.0.0'* ]]
    [[ "$output" != *'###'* ]]
    # Directly capture stdout and stderr separately as well.
    local result=0
    generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.75.3-data.1 v1.0.0 v999.0.0 > "$BATS_TEST_TMPDIR/stdout" 2> "$BATS_TEST_TMPDIR/stderr" || result=$?
    [ "$result" -eq 1 ]
    [ ! -s "$BATS_TEST_TMPDIR/stdout" ]
    [ -s "$BATS_TEST_TMPDIR/stderr" ]
}

@test "generate changelog from two committed pin snapshots" {
    create_git_repo
    run generate_changelog_from_pins old-pin new-pin prod
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_changelog)" ]
}

# --- Additional API and integration boundary scenarios ---

@test "one commit with multiple MRs excludes opened and closed candidates" {
    export STUB_RESPONSE='[{"iid":1,"title":"relevant","state":"merged"},{"iid":2,"title":"irrelevant open MR","state":"opened"},{"iid":3,"title":"irrelevant closed MR","state":"closed"}]'
    run map_commits_to_mrs 'abc fix: one'
    [ "$status" -eq 0 ]
    [ "$output" = 'MR 1 relevant' ]
}

@test "known limitation: multiple merged MR candidates are retained pending relevance rule" {
    export STUB_RESPONSE='[{"iid":1,"title":"relevant main MR","state":"merged","target_branch":"main"},{"iid":2,"title":"potentially irrelevant backport","state":"merged","target_branch":"other"}]'
    run map_commits_to_mrs 'abc fix: one'
    [ "$status" -eq 0 ]
    [ "$output" = $'MR 1 relevant main MR\nMR 2 potentially irrelevant backport' ]
}

@test "valid empty compare response yields no relevant changes" {
    export STUB_RESPONSE='{"commits":[],"compare_timeout":false}'
    run generate_app_section 1.0.0 1.0.1
    [ "$status" -eq 0 ]
    [[ "$output" == *'Keine relevanten Änderungen gefunden.' ]]
    [ "$(wc -l < "$CURL_LOG")" -eq 1 ]
}

@test "valid empty diff response is not ETL relevant" {
    run is_etl_relevant '[]'
    [ "$status" -eq 0 ]
    [ "$output" = false ]
}

@test "empty HTTP response body is rejected instead of interpreted as no changes" {
    export STUB_RESPONSE=''
    run generate_app_section 1.0.0 1.0.1
    [ "$status" -ne 0 ]
    [[ "$output" == *'Invalid or incomplete GitLab API response.'* ]]
    [[ "$output" != *'###'* ]]
}

@test "empty MR body does not trigger standalone commit fallback" {
    export STUB_RESPONSE=''
    run map_commits_to_mrs 'abc fix: one'
    [ "$status" -ne 0 ]
    [[ "$output" != *'COMMIT abc'* ]]
}

@test "malformed or unexpected JSON fails all parsers" {
    for parser in parse_compare_response parse_mr_response is_etl_relevant; do
        for body in 'not json' 'null' '{"message":"Forbidden"}' ''; do
            run "$parser" "$body"
            [ "$status" -ne 0 ]
        done
    done
}

@test "comparison timeout is rejected even when commits are present" {
    run parse_compare_response '{"compare_timeout":true,"commits":[{"id":"abc","title":"partial"}]}'
    [ "$status" -ne 0 ]
}

@test "HTTP failure in MR lookup is not a standalone commit" {
    export STUB_FAIL=22
    run map_commits_to_mrs 'abc fix: one'
    [ "$status" -ne 0 ]
    [[ "$output" != *'COMMIT abc'* ]]
}

@test "API timeout propagates failure" {
    export STUB_FAIL=28
    run generate_app_section 1.0.0 1.0.1
    [ "$status" -ne 0 ]
    [[ "$output" == *'GitLab API request failed.'* ]]
}

@test "MR integration fallback preserves successful status and emits no partial Markdown" {
    create_git_repo
    export STUB_FAIL=22
    local result
    result=$(generate_changelog_or_fallback old-pin new-pin prod 2> "$BATS_TEST_TMPDIR/error.log")
    [ "$result" = $'## Änderungen\n\nÄnderungsliste nicht verfügbar' ]
    grep -q 'Warning:' "$BATS_TEST_TMPDIR/error.log"
}

@test "missing token or API configuration fails without calling curl" {
    unset GL_TOKEN
    run api_compare_versions 1.0.0 1.0.1
    [ "$status" -ne 0 ]
    [ ! -s "$CURL_LOG" ]
    export GL_TOKEN=test-token
    unset CI_PROJECT_ID
    run api_compare_versions 1.0.0 1.0.1
    [ "$status" -ne 0 ]
    [ ! -s "$CURL_LOG" ]
}

@test "all identical versions work without API or Git remote" {
    unset GL_TOKEN CI_API_V4_URL CI_PROJECT_ID
    run generate_changelog 3.75.3 3.75.3 v3.75.3-data.1 v3.75.3-data.1 v3.70.0 v3.70.0
    [ "$status" -eq 0 ]
    [[ "$output" == *'unverändert (`3.75.3`)'* ]]
    [ ! -s "$CURL_LOG" ]
}

@test "Data fetch obtains missing historical tags in shallow clone" {
    create_git_repo
    git clone -q --depth=1 --no-tags "file://$BATS_TEST_TMPDIR/origin.git" "$BATS_TEST_TMPDIR/shallow"
    cd "$BATS_TEST_TMPDIR/shallow"
    [ "$(git rev-parse --is-shallow-repository)" = true ]
    if git show-ref --verify --quiet refs/tags/3.65.4; then
        return 1
    fi
    local original_head
    original_head=$(git rev-parse HEAD)
    run generate_data_section v3.65.4-data.1 v3.75.3-data.1
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_data)" ]
    git show-ref --verify --quiet refs/tags/3.65.4
    git show-ref --verify --quiet refs/tags/3.75.3
    [ "$(git rev-parse HEAD)" = "$original_head" ]
}

@test "missing remote Data tag causes controlled failure" {
    create_git_repo
    run generate_data_section v3.65.4-data.1 v9.9.9-data.1
    [ "$status" -ne 0 ]
    [[ "$output" != *'### Daten'* ]]
}

@test "Data rollback reverses additions and deletions" {
    create_git_repo
    run generate_data_section v3.75.3-data.1 v3.65.4-data.1
    [ "$status" -eq 0 ]
    [[ "$output" == *'- neu: 501 Reha-Rente'* ]]
    [[ "$output" == *'- entfernt: 604 Altersvorsorge'* ]]
}

@test "standalone execution uses API with three arguments" {
    create_git_repo
    run bash "$SCRIPT" old-pin new-pin prod
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_changelog)" ]
}

@test "standalone execution rejects obsolete fourth argument" {
    run bash "$SCRIPT" old-pin new-pin prod obsolete
    [ "$status" -eq 2 ]
}

@test "bot-only comparison skips all MR requests" {
    export STUB_RESPONSE='{"commits":[{"id":"abc","title":"chore(version): release"},{"id":"def","title":"chore(deploy): QA"}]}'
    run generate_app_section 1.0.0 1.0.1
    [ "$status" -eq 0 ]
    [[ "$output" == *'Keine relevanten Änderungen gefunden.' ]]
    [ "$(wc -l < "$CURL_LOG")" -eq 1 ]
}

@test "ETL relevance includes old path when a relevant file moves out of the directory" {
    run is_etl_relevant '[{"old_path":"backend/src/etl/loader.py","new_path":"backend/src/archive/loader.py"}]'
    [ "$status" -eq 0 ]
    [ "$output" = true ]
}

@test "missing diff paths fail rather than being classified as irrelevant" {
    run is_etl_relevant '[{"old_path":"backend/src/etl/loader.py"}]'
    [ "$status" -ne 0 ]
}

@test "Data-only promotion does not call the API" {
    create_git_repo
    run generate_changelog 3.75.3 3.75.3 v3.65.4-data.1 v3.75.3-data.1 v3.70.0 v3.70.0
    [ "$status" -eq 0 ]
    [[ "$output" == *"$(expected_data)"* ]]
    [ ! -s "$CURL_LOG" ]
}

@test "ETL-only promotion does not retrieve the Application comparison" {
    run generate_changelog 3.75.3 3.75.3 v3.65.4-data.1 v3.65.4-data.1 v3.63.0 v3.70.0
    [ "$status" -eq 0 ]
    [[ "$output" == *"$(expected_etl)"* ]]
    [ "$(wc -l < "$CURL_LOG")" -eq 6 ]
    grep -q 'from=3.63.0&to=3.70.0' "$CURL_LOG"
}

@test "conflicting local Data tag is not overwritten by fetch" {
    create_git_repo
    git tag -f 3.65.4 HEAD >/dev/null
    local local_tag
    local_tag=$(git rev-parse refs/tags/3.65.4)
    run generate_data_section v3.65.4-data.1 v3.75.3-data.1
    [ "$status" -ne 0 ]
    [ "$(git rev-parse refs/tags/3.65.4)" = "$local_tag" ]
}

@test "promotion fallback handles missing Data tag after successful Application retrieval" {
    create_git_repo
    git --git-dir="$BATS_TEST_TMPDIR/origin.git" tag -d 3.65.4 >/dev/null
    local result
    result=$(generate_changelog_or_fallback old-pin new-pin prod 2> "$BATS_TEST_TMPDIR/error.log")
    [ "$result" = $'## Änderungen\n\nÄnderungsliste nicht verfügbar' ]
    grep -q 'Warning:' "$BATS_TEST_TMPDIR/error.log"
    [ -s "$CURL_LOG" ]
}

@test "promotion fallback wrapper returns full changelog on success in strict mode" {
    create_git_repo
    run bash -euo pipefail -c 'source "$1"; generate_changelog_or_fallback old-pin new-pin prod' bash "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_changelog)" ]
}

@test "promotion fallback continues under strict mode when API fails" {
    create_git_repo
    export STUB_FAIL=22
    run bash -euo pipefail -c 'source "$1"; generate_changelog_or_fallback old-pin new-pin prod 2>/dev/null; printf "continued\n"' bash "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$output" = $'## Änderungen\n\nÄnderungsliste nicht verfügbar\ncontinued' ]
}
