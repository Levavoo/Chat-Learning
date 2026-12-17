#!/usr/bin/env bash
# Promotion changelog generator (GitLab API + local Git).
# Requires Bash 4+, jq, curl, Git and access to origin for Data comparisons.
# Source to call functions or execute with old ref, new ref and environment.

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

# Local Git helper for inspecting application commits (manual inspection only).
# Args: old ref, new ref. Output: SHA and subject per line.
get_app_commits() {
    local from_ref="$1"
    local to_ref="$2"
    git log --pretty=format:"%H %s" "${from_ref}..${to_ref}"
}

# Fetch only the two immutable release tags needed for a Data comparison.
fetch_data_tags() {
    local old_tag="$1" new_tag="$2" tag
    local -a refs=()
    for tag in "$old_tag" "$new_tag"; do
        if [[ ! "$tag" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-.][0-9A-Za-z.-]+)?$ ]] ||
            ! git check-ref-format "refs/tags/$tag"; then
            printf 'Invalid Data tag: %s\n' "$tag" >&2
            return 1
        fi
        refs+=("refs/tags/$tag:refs/tags/$tag")
        [[ "$old_tag" == "$new_tag" ]] && break
    done
    git fetch --quiet --no-tags --no-recurse-submodules origin "${refs[@]}" >&2 || return 1
    git rev-parse --verify "refs/tags/$old_tag^{commit}" >/dev/null || return 1
    git rev-parse --verify "refs/tags/$new_tag^{commit}" >/dev/null || return 1
}

# Compare source documents between two data artifact versions using local Git.
# Args: old and new artifact versions. Output: tab-separated status and path.
get_data_changes() {
    local old_version="$1"
    local new_version="$2"
    local old_tag new_tag

    old_tag=$(data_version_to_tag "$old_version") || return 1
    new_tag=$(data_version_to_tag "$new_version") || return 1

    # Fetch exact tag refs, independent of the current branch or shallow checkout.
    # Do not force-update tags: a conflicting local tag is an error.
    fetch_data_tags "$old_tag" "$new_tag" || return 1
    git -c core.quotePath=false diff --no-renames --name-status \
        "refs/tags/$old_tag" "refs/tags/$new_tag" -- \
        'cdk/seed-data/source/*.xml' \
        'cdk/seed-data/source/*.md'
}

# Local Git helper for inspecting ETL commits (manual inspection only).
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

# --- Commit and MR processing ---

# Validate a single JSON response before interpreting empty collections as success.
validate_api_json() {
    local response="$1" predicate="$2"
    if ! printf '%s\n' "$response" | jq -e -s "length == 1 and (.[0] | ($predicate))" >/dev/null; then
        printf 'Invalid or incomplete GitLab API response.\n' >&2
        return 1
    fi
}

# Extract SHA and subject per line from raw comparison JSON.
parse_compare_response() {
    local response="$1"

    validate_api_json "$response" '
        type == "object" and
        (.compare_timeout != true) and
        (.commits | type == "array") and
        all(.commits[];
            (.id | type == "string" and test("^[0-9a-f]+$")) and
            (.title | type == "string"))
    ' || return 1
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

    # Multiple merged MRs remain candidates; relevance selection is a follow-up.
    validate_api_json "$response" '
        type == "array" and all(.[];
            (.state | type == "string") and
            (.iid | type == "number") and
            (.title | type == "string"))
    ' || return 1
    printf '%s\n' "$response" |
        jq -r '.[] | select(.state == "merged") | "\(.iid) \(.title)"' || return 1
}

# Map commits to merged MRs, falling back to the commit subject when none qualify.
# Args: commit list. Output: MR <iid> <title> or COMMIT <sha> <subject>.
map_commits_to_mrs() {
    local commits="$1"
    local sha subject response parsed

    [[ -z "$commits" ]] && return 0

    printf '%s\n' "$commits" |
        while IFS=' ' read -r sha subject; do
            response=$(api_get_commit_mrs "$sha") || return 1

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
    validate_api_json "$response" '
        type == "array" and all(.[];
            (.old_path | type == "string") and
            (.new_path | type == "string"))
    ' || return 1
    printf '%s\n' "$response" |
        jq 'any(.[] | (.old_path, .new_path);
            startswith("backend/src/etl/") or
            startswith("backend/src/bm25_shared/")
        )' || return 1
}

# Retain commits with relevant file changes using API diff responses.
# Args: commit list. Output: SHA and subject per line.
filter_etl_commits() {
    local commits="$1"
    local sha subject response relevant

    [[ -z "$commits" ]] && return 0

    printf '%s\n' "$commits" |
        while IFS=' ' read -r sha subject; do
            response=$(api_get_commit_diff "$sha") || return 1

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

# Generate the Application and Infrastructure section from comparison and MR API responses.
# Args: old version, new version.
generate_app_section() {
    local old_version="$1"
    local new_version="$2"

    local response commits filtered mapped unique formatted

    if [[ "$old_version" == "$new_version" ]]; then
        printf '### Anwendung und Infrastruktur\n'
        format_version_transition "$old_version" "$new_version"
        return $?
    fi

    response=$(api_compare_versions \
        "$old_version" "$new_version") || return 1

    commits=$(parse_compare_response "$response") || return 1

    filtered=$(filter_bot_commits "$commits") || return 1

    mapped=$(map_commits_to_mrs "$filtered") || return 1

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

# Generate the ETL section using comparison, diff and MR API responses.
# Args: old ETL version, new ETL version.
generate_etl_section() {
    local old_version="$1"
    local new_version="$2"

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
    response=$(api_compare_versions \
        "$old_tag" "$new_tag") || return 1
    commits=$(parse_compare_response "$response") || return 1
    filtered=$(filter_bot_commits "$commits") || return 1
    etl_commits=$(filter_etl_commits "$filtered") || return 1
    mapped=$(map_commits_to_mrs "$etl_commits") || return 1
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
# Args: old/new app, old/new data, old/new ETL.
generate_changelog() {
    local old_app="$1"
    local new_app="$2"
    local old_data="$3"
    local new_data="$4"
    local old_etl="$5"
    local new_etl="$6"

    local app_section data_section etl_section

    # Capture every section before writing any Markdown.
    app_section=$(generate_app_section "$old_app" "$new_app") || return 1
    data_section=$(generate_data_section "$old_data" "$new_data") || return 1
    etl_section=$(generate_etl_section "$old_etl" "$new_etl") || return 1
    printf '## Änderungen\n\n'
    printf '%s\n\n' "$app_section"
    printf '%s\n\n' "$data_section"
    printf '%s\n' "$etl_section"
}

# Read both committed pin files and delegate to the changelog generator.
# Args: old ref, new ref, environment.
generate_changelog_from_pins() {
    local old_ref="$1"
    local new_ref="$2"
    local environment="$3"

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
        "$old_etl" "$new_etl"
}

# --- API ---

validate_api_config() {
    if [[ -z "${GL_TOKEN:-}" || -z "${CI_API_V4_URL:-}" || -z "${CI_PROJECT_ID:-}" ]]; then
        printf 'GL_TOKEN, CI_API_V4_URL and CI_PROJECT_ID are required.\n' >&2
        return 1
    fi
    if [[ "$CI_API_V4_URL" != https://* ]]; then
        printf 'GitLab API requires HTTPS.\n' >&2
        return 1
    fi
}

api_get() {
    local url="$1"
    validate_api_config || return 1
    if [[ "$url" != "${CI_API_V4_URL%/}/projects/${CI_PROJECT_ID}/"* ]]; then
        printf 'Unexpected GitLab API endpoint.\n' >&2
        return 1
    fi

    local args=(
        -q
        -sS
        --connect-timeout 10
        --max-time 30
        --fail
        --globoff
        --proto '=https'
        --header "PRIVATE-TOKEN: ${GL_TOKEN}"
        "$url"
    )

    curl "${args[@]}" || { printf 'GitLab API request failed.\n' >&2; return 1; }
}

api_compare_versions() {
    local old_tag="$1"
    local new_tag="$2"
    local url
    validate_api_config || return 1
    old_tag=$(jq -rn --arg value "$old_tag" '$value | @uri') || return 1
    new_tag=$(jq -rn --arg value "$new_tag" '$value | @uri') || return 1
    url="${CI_API_V4_URL%/}/projects/${CI_PROJECT_ID}/repository/compare?from=${old_tag}&to=${new_tag}"
    api_get "$url"
}

api_get_commit_mrs() {
    local sha="$1"
    local url
    validate_api_config || return 1
    url="${CI_API_V4_URL%/}/projects/${CI_PROJECT_ID}/repository/commits/${sha}/merge_requests"
    api_get "$url"
}

api_get_commit_diff() {
    local sha="$1"
    local url
    validate_api_config || return 1
    url="${CI_API_V4_URL%/}/projects/${CI_PROJECT_ID}/repository/commits/${sha}/diff"
    api_get "$url"
}

# Optional MR integration wrapper: preserve the caller's existing version summary
# and allow promotion to proceed when changelog generation fails.
# Args: old ref, new ref, target environment.
generate_changelog_or_fallback() {
    local changelog
    if changelog=$(generate_changelog_from_pins "$1" "$2" "$3"); then
        printf '%s\n' "$changelog"
    else
        printf 'Warning: promotion changelog generation failed.\n' >&2
        printf '## Änderungen\n\nÄnderungsliste nicht verfügbar\n'
    fi
}

# Standalone entry point: use committed pins and the GitLab API.
main() {
    if [[ "$#" -ne 3 ]]; then
        printf 'Usage: %s <old-ref> <new-ref> <environment>\n' "$0" >&2
        return 2
    fi

    generate_changelog_from_pins "$1" "$2" "$3"
}
# Execute main only when the script is run directly, not when sourced.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
