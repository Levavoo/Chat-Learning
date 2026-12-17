#!/usr/bin/env bats
# Offline tests . All fixture data is synthetic.
# Run: bats .gitlab/ci/scripts/tests/release/promotion-changelog.bats

setup() {
    source "$BATS_TEST_DIRNAME/../../release/promotion-changelog.sh"
    fixture_dir="$BATS_TEST_TMPDIR/fixtures"
}

# Create fixed API-shaped responses without contacting GitLab.
create_fixtures() {
    mkdir -p "$fixture_dir"/{compare,merge_requests,commit_diff}
    cat > "$fixture_dir/commit_diff/aaaaaaaa.json" <<'JSON'
[{"old_path": "backend/src/etl/loader.py", "new_path": "backend/src/etl/loader.py"}]
JSON
    cat > "$fixture_dir/commit_diff/bbbbbbbb.json" <<'JSON'
[{"old_path": "drv-frontend/layout.ts", "new_path": "drv-frontend/layout.ts"}]
JSON
    cat > "$fixture_dir/commit_diff/cccccccc.json" <<'JSON'
[{"old_path": "backend/src/bm25_shared/ranking.py", "new_path": "backend/src/bm25_shared/ranking.py"}]
JSON
    cat > "$fixture_dir/compare/3.63.0..3.64.0.json" <<'JSON'
{"commits": [{"id": "bbbbbbbb", "title": "fix: frontend layout"}]}
JSON
    cat > "$fixture_dir/compare/3.63.0..3.70.0.json" <<'JSON'
{"commits": [{"id": "aaaaaaaa", "title": "fix: update loader"}, {"id": "bbbbbbbb", "title": "fix: frontend layout"}, {"id": "cccccccc", "title": "feat: improve ranking"}]}
JSON
    cat > "$fixture_dir/compare/3.75.1..3.75.3.json" <<'JSON'
{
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
}
JSON
    cat > "$fixture_dir/merge_requests/1111111111111111111111111111111111111111.json" <<'JSON'
[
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
]
JSON
    cat > "$fixture_dir/merge_requests/2222222222222222222222222222222222222222.json" <<'JSON'
[
  {
    "iid": 1439,
    "title": "fix(broschures): Merkblätter V0015 und V0017 vorübergehend zurück (Stand A)",
    "state": "merged",
    "target_branch": "main"
  }
]
JSON
    cat > "$fixture_dir/merge_requests/3333333333333333333333333333333333333333.json" <<'JSON'
[
  {
    "iid": 1440,
    "title": "fix(cdk): weitere Träger-Domains für Registrierung in dev freigeben",
    "state": "merged",
    "target_branch": "main"
  }
]
JSON
    cat > "$fixture_dir/merge_requests/4444444444444444444444444444444444444444.json" <<'JSON'
[
  {
    "iid": 1438,
    "title": "fix(ci): Aussteller in cert-renew mit ACM-Organisation vergleichen",
    "state": "merged",
    "target_branch": "main"
  }
]
JSON
    cat > "$fixture_dir/merge_requests/7777777777777777777777777777777777777777.json" <<'JSON'
[]
JSON
    cat > "$fixture_dir/merge_requests/aaaaaaaa.json" <<'JSON'
[{"iid": 1395, "title": "fix(etl): update loader", "state": "merged"}]
JSON
    cat > "$fixture_dir/merge_requests/cccccccc.json" <<'JSON'
[{"iid": 1401, "title": "feat(etl): improve ranking", "state": "merged"}]
JSON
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
    create_fixtures
    run map_commits_to_mrs "aaaaaaaa fix: update loader" "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = 'MR 1395 fix(etl): update loader' ]
}

@test "fall back to standalone commit subject" {
    create_fixtures
    run map_commits_to_mrs "7777777777777777777777777777777777777777 fix: standalone" "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = 'COMMIT 7777777777777777777777777777777777777777 fix: standalone' ]
}

@test "deduplicate by identifier and preserve order" {
    run deduplicate_records $'MR 1 same title\nMR 1 duplicate\nMR 2 same title\nCOMMIT abc standalone\nCOMMIT abc duplicate'
    [ "$status" -eq 0 ]
    [ "$output" = $'MR 1 same title\nMR 2 same title\nCOMMIT abc standalone' ]
}

@test "retain ETL and BM25 commits only" {
    create_fixtures
    run filter_etl_commits $'aaaaaaaa loader\nbbbbbbbb frontend\ncccccccc ranking' "$fixture_dir"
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
    create_fixtures
    run generate_app_section 3.75.1 3.75.3 "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_app)" ]
}

@test "unchanged Application skips fixture retrieval" {
    run generate_app_section 3.75.3 3.75.3 "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = $'### Anwendung und Infrastruktur\nunverändert (`3.75.3`)' ]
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
    create_fixtures
    run generate_etl_section v3.63.0 v3.70.0 "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_etl)" ]
}

@test "unchanged ETL skips fixture retrieval" {
    run generate_etl_section v3.70.0 v3.70.0 "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = $'### ETL\nunverändert (`v3.70.0`)' ]
}

@test "changed ETL version with no relevant commits" {
    create_fixtures
    run generate_etl_section v3.63.0 v3.64.0 "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = $'### ETL\n`v3.63.0` → `v3.64.0`\nKeine ETL-relevanten Änderungen gefunden.' ]
}

# --- Complete changelog ---

@test "generate all three changed sections" {
    create_fixtures
    create_git_repo
    run generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.75.3-data.1 v3.63.0 v3.70.0 "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_changelog)" ]
}

@test "Application-only promotion" {
    create_fixtures
    run generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.65.4-data.1 v3.63.0 v3.63.0 "$fixture_dir"
    [ "$status" -eq 0 ]
    expected=$(printf '## Änderungen\n\n%s\n\n%s\n\n%s\n' "$(expected_app)" $'### Daten\nunverändert (`v3.65.4-data.1`)' $'### ETL\nunverändert (`v3.63.0`)')
    [ "$output" = "$expected" ]
}

@test "failure produces no partial Markdown on stdout" {
    create_fixtures
    create_git_repo
    # Redirect stderr separately; Bats run normally combines both streams.
    run generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.75.3-data.1 v1.0.0 v999.0.0 "$fixture_dir"
    [ "$status" -eq 1 ]
    [[ "$output" == *'1.0.0..999.0.0.json'* ]]
    [[ "$output" != *'###'* ]]
    # Directly capture stdout and stderr separately as well.
    local result=0
    generate_changelog 3.75.1 3.75.3 v3.65.4-data.1 v3.75.3-data.1 v1.0.0 v999.0.0 "$fixture_dir" > "$BATS_TEST_TMPDIR/stdout" 2> "$BATS_TEST_TMPDIR/stderr" || result=$?
    [ "$result" -eq 1 ]
    [ ! -s "$BATS_TEST_TMPDIR/stdout" ]
    [ -s "$BATS_TEST_TMPDIR/stderr" ]
}

@test "generate changelog from two committed pin snapshots" {
    create_fixtures
    create_git_repo
    run generate_changelog_from_pins old-pin new-pin prod "$fixture_dir"
    [ "$status" -eq 0 ]
    [ "$output" = "$(expected_changelog)" ]
}
