#!/bin/sh
# Stop: o agente não termina enquanto a checagem rápida da fábrica falhar.
# Só age em projetos com factory/check.sh. A checagem completa é do "sh factory/check.sh" e do CI.
set -eu

input=$(cat)
root="${CLAUDE_PROJECT_DIR:-.}"
[ -f "$root/factory/check.sh" ] && [ -f "$root/factory/areas.json" ] || exit 0
# Na segunda parada seguida o agente já viu a falha; deixa parar para não entrar em laço. O CI segura o merge.
if [ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = true ]; then
    exit 0
fi

cd "$root"
if out=$(sh factory/check.sh --rapido 2>&1); then
    exit 0
fi
{
    echo "A checagem rápida da fábrica falhou. Corrija antes de terminar."
    printf '%s\n' "$out" | tail -n 60
    echo "Evidência: build/factory/evidence.json"
} >&2
exit 2
