#!/bin/sh
# PreToolUse (Edit|Write|MultiEdit|NotebookEdit): barra edição em arquivo protegido pela fábrica.
# As regras vêm de factory/areas.json do projeto ("protegidos" e "imutaveis_na_base"). Sem esse arquivo, o
# hook não faz nada. Sai com 2 e explica o motivo; o Claude Code mostra a mensagem ao agente.
set -eu

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
config="$root/factory/areas.json"
[ -f "$config" ] || exit 0
command -v jq >/dev/null 2>&1 || { echo "salt: jq ausente, proteção de arquivos desligada" >&2; exit 0; }

path=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' | tr '\\' '/')
[ -n "$path" ] || exit 0
rel="${path#"$root"/}"
base=$(jq -r '.base // "origin/main"' "$config")

# Cada regra é uma linha: glob, exceto e motivo, separados por \037 (um separador que não some quando o campo é vazio)
SEP=$(printf '\037')
jq -r '(.protegidos // [])[] | [.glob, (.exceto // ""), (.motivo // "")] | join("\u001f")' "$config" | while IFS="$SEP" read -r glob exceto motivo; do
    # shellcheck disable=SC2254
    case "$rel" in
    $glob)
        if [ -n "$exceto" ]; then case "$rel" in $exceto) continue ;; esac; fi
        echo "Arquivo protegido pela fábrica: $rel. $motivo" >&2
        exit 2
        ;;
    esac
done || exit 2

jq -r '(.imutaveis_na_base // [])[] | [.glob, (.motivo // "")] | join("\u001f")' "$config" | while IFS="$SEP" read -r glob motivo; do
    # shellcheck disable=SC2254
    case "$rel" in
    $glob)
        if git -C "$root" cat-file -e "$base:$rel" 2>/dev/null || git -C "$root" cat-file -e "HEAD:$rel" 2>/dev/null; then
            echo "Arquivo protegido pela fábrica: $rel. $motivo" >&2
            exit 2
        fi
        ;;
    esac
done || exit 2
exit 0
