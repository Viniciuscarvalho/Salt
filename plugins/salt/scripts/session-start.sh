#!/bin/sh
# SessionStart: em projeto com a fábrica instalada, manda os pedidos de código passarem pelo /salt-mode.
# Em projeto sem a fábrica, só lembra que /salt-init existe.
set -eu
root="${CLAUDE_PROJECT_DIR:-.}"
if [ -f "$root/factory/areas.json" ]; then
    texto="Este projeto usa a fábrica de software (plugin salt). Para qualquer pedido que mude código (bug, feature, ajuste, refatoração), use a skill salt-mode antes de começar: ela escolhe a pista e o playbook, e o trabalho só termina com 'sh factory/check.sh' saindo com 0. Perguntas só de leitura não precisam dela."
else
    texto="O plugin salt está instalado, mas este projeto ainda não tem a fábrica. Se a pessoa quiser, '/salt-init' instala o portão, os hooks e o contrato da Open Factory Spec aqui."
fi
jq -n --arg t "$texto" '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $t}}'
