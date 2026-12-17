#!/bin/sh
# Portão determinístico da fábrica (plugin salt). Rode da raiz do projeto: sh factory/check.sh
#
# "Pronto" quer dizer: este script saiu com 0. O resultado de cada passo fica em
# build/factory/evidence.json (comando, código de saída, duração e o fim da saída) e o log inteiro em
# build/factory/<passo>.log, para colar no PR e para os revisores lerem sem rodar nada de novo.
#
# As áreas do projeto (o que conferir e quando) ficam em factory/areas.json.
#
# Opções:
#   --area auto|tudo|<nome>   o que conferir (padrão: auto, as áreas que mudaram desde a base)
#   --rapido                  só os comandos rápidos de cada área (é o que o hook Stop usa)
#   --preparar                só os comandos de preparo (instalar dependências) das áreas, e sai
#   --listar                  imprime o nome das áreas que mudaram, uma por linha, e sai
set -eu

AREA=auto
MODO=completo
while [ $# -gt 0 ]; do
    case "$1" in
    --area) AREA="${2:-}"; shift 2 ;;
    --area=*) AREA="${1#--area=}"; shift ;;
    --rapido) MODO=rapido; shift ;;
    --preparar) MODO=preparar; shift ;;
    --listar) MODO=listar; shift ;;
    *) echo "opção desconhecida: $1" >&2; exit 64 ;;
    esac
done

CONFIG=factory/areas.json
[ -f "$CONFIG" ] || { echo "rode da raiz do projeto ($CONFIG não encontrado)" >&2; exit 64; }
command -v jq >/dev/null 2>&1 || { echo "o portão precisa do jq" >&2; exit 69; }
jq -e '.areas | type == "array"' "$CONFIG" >/dev/null || { echo "$CONFIG precisa de uma lista \"areas\"" >&2; exit 65; }

OUT_DIR=build/factory
EVIDENCE="$OUT_DIR/evidence.json"
SISTEMA=$(uname -s)
# SALT_BASE troca a base sem editar o arquivo (o CI passa o commit base do PR).
BASE_REF="${SALT_BASE:-$(jq -r '.base // "origin/main"' "$CONFIG")}"

# Arquivos que mudaram desde a base (commits, alterações e arquivos novos).
changed_files() {
    base=$(git merge-base HEAD "$BASE_REF" 2>/dev/null || git rev-parse HEAD)
    { git diff --name-only "$base"; git ls-files --others --exclude-standard; } | sort -u
}

nomes=$(jq -r '.areas[].nome' "$CONFIG")
case "$AREA" in
tudo) escolhidas="$nomes" ;;
auto)
    files=$(changed_files)
    escolhidas=""
    for nome in $nomes; do
        padrao=$(jq -r --arg n "$nome" '.areas[] | select(.nome == $n) | .caminhos' "$CONFIG")
        # O próprio portão e a configuração dele contam como mudança em todas as áreas.
        if printf '%s\n' "$files" | grep -qE "$padrao|^factory/(check\.sh|areas\.json)$"; then
            escolhidas="$escolhidas $nome"
        fi
    done
    ;;
*)
    printf '%s\n' "$nomes" | grep -qx "$AREA" || { echo "área desconhecida: $AREA (há: $(echo $nomes))" >&2; exit 64; }
    escolhidas="$AREA"
    ;;
esac

if [ "$MODO" = listar ]; then
    for nome in $escolhidas; do echo "$nome"; done
    exit 0
fi

campo() { jq -r --arg n "$1" --arg c "$2" '.areas[] | select(.nome == $n) | .[$c] // empty | if type == "array" then .[] else . end' "$CONFIG"; }

if [ "$MODO" = preparar ]; then
    for nome in $escolhidas; do
        campo "$nome" preparar | while IFS= read -r cmd; do
            [ -n "$cmd" ] || continue
            echo "== $nome: preparar: $cmd"
            sh -c "$cmd"
        done
    done
    exit 0
fi

mkdir -p "$OUT_DIR"
STEPS=$(mktemp)
LOG=$(mktemp)
trap 'rm -f "$STEPS" "$LOG"' EXIT
FAILED=0

# step <nome> <comando>: roda, mede e grava o passo na evidência.
step() {
    name="$1"
    cmd="$2"
    echo "== $name: $cmd"
    start=$(date +%s)
    set +e
    sh -c "$cmd" >"$LOG" 2>&1
    code=$?
    set -e
    duration=$(($(date +%s) - start))
    status=passou
    [ "$code" -eq 0 ] || { status=falhou; FAILED=1; }
    slug=$(printf '%s' "$name" | tr -c 'A-Za-z0-9' '-' | tr -s '-')
    cp "$LOG" "$OUT_DIR/$slug.log"
    if [ "$code" -eq 0 ]; then tail -n 5 "$LOG"; else tail -n 80 "$LOG"; fi
    jq -n --arg name "$name" --arg cmd "$cmd" --arg status "$status" --arg log "$OUT_DIR/$slug.log" \
        --argjson code "$code" --argjson duration "$duration" --rawfile tail "$LOG" \
        '{passo: $name, comando: $cmd, status: $status, exit_code: $code, segundos: $duration, log: $log,
          saida_final: ($tail | split("\n") | .[-80:] | join("\n"))}' >>"$STEPS"
    echo "   $status (exit $code, ${duration}s)"
}

# skip <nome> <motivo>: registra um passo que não rodou aqui. Não conta como aprovado.
skip() {
    echo "== $1: pulado ($2)"
    jq -n --arg name "$1" --arg reason "$2" '{passo: $name, status: "pulado", motivo: $reason}' >>"$STEPS"
}

for nome in $escolhidas; do
    sistema=$(campo "$nome" sistema)
    if [ -n "$sistema" ] && [ "$sistema" != "$SISTEMA" ]; then
        if [ "$MODO" = rapido ]; then
            # Na checagem rápida, roda o que der neste sistema; o que faltar a ferramenta, pula.
            :
        else
            skip "$nome" "precisa de $sistema; aqui é $SISTEMA"
            continue
        fi
    fi
    if [ "$MODO" = completo ]; then
        campo "$nome" preparar | while IFS= read -r cmd; do
            [ -n "$cmd" ] && sh -c "$cmd" >/dev/null 2>&1 || true
        done
    fi
    i=0
    campo "$nome" "$MODO" >"$LOG.cmds"
    while IFS= read -r cmd; do
        [ -n "$cmd" ] || continue
        i=$((i + 1))
        ferramenta=$(printf '%s' "$cmd" | awk '{print ($1 == "sh" || $1 == "bash") ? $2 : $1}')
        if [ "$MODO" = rapido ] && ! command -v "$ferramenta" >/dev/null 2>&1 && [ ! -f "$ferramenta" ]; then
            skip "$nome: $MODO $i" "$ferramenta não instalado"
            continue
        fi
        step "$nome: $MODO $i" "$cmd"
    done <"$LOG.cmds"
    rm -f "$LOG.cmds"
done

result=passou
[ "$FAILED" -eq 0 ] || result=falhou
if [ ! -s "$STEPS" ]; then
    result=nada_a_conferir
elif [ "$FAILED" -eq 0 ] && grep -q '"status": "pulado"' "$STEPS"; then
    # Passou no que rodou, mas algo ficou para outra máquina (o CI). Não é aprovação completa.
    result=passou_com_pulos
fi

jq -s --arg result "$result" --arg area "$AREA" --arg modo "$MODO" \
    --arg commit "$(git rev-parse HEAD)" --arg when "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg sistema "$SISTEMA" \
    '{resultado: $result, area: $area, modo: $modo, sistema: $sistema, commit: $commit, quando: $when,
      pulados: [.[] | select(.status == "pulado") | .passo], passos: .}' "$STEPS" >"$EVIDENCE"

echo "== resultado: $result (evidência em $EVIDENCE)"
[ "$FAILED" -eq 0 ]
