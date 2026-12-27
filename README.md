# git-uncoauthor

Strips coding-agent `Co-authored-by` trailers from commit messages with a
`commit-msg` hook. Human co-authors are left alone. Written in Bash and awk for
Linux, macOS and Windows (through Git for Windows).

## Use

```sh
./git-uncoauthor install                  # inside a repo: that repo; elsewhere: global
./git-uncoauthor install --global --agent claude,codex
./git-uncoauthor uninstall [--local|--global]
./git-uncoauthor scan                     # who is listed as co-author in this repo
./git-uncoauthor agents                   # known agents and their emails
```

To put it on your PATH: `ln -s "$PWD/git-uncoauthor" ~/.local/bin/`
(git then also accepts `git uncoauthor scan`).

### Windows

Run it from PowerShell or cmd through `git-uncoauthor.cmd`, which starts the
script with the bash that ships with Git for Windows. No WSL is needed.

```powershell
.\git-uncoauthor.cmd install --agent claude
```

To run it from anywhere, add this folder to your `PATH`.

## Agents

`agents.conf` holds the built-in list; add your own in
`~/.config/git-uncoauthor/agents.conf`, then run `install` again.

```
myagent email bot@example.com
myagent cmd myagent
```

The `claude` and `aider` addresses are confirmed. `codex`, `cursor` and
`copilot` come from third-party write-ups, so check them against `scan`.
There is no entry yet for opencode or Gemini CLI.

## Existing hooks

- A `commit-msg` hook already in place is renamed to
  `commit-msg.uncoauthor-orig`, still runs first, and comes back on uninstall.
- A global install with no `core.hooksPath` sets one and forwards each hook to
  the repo's `.git/hooks`. With one already set, it installs there.
- husky repos are not modified; `install` prints the line to add by hand.

## Limits

- `git commit --no-verify` skips the hook, and `git cherry-pick` does not run it.
- A global install does not reach repos that set their own `core.hooksPath`.
- With the global hooks directory active, tools that install hooks
  (`git lfs install`, `pre-commit install`) may refuse or write into it.
- Existing history is not rewritten.

## Test

```sh
./test.sh
```
