---
name: zomp-github
description: Zomp conventions for writing on GitHub - PR descriptions, issue bodies, comments and reviews, and merging PRs. Covers length, closing keywords, re-reading threads and testing claims before posting, the checks before reporting upstream, a "To test before merging" checklist on our own PRs, one session owning a PR, cross-repo references and squash-merge. Load this before writing or posting any GitHub PR, issue, comment or review, and before pushing to or merging a PR.
---

# Zomp GitHub conventions

These extend the global conventions in `AGENTS.md`, which stay in force: no hard-wrapping in web UIs (Line breaks), and no session links, AI `Co-Authored-By:` trailers or tool-attribution lines (Agent session links).

## Before posting

Re-read the whole thread right before drafting a comment, and again right before posting it: issue comments, reviews and inline review comments, all of them rather than the last few (`gh api repos/<owner>/<repo>/issues/<n>/comments?per_page=100`, plus `pulls/<n>/reviews` and `pulls/<n>/comments` on a PR). A read from earlier in the session is stale. Posting past a reply you have not seen answers a question nobody is asking now and ignores the one they are.

If a comment claims something works or would work, and an experiment within reach can check it (a build, a test run, a repro), run it first and post the result. If it is too expensive, say the claim is untested. A prediction posted as fact gets tested by the reviewer instead, and costs credibility when it fails.

## Reporting upstream

Before filing a bug, a feature request or a PR against someone else's project, do these yourself, without asking the user first:

1. **Reproduce it on the latest release**, and on the default branch too when building it is practical. Maintainers waste time on reports against versions where the problem may already be fixed. If upgrading would disturb the user's setup, install the newer version alongside (a separate toolchain or virtualenv, a scratch directory) rather than skipping the check. State the exact versions tested in the report.
1. **Search existing issues and PRs, open and closed**, in that repo and in the closely related ones (the library a tool wraps, the fork it builds on), with several phrasings: the error text, the function or option name, the symptom. Comment on or link a match instead of opening a duplicate, and mention near misses that turned out unrelated only if a reader would otherwise wonder.
1. **Before proposing a patch, cut it to what the fix needs.** Run unmodified upstream with only the trigger removed, then drop each part of the patch in turn and retest. A change that works can carry parts that do nothing, and the real cause can lie outside the patch: a "missing feature" can turn out to be a latency problem in the caller.
1. **Read the project's own contributor and agent rules** (`AGENTS.md`, `CONTRIBUTING.md`, the PR template) before writing anything. Some forbid agents from opening issues, or require a line disclosing AI help; where a project requires disclosure, its rule overrides the no-attribution rule above.

1. **Close every testing gap you cheaply can before offering to open the PR.** A gap is anything you would otherwise list as unverified, such as a test that was built but not run. If minutes of your own work with the hardware and tools at hand can close it, do that first. For example, when the project's test runner needs equipment you lack, reproduce the test's steps in a plain program and check them over a serial console. Don't offer to open the PR while a gap that cheap is still open.

Only ask the user when one of the first two is impossible (no access to the latest version, a download or install they must approve), and say which. The same applies to a gap that only a purchase, new hardware or the user's own time can close. Raise it with the user on its own, saying what it needs (the part, the cost, the setup), so they can decide. Don't leave it as a caveat in the PR text.

## Testing left on our own PRs

On a PR to a repo we own, testing that only the user can do, or that needs hardware or a place not at hand (a device in another room, a car, a second phone), goes in the description as a checklist under "To test before merging". Each item says what to do and what should happen, specifically enough that whoever runs it later, the user or a new session, needs nothing else:

```markdown
- [ ] **Stale pairing.** Unpair the device on the phone only, then reset the device. Its log shows three failed attempts, then `waiting to pair again`, and it stops retrying.
```

Close what you cheaply can first, as above; the checklist is for what remains. A bare "not tested" list doesn't do this job: it doesn't say how to test. When an item passes, tick it, and if the run turned up something worth keeping, note it in a comment. When one fails, fix it on the branch and leave the item open until it passes.

## One session owns a PR

When several agent sessions contribute to one PR, the session that opened it owns the branch and the description. The others send it their suggestions (`ListAgents`, `SendMessage`) instead of pushing, and it decides what goes in. Several sessions pushing to one branch race each other's force-pushes and leave edits that contradict each other for the user to reconcile.

## Length

Keep PR descriptions, PR and review comments, and issue bodies as short as possible: what changed or what is broken, one line of cause, one line of fix. Leave out thanks and sign-offs, restatements of the diff, background the reader can get from the linked code, and offers to change things.

Why: every sentence is something the reader has to process, and padded text reads as machine-generated. Draft, then cut until removing anything more would lose a fact the reader needs. A code snippet plus two sentences usually beats prose; use a table only when it replaces more text than it adds.

## Links

When a PR fully resolves an issue, link it with a closing keyword (`Fixes #123`) so the issue closes on merge; use whichever keyword the repo's merged PRs already use. For partial work write `Part of #123`, without a keyword. Words like "Addresses" or "Relates to" create no link, so the issue stays open after merge and has to be closed by hand. Keywords only take effect when the PR targets the default branch.

In a comment on one repo, refer to another repo's issue or PR as `owner/repo#123`. A bare `#123` always links to the current repo, so it silently points at the wrong thread.

## Merging

Before merging, read the PR description. If a "To test before merging" item is unticked, don't merge; tell the user which items are open, and merge only if they say to merge anyway.

Squash-merge PRs (`gh pr merge --squash`) unless the PR is a single commit or the user explicitly asks for a different merge strategy. Topic-branch fix-up commits ("address review", "fix typo") are noise on the default branch; one commit per PR keeps history linear and revertable. A single-commit PR can merge as-is since there is nothing to squash.
