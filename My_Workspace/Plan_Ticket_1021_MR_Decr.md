---
type: project-plan
kind: other
tags: [planning, promotion-changelog]
---

# Ticket 1021 · Promotion MR description

My working checklist for generating three sections from the old and new application, data and ETL pins. The [diary](README.md) records what I tried. I kept the original checkbox states here so I can verify completion myself.

## P0 — Understand the existing mechanisms

- [ ] 0.1 Understand Git tags and release versions
- [ ] 0.2 Understand Git references and git show
- [ ] 0.3 Understand commit ranges and git log
- [ ] 0.4 Understand file comparisons with git diff
- [ ] 0.5 Understand the relationship between commits and MRs
- [ ] 0.6 Understand the existing promotion script

## P1 — Local Git operations

- [ ] 1.1 Read a pin file from a specified Git reference
- [ ] 1.2 Extract the three version values
- [ ] 1.3 Compare application tags
- [ ] 1.4 Exclude chore(version) and chore(deploy) commits
- [ ] 1.5 Convert data artifact versions into Git tags
- [ ] 1.6 Retrieve changed XML and Markdown files
- [ ] 1.7 Convert filenames into document numbers and titles
- [ ] 1.8 Convert ETL versions into Git tags
- [ ] 1.9 Retrieve commits affecting ETL paths

## P2 — Simulated GitLab API

- [ ] 2.1 Understand the expected JSON response structures
- [ ] 2.2 Create artificial API response fixtures
- [ ] 2.3 Extract MR IID, title and state
- [ ] 2.4 Associate commits with merged MRs
- [ ] 2.5 Deduplicate MRs
- [ ] 2.6 Handle commits without associated MRs
- [ ] 2.7 Filter ETL commits by changed paths

## P3 — Markdown generation

- [ ] 3.1 Define the script input arguments
- [ ] 3.2 Generate Anwendung und Infrastruktur section
- [ ] 3.3 Generate Daten section
- [ ] 3.4 Generate ETL section
- [ ] 3.5 Handle unchanged data and ETL versions
- [ ] 3.6 Combine all sections into the exact Markdown format
- [ ] 3.7 Execute the complete script locally

## P4 — Local automated testing

- [ ] 4.1 Create promotion-changelog.bats
- [ ] 4.2 Create controlled Git history and test fixtures
- [ ] 4.3 Test application commit filtering
- [ ] 4.4 Test MR deduplication
- [ ] 4.5 Test commits without MRs
- [ ] 4.6 Test data addition, modification and removal
- [ ] 4.7 Test document name extraction
- [ ] 4.8 Test ETL path filtering
- [ ] 4.9 Test unchanged data
- [ ] 4.10 Test unchanged ETL
- [ ] 4.11 Test simulated API failure
- [ ] 4.12 Test conflicting input versions and pin files
- [ ] 4.13 Run Bats and ShellCheck

## P5 — Real GitLab API access

- [ ] 5.1 Investigate existing GL_TOKEN permissions
- [ ] 5.2 Agree on token requirements with the team
- [ ] 5.3 Test repository/compare endpoint
- [ ] 5.4 Test commits/:sha/merge_requests endpoint
- [ ] 5.5 Test commits/:sha/diff endpoint
- [ ] 5.6 Check pagination and API failure handling
- [ ] 5.7 Connect real API responses to existing logic
- [ ] 5.8 Verify output against MR !1429
- [ ] 5.9 Verify output against MR !1436
- [ ] 5.10 Verify output against MR !1442

## P6 — Promotion integration

- [ ] 6.1 Read old versions from main
- [ ] 6.2 Read new versions from promotion branch
- [ ] 6.3 Ensure pin files override job arguments
- [ ] 6.4 Call promotion-changelog.sh from promote-mr.sh
- [ ] 6.5 Append Markdown to the MR description
- [ ] 6.6 Implement non-blocking API failure handling
- [ ] 6.7 Agree on stale-description strategy
- [ ] 6.8 Implement agreed stale-description strategy
- [ ] 6.9 Extend existing promotion tests
- [ ] 6.10 Update CI validation changes rules
- [ ] 6.11 Perform controlled QA promotion
- [ ] 6.12 Document and submit feature MR

## What I planned to learn

The phase numbers below reflect the original learning plan. The checklist above evolved to put local tests in P4 and live API work in P5.

| Technology | What you will learn | Phase |
|---|---|---|
| Git | Commit graphs, tags, references, ranges | P0 |
| Bash | Functions, variables, arguments, exit codes | P1 |
| Regular expressions | Validation and filtering | P1 |
| Data processing | Separation of retrieval and processing | P2 |
| Markdown | Programmatic document generation | P2 |
| Bats | Automated Bash testing | P3 |
| ShellCheck | Static code analysis | P3 |
| HTTP | Requests, responses, status codes | P4 |
| REST API | Accessing remote repository information | P4 |
| JSON / jq | Extracting and transforming structured data | P4 |
| Authentication | Tokens, permissions and scopes | P4 |
| GitLab CI/CD | Integrating functionality into existing pipelines | P5 |

## Questions to resolve

| Question | Why it matters |
|---|---|
| How does a data artifact version map to a Git commit? | Removing v and -data.1 may not always identify the exact artifact source. |
| How does an ETL version map to its source commit? | An image version is not necessarily a Git tag. |
| Should release and deployment commits be excluded? | They may add noise to the application change summary. |
| Which paths belong to application changes? | Prevents unrelated changes from appearing in the wrong section. |
| Are the ETL paths complete? | Other files may influence ETL behavior. |
| How should rollbacks be represented? | Comparing newer versions against older versions requires deliberate handling. |
| Is the existing GL_TOKEN sufficient? | Its actual permissions have not yet been verified. |
| What happens when comparison fails? | We need to decide whether promotion fails or continues with a warning. |

[Original Plan_Ticket_1021_MR_Decr.md](https://github.com/Levavoo/Chat-Learning/blob/d3383e1b967dac4d1b2468e1b59a347a7f7640c0/My_Workspace/Plan_Ticket_1021_MR_Decr.md) · [API helper draft](api-for-later.md)
