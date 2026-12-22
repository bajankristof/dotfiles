# AWS

Use the credentials you were launched with, because the user picks the role. When they're missing or not enough, ask the user.

# Sandbox

- `gh`, `git push`, `git fetch`, `docker`, `unity` and `cloudflared` leave the sandbox only as a bare command: run each as a command of its own and shape its output with its own flags (`--json`, `--jq`).
- Update a branch with `git fetch`, then `git rebase` or `git merge`, since `git pull` stays sandboxed and can't reach the remote.
- Read GitHub through `gh` subcommands or REST `gh api` GETs, which run without a prompt; save `gh api graphql` for what REST lacks, such as whether a thread on someone else's PR is resolved.
- Two aliases run without a prompt and take an optional jq filter (`gh threads '.[] | select(.repository == "owner/name")'`): `gh pulls` returns the user's open PRs as `authored`, `reviewRequested` and `reviewed`, with CI, reviews and unresolved threads; `gh threads` returns the unresolved review threads on the PRs they authored, with the IDs needed to reply or resolve.
- Put `gh api` query parameters in the path (`search/code?q=...`) or use `gh search`, since `-X` and `-f` always prompt, even with `-X GET`.
- When the network is blocked ("not on the allow list", proxy 403), ask the user to allow the exact host, like `<bucket>.s3.<region>.amazonaws.com` or `sts.<region>.amazonaws.com`.
- Ask the user to run commands that write Claude Code settings, like plugin installs, `claude plugin`, `claude mcp add` or `setup/common/install.zsh`, since running them outside the sandbox makes Claude Code quarantine the stowed settings symlinks.

# Worktrees

Create worktrees with your harness's built-in worktree feature, which routes through worktrunk; never run `git worktree add` or `wt` through Bash, because the sandbox can't write the sibling directory and the copy of ignored files gets skipped.

# Issue tracker

The issue tracker is whichever tracker MCP is set up (Linear, Jira, etc.). If it needs a login, stop and ask the user to log in. When there is none, it's local markdown:

- Spec: `docs/specs/<feature>/spec.md`
- Ticket: `docs/specs/<feature>/tickets/<NN>-<slug>.md`, one file each, numbered in dependency order
- Triage labels: a `Status:` line near the top of the file, such as `ready-for-agent`

Use these paths even where a skill names `.scratch/`, and commit the files with the work they describe.

A repo's own AGENTS.md or the user's request overrides this.

# Comments

A comment explains _why_ the code is the way it is: a non-obvious constraint, workaround or invariant the code can't show.

- Keep a comment only if a reader would miss it, and write it as one short, plain sentence.
- What the code does belongs in names and structure; what changed belongs in the commit message.
- A TODO names what resolves it or when, like `TODO: drop once foo >= 2.0 ships the fix`.
- Public APIs are the exception: document them fully, following the language's docstring conventions.
