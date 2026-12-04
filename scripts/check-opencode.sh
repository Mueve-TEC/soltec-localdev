#!/usr/bin/env bash
#
# Verifica la configuración local de OpenCode del equipo Odoo.
#
# Solo lee configuración y agentes efectivos: no usa Docker, no toca bases de
# datos y no escribe archivos (ni siquiera temporales).
#
# Uso:
#   scripts/check-opencode.sh
#
# Requiere: opencode, jq.

set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

for cmd in opencode jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    printf 'ERROR: falta el comando requerido: %s\n' "$cmd" >&2
    exit 1
  fi
done

errors=0
ok() { printf 'OK: %s\n' "$*"; }
fail() {
  printf 'ERROR: %s\n' "$*" >&2
  errors=$((errors + 1))
}

AGENTS_JSON=$(opencode debug agents 2>/dev/null) || {
  printf 'ERROR: "opencode debug agents" falló\n' >&2
  exit 1
}
CONFIG_JSON=$(opencode debug config 2>/dev/null) || {
  printf 'ERROR: "opencode debug config" falló\n' >&2
  exit 1
}

if ! printf '%s' "$AGENTS_JSON" | jq -e 'type == "array"' >/dev/null 2>&1; then
  printf 'ERROR: "opencode debug agents" no devolvió un arreglo JSON válido\n' >&2
  exit 1
fi
if ! printf '%s' "$CONFIG_JSON" | jq -e 'type == "array"' >/dev/null 2>&1; then
  printf 'ERROR: "opencode debug config" no devolvió un arreglo JSON válido\n' >&2
  exit 1
fi

# Evaluación de permisos con semántica last-match-wins. Los patrones de acción y
# recurso son globs de valor completo (* y ?), e incluyen las reglas amplias de
# action/resource "*".
#
# La equivalencia de los patrones shell terminados en " *" (también matchean el
# comando sin argumentos) se aplica solo cuando la acción consultada es `shell`.
# El checker evalúa recursos simples, un comando por consulta: no modela
# comandos compuestos ni el scanner de shell de OpenCode.
JQ_LIB='
def glob2regex:
  explode
  | map(
      if . == 42 then ".*"
      elif . == 63 then "."
      elif (. == 46 or . == 94 or . == 36 or . == 43 or . == 123 or . == 125
            or . == 40 or . == 41 or . == 124 or . == 91 or . == 93 or . == 92)
      then "\\" + ([.] | implode)
      else [.] | implode
      end
    )
  | join("");
def matches($action; $pattern; $value):
  ($pattern | glob2regex) as $re
  | ($value | test("^" + $re + "$"))
    # Solo para shell: un patrón terminado en " *" matchea también sin args.
    or ($action == "shell" and ($pattern | endswith(" *")) and $value == $pattern[0:-2]);
def effect($perms; $action; $resource):
  reduce $perms[] as $rule (null;
    if (matches($action; $rule.action; $action) and matches($action; $rule.resource; $resource))
    then $rule.effect
    else .
    end);
def effective($list; $id; $action; $resource):
  ($list | map(select(.id == $id)) | .[0].permissions) as $perms
  | if $perms == null then "MISSING" else (effect($perms; $action; $resource) // "NONE") end;
'

effective_effect() { # <action> <resource> <agent-id>
  jq -r --arg action "$1" --arg resource "$2" --arg id "$3" \
    "$JQ_LIB"' effective(.; $id; $action; $resource)' <<<"$AGENTS_JSON"
}

agent_mode() { # <agent-id>
  jq -r --arg id "$1" \
    'map(select(.id == $id)) | if length == 0 then "MISSING" else .[0].mode end' \
    <<<"$AGENTS_JSON"
}

agent_hidden() { # <agent-id>
  jq -r --arg id "$1" \
    'map(select(.id == $id)) | if length == 0 then "MISSING" else (.[0].hidden | tostring) end' \
    <<<"$AGENTS_JSON"
}

require_effect() { # <descripción> <action> <resource> <agent-id> <efecto esperado>
  local desc=$1 action=$2 resource=$3 id=$4 expected=$5 actual
  actual=$(effective_effect "$action" "$resource" "$id")
  if [[ "$actual" == "$expected" ]]; then
    ok "$desc"
  else
    fail "$desc: se esperaba '$expected' y se obtuvo '$actual' (agente '$id', $action '$resource')"
  fi
}

# --- default_agent local -----------------------------------------------------
DEFAULT_AGENT=$(jq -r '
  map(select(.info.default_agent? != null))
  | if length == 0 then "" else .[-1].info.default_agent end
' <<<"$CONFIG_JSON")
LOCAL_DEFAULT_COUNT=$(jq -r --arg root "$ROOT" '
  map(select(.info.default_agent? != null and (.path | startswith($root))))
  | length
' <<<"$CONFIG_JSON")

if [[ -z "$DEFAULT_AGENT" ]]; then
  fail "no hay default_agent configurado; se esperaba un default_agent local"
else
  ok "default_agent efectivo: $DEFAULT_AGENT"
fi

if [[ "$LOCAL_DEFAULT_COUNT" -lt 1 ]]; then
  fail "el default_agent no está definido en la configuración local del proyecto"
else
  ok "el default_agent se define en la configuración local del proyecto"
fi

if [[ -n "$DEFAULT_AGENT" ]]; then
  default_mode=$(agent_mode "$DEFAULT_AGENT")
  default_hidden=$(agent_hidden "$DEFAULT_AGENT")
  if [[ "$default_mode" == "MISSING" ]]; then
    fail "el agente default_agent '$DEFAULT_AGENT' no existe"
  elif [[ "$default_mode" != "primary" ]]; then
    fail "el agente default_agent '$DEFAULT_AGENT' tiene mode '$default_mode'; se esperaba 'primary'"
  else
    ok "el agente default_agent '$DEFAULT_AGENT' existe y es primary"
  fi
  if [[ "$default_hidden" != "false" ]]; then
    fail "el agente default_agent '$DEFAULT_AGENT' no es visible (hidden=$default_hidden)"
  else
    ok "el agente default_agent '$DEFAULT_AGENT' es visible"
  fi
fi

# --- agentes odoo/* con modos correctos -------------------------------------
while IFS=$'\t' read -r id expected_mode; do
  mode=$(agent_mode "$id")
  if [[ "$mode" == "MISSING" ]]; then
    fail "falta el agente '$id'"
  elif [[ "$mode" != "$expected_mode" ]]; then
    fail "el agente '$id' tiene mode '$mode'; se esperaba '$expected_mode'"
  else
    ok "el agente '$id' existe con mode '$expected_mode'"
  fi
done <<'EOF'
odoo/orchestrator	primary
odoo/explore	subagent
odoo/implementer	subagent
odoo/tester	subagent
odoo/reviewer	subagent
EOF

mapfile -t ALL_AGENT_IDS < <(jq -r '.[].id' <<<"$AGENTS_JSON")

# --- execute (Code Mode): deny en los cinco --------------------------------
for id in odoo/orchestrator odoo/explore odoo/implementer odoo/tester odoo/reviewer; do
  require_effect "'$id' no puede usar execute sobre automation" \
    execute "tools.automation.create" "$id" deny
  require_effect "'$id' no puede usar execute sobre sessions" \
    execute "tools.opencode.session.move" "$id" deny
done

# --- orchestrator: sin edición ni shell -------------------------------------
require_effect "odoo/orchestrator no puede editar archivos" \
  edit "submodules/odoo-ocr/ejemplo/__manifest__.py" odoo/orchestrator deny
require_effect "odoo/orchestrator no puede ejecutar shell" \
  shell "make sync" odoo/orchestrator deny
require_effect "odoo/orchestrator no puede editar ningún recurso" \
  edit "*" odoo/orchestrator deny
require_effect "odoo/orchestrator no puede ejecutar ningún comando" \
  shell "*" odoo/orchestrator deny

# Ningún allow de edit/shell puede quedar escondido en las reglas configuradas
# (se excluye el allow base action/resource "*" que precede a los denies).
HIDDEN_ORCH_ALLOWS=$(jq -r '
  [ .[]
    | select(.id == "odoo/orchestrator")
    | .permissions[]
    | select(.effect == "allow")
    | select(.action == "edit" or .action == "shell" or .action == "*")
    | select(.resource != "*")
    | "\(.action) \(.resource)"
  ]
  | join(", ")
' <<<"$AGENTS_JSON")
if [[ -n "$HIDDEN_ORCH_ALLOWS" ]]; then
  fail "odoo/orchestrator tiene allows de edit/shell escondidos: $HIDDEN_ORCH_ALLOWS"
else
  ok "odoo/orchestrator no tiene allows de edit/shell escondidos"
fi

# --- orchestrator: solo puede lanzar a los cuatro workers --------------------
for id in odoo/explore odoo/implementer odoo/tester odoo/reviewer; do
  require_effect "odoo/orchestrator puede lanzar '$id'" \
    subagent "$id" odoo/orchestrator allow
done

require_effect "odoo/orchestrator no puede lanzar 'general'" \
  subagent general odoo/orchestrator deny

for id in "${ALL_AGENT_IDS[@]}"; do
  case "$id" in
    odoo/explore | odoo/implementer | odoo/tester | odoo/reviewer | general) continue ;;
  esac
  require_effect "odoo/orchestrator no puede lanzar '$id'" \
    subagent "$id" odoo/orchestrator deny
done

ALLOWED_SUBAGENTS=$(jq -r '
  [ .[]
    | select(.id == "odoo/orchestrator")
    | .permissions[]
    | select(.action == "subagent" and .effect == "allow")
    | .resource
  ]
  | sort
  | join(",")
' <<<"$AGENTS_JSON")
if [[ "$ALLOWED_SUBAGENTS" != "odoo/explore,odoo/implementer,odoo/reviewer,odoo/tester" ]]; then
  fail "los allows efectivos de subagent en odoo/orchestrator no son exactamente los cuatro workers: '$ALLOWED_SUBAGENTS'"
else
  ok "los allows de subagent en odoo/orchestrator son exactamente los cuatro workers"
fi

# --- workers: sin delegación -------------------------------------------------
# Cada worker debe denegar el subagent para TODOS los IDs existentes (no solo
# el literal "*"), y no puede tener allows de subagent escondidos.
require_subagent_denied_all() { # <agent-id>
  local id=$1 sub actual
  local -a bad=()
  for sub in "${ALL_AGENT_IDS[@]}"; do
    actual=$(effective_effect subagent "$sub" "$id")
    if [[ "$actual" != "deny" ]]; then
      bad+=("$sub=$actual")
    fi
  done
  if [ "${#bad[@]}" -eq 0 ]; then
    ok "'$id' no puede lanzar ningún agente (${#ALL_AGENT_IDS[@]} IDs verificados)"
  else
    fail "'$id' puede lanzar agentes: ${bad[*]}"
  fi
}

for id in odoo/explore odoo/implementer odoo/tester odoo/reviewer; do
  require_effect "'$id' tiene subagent deny global" \
    subagent "*" "$id" deny
  require_subagent_denied_all "$id"

  HIDDEN_WORKER_ALLOWS=$(jq -r --arg id "$id" '
    [ .[]
      | select(.id == $id)
      | .permissions[]
      | select(.effect == "allow")
      | select(.action == "subagent" or .action == "*")
      | select(.resource != "*")
      | "\(.action) \(.resource)"
    ]
    | join(", ")
  ' <<<"$AGENTS_JSON")
  if [[ -n "$HIDDEN_WORKER_ALLOWS" ]]; then
    fail "'$id' tiene allows de subagent escondidos: $HIDDEN_WORKER_ALLOWS"
  else
    ok "'$id' no tiene allows de subagent escondidos"
  fi
done

# --- explore: shell deny total ----------------------------------------------
require_effect "odoo/explore no puede ejecutar shell" \
  shell "make sync" odoo/explore deny
require_effect "odoo/explore no puede escribir por shell" \
  shell "sed -i s/a/b/ archivo.txt" odoo/explore deny

# --- shell de los workers: default ask, allowlist y denies ------------------
for id in odoo/implementer odoo/tester odoo/reviewer; do
  require_effect "'$id' pide aprobación para comandos no listados" \
    shell "sed -i s/a/b/ archivo.txt" "$id" ask
done

require_effect "odoo/implementer puede hacer make sync" \
  shell "make sync" odoo/implementer allow
require_effect "odoo/tester puede correr make test" \
  shell "make test DB=odoo MODULE=base" odoo/tester allow
require_effect "odoo/reviewer puede ver git diff" \
  shell "git diff --stat" odoo/reviewer allow

for id in odoo/implementer odoo/tester odoo/reviewer; do
  require_effect "'$id' no puede ejecutar make -s down-clean" \
    shell "make -s down-clean" "$id" deny
  require_effect "'$id' no puede ejecutar docker compose down -v con opciones" \
    shell "docker compose -p tkt-x down -v" "$id" deny
  require_effect "'$id' no puede ejecutar docker volume prune" \
    shell "docker volume prune -f" "$id" deny
  require_effect "'$id' no puede ejecutar rm -rf" \
    shell "rm -rf x" "$id" deny
done

for id in odoo/implementer odoo/tester odoo/reviewer; do
  require_effect "'$id' pide aprobación para ticket-done" \
    shell "make -C . ticket-done SLUG=x" "$id" ask
  require_effect "'$id' pide aprobación para ticket.sh done" \
    shell "./scripts/ticket.sh done x" "$id" ask
  require_effect "'$id' pide aprobación para psql" \
    shell 'psql -c "SELECT 1"' "$id" ask
done

# Precisión de la allowlist: nada de intérpretes genéricos, pre-commit install,
# heap dumps de OpenCode ni el runner directo del tester.
require_effect "odoo/implementer pide aprobación para python -c" \
  shell "python -c 'print(1)'" odoo/implementer ask
require_effect "odoo/implementer pide aprobación para python3 -c" \
  shell "python3 -c 'print(1)'" odoo/implementer ask
require_effect "odoo/implementer pide aprobación para pre-commit install" \
  shell "pre-commit install" odoo/implementer ask
require_effect "odoo/implementer pide aprobación para opencode debug heap-dump" \
  shell "opencode debug heap-dump" odoo/implementer ask
require_effect "odoo/tester pide aprobación para el runner directo" \
  shell "bash scripts/test-runner.sh bash -c true" odoo/tester ask
require_effect "odoo/tester puede correr ruff check" \
  shell "ruff check submodules/example" odoo/tester allow
require_effect "odoo/tester pide aprobación para ruff check --fix" \
  shell "ruff check --fix submodules/example" odoo/tester ask
require_effect "odoo/tester pide aprobación para ruff format con autofix" \
  shell "ruff format submodules/example" odoo/tester ask
require_effect "odoo/tester pide aprobación para pre-commit (puede autofixear)" \
  shell "pre-commit run ruff --files x" odoo/tester ask
require_effect "odoo/implementer puede compilar con python3 -m py_compile" \
  shell "python3 -m py_compile foo.py" odoo/implementer allow
require_effect "odoo/implementer puede correr pre-commit run" \
  shell "pre-commit run --files foo" odoo/implementer allow
require_effect "odoo/implementer puede consultar opencode debug agents" \
  shell "opencode debug agents" odoo/implementer allow

# --- archivos del equipo -----------------------------------------------------
for rel in \
  '.opencode/skills/soltec-odoo/SKILL.md' \
  '.opencode/commands/odoo.md' \
  '.opencode/commands/dev.md'; do
  if [[ -s "$ROOT/$rel" ]]; then
    ok "existe $rel"
  else
    fail "falta o está vacío: $rel"
  fi
done

# --- prerequisito de /dev: orchestrator global ------------------------------
global_mode=$(agent_mode orchestrator)
global_hidden=$(agent_hidden orchestrator)
if [[ "$global_mode" == "MISSING" ]]; then
  fail "falta el agente global 'orchestrator', prerequisito del comando /dev"
elif [[ "$global_mode" != "primary" ]]; then
  fail "el agente global 'orchestrator' tiene mode '$global_mode'; /dev requiere 'primary'"
elif [[ "$global_hidden" != "false" ]]; then
  fail "el agente global 'orchestrator' no es visible (hidden=$global_hidden)"
else
  ok "el agente global 'orchestrator' existe, es visible y primary"
fi

# --- resumen -----------------------------------------------------------------
if ((errors > 0)); then
  printf '\n%d verificación(es) fallaron.\n' "$errors" >&2
  exit 1
fi

printf '\nTodas las verificaciones de la configuración local de OpenCode pasaron.\n'
