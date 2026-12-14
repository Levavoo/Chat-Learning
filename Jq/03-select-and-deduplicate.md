---
type: learnpaper
kind: concept
technology: jq
chapter: "03"
level: beginner
status: draft
tags: [jq, scripting]
---

# Which merge requests belong in the list?

**Filtering and deduplication** are two separate concepts. First decide which records qualify. Then decide which records refer to the same thing.

Open [links.json](examples/links.json). This teaching fixture groups example lookup results by commit. It assumes one project and simplified IDs. Commit `a1` has two merged MRs targeting different branches. Commit `b2` shares MR 17 and also has an open MR. Commit `c3` has none.

```bash
jq -r '.[] | .mrs[] | "\(.iid) \(.state) \(.target_branch)"' Jq/examples/links.json
```

The four rows start with `17`, `20`, `17` and `18`. For this exercise, include only merged requests targeting main and show each once.

```bash
jq -r --arg target main '
  [.[] | .mrs[] | select(.state == "merged" and .target_branch == $target)]
  | unique_by(.iid)
  | .[]
  | "!\(.iid) \(.title)"
' Jq/examples/links.json
```

| Operation | What remains |
|---|---|
| `.[]` then `.mrs[]` | Four MR objects. An empty array contributes no object. |
| `select(...)` | Both occurrences of MR 17. A false condition emits nothing. |
| `[ ... ]` | A single array containing those two records. |
| `unique_by(.iid)` | One record per project-local MR number, sorted by key. |
| `.[]` and string formatting | One line reading `!17 Handle input`. |

## Where the rule can fail

Being associated with a commit alone does not establish that both MRs belong in a promotion. The chosen version range establishes the commits. Project rules determine eligible MRs. If two different merged MRs target main, this example keeps both. Confirm the rule with the team before using it in a real report.

Titles can repeat. Across projects, use a key such as `unique_by([.project_id, .iid])` if both fields are present. If first-seen order matters, remember that `unique_by` sorts. Keep a separate fallback for commits without a matching MR.

## Try it

Change `main` to `release` after `--arg target`. Expect `!20 Backport`. Then remove only the deduplication line and run with main again. MR 17 appears twice.

- [ ] I can explain why a branch filter and an identity key solve different problems.

## Related notes and sources

[[Jq/README|Jq guide]] · [[Bash/README|Bash guide]] · [jq manual](https://jqlang.org/manual/)
