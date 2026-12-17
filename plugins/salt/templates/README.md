# Fábrica

Este projeto usa o plugin [Salt](https://github.com/Viniciuscarvalho/Salt): os princípios da
[Fábrica de Software IA](https://hdoria.github.io/fabrica-de-software-ia/) com o contrato da
[Open Factory Spec](https://github.com/warpdotdev/open-factory-spec).

**Pronto quer dizer: `sh factory/check.sh` saiu com 0.** O agente, o CI e a pessoa usam o mesmo critério.

| Peça | Onde | O que faz |
| --- | --- | --- |
| Áreas | `factory/areas.json` | O que conferir em cada parte do projeto, quando conferir e o que proteger |
| Portão | `factory/check.sh` | Confere as áreas que mudaram e grava `build/factory/evidence.json` |
| Hooks | plugin salt | O Stop segura o agente enquanto a checagem rápida falha; o protect-files barra os arquivos protegidos |
| Roteador | skill `salt-mode` | Escolhe a pista e o playbook de cada pedido |
| Pista autônoma | `factory/autonoma/rodar.sh` | Entrega uma tarefa pequena como PR, sem supervisão, na sua máquina |
| CI | `.github/workflows/factory.yml` | O mesmo portão, só no que mudou |
| Contrato | `factory/ofs/` | A fábrica no formato da Open Factory Spec v0.1, validada por `factory/validate-ofs.py` |

## Uso

```sh
sh factory/check.sh                 # áreas que mudaram, checagem completa
sh factory/check.sh --rapido        # só os comandos rápidos (é o que o hook Stop roda)
sh factory/check.sh --area tudo     # todas as áreas

sh factory/autonoma/rodar.sh "corrigir X"   # pista autônoma, sem supervisão
sh factory/autonoma/rodar.sh --issue 12
sh factory/autonoma/rodar.sh --fila         # issues abertas com o label salt
```

Numa sessão do Claude Code, peça normalmente: a skill `salt-mode` entra em todo pedido que muda código.

Resultados em `evidence.json`: `passou`, `falhou`, `passou_com_pulos` (uma área precisa de outro sistema e fica
para o CI) e `nada_a_conferir`.
