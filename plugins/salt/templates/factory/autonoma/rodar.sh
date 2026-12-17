#!/bin/sh
# Pista autônoma da fábrica, na sua máquina. Rode da raiz do projeto e pode sair de perto.
#
#   sh factory/autonoma/rodar.sh --issue 12          entrega uma issue
#   sh factory/autonoma/rodar.sh --fila              entrega, uma por vez, as issues abertas com o label "salt"
#   sh factory/autonoma/rodar.sh "texto da tarefa"   entrega uma tarefa sem issue
#
# Cada tarefa roda numa worktree própria, a partir da main, sem tocar na sua cópia de trabalho. O Claude Code
# roda headless (claude -p) com factory/autonoma/settings.json: só as ferramentas da lista e os plugins do
# seu usuário (salt, pstack, superpowers), sem os hooks do projeto. Quando o agente termina, este script roda o portão de novo, por conta
# própria e comenta o resultado no PR. O agente sempre abre o PR em rascunho; só este script o marca como
# pronto, e só com o portão aprovado. Quando nada foi pulado, o PR ganha o label "verificado-local", que
# dispensa os jobs caros do CI (por exemplo o macOS).
#
# Variáveis: SALT_MODELO (padrão sonnet), SALT_TURNOS (80), SALT_ORCAMENTO_USD (5),
# SALT_WORKTREES (padrão ~/.salt/worktrees/<pasta do projeto>).
set -eu

MODELO="${SALT_MODELO:-sonnet}"
TURNOS="${SALT_TURNOS:-80}"
ORCAMENTO="${SALT_ORCAMENTO_USD:-5}"
WORKTREES="${SALT_WORKTREES:-$HOME/.salt/worktrees/$(basename "$(pwd)")}"

fail() {
    echo "FALHOU: $1" >&2
    exit 1
}

[ -f factory/check.sh ] && [ -f factory/areas.json ] || fail "rode da raiz de um projeto com a fábrica (factory/areas.json)"
for tool in git gh jq claude; do
    command -v "$tool" >/dev/null 2>&1 || fail "precisa do $tool no PATH"
done
ROOT=$(pwd)
mkdir -p "$WORKTREES" build/factory/autonoma

# entregar <slug> <número da issue ou vazio> <texto da tarefa>
entregar() {
    slug="$1"
    issue="$2"
    tarefa="$3"
    branch="salt/$slug"
    wt="$WORKTREES/$slug"
    log="$ROOT/build/factory/autonoma/$slug.jsonl"

    echo "== $branch"
    git fetch --quiet origin main
    if git show-ref --quiet "refs/heads/$branch" || git ls-remote --exit-code --heads origin "$branch" >/dev/null 2>&1; then
        echo "   pulado: a branch $branch já existe (apague-a para rodar de novo)"
        return 0
    fi
    git worktree add --quiet -b "$branch" "$wt" origin/main
    (cd "$wt" && sh factory/check.sh --preparar --area tudo >/dev/null)

    prompt=$(
        cat "$ROOT/factory/autonoma/prompt.md"
        echo
        echo "## Tarefa"
        echo
        echo "Branch: $branch"
        [ -z "$issue" ] || echo "Issue: #$issue"
        echo
        printf '%s\n' "$tarefa"
    )

    echo "   agente rodando (modelo $MODELO, até $TURNOS turnos, até US\$ $ORCAMENTO). Log: $log"
    set +e
    (cd "$wt" && SALT_PISTA=autonoma AIDLC_UNATTENDED=1 claude -p "$prompt" \
        --model "$MODELO" \
        --max-turns "$TURNOS" \
        --max-budget-usd "$ORCAMENTO" \
        --permission-mode dontAsk \
        --setting-sources user \
        --settings "$wt/factory/autonoma/settings.json" \
        --output-format stream-json --verbose) >"$log" 2>&1
    agente=$?
    set -e
    echo "   agente terminou (exit $agente)"

    # O veredito não é do agente: o portão roda de novo, aqui, sobre o que ele deixou na branch.
    set +e
    (cd "$wt" && sh factory/check.sh --area tudo) >"$ROOT/build/factory/autonoma/$slug-portao.log" 2>&1
    portao=$?
    set -e
    resultado=$(jq -r .resultado "$wt/build/factory/evidence.json" 2>/dev/null || echo desconhecido)
    echo "   portão independente: $resultado (exit $portao)"

    pr=$(cd "$wt" && gh pr view "$branch" --json number --jq .number 2>/dev/null || true)
    if [ -n "$pr" ]; then
        resumo=$(jq -r '"Resultado: **\(.resultado)** no commit `\(.commit[0:7])`\n\n| Passo | Status | Exit | Segundos |\n| --- | --- | --- | --- |\n" + ([.passos[] | "| \(.passo) | \(.status) | \(.exit_code // "-") | \(.segundos // "-") |"] | join("\n"))' \
            "$wt/build/factory/evidence.json" 2>/dev/null || echo "Sem evidence.json.")
        gh pr comment "$pr" --body "Portão rodado de novo pelo script da pista autônoma, fora do agente, em $(uname -s).

$resumo" >/dev/null
        # Só sai do rascunho com o portão aprovado aqui. No macOS, "passou" já inclui o iOS completo:
        # o label avisa o CI para não gastar minuto de macOS repetindo a mesma conferência.
        # Sem nada pulado, o portão completo já rodou aqui: o label avisa o CI para não repetir o que custa caro.
        if [ "$resultado" = passou ]; then
            gh pr edit "$pr" --add-label verificado-local >/dev/null 2>&1 || true
            gh pr ready "$pr" >/dev/null
        elif [ "$resultado" = passou ] || [ "$resultado" = passou_com_pulos ]; then
            gh pr ready "$pr" >/dev/null
        fi
        echo "   PR #$pr comentado"
    else
        echo "   o agente não abriu PR; veja o log e a issue"
    fi
    [ -z "$issue" ] || gh issue edit "$issue" --remove-label salt >/dev/null 2>&1 || true

    # A worktree sai; a branch e o PR ficam.
    git worktree remove --force "$wt"
}

case "${1:-}" in
--issue)
    n="${2:?número da issue}"
    dados=$(gh issue view "$n" --json title,body)
    entregar "issue-$n" "$n" "$(printf '%s' "$dados" | jq -r '"Título: \(.title)\n\n\(.body)"')"
    ;;
--fila)
    for n in $(gh issue list --label salt --state open --json number --jq '.[].number' | sort -n); do
        dados=$(gh issue view "$n" --json title,body)
        entregar "issue-$n" "$n" "$(printf '%s' "$dados" | jq -r '"Título: \(.title)\n\n\(.body)"')" || echo "   issue #$n falhou, seguindo a fila"
    done
    ;;
"" | -h | --help)
    sed -n '2,16p' "$0"
    ;;
*)
    slug="tarefa-$(date +%Y%m%d-%H%M%S)"
    entregar "$slug" "" "$*"
    ;;
esac
