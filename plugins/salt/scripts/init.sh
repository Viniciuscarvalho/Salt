#!/bin/sh
# Instala a fábrica no projeto atual (chamado pela skill salt-init). Rode da raiz do projeto.
# Copia os modelos sem sobrescrever nada que já exista e lista o que copiou e o que pulou.
#
#   sh "$CLAUDE_PLUGIN_ROOT/scripts/init.sh" [--nome N] [--owner O] [--repo R] [--sem-ci] [--sem-ofs]
set -eu

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
T="$PLUGIN_ROOT/templates"
NOME=""; OWNER=""; REPO=""; CI=1; OFS=1
while [ $# -gt 0 ]; do
    case "$1" in
    --nome) NOME="$2"; shift 2 ;;
    --owner) OWNER="$2"; shift 2 ;;
    --repo) REPO="$2"; shift 2 ;;
    --sem-ci) CI=0; shift ;;
    --sem-ofs) OFS=0; shift ;;
    *) echo "opção desconhecida: $1" >&2; exit 64 ;;
    esac
done

git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "rode dentro de um repositório git" >&2; exit 64; }
cd "$(git rev-parse --show-toplevel)"

remote=$(git remote get-url origin 2>/dev/null || true)
slug=$(printf '%s' "$remote" | sed -E 's#(\.git)?$##; s#^.*github\.com[:/]##')
[ -n "$OWNER" ] || OWNER="${slug%%/*}"
[ -n "$REPO" ] || REPO="${slug##*/}"
[ -n "$REPO" ] || REPO=$(basename "$(pwd)")
[ -n "$OWNER" ] || OWNER="owner"
[ -n "$NOME" ] || NOME="$REPO"

copiar() {
    origem="$1"
    destino="$2"
    if [ -e "$destino" ]; then
        echo "pulado   $destino (já existe)"
        return 0
    fi
    mkdir -p "$(dirname "$destino")"
    sed -e "s#{{NOME}}#$NOME#g" -e "s#{{OWNER}}#$OWNER#g" -e "s#{{REPO}}#$REPO#g" "$origem" >"$destino"
    case "$destino" in *.sh) chmod +x "$destino" ;; esac
    echo "criado   $destino"
}

for f in check.sh areas.json validate-ofs.py autonoma/prompt.md autonoma/settings.json autonoma/rodar.sh; do
    copiar "$T/factory/$f" "factory/$f"
done
if [ "$OFS" -eq 1 ]; then
    (cd "$T/factory" && find ofs -type f | sort) | while read -r f; do copiar "$T/factory/$f" "factory/$f"; done
fi
[ "$CI" -eq 0 ] || copiar "$T/github/workflows/factory.yml" ".github/workflows/factory.yml"
copiar "$T/README.md" "factory/README.md"

if ! git check-ignore -q build/factory/evidence.json; then
    printf '\n# Evidência e logs do portão da fábrica\nbuild/factory/\n' >>.gitignore
    echo "alterado .gitignore (build/factory/)"
fi
echo "pronto: ajuste factory/areas.json para a stack do projeto e rode 'sh factory/check.sh --area tudo'"
