---
type: learnpaper
kind: concept
technology: jq
chapter: "05"
level: beginner
status: draft
tags: [jq, scripting]
---

# Practice reading one commit at a time

This exercise connects two concepts. jq turns JSON objects into records. Bash decides what to do with each record. Run the entire block from the repository root in Bash with jq installed.

```bash
show_changes() {
    local rows row count=0
    rows=$(jq -c '.commits[] | select(.title | startswith("chore(") | not)' "$1") || return 1
    if [[ -z "$rows" ]]; then
        printf 'No matching commits\n'
        return 0
    fi

    while IFS= read -r row; do
        jq -r '"- \(.id) \(.title)"' <<< "$row" || return 1
        count=$((count + 1))
    done <<< "$rows"
    printf 'Total: %s\n' "$count"
}
show_changes Jq/examples/compare.json
```

```text
- a1 fix: keep spaces
- b2 docs: explain paths
Total: 2
```

## Trace the first record

1. `"$1"` names the fixture. The first jq call looks inside each title. `startswith` produces a Boolean and `not` reverses it. `select` keeps the **whole object** when the result is true.
2. `-c` puts each surviving object on one line. The first line is `{"id":"a1","title":"fix: keep spaces"}`. A parsing failure exits the function before the empty check.
3. `-z` checks whether jq printed any records. `return 0` means an empty report is a successful outcome.
4. `read -r` preserves the JSON escapes in each line. The inner `<<<` gives just that line to jq. `jq -r` prints the final bullet without JSON quotes.
5. The loop finishes after two records. The counter is still available in the function.

This example skips **every** title starting with `chore(`. The narrower [grep example](../Bash/04-pipes-grep-and-counts.md) skips only two categories. For a large report, processing all records with one jq invocation avoids starting jq once per row.

## Test the empty case

In the same shell after defining the function, run the following command.

```bash
show_changes <(printf '%s\n' '{"commits":[]}')
```

Process substitution supplies a readable path as the first argument. Expect `No matching commits`.

## Try it

Replace the empty array with `[{"id":"d4","title":"fix: retry"}]`. Expect one bullet and a total of 1.

- [ ] I can explain the role of each of the two `<<<` operators and why the script uses three different options.

## Related notes and sources

[[Jq/README|Jq guide]] · [[Bash/README|Bash guide]] · [jq manual](https://jqlang.org/manual/) · [[Bash/03-while-ifs-read]]
