"""Valida a árvore da fábrica (factory/ofs) contra a Open Factory Spec v0.1.

Uso: python3 -I factory/validate-ofs.py [raiz]   (padrão: factory/ofs)
Confere o JSON Schema de cada arquivo e as regras entre arquivos que o schema não cobre (SPEC.md §5).
Sai com 1 e lista os problemas quando algo não bate.
"""

import json
import pathlib
import sys

import yaml
from jsonschema import Draft202012Validator
from referencing import Registry, Resource

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "factory/ofs")
schemas_dir = root / "schemas"
problems = []

registry = Registry()
schemas = {}
for path in schemas_dir.glob("*.json"):
    schema = json.loads(path.read_text())
    schemas[path.name] = schema
    resource = Resource.from_contents(schema)
    registry = registry.with_resource(path.name, resource)
    if "$id" in schema:
        registry = registry.with_resource(schema["$id"], resource)


def check(schema_name, data, where):
    validator = Draft202012Validator(schemas[schema_name], registry=registry)
    for error in validator.iter_errors(data):
        problems.append(f"{where}: {error.json_path}: {error.message}")


def frontmatter(path):
    text = path.read_text().replace("\r\n", "\n")
    if not text.startswith("---\n") or "\n---\n" not in text[4:]:
        problems.append(f"{path}: falta o bloco --- de frontmatter")
        return {}, ""
    head, body = text[4:].split("\n---\n", 1)
    return yaml.safe_load(head) or {}, body


factory = yaml.safe_load((root / "factory.yaml").read_text())
check("factory.schema.json", factory, "factory.yaml")

workers = {}
for path in sorted(root.glob("workers/*/worker.md")):
    data, _ = frontmatter(path)
    check("worker.schema.json", data, str(path))
    workers[path.parent.name] = data
if not workers:
    problems.append("nenhum worker em workers/")
foremen = [name for name, data in workers.items() if data.get("workerRole") == "foreman"]
if len(foremen) != 1:
    problems.append(f"precisa de exatamente um foreman, há {len(foremen)}: {foremen}")

stages = {}


def walk(scope, path):
    for name, stage in (scope.get("stages") or {}).items():
        if name in stages:
            problems.append(f"blueprint: estágio repetido {name}")
        if name in ("start", "end", "foreman") or "/" in name:
            problems.append(f"blueprint: nome reservado ou inválido {name}")
        stages[name] = stage
        if stage.get("worker") not in workers:
            problems.append(f"blueprint.{path}{name}: worker {stage.get('worker')} não existe")
        prompt = stage.get("prompt")
        if isinstance(prompt, dict) and not (root / prompt["file"]).is_file():
            problems.append(f"blueprint.{path}{name}: arquivo {prompt['file']} não existe")
        if "stages" in stage:
            walk(stage, f"{path}{name}.")
    siblings = set(scope.get("stages") or {})
    start = (scope.get("start") or {}).get("to")
    if start not in siblings:
        problems.append(f"blueprint.{path}start: {start} não é estágio deste escopo")
    for name, stage in (scope.get("stages") or {}).items():
        edges = stage.get("to")
        targets = [edges] if isinstance(edges, str) else [e.get("stage") for e in edges or []]
        for target in targets:
            if target != "end" and target not in siblings:
                problems.append(f"blueprint.{path}{name}: destino {target} fora do escopo")
    # end alcançável a partir de start
    seen, todo = set(), [start]
    while todo:
        node = todo.pop()
        if node in seen or node is None:
            continue
        seen.add(node)
        if node == "end":
            break
        edges = (scope.get("stages") or {}).get(node, {}).get("to")
        todo += [edges] if isinstance(edges, str) else [e.get("stage") for e in edges or []]
    if "end" not in seen:
        problems.append(f"blueprint.{path or 'raiz'}: end não é alcançável a partir de start")


blueprint = factory.get("blueprint")
if blueprint:
    if blueprint.get("worker") not in foremen:
        problems.append("blueprint.worker precisa ser o foreman")
    walk(blueprint, "")

for path in sorted(root.glob("scorers/*/scorer.md")):
    data, body = frontmatter(path)
    check("scorer.schema.json", data, str(path))
    if not body.strip():
        problems.append(f"{path}: rubrica vazia")
    for stage in data.get("stages") or []:
        if stage not in stages:
            problems.append(f"{path}: estágio {stage} não existe no blueprint")
    passing = data.get("passingScore", 1)
    scores = [label.get("score", 0) for label in data.get("labels") or []]
    if not any(s >= passing for s in scores) or not any(s < passing for s in scores):
        problems.append(f"{path}: precisa de um label aprovado e um reprovado")

for path in sorted(root.glob("automations/*/automation.md")):
    data, _ = frontmatter(path)
    check("automation.schema.json", data, str(path))
    if "worker" in data and data["worker"] not in workers:
        problems.append(f"{path}: worker {data['worker']} não existe")
    if "stage" in data and data["stage"] not in stages:
        problems.append(f"{path}: estágio {data['stage']} não existe no blueprint")

if problems:
    print("A árvore da fábrica não bate com a Open Factory Spec:")
    for problem in problems:
        print(f"- {problem}")
    sys.exit(1)
print(f"OK: {len(workers)} workers, {len(stages)} estágios, factory.yaml válido (OFS v0.1).")
