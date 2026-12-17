---
name: salt-init
description: Instala a fábrica de software no projeto atual — portão factory/check.sh com as áreas da stack, pista autônoma, CI barato e o contrato da Open Factory Spec. Use quando a pessoa pedir para instalar, configurar ou adaptar a fábrica num projeto.
disable-model-invocation: true
allowed-tools: Bash(sh "${CLAUDE_PLUGIN_ROOT}/scripts/init.sh" *), Bash(sh "${CLAUDE_PLUGIN_ROOT}/scripts/init.sh")
---

# salt-init

Instale a fábrica neste projeto e deixe o portão passando. Não sobrescreva nada que já exista: o script de
instalação pula o que já está lá, e você ajusta à mão o que precisar.

## 1. Entenda a stack

Leia o README, os manifestos (`package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `Package.swift`,
`project.yml`, `Gemfile`...), os scripts de CI que já existam e o CLAUDE.md ou AGENTS.md. Descubra, para cada
parte do projeto que tem build próprio (um app, um servidor, um pacote do monorepo):

- os caminhos que pertencem a ela;
- como instalar dependências;
- os comandos rápidos (formatação, lint, tipos: segundos);
- o comando completo (testes, cobertura, build: o que o CI deveria rodar);
- se só roda num sistema (por exemplo `xcodebuild` só no macOS).

Rode os comandos que encontrar para confirmar que existem e passam hoje. Se um comando falha na main, anote:
o portão não pode começar vermelho sem a pessoa saber.

## 2. Copie os modelos

```sh
sh "${CLAUDE_PLUGIN_ROOT}/scripts/init.sh"
```

Opções: `--nome`, `--owner`, `--repo` (o padrão vem do remote `origin`), `--sem-ci`, `--sem-ofs`.

## 3. Ajuste `factory/areas.json`

Troque a área de exemplo pelas áreas reais:

```json
{
  "nome": "servidor",
  "caminhos": "^server/",
  "preparar": "[ -d server/node_modules ] || npm --prefix server ci --silent",
  "rapido": ["npm --prefix server run lint --silent", "npm --prefix server run typecheck --silent"],
  "completo": "npm --prefix server test --silent",
  "sistema": "Darwin"
}
```

`caminhos` é uma regex estendida sobre o caminho do arquivo. `sistema` só quando a área exige um sistema
(`Darwin`, `Linux`); sem ele, roda em qualquer um. Em `protegidos` ficam segredos, lockfiles e o que o agente
nunca edita; em `imutaveis_na_base`, o que pode ser criado mas não alterado depois de entrar na main (por
exemplo migrações aplicadas).

Se o projeto já tem um script de verificação completo, use-o como `completo` em vez de repetir os passos.

## 4. Ajuste o resto

- `factory/autonoma/settings.json`: acrescente em `permissions.allow` os comandos de teste e build da stack
  (por exemplo `Bash(npx vitest:*)`), para a pista autônoma conseguir rodar um teste isolado.
- `.github/workflows/factory.yml`: se houver área com `"sistema": "Darwin"`, acrescente no job `macos` a
  instalação das ferramentas (por exemplo `brew install xcodegen swiftlint`). Se não houver, apague o job
  `macos`.
- `factory/ofs/factory.yaml`: se o projeto tiver um fluxo próprio com gates (por exemplo AI-DLC), registre em
  `x-salt` qual estágio dele cumpre cada estágio do blueprint.

## 5. Prove

```sh
sh factory/check.sh --area tudo
sh factory/check.sh --rapido --area tudo
python3 -I factory/validate-ofs.py      # precisa de jsonschema e pyyaml
```

Mostre o resumo de `build/factory/evidence.json`. Se algo foi pulado por sistema, diga que fecha no CI.

## 6. Entregue

Numa branch `salt/instalar`, um commit, e um PR com o que foi instalado, as áreas e a evidência. Diga à
pessoa o que fica com ela:

- instalar os plugins `pstack@pstack-claude` e `superpowers@claude-plugins-official`, se ainda não tiver;
- criar o label `salt` no repositório (`gh label create salt`), para a fila da pista autônoma;
- aprovar os hooks em `/hooks` se o Claude Code pedir.
