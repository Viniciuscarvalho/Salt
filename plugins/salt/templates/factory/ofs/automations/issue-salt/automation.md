---
displayName: Issue com label salt
worker: autonomo
triggers:
  - provider: github
    event: issues.labeled
    filter:
      label: salt
---
Entregue a issue que tem o label `salt` seguindo `factory/autonoma/prompt.md`. Quem atende este gatilho é
`sh factory/autonoma/rodar.sh --fila`, rodado na máquina do dono, não um runner na nuvem.
