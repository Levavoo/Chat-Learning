---
type: learnpaper
kind: command
technology: Bash
chapter: "05"
level: beginner
status: draft
tags: [bash, scripting]
---

# From two Git versions to a change list

`git log` and `git diff` are **commands** answering different questions. One lists history. The other compares file contents at two points. Bash supplies their arguments.

## Try this in a local repository with at least two commits

```bash
old=HEAD~1
new=HEAD
git log "$old..$new" --reverse --format='%H %s'
git diff --name-status "$old" "$new" --
```

`HEAD~1` follows the first parent once. Replace both values with known local tags when comparing versions. The actual output depends on your repository.

- `old..new` selects commits reachable from new that are absent from old’s history. It excludes old itself. A merge can bring in several commits.
- `--reverse` reverses the output order. `%H` is the full commit hash and `%s` the subject. Git interprets these placeholders. Bash passes the quoted format through unchanged.
- `--name-status` pairs each change type with a path. `A` means added, `M` modified and `D` deleted. A rename such as `R100` carries an old and a new path.
- `--` separates revisions from path arguments. In `git diff --name-status "$old" "$new" -- 'docs/**'`, quoting lets Git handle the pattern. An empty result can mean that other folders changed.

## Read a file at a revision

```bash
printf 'version: 1.4.0\n' | grep '^version:' | sed 's/^version: *//'
```

The result is `1.4.0`. `grep` chooses the line. In `s/pattern/replacement/`, the empty replacement deletes the matched prefix. In a repository, `git show "$old:config/version.yaml"` could supply the text if that path exists. This demonstration assumes a single simple top-level key. A YAML parser handles quoted values, comments and nested keys.

For unusual filenames, Git’s `--name-status -z` uses a zero byte as a separator. Read those fields with `read -r -d ''` directly from the stream. Bash variables cannot store zero bytes. This Git option has a different purpose from `[[ -z … ]]`.

## Try it

Compare `HEAD` with itself. Both commands should produce no changes. Then compare a commit that adds a file with its parent and find the `A` row.

- [ ] I can choose which command supplies subjects and which supplies changed paths.

## Related notes and sources

[[Bash/README|Bash guide]] · [[Jq/README|jq guide]] · [Bash manual](https://www.gnu.org/software/bash/manual/bash.html) · [git log](https://git-scm.com/docs/git-log) · [git diff](https://git-scm.com/docs/git-diff) · [GNU sed](https://www.gnu.org/software/sed/manual/sed.html)
