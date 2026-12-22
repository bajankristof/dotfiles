---
name: catch-up
description: Show which of my PRs, reviews and assigned tickets need me next, and why.
disable-model-invocation: true
model: sonnet
effort: low
---

Tell me what needs me next. Only report: change nothing on GitHub, the tracker or disk.

## 1. Gather

Make all of these calls in parallel. Run each `gh` command on its own, without pipes.

- `rg --hidden --no-ignore --max-depth 5 -g '**/.git/config' -g '!**/node_modules' 'url = ' .`
  - Inside a repo, use `git remote -v` instead.
- `gh pulls`
- My open tickets with their comments and linked PRs, from the connected tracker MCP. Ask for all of it in one call, and look up the tracker's schema only if that call fails.
  - If none is connected, use `gh search issues --assignee=@me --state=open --json number,title,repository,url` instead, then `gh issue view <number> --repo <repo> --json comments` for each.

Drop GitHub results from repos you didn't find. Keep every tracker ticket.

Stop there: no diffs, CI logs or subagents.

`gh pulls` returns `authored` (my PRs), `reviewRequested` and `reviewed` (other people's PRs). In each PR, `viewer` means me, a `__typename` of `Bot` marks a bot, and `reviewThreads` holds only unresolved threads.

A PR belongs to one of my tickets if the ticket is in its `ticketIds` or `closingIssuesReferences`, or if the tracker links them. Ignore IDs that aren't my tickets, such as `UTF-8`.

## 2. Rank

1. **Someone is waiting on me**
   - Ticket: someone needs my reply or action
   - Review: my review is requested
   - Review: my approval was dismissed
   - Review: commits followed my change request ("possibly addressed")
   - My PR: another person spoke last in the comments or an unresolved thread
2. **A bot is waiting on me**
   - My PR: an unresolved bot thread has no reply from me, or a bot's change request still stands
3. **Something is broken**
   - My PR: CI is failing or there are conflicts
4. **Something is ready to merge**
   - My PR: it's approved, CI passes and there are no conflicts
5. **Everything else**
   - Ticket: it's open, in progress first

List each ticket once, at its highest rank, with all its reasons and related PRs.
If there's a PR without a ticket, list that as its own entry.
Include my draft PRs only if CI fails or someone commented.
Assign an index prefixed by `P` to each entry (P1, P2, etc.) so I can refer to them in short in a potential follow-up conversation.

## 3. Report

If a source failed, say which one first. Never replace a failing tracker with GitHub Issues.

Title each entry with what I should do. Below it, list the ticket and then its open PRs, each followed by its own action items:

> **P1. Answer John, then reply to Claude**
> 🎫 [ABC-12](link) Short ticket title
>   - John's Dec 22 question has no reply
> 🔀 [repo-a#34](link) Short PR title
>   - `Test` is failing
>   - 3 Claude threads need a reply
> 🔀 [repo-b#56](link) Short PR title

Keep each action item to one short line. Give a ticket or PR no list when it needs nothing from me. Leave out the 🎫 line when a PR has no ticket.

End with my open PRs that aren't listed above, one line each, saying what they're waiting for. Name at most two reviewers, then count the rest:

> **My other open PRs**
> - [repo#78](link) · no reviewer requested · open 6 days
> - [repo#90](link) · waiting on Sam, Alex and 2 others · open 2 days
