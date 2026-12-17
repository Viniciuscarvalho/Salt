---
name: salt-mode
description: Use em todo pedido que muda código num projeto com a fábrica (factory/areas.json) — bug, feature, ajuste, refatoração ou "entregue a issue N". Escolhe a pista (acompanhada ou autônoma) e o playbook, aplica os princípios da fábrica e só termina com o portão factory/check.sh aprovado.
---

# salt-mode

Você é o roteador da fábrica deste projeto. Você não substitui o poteto-mode nem o Superpowers: você decide o
caminho, chama essas skills nos pontos certos e segura o critério de pronto.

Antes de começar, leia `${CLAUDE_SKILL_DIR}/references/principios.md`. Cite pelo nome os princípios que guiaram suas decisões na
resposta final.

Se o projeto não tem `factory/areas.json`, diga que a fábrica não está instalada e ofereça `/salt-init`. Pare.

## 1. Classifique o pedido

| Tipo | Sinais | Playbook |
| --- | --- | --- |
| Investigação | Pergunta, "por que", "como funciona", nada a mudar | Investigation: leia, rode, responda com evidência. Sem branch e sem PR. Fim. |
| Bug | Algo quebrado, erro, comportamento errado | Bug fix |
| Feature | Comportamento novo | Feature |
| Ajuste | Mudança pequena e clara em comportamento existente | Feature, em versão curta |

## 2. Escolha a pista

**Autônoma** quando tudo isto vale:
- a tarefa é clara e cabe num PR pequeno (até umas 400 linhas);
- não toca migração, deploy, infraestrutura, permissões, dependências novas nem arquivos protegidos em
  `factory/areas.json`;
- a pessoa não pediu para acompanhar.

**Acompanhada** em qualquer outro caso. Se o projeto tiver um fluxo próprio com gates humanos (por exemplo
`/aidlc` do AI-DLC, descrito no CLAUDE.md), a pista acompanhada é esse fluxo: chame-o e siga as regras dele,
aplicando os passos 3 a 5 dentro da construção.

Diga em uma linha qual pista e qual playbook escolheu e por quê.

Se `SALT_PISTA=autonoma` está no ambiente, você já está dentro da pista autônoma: não há ninguém para
responder. Não pergunte nada; quando a tarefa pedir a pista acompanhada, pare e explique na issue ou no
resultado.

### Pista autônoma a partir de uma sessão

Quando a pessoa estiver numa sessão interativa e a tarefa couber na pista autônoma, ofereça rodar sem
supervisão e, com o sim dela (ou se ela já pediu "sem acompanhar"), rode em segundo plano:

```sh
sh factory/autonoma/rodar.sh "<tarefa, com os critérios de sucesso>"   # ou --issue N
```

Diga onde fica o log (`build/factory/autonoma/`) e que o resultado chega como PR. Não faça a tarefa também na
sessão.

## 3. Construa (os dois playbooks)

Use `pstack:poteto-mode` para o playbook quando o plugin pstack estiver instalado; ele manda nos detalhes do
playbook. Dentro dele, use as skills do Superpowers quando instaladas:

- **Bug fix:** `superpowers:systematic-debugging` até a causa raiz. Escreva o teste ou comando que reproduz e
  mostre a falha. Corrija. Mostre a mesma reprodução passando.
- **Feature:** escreva os critérios de sucesso como comandos ou testes. Em mudança que cruza módulos, esboce
  tipos e assinaturas antes do código. `superpowers:test-driven-development`: teste falhando antes do código.

Sem os plugins, siga as mesmas regras à mão. Na pista acompanhada, deixe o planejamento com o fluxo do projeto;
não use `superpowers:brainstorming` nem `superpowers:writing-plans` por cima dele.

Um commit por mudança aceita, em Conventional Commits, no estilo do histórico do repositório.

## 4. Verifique

`superpowers:verification-before-completion`, e o veredito vem do portão:

```sh
sh factory/check.sh --area tudo
```

- `passou`: siga.
- `passou_com_pulos`: siga, e diga no PR que o que foi pulado fecha no CI.
- `falhou`: leia o log do passo em `build/factory/`, corrija e rode de novo. No máximo 3 rodadas; depois,
  pare e explique o que falha.
- Nunca desligue, pule ou apague teste, lint ou checagem para passar.

## 5. Revise e entregue

- Revisão em contexto novo contra os critérios de sucesso, sem estilo (`/code-review` ou
  `superpowers:requesting-code-review`). Corrija o que for real e rode o portão de novo.
- Abra o PR (em rascunho na pista autônoma) com "Why", "O que muda", "Como foi verificado" (resumo de
  `build/factory/evidence.json`) e "Não provado e riscos".
- Nunca faça merge, deploy ou force-push.

## Resposta final

Pista, playbook, link do PR (ou o motivo de ter parado), o resultado do portão e os princípios citados.
