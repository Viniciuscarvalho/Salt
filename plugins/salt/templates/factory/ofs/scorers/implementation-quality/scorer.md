---
name: Qualidade da implementação
description: Confere se a construção entregou um diff pronto para merge, com evidência do portão.
stages:
  - verify
labels:
  - value: approve
    score: 1.0
    description: Diff focado, requisitos atendidos e evidence.json com resultado passou.
  - value: evidencia_insuficiente
    score: 0.5
    description: A mudança parece certa, mas falta a evidência do portão ou teste de caso de borda.
  - value: block
    score: 0.0
    description: Bug de correção, teste desligado ou apagado, ou arquivo fora do escopo alterado.
passingScore: 0.8
samplingRate: 100
---
# Rubrica

Avalie a construção como um mantenedor rigoroso do projeto:

1. O diff atende aos critérios de sucesso da tarefa sem mudanças fora do escopo.
2. `build/factory/evidence.json` mostra `factory/check.sh` com resultado `passou`, ou `passou_com_pulos` com o CI verde.
3. Em bug fix, a transcrição mostra a reprodução falhando antes e passando depois.
4. Nenhum teste foi desligado, pulado ou apagado.

Responda `approve` só quando o PR puder entrar sem ajuste; `evidencia_insuficiente` quando faltar prova;
`block` em erro de correção ou de escopo.
