# New project blueprint

What a new Laravel and React application starts with: packages, tools, architecture and AI rules. It comes from a
production application on Laravel 13, React 19 and MySQL. Versions are the majors in use on 2026-12-28.

| File | Contents |
| --- | --- |
| [packages.md](packages.md) | PHP and JavaScript packages, each with its purpose, and what to leave out |
| [tools.md](tools.md) | Formatters, static analysis, hooks, CI, monitoring and AI tooling |
| [testing.md](testing.md) | Test layers, the guarded runner, test data, coverage and mutation tests |
| [commands.md](commands.md) | The standard commands and the scripts behind them |
| [architecture.md](architecture.md) | Modules, layers, allowed dependencies, data stores and security defaults |
| [ai-rules.md](ai-rules.md) | Rules for coding agents, grouped by the paths they apply to |
| [pint.json](pint.json) | The PHP code style, ready to copy |

`/update-blueprint` in Claude Code transfers what the current project does into these files. Run it in a project whose
architecture or tools have moved on. The skill lives in the [harness repository](https://github.com/stanimirdim92/harness).

To start a project, tell the agent: "Set up this project from `setup_scripts/new-project`".

## Pick a size first

| Size | Take |
| --- | --- |
| Small: one domain, one developer | The core packages, Pint, PHPStan, Pest, the pre-commit hooks, and the layers without modules |
| Medium: several domains or developers | Add modules, Deptrac, Vitest, browser smoke tests and full CI |
| Large: parallel work by people or agents | Add worktree isolation, coverage gates and mutation tests |

Add a tool when the project has the problem that the tool solves. Each entry in these files names that problem.

## Order of setup

First agree on the list: what to add, what to leave out, and the current version of each package. After each step, run the
new tool, then break one line and see it fail.

1. Create the application, set the PHP and Node versions, and commit the lockfiles.
2. Add Pint, PHPStan at level 8 and the pre-commit hooks before the first feature. A baseline is then never needed.
3. Write the module and layer rules in `deptrac.php` while the code is still small.
4. Set up the test database, the test runner and one test of each layer you use. Add the standard
   commands.
5. Add CI with one gate job that requires every other job.
6. Add `AGENTS.md`, the path rules and the MCP servers.
7. Add health checks and failure alerts before the first deploy.
