---
type: reference
kind: command
tags: [wsl, bash, git, workflow]
---

# My daily WSL workflow

This is my command reference for the project checkout. I start in Ubuntu, in the directory containing `flake.nix`. [Which shell is running?](../Bash/00-shell-and-bash.md)

## 1 · Enter the development shell

```bash
nix develop
type -a node npm npx
git status --short --branch
```

Nix provides the tools configured by the project. If npm resolves to a Windows installation, I check the path and `npm config get script-shell` before reinstalling packages. I run `make install` when project dependencies need installing.

| When I need it | Command | Why |
|---|---|---|
| Run Python directly | `source .venv/bin/activate` | Uses the existing Python environment. `uv run` can also use it. |
| Frontend tests need Chrome | `command -v google-chrome` | If it returns `/usr/bin/google-chrome`, I can use `export CHROME_BIN=/usr/bin/google-chrome`. |
| Review upstream changes | `git fetch origin` then `git log --oneline HEAD..origin/main` | See incoming commits before merging anything. |

## 2 · Prepare the changelog only when needed

For local API experiments I use the approved values for `CI_API_V4_URL` and `CI_PROJECT_ID`. The project ID can be numeric or an encoded project path. I enter the token privately in Bash with tracing disabled.

```bash
set +x
read -rsp 'GitLab token: ' GL_TOKEN
printf '\n'
[[ -n "$GL_TOKEN" ]] && printf 'Token is set\n'
export GL_TOKEN CI_API_V4_URL CI_PROJECT_ID
```

The check confirms a nonempty value only. [Why export matters](../Bash/06-running-shell-scripts.md). After the session, `unset GL_TOKEN` removes it from this shell.

```bash
source .gitlab/ci/scripts/release/promotion-changelog.sh
```

I reload the functions after editing the file. The older prototype used `CHANGELOG_MODE=api` and `fixture_dir=".gitlab/ci/scripts/tests/release/fixtures/promotion-changelog"`. The 16 December refactor removed both settings from the production workflow.

## 3 · Inspect and test

```bash
git log origin/main..HEAD --oneline
git log origin/main..HEAD --pretty=format:'%h | %ad | %an | %s' --date=short
git diff
bats .gitlab/ci/scripts/tests/release/
```

The range lists commits reachable from my current branch that are absent from `origin/main`. It can include other authors. Swapping the two refs shows what I am missing.

## 4 · Stage and commit

```bash
git add -p
git diff --staged
git status
git commit -m "feat(ci): integrate GitLab API into promotion changelog generator"
```

I stage new files explicitly by path. My earlier shortcut `git add -A -- . ':!.gitignore'` includes other changes below the current directory, even unrelated downloads. It leaves anything already staged in place.

If a hook fails, I check `git status` and `git log -1 --oneline`. If no new commit exists, I review the fixes, stage them and retry the commit. `git commit --amend --no-edit` replaces the latest commit, so I reserve it for a deliberate correction to that commit.

## 5 · If Git opens Vim

| Command | Meaning |
|---|---|
| i | Enter INSERT mode |
| Esc | Return to NORMAL mode |
| :w | Save |
| :q | Quit |
| :wq | Save and quit |
| :q! | Quit without saving edits |
| :cq | Exit with an error, preventing Git from completing the commit |

`Esc` followed by `:wq` and Enter accepts the message. `:q!` can still leave Git with a valid default message. To cancel the commit from Vim I use `:cq` and check `git status` afterwards.

## 6 · Open a merge request

I check `git branch --show-current` and confirm I am on my feature branch. For the first push I use `git push -u origin HEAD`. For later pushes I use `git push` with the upstream configured. I follow the GitLab link printed after pushing, select the intended target branch, review the diff, describe my tests and create the MR. If an MR already exists for the branch, pushing updates it.

[Diary](README.md) · [17 December](17.12.md) · [Original notes](https://github.com/Levavoo/Chat-Learning/blob/6ad1da42dd06cc7dae80969ed2932b46b676ea36/My_Workspace/Workflow.md)
