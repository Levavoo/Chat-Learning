---
type: navigation
kind: other
tags: [diary, promotion-changelog]
---

# My work diary · December 2026

I wanted a reviewer to see what would change in a promotion without opening every commit. These entries follow my work from reading a single pin file to assembling a Markdown description for application, data and ETL changes.

| Date | What I worked on | What clicked |
|---|---|---|
| [8 Dec](08.12.md) | Tags and version pins | Each component has its own version. |
| [9 Dec](09.12.md) | Git history, refs and file comparisons | Eight commits became three candidates. Several commits can belong to one MR. |
| [10 Dec](10.12.md) | Existing promotion script and Bash helpers | I need the old pins before the script overwrites them. |
| [11 Dec](11.12.md) | jq, saved responses and MR lookups | An empty result and a failed lookup need different handling. |
| [14 Dec](14.12.md) | Deduplication, Markdown and Bats | I can test each section before combining the report. |
| [15 Dec](15.12.md) | [First API comparisons](15.12%20Tests.md) | Three live lookups worked locally. A child Bash needed exported values. |
| [16 Dec](16.12.md) | Integration and offline tests | Reading two committed pins makes the previous values available after checkout. |
| [17 Dec](17.12.md) | Rollback and release tests | Different branches can contain identical deployment pins. |

## My daily reference

[WSL workflow](Workflow.md) · [What is a shell?](../Bash/00-shell-and-bash.md) · [Bash, source and export](../Bash/06-running-shell-scripts.md) · [Why .sh and .bats?](../Bash/07-bash-and-bats.md)

## Working material

- [Ticket 1021 checklist](Plan_Ticket_1021_MR_Decr.md) tracks tasks and open questions.
- [Bash draft](promotion-changelog-draft.sh) contains the functions I was developing.
- [API helper](api-for-later.md) holds the curl draft for later.

I kept German output examples as they would appear in the MR. Each entry links to its original notes, including longer terminal sessions, patches and earlier code. The commands describe work in the project repository. Their paths and tags depend on that checkout.
