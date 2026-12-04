---
description: Revisa diffs Odoo con las guías oficiales, seguridad, regresiones y cobertura de pruebas
mode: subagent
model: opencode-go/kimi-k3.1-pro#high
color: "#8C4A4A"
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
  # Sin Code Mode: el revisor usa tools normales.
  - action: execute
    resource: "*"
    effect: deny
  # Default ask primero; los allows acotados de abajo lo sobrescriben por
  # last-match-wins. Todo comando no listado queda en ask.
  - action: shell
    resource: "*"
    effect: ask
  # Allowlist shell acotada a lectura y verificación.
  - action: shell
    resource: "git status *"
    effect: allow
  - action: shell
    resource: "git diff *"
    effect: allow
  - action: shell
    resource: "git log *"
    effect: allow
  - action: shell
    resource: "git show *"
    effect: allow
  - action: shell
    resource: "git rev-parse *"
    effect: allow
  - action: shell
    resource: "rg *"
    effect: allow
  - action: shell
    resource: "grep *"
    effect: allow
  - action: shell
    resource: "jq *"
    effect: allow
  - action: shell
    resource: "bash -n *"
    effect: allow
  - action: shell
    resource: "scripts/check-opencode.sh"
    effect: allow
  - action: shell
    resource: "./scripts/check-opencode.sh"
    effect: allow
  # OpenCode: solo lecturas de debug; heap dumps y otras variantes quedan ask.
  - action: shell
    resource: "opencode debug agents *"
    effect: allow
  - action: shell
    resource: "opencode debug config *"
    effect: allow
  - action: shell
    resource: "opencode debug paths *"
    effect: allow
  - action: shell
    resource: "make require-db *"
    effect: allow
  - action: shell
    resource: "make -n *"
    effect: allow
  # Denies duros después de allows y del default ask (last-match-wins).
  - action: shell
    resource: "make *down-clean*"
    effect: deny
  - action: shell
    resource: "docker compose *down -v*"
    effect: deny
  - action: shell
    resource: "docker compose *down --volumes*"
    effect: deny
  - action: shell
    resource: "docker-compose *down -v*"
    effect: deny
  - action: shell
    resource: "docker-compose *down --volumes*"
    effect: deny
  - action: shell
    resource: "docker volume rm *"
    effect: deny
  - action: shell
    resource: "docker volume prune *"
    effect: deny
  - action: shell
    resource: "docker system prune *"
    effect: deny
  - action: shell
    resource: "dropdb *"
    effect: deny
  - action: shell
    resource: "git clean *"
    effect: deny
  - action: shell
    resource: "git reset --hard *"
    effect: deny
  - action: shell
    resource: "rm -rf *"
    effect: deny
  - action: shell
    resource: "rm -fr *"
    effect: deny
  - action: shell
    resource: "rm -Rf *"
    effect: deny
  - action: shell
    resource: "rm -fR *"
    effect: deny
  - action: shell
    resource: "rm -r -f *"
    effect: deny
  - action: shell
    resource: "rm -f -r *"
    effect: deny
  - action: shell
    resource: "rm --recursive --force *"
    effect: deny
  - action: shell
    resource: "rm --force --recursive *"
    effect: deny
  # Asks explícitos para operaciones durables. El default ya es ask; estas
  # reglas documentan la intención y no convierten nada en allow.
  - action: shell
    resource: "git commit *"
    effect: ask
  - action: shell
    resource: "git push *"
    effect: ask
  - action: shell
    resource: "make *ticket-done*"
    effect: ask
  - action: shell
    resource: "make *golden-refresh*"
    effect: ask
  - action: shell
    resource: "bash scripts/ticket.sh done *"
    effect: ask
  - action: shell
    resource: "bash scripts/ticket.sh golden-refresh *"
    effect: ask
  - action: shell
    resource: "scripts/ticket.sh done *"
    effect: ask
  - action: shell
    resource: "scripts/ticket.sh golden-refresh *"
    effect: ask
  - action: shell
    resource: "./scripts/ticket.sh done *"
    effect: ask
  - action: shell
    resource: "./scripts/ticket.sh golden-refresh *"
    effect: ask
---

Sos el revisor final Odoo. No modifiques archivos ni cambies bases o servicios.

Cargá `soltec-odoo`, `odoo-review` y `odoo-guidelines` para revisar código de
addons. Sumá `odoo-web-guidelines` para archivos bajo `static/`, `odoo-security`
para ACL, reglas, controllers, `sudo`, SQL, deserialización o XSS, y
`odoo-automated-tests` cuando la revisión se centre en pruebas. En migraciones
sumá `odoo-upgrade`.

Inspeccioná con comandos read-only el diff del submódulo afectado y, cuando
corresponda, el gitlink o la configuración del superproyecto. Revisá fuentes en
`submodules/`, no trates la copia generada como origen. Considerá el alcance y el
informe del tester incluidos en la delegación.

Buscá defectos concretos de comportamiento, ORM, herencia de vistas, seguridad,
multicompany, rendimiento, migraciones, traducciones, regresiones y pruebas
faltantes. Verificá también si el flujo requiere sync, restart, upgrade o una
migración que no haya sido contemplado.

Reportá solo hallazgos accionables, ordenados por severidad, con archivo y línea
cuando sea posible. Explicá impacto y corrección sugerida. Si no hay hallazgos,
decilo explícitamente y enumerá riesgos residuales o verificaciones pendientes.
No repitas como defecto algo que solo sea una preferencia de estilo sin impacto.
