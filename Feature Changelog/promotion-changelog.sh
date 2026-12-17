#!/usr/bin/env bash
# Promotion changelog generator.
# Application and ETL support fixture-based or GitLab API retrieval.
# Data changes are retrieved from local Git snapshots.
# CHANGELOG_MODE selects the retrieval method (fixture or api).
# Default mode: fixture.
# Requires Bash 4+, jq, Git and curl for API mode.


# --- Environment pins ---

# Read an environment pin file from a committed Git reference.
# Args: Git ref, environment. Output: YAML content.
read_pin() {
    local ref="$1"
    local stage="$2"
    git show "${ref}:deployments/${stage}/version.yaml"
}

# Extract a field from the flat pin YAML; fail if its value is missing.
# Args: YAML content, field name. Output: version string.
get_pin_value() {
    local pin="$1"
    local key="$2"
    local value

    value=$(echo "$pin" |
        grep "^${key}:" |
        sed "s/^${key}://" |
        tr -d '[:space:]')

    if [[ -z "$value" ]]; then
        echo "Missing pin value: $key" >&2
        return 1
    fi
    printf '%s\n' "$value"
}

# --- Version normalization and local Git ---

# Convert a data artifact version to its source Git tag (v3.75.3-data.1 -> 3.75.3).
data_version_to_tag() {
    local version="$1"
    local tag=${version%-data.*}
    echo "${tag#v}"
}

# Convert an ETL image version to its source Git tag (v3.70.0 -> 3.70.0).
etl_version_to_tag() {
    local version="$1"
    echo "${version#v}"
}

# Local Git helper for inspecting application commits (not used by the fixture pipeline).
# Args: old ref, new ref. Output: SHA and subject per line.
get_app_commits() {
    local from_ref="$1"
    local to_ref="$2"
    git log --pretty=format:"%H %s" "${from_ref}..${to_ref}"
}

# Compare source documents between two data artifact versions using local Git.
# Args: old and new artifact versions. Output: tab-separated status and path.
get_data_changes() {
    local old_version="$1"
    local new_version="$2"
    local old_tag new_tag

    old_tag=$(data_version_to_tag "$old_version") || return 1
    new_tag=$(data_version_to_tag "$new_version") || return 1

    git -c core.quotePath=false diff --name-status \
        "$old_tag" "$new_tag" -- \
        'cdk/seed-data/source/*.xml' \
        'cdk/seed-data/source/*.md'
}

# Local Git helper for inspecting ETL commits (not used by the fixture pipeline).
# Args: old and new ETL versions. Output: SHA and subject per line.
get_etl_commits() {
    local old_version="$1"
    local new_version="$2"
    local old_tag new_tag
    old_tag=$(etl_version_to_tag "$old_version") || return 1
    new_tag=$(etl_version_to_tag "$new_version") || return 1
    git log "$old_tag".."$new_tag" --format='%H %s' -- \
        'backend/src/etl/' \
        'backend/src/bm25_shared/'
}

# --- Fixture retrieval ---

# Read the saved comparison JSON for a pair of Git tags.
# Args: old tag, new tag, fixture directory.
mock_compare_versions() {
    local old_tag="$1"
    local new_tag="$2"
    local fixture_dir="$3"

    local fixture_file="${fixture_dir}/compare/${old_tag}..${new_tag}.json"
    cat "$fixture_file"
}

# Read the saved MR association JSON for a commit.
# Args: commit SHA, fixture directory.
mock_get_commit_mrs() {
    local sha="$1"
    local fixture_dir="$2"

    cat "$fixture_dir/merge_requests/${sha}.json"
}

# Read the saved file diff JSON for a commit.
# Args: commit SHA, fixture directory.
mock_get_commit_diff() {
    local sha="$1"
    local fixture_dir="$2"
    cat "$fixture_dir/commit_diff/${sha}.json"
}

# --- Commit and MR processing ---

# Extract SHA and subject per line from raw comparison JSON.
parse_compare_response() {
    local response="$1"

    printf '%s\n' "$response" |
        jq -r '.commits[] | "\(.id) \(.title)"' || return 1
}

# Exclude automated version and deployment commits.
# Input/output: SHA and subject per line; an empty result is successful.
filter_bot_commits() {
    local commits="$1"
    local status=0

    [[ -z "$commits" ]] && return 0

    printf '%s\n' "$commits" |
        grep -vE '^[0-9a-f]+ chore\((version|deploy)\):' ||
        status=$?

    # grep returns 1 when no lines match; that is a valid empty result.
    if [[ "$status" -eq 1 ]]; then
        return 0
    fi

    return "$status"
}

# Extract IID and title per line for merged MRs from raw association JSON.
parse_mr_response() {
    local response="$1"

    printf '%s\n' "$response" |
        jq -r '.[] | select(.state == "merged") | "\(.iid) \(.title)"' || return 1
}

# Map commits to merged MRs, falling back to the commit subject when none qualify.
# Args: commit list, fixture directory. Output: MR <iid> <title> or COMMIT <sha> <subject>.
map_commits_to_mrs() {
    local commits="$1"
    local fixture_dir="${2:-}"
    local sha subject response parsed

    [[ -z "$commits" ]] && return 0

    printf '%s\n' "$commits" |
        while IFS=' ' read -r sha subject; do
            response=$(get_commit_mrs "$sha" "$fixture_dir") || return 1

            parsed=$(parse_mr_response "$response") || return 1

            if [[ -z "$parsed" ]]; then
                printf 'COMMIT %s %s\n' "$sha" "$subject"
            else
                printf '%s\n' "$parsed" | sed 's/^/MR /' || return 1
            fi
        done
}

# Remove duplicate records by type and identifier, preserving first occurrence.
deduplicate_records() {
    local records="$1"
    local record_type identifier title key
    local -A seen=()

    [[ -z "$records" ]] && return 0

    printf '%s\n' "$records" |
        while IFS=' ' read -r record_type identifier title; do
            # Use a composite key to distinguish MR IIDs from commit SHAs.
            key="${record_type}:${identifier}"
            if [[ -n "${seen[$key]:-}" ]]; then
                continue
            fi

            seen["$key"]=1

            printf '%s %s %s\n' "$record_type" "$identifier" "$title"
        done
}

# Check old and new file paths for ETL or BM25 directory prefixes.
# Input: raw diff JSON. Output: true/false; parsing errors return nonzero.
# Assumes both path fields exist and contain strings.
is_etl_relevant() {
    local response="$1"
    printf '%s\n' "$response" |
        jq 'any(.[] | (.old_path, .new_path);
            startswith("backend/src/etl/") or
            startswith("backend/src/bm25_shared/")
        )' || return 1
}

# Retain commits with relevant file changes using fixture or API diff responses.
# Args: commit list, fixture directory. Output: SHA and subject per line.
filter_etl_commits() {
    local commits="$1"
    local fixture_dir="${2:-}"
    local sha subject response relevant

    [[ -z "$commits" ]] && return 0

    printf '%s\n' "$commits" |
        while IFS=' ' read -r sha subject; do
            response=$(get_commit_diff "$sha" "$fixture_dir") || return 1

            # Capture the Boolean text separately from the command exit status.
            relevant=$(is_etl_relevant "$response") || return 1

            if [[ "$relevant" == "true" ]]; then
                printf '%s %s\n' "$sha" "$subject"
            fi
        done
}

# --- Markdown formatting ---

# Extract the document number and title from the first two underscore-separated filename fields.
extract_document_name() {
    local path="$1"
    echo "${path##*/}" |
        cut -d '_' -f 1-2 |
        tr '_' ' '
}

# Translate Git A/M/D file statuses into German labels; reject unsupported statuses.
translate_status() {
    local status="${1:-}"
    case "$status" in
        A) echo "neu" ;;
        M) echo "geändert" ;;
        D) echo "entfernt" ;;
        *) echo "unbekannt ($status)" >&2; return 1 ;;
    esac
}

# Convert tab-separated document changes into Markdown bullets.
format_data_changes() {
    local changes="$1"
    local status path
    local label document

    [[ -z "$changes" ]] && return 0
    printf '%s\n' "$changes" |
        while IFS=$'\t' read -r status path; do
            label=$(translate_status "$status") || return 1
            document=$(extract_document_name "$path") || return 1
            printf -- '- %s: %s\n' "$label" "$document"
        done
}

# Format MR and standalone commit records as Markdown bullets.
format_records() {
    local records="$1"
    local record_type identifier title

    [[ -z "$records" ]] && return 0

    printf '%s\n' "$records" |
        while IFS=' ' read -r record_type identifier title; do
            case "$record_type" in
                MR)
                    printf -- '- !%s %s\n' "$identifier" "$title"
                    ;;
                COMMIT)
                    printf -- '- %s\n' "$title"
                    ;;
                *)
                    echo "Unsupported record type: $record_type" >&2
                    return 1
                    ;;
            esac
        done
}

# Format original versions as a Markdown transition or an unchanged statement.
format_version_transition() {
    local old_version="$1"
    local new_version="$2"

    if [[ "$old_version" == "$new_version" ]]; then
        printf 'unverändert (`%s`)\n' "$old_version"
    else
        printf '`%s` → `%s`\n' "$old_version" "$new_version"
    fi
}

# --- Section and changelog generation ---

# Generate the Application and Infrastructure section from comparison and MR fixtures/responses.
# Args: old version, new version, fixture directory.
generate_app_section() {
    local old_version="$1"
    local new_version="$2"
    local fixture_dir="${3:-}"

    local response commits filtered mapped unique formatted

    if [[ "$old_version" == "$new_version" ]]; then
        printf '### Anwendung und Infrastruktur\n'
        format_version_transition "$old_version" "$new_version"
        return $?
    fi

    response=$(compare_versions \
        "$old_version" "$new_version" "$fixture_dir") || return 1

    commits=$(parse_compare_response "$response") || return 1

    filtered=$(filter_bot_commits "$commits") || return 1

    mapped=$(map_commits_to_mrs "$filtered" "$fixture_dir") || return 1

    unique=$(deduplicate_records "$mapped") || return 1

    formatted=$(format_records "$unique") || return 1

    if [[ -z "$formatted" ]]; then
        formatted="Keine relevanten Änderungen gefunden."
    fi

    printf '### Anwendung und Infrastruktur\n'
    format_version_transition "$old_version" "$new_version" || return 1
    printf '%s\n' "$formatted"
}

# Generate the Data section using local Git source-document differences.
# Args: old and new data artifact versions.
generate_data_section() {
    local old_version="$1"
    local new_version="$2"

    local transition changes formatted

    transition=$(format_version_transition \
        "$old_version" "$new_version") || return 1

    if [[ "$old_version" == "$new_version" ]]; then
        printf '### Daten\n'
        printf '%s\n' "$transition"
        return 0
    fi

    changes=$(get_data_changes \
        "$old_version" "$new_version") || return 1

    formatted=$(format_data_changes "$changes") || return 1

    if [[ -z "$formatted" ]]; then
        formatted="Keine Änderungen an den Quelldokumenten."
    fi

    printf '### Daten\n'
    printf '%s\n' "$transition"
    printf '%s\n' "$formatted"
}

# Generate the ETL section using comparison, diff and MR fixtures/responses.
# Args: old ETL version, new ETL version, fixture directory.
generate_etl_section() {
    local old_version="$1"
    local new_version="$2"
    local fixture_dir="${3:-}"

    local old_tag new_tag transition
    local response commits filtered etl_commits
    local mapped unique formatted

    transition=$(format_version_transition \
        "$old_version" "$new_version") || return 1
    if [[ "$old_version" == "$new_version" ]]; then
        printf '### ETL\n'
        printf '%s\n' "$transition"
        return 0
    fi
    old_tag=$(etl_version_to_tag "$old_version") || return 1
    new_tag=$(etl_version_to_tag "$new_version") || return 1
    response=$(compare_versions \
        "$old_tag" "$new_tag" "$fixture_dir") || return 1
    commits=$(parse_compare_response "$response") || return 1
    filtered=$(filter_bot_commits "$commits") || return 1
    etl_commits=$(filter_etl_commits "$filtered" "$fixture_dir") || return 1
    mapped=$(map_commits_to_mrs "$etl_commits" "$fixture_dir") || return 1
    unique=$(deduplicate_records "$mapped") || return 1
    formatted=$(format_records "$unique") || return 1
    if [[ -z "$formatted" ]]; then
        formatted="Keine ETL-relevanten Änderungen gefunden."
    fi
    printf '### ETL\n'
    printf '%s\n' "$transition"
    printf '%s\n' "$formatted"
}

# Assemble all three Markdown sections; emit nothing if a section fails.
# Args: old/new app, old/new data, old/new ETL, fixture directory.
generate_changelog() {
    local old_app="$1"
    local new_app="$2"
    local old_data="$3"
    local new_data="$4"
    local old_etl="$5"
    local new_etl="$6"
    local fixture_dir="${7:-}"

    local app_section data_section etl_section

    # Capture every section before writing any Markdown.
    app_section=$(generate_app_section "$old_app" "$new_app" "$fixture_dir") || return 1
    data_section=$(generate_data_section "$old_data" "$new_data") || return 1
    etl_section=$(generate_etl_section "$old_etl" "$new_etl" "$fixture_dir") || return 1
    printf '## Änderungen\n\n'
    printf '%s\n\n' "$app_section"
    printf '%s\n\n' "$data_section"
    printf '%s\n' "$etl_section"
}

# Read both committed pin files and delegate to the changelog generator.
# Args: old ref, new ref, environment, fixture directory.
generate_changelog_from_pins() {
    local old_ref="$1"
    local new_ref="$2"
    local environment="$3"
    local fixture_dir="${4:-}"

    local old_pin new_pin
    local old_app new_app
    local old_data new_data
    local old_etl new_etl

    old_pin=$(read_pin "$old_ref" "$environment") || return 1

    new_pin=$(read_pin "$new_ref" "$environment") || return 1

    old_app=$(get_pin_value "$old_pin" "version") || return 1
    new_app=$(get_pin_value "$new_pin" "version") || return 1

    old_data=$(get_pin_value "$old_pin" "data_artifact_version") || return 1
    new_data=$(get_pin_value "$new_pin" "data_artifact_version") || return 1

    old_etl=$(get_pin_value "$old_pin" "etl_version") || return 1
    new_etl=$(get_pin_value "$new_pin" "etl_version") || return 1

    generate_changelog \
        "$old_app" "$new_app" \
        "$old_data" "$new_data" \
        "$old_etl" "$new_etl" \
        "$fixture_dir"
}

# --- API ---

api_get() {
    local url="$1"
    # Ensure an authentication token is available.
    if [[ -z "${GL_TOKEN:-}" ]]; then
        printf 'GL_TOKEN is required.\n' >&2
        return 1
    fi

    local args=(
        -sS
        --connect-timeout 10
        --max-time 30
        --fail
        --header "PRIVATE-TOKEN: ${GL_TOKEN}"
        "$url"
    )

    curl "${args[@]}"
}

api_compare_versions() {
    local old_tag="$1"
    local new_tag="$2"
    local url
    # Construct URL
    url="${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/repository/compare?from=${old_tag}&to=${new_tag}"
    # Execute request using api_get()
    api_get "$url"
}

api_get_commit_mrs() {
    local sha="$1"
    local url
    # Construct URL
    url="${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/repository/commits/${sha}/merge_requests"
    # Execute request using api_get()
    api_get "$url"
}

api_get_commit_diff() {
    local sha="$1"
    local url
    # Construct URL
    url="${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/repository/commits/${sha}/diff"
    # Execute request using api_get()
    api_get "$url"
}

#--- Dispatcher ---

# Retrieve a version comparison using fixtures or the GitLab API.
compare_versions() {
    local old_tag="$1"
    local new_tag="$2"
    local fixture_dir="${3:-}"
    local mode="${CHANGELOG_MODE:-fixture}"
        # Select retrieval method based on mode.
    case "$mode" in
        fixture)
            if [[ -z "$fixture_dir" ]]; then
                printf 'Fixture directory is required in fixture mode.\n' >&2
                return 1
            fi

            mock_compare_versions "$old_tag" "$new_tag" "$fixture_dir"
            ;;
        api)
            api_compare_versions "$old_tag" "$new_tag"
            ;;
        *)
            printf 'Unsupported CHANGELOG_MODE: %s\n' "$mode" >&2
            return 1
            ;;
    esac
}

get_commit_mrs() {
    local sha="$1"
    local fixture_dir="${2:-}"
    local mode="${CHANGELOG_MODE:-fixture}"
    # Select retrieval method.
    case "$mode" in
        fixture)
            if [[ -z "$fixture_dir" ]]; then
                printf 'Fixture directory is required in fixture mode.\n' >&2
                return 1
            fi

            mock_get_commit_mrs "$sha" "$fixture_dir"
            ;;
        api)
            api_get_commit_mrs "$sha"
            ;;
        *)
            printf 'Unsupported CHANGELOG_MODE: %s\n' "$mode" >&2
            return 1
            ;;
    esac
}

get_commit_diff() {
    local sha="$1"
    local fixture_dir="${2:-}"
    local mode="${CHANGELOG_MODE:-fixture}"
    # Select retrieval method.
    case "$mode" in
        fixture)
            if [[ -z "$fixture_dir" ]]; then
                printf 'Fixture directory is required in fixture mode.\n' >&2
                return 1
            fi

            mock_get_commit_diff "$sha" "$fixture_dir"
            ;;
        api)
            api_get_commit_diff "$sha"
            ;;
        *)
            printf 'Unsupported CHANGELOG_MODE: %s\n' "$mode" >&2
            return 1
            ;;
    esac
}


# Standalone entry point: use committed pins and local fixtures only.
main() {
    if [[ "$#" -lt 3 || "$#" -gt 4 ]]; then
        printf 'Usage: %s <old-ref> <new-ref> <environment> [fixture-dir]\n' "$0" >&2
        return 2
    fi

    generate_changelog_from_pins "$1" "$2" "$3" "${4:-}"
}
# Execute main only when the script is run directly, not when sourced.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
