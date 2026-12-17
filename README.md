# Salt

Plugin do Claude Code que transforma qualquer repositório numa **fábrica de software com IA**: o agente trabalha, mas quem decide se o trabalho está pronto é um portão determinístico (exit code + `evidence.json`), não o texto do agente.

Junta três ideias:

- **[Fábrica de Software IA](https://hdoria.github.io/fabrica-de-software-ia/)**: ordem de confiança (código limpo > checagens determinísticas > prova em execução > texto), hooks que bloqueiam o "pronto" sem evidência, revisão independente e humano só no irreversível.
- **[Open Factory Spec v0.1](https://github.com/warpdotdev/open-factory-spec)**: a fábrica descrita como contrato declarativo (`factory.yaml`, workers, stages, gates, scorers, automations).
- **[poteto-mode](https://github.com/michael-denyer/pstack-claude)** como playbook de construção e **[Superpowers](https://github.com/obra/superpowers)** como disciplina (TDD, systematic debugging, verificação, code review).

## Instalação

No Claude Code:

```
/plugin marketplace add Viniciuscarvalho/Salt
/plugin install salt@salt
```

O `salt` declara como dependências `pstack@pstack-claude` e `superpowers@claude-plugins-official`. Se o Claude Code não instalar sozinho, adicione os marketplaces:

```
/plugin marketplace add michael-denyer/pstack-claude
/plugin install pstack@pstack-claude
/plugin install superpowers@claude-plugins-official
```

Depois, dentro do projeto:

```
/salt-init
```

Ele entende a stack, copia os templates sem sobrescrever nada, ajusta `factory/areas.json` aos comandos reais do projeto, prova o portão e entrega tudo numa branch `salt/instalar` com PR.

## O que vem no plugin

| Peça | O que faz |
|---|---|
| `/salt-mode` (skill) | Roteador: classifica o pedido (investigação, bug, feature, ajuste), escolhe a pista, constrói com poteto + TDD, verifica com o portão (até 3 rodadas), revisa em contexto limpo e abre PR. Nunca faz merge. |
| `/salt-init` (skill) | Instala a fábrica no projeto atual. |
| Hook `SessionStart` | Lembra o agente de trabalhar pelo `salt-mode` (ou sugere `/salt-init`). |
| Hook `PreToolUse` | Bloqueia edição de arquivos protegidos (`.env`, lockfiles, migrations já aplicadas...) definidos em `factory/areas.json`. |
| Hook `Stop` | Roda `factory/check.sh --rapido` e não deixa o agente encerrar com o portão vermelho. |

Os hooks só agem em projetos que têm `factory/areas.json`; nos demais não fazem nada.

## O que o `/salt-init` cria no projeto

```
factory/
  check.sh          # portão determinístico, guiado por areas.json
  areas.json        # áreas do projeto (caminhos, comandos rápido/completo, SO)
  validate-ofs.py   # valida a árvore OFS
  ofs/              # factory.yaml, workers, stages, scorer, automation (OFS v0.1)
  autonoma/         # pista autônoma: rodar.sh, prompt.md, settings.json
  README.md
.github/workflows/factory.yml   # CI barato: só roda o que mudou
```

### `factory/areas.json`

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
    { "glob": ".env.*", "exceto": "*.example", "motivo": "Segredos ficam fora do agente." }
  ],
  "imutaveis_na_base": [
    { "glob": "migrations/*.sql", "motivo": "Migration aplicada não se edita; crie outra." }
  ]
}
```

`sistema` restringe uma área a um SO (`"Darwin"` para iOS, por exemplo). Em Linux ela aparece como pulada, e o CI só sobe uma máquina macOS quando essa área muda.

### O portão

```
sh factory/check.sh                 # áreas que mudaram desde a base
sh factory/check.sh --area tudo     # todas
sh factory/check.sh --rapido        # só os passos rápidos (o hook Stop usa este)
sh factory/check.sh --listar        # áreas afetadas
```

Resultado em `build/factory/evidence.json`: `passou`, `falhou`, `passou_com_pulos` ou `nada_a_conferir`, com cada passo, log e commit.

## Duas pistas

- **Acompanhada**: você conversa na sessão. Se o projeto tem um fluxo com gates (por exemplo AI-DLC), ele é o orquestrador e o `salt-mode` roda dentro da construção.
- **Autônoma**: o único gate humano é a revisão do PR. Roda **local** (sem gastar minutos de CI):

```
factory/autonoma/rodar.sh --issue 42     # uma issue
factory/autonoma/rodar.sh --fila         # issues com label "salt"
factory/autonoma/rodar.sh "corrigir X"   # texto livre
```

Cria um worktree, roda `claude -p` headless com permissões restritas (sem merge, sem force-push, sem tocar em segredos), roda o portão de novo **fora** do agente e só tira o PR de rascunho se passar.

## Princípios

Ver [`plugins/salt/skills/salt-mode/references/principios.md`](plugins/salt/skills/salt-mode/references/principios.md).

## Créditos

- Fábrica de Software IA, de Henrique Dória.
- Open Factory Spec (Warp, MIT): os schemas em `templates/factory/ofs/schemas/` mantêm a licença original.
- pstack-claude (port do poteto-mode de Lauren Tan) e Superpowers (Jesse Vincent).

## Licença

MIT.
