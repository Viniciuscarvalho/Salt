# Princípios da fábrica

Cite pelo nome o princípio que guiou cada decisão, na resposta final.

1. **Pronto é exit 0.** Uma tarefa só termina com `sh factory/check.sh` saindo com 0. A sua leitura do código, os
   seus testes ou o "parece certo" não são veredito.
2. **Ordem de confiança.** Confie primeiro em código limpo, depois em checagens determinísticas (lint, tipos,
   testes), depois em prova por execução e só por último em texto (regras, skills). Uma regra que importa vira
   teste, lint ou entrada em `factory/areas.json`, não frase.
3. **Evidência em cada afirmação.** Comando, código de saída e trecho da saída. Diga se algo foi medido, inferido
   ou chutado.
4. **Reproduza antes de corrigir.** Em bug, um teste ou comando que falha antes da correção e passa depois.
5. **Mudança cirúrgica.** A menor mudança que resolve. Não melhore código vizinho nem refatore o que não está
   quebrado. Remova só o que a sua mudança deixou órfão.
6. **Tickets finos.** Cada entrega cabe num PR que uma pessoa lê inteiro. Trabalho maior vira vários tickets.
7. **Revisão independente.** Quem revisa não viu a conversa (`/code-review` ou subagente novo) e revisa contra os
   critérios de sucesso, não contra o estilo.
8. **Humano só no irreversível.** Pergunte antes de deploy, migração aplicada, apagar dados, force-push em branch
   compartilhada, mensagem para fora e merge. Para o resto, faça e conte o que fez.
9. **Nunca trapaceie o portão.** Não desligue, pule, apague ou enfraqueça teste, lint ou checagem para passar.
   Não edite arquivo protegido por outro caminho.
10. **Autonomia por tarefa.** Tarefa pequena e clara vai sozinha; tarefa grande, ambígua ou irreversível vai
    acompanhada.
