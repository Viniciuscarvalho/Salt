# 🧂 Salt

**Turn any repo into an AI software factory, where "done" means exit 0.**

Salt is a [Claude Code](https://claude.com/claude-code) plugin. You ask for a fix or a feature and the agent builds it, but the agent doesn't decide when the work is finished. A deterministic gate does, and it leaves evidence you can audit. Every change ends as a pull request. You review it and you merge it.

```
/plugin marketplace add Viniciuscarvalho/Salt
/plugin install salt@salt
/salt-init
```

That's it. Three commands, and your project has a gate, guardrails and an autonomous lane.

---

## Why Salt

Coding agents are fast, but they also say "all tests pass" when no tests ran. Reviewing every step by hand undoes the speed.

Salt flips the trust model. **It doesn't trust what the agent says. It trusts what a command returns.**

- ✅ **Exit code over opinion.** A task is done only when `factory/check.sh` exits 0. Its verdict goes into `evidence.json` with each step, log and commit.
- 🛑 **The agent can't quit on a red build.** A Stop hook runs the fast checks and sends the agent back to work while they fail.
- 🔒 **Hands off what matters.** Edits to `.env`, lockfiles and already-applied migrations are blocked before they happen.
- 🧪 **Discipline built in.** Test-first, systematic debugging and a code review in a fresh context come from [Superpowers](https://github.com/obra/superpowers) and [poteto-mode](https://github.com/michael-denyer/pstack-claude).
- 👤 **Humans only where it's irreversible.** Merges, deploys, data deletion and force-pushes always wait for you. Everything else just gets done.
- 💸 **Cheap CI.** CI checks only the areas that changed. A macOS runner (10× the cost) starts only when iOS code changes and the PR is ready for review.

## How it works

```
 you ─► /salt-mode ─► triage ─► spec ─► build (TDD) ─► verify ─► review ─► PR ─► you merge
                                          ▲              │
                                          └── fix ◄──────┘  check.sh ≠ 0 (max 3 rounds)
```

| Piece | What it does |
|---|---|
| **`/salt-mode`** | The router. It classifies the request (bug, feature, tweak, investigation), picks a lane and a playbook, builds, verifies with the gate, reviews and opens the PR. It never merges. |
| **`/salt-init`** | Installs the factory in your repo. It reads your stack, writes the config, proves the gate passes and delivers everything as a PR. |
| **Gate**: `factory/check.sh` | Runs the checks for every area your diff touches. The result is `passou` (passed), `falhou` (failed), `passou_com_pulos` (passed with skips) or `nada_a_conferir` (nothing to check). |
| **Hooks** | SessionStart points the agent at `salt-mode`. PreToolUse blocks protected files. Stop won't let the agent finish while the fast gate is red. |
| **Contract** | `factory/ofs/` describes the factory with the [Open Factory Spec](https://github.com/warpdotdev/open-factory-spec): workers, stages, gates and scorers. |

The hooks act only in repos that have a `factory/areas.json`. Everywhere else they stay out of the way.

## Two lanes

**🤝 Pair lane.** You chat in a Claude Code session as usual, and `salt-mode` handles everything that changes code. If your project already has a gated workflow (AI-DLC, for example), that workflow runs the show and Salt works inside its build stage.

**🤖 Autonomous lane.** You file an issue and get back a PR. The only human gate is your review. It runs **on your machine**, so it uses no CI minutes:

```sh
factory/autonoma/rodar.sh --issue 42      # one issue
factory/autonoma/rodar.sh --fila          # every open issue labeled "salt"
factory/autonoma/rodar.sh "fix the date"  # free text
```

Each run gets its own git worktree and runs Claude Code headless with locked-down permissions: no merge, no force-push, no secrets. When the agent finishes, Salt **re-runs the gate outside the agent**. The PR leaves draft only if that run passes.

## Configure once, in one file

`factory/areas.json` describes your project's areas. `/salt-init` writes it for you, and you can tune it later.

```json
{
  "versao": 1,
  "base": "origin/main",
  "areas": [
    {
      "nome": "app",
      "caminhos": "^(src|test)/|^package\\.json$",
      "preparar": "npm ci",
      "rapido": ["npm run lint", "npm run typecheck"],
      "completo": "npm test"
    },
    {
      "nome": "ios",
      "caminhos": "^ios/",
      "rapido": ["swiftlint --strict"],
      "completo": "scripts/verify.sh",
      "sistema": "Darwin"
    }
  ],
  "protegidos": [
    { "glob": ".env.*", "exceto": "*.example", "motivo": "Secrets stay out of the agent's reach." }
  ],
  "imutaveis_na_base": [
    { "glob": "migrations/*.sql", "motivo": "Applied migrations are immutable; add a new one." }
  ]
}
```

Each area has a name (`nome`), a path regex (`caminhos`), an optional setup command (`preparar`), fast steps (`rapido`), a full check (`completo`) and, if needed, an OS (`sistema`). `protegidos` lists files the agent can never edit. `imutaveis_na_base` lists files it can add but not change once they're in the base branch. Any stack works: Node, Swift, Python, Go, a monorepo. If it has a command, Salt can gate on it.

```sh
sh factory/check.sh               # areas changed since base
sh factory/check.sh --area tudo   # all areas
sh factory/check.sh --rapido      # fast steps only (what the Stop hook runs)
sh factory/check.sh --listar      # which areas this diff touches
```

## Principles

1. **Done is exit 0.** "Looks right" isn't a verdict.
2. **Trust order.** Clean code beats deterministic checks, checks beat runtime proof, and runtime proof beats prose. A rule that matters becomes a check.
3. **Evidence for every claim.** Show the command, the exit code and the output.
4. **Reproduce before you fix.** Write a failing test first.
5. **Surgical changes.** Make the smallest change that solves the problem.
6. **Thin tickets.** Every PR is small enough for a person to read in full.
7. **Independent review.** The reviewer never saw the conversation.
8. **Humans only for the irreversible.**
9. **Never game the gate.** Don't skip tests or weaken checks.
10. **Autonomy per task.** Small and clear runs alone. Big or ambiguous gets paired.

## Requirements

- Claude Code with plugin support
- `git`, `jq`, `sh` and the [GitHub CLI](https://cli.github.com/) (`gh`) for the autonomous lane
- [pstack](https://github.com/michael-denyer/pstack-claude) and [Superpowers](https://github.com/obra/superpowers). Salt declares both as dependencies. If they aren't installed automatically, run:

```
/plugin marketplace add michael-denyer/pstack-claude
/plugin install pstack@pstack-claude
/plugin install superpowers@claude-plugins-official
```

> **Note:** the generated config, skills and logs are currently in Portuguese 🇧🇷. The agent works in whatever language you use. English templates are on the roadmap.

## Standing on the shoulders of

- [**Fábrica de Software IA**](https://hdoria.github.io/fabrica-de-software-ia/) by Henrique Dória, for the factory model, the trust order and evidence-based "done".
- [**Open Factory Spec**](https://github.com/warpdotdev/open-factory-spec) by Warp (MIT), for the declarative factory contract. The schemas are vendored with their original license.
- [**pstack / poteto-mode**](https://github.com/michael-denyer/pstack-claude), a port of Lauren Tan's poteto-mode, for the build playbooks.
- [**Superpowers**](https://github.com/obra/superpowers) by Jesse Vincent, for the TDD, debugging and review discipline.

## License

MIT © Vinicius Carvalho
