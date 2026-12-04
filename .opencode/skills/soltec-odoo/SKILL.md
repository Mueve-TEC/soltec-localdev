---
name: SolTec Odoo LocalDev
description: Flujo para desarrollar, migrar, probar y revisar módulos Odoo 19 en soltec-localdev. Usar en cualquier tarea sobre este entorno o sus submódulos.
---

# SolTec Odoo LocalDev

Usá esta skill junto con `AGENTS.md`, que es la referencia completa y actualizada
del entorno. Si `AGENTS.md` no está disponible en el contexto, leélo antes de
trabajar.

## Reglas no negociables

- El código durable se edita en `submodules/<repo>/<modulo>/`. Nunca edites
  manualmente `custom-addons/`: se genera con `make sync`.
- Después de cambiar un módulo, ejecutá `make sync` antes de probarlo en Odoo.
- Commiteá primero dentro del submódulo y después actualizá el gitlink en el
  superproyecto, pero únicamente cuando el usuario pida commits explícitamente.
- Preservá cambios ajenos. Revisá el estado del superproyecto y del submódulo
  antes de editar o descartar cualquier cambio.
- En un worktree de ticket, trabajá únicamente dentro de ese worktree.
- No uses `make down-clean`, `docker compose down -v`, ni borres bases,
  filestores, volúmenes o worktrees salvo una autorización puntual y explícita.
- Toda invocación de Odoo CLI debe indicar `-d <db>` y los parámetros de conexión
  cuando se usa el comando crudo. En los targets `install`, `upgrade`, `test`,
  `test-install`, `test-raw` y `test-install-raw` indicá siempre `DB=<db>`: no
  uses la base default implícita. Usá la base del pedido, `TICKET_DB` de
  `.ticket/env.mk`, o pedí confirmación.

## Skills complementarias

Cargá las skills que correspondan antes de ejecutar la tarea; no cargues todas
por defecto.

| Tipo de trabajo                              | Skills                                |
| -------------------------------------------- | ------------------------------------- |
| Modelos, vistas, wizards o manifests         | `odoo-development`, `odoo-guidelines` |
| Migración entre versiones de Odoo            | `odoo-upgrade`                        |
| Escritura o ejecución de tests               | `odoo-automated-tests`                |
| Revisión de módulos o diffs                  | `odoo-review`, `odoo-guidelines`      |
| ACL, record rules, `sudo`, SQL o controllers | `odoo-security`                       |
| Archivos bajo `static/`                      | `odoo-web-guidelines`                 |
| Commits, ramas o pull requests               | `odoo-git`                            |

Ante diferencias entre skills de terceros y las skills oficiales de Odoo,
seguí las reglas oficiales `odoo-*` indicadas en `AGENTS.md`.

## Secuencia de desarrollo por rol

El trabajo se reparte por rol: cada worker ejecuta solo su parte y no asume las
tareas de los demás.

- **`odoo/orchestrator` (coordina)**: clasifica el pedido, confirma módulo,
  submódulo, checkout, base de datos y criterios de aceptación; delega unidades
  acotadas e integra los informes. No edita archivos ni ejecuta shell, y no
  afirma resultados que ningún worker haya reportado.
- **`odoo/explore` (read-only)**: localiza fuentes en `submodules/`,
  dependencias, modelos, vistas, datos, seguridad, controllers, assets, tests y
  documentación; entrega rutas, símbolos y una recomendación de alcance. No
  edita, no sincroniza, no reinicia, no actualiza bases ni ejecuta tests.
- **`odoo/implementer` (edita)**: hace el diff acotado exclusivamente en
  `submodules/` y agrega o actualiza tests cuando corresponde. Al terminar
  ejecuta `make sync` y comprobaciones rápidas de sintaxis o lint. No reinicia
  servicios, no actualiza bases ni ejecuta suites salvo delegación expresa.
- **`odoo/tester` (verifica, no edita)**: ejecuta los reinicios, upgrades,
  linters y tests necesarios con la base y el módulo explícitos. No edita ni
  sincroniza: si falta `make sync`, lo informa al orquestador para que lo
  ejecute el implementer.
- **`odoo/reviewer` (read-only)**: revisa el diff, seguridad, regresiones y
  cobertura de pruebas, y reporta hallazgos accionables. No reimplementa ni
  cambia bases o servicios.

Orden típico: explorar → planificar → implementar (`make sync`) → reiniciar y
actualizar si hace falta → probar y lintear → revisar → integrar el informe. Si
una etapa no aplica, omitila en lugar de forzar el pipeline completo.

Para cambios solo Python alcanza con reiniciar; vistas, data, security,
manifests y traducciones requieren además actualizar el módulo en cada base
objetivo. Usá los targets del `Makefile` cuando cubran la operación
(`make restart`, `make upgrade DB=<db> MODULE=<modulo>`,
`make test DB=<db> MODULE=<modulo>`). Para traducciones, upgrades con
`--i18n-overwrite` o suites que requieran `--workers=0`, usá el comando crudo
documentado en `AGENTS.md`. Ejecutá lint en el nivel correcto: pre-commit del
submódulo cuando exista, o Ruff directo sobre los archivos modificados. No
reformatees archivos ajenos.

Reportá por separado cambios, sincronización, actualizaciones de base,
verificaciones ejecutadas y riesgos o comprobaciones pendientes.

## Base de datos explícita

Toda operación sobre una base debe mostrar `DB=<db>` en la misma invocación:

- `make install DB=<db> MODULE=<modulo>`
- `make upgrade DB=<db> MODULE=<modulo>`
- `make test DB=<db> MODULE=<modulo>`
- `make test-install DB=<db> MODULE=<modulo>`
- `make test-raw DB=<db> MODULE=<modulo>`
- `make test-install-raw DB=<db> MODULE=<modulo>`

No uses la base default implícita del `Makefile`. El valor concreto surge del
pedido, de `TICKET_DB` en `.ticket/env.mk` (en tickets) o de una confirmación
explícita. Al delegar a un worker, pasale el valor concreto de `DB` ya resuelto
(por ejemplo, el `TICKET_DB` del ticket), no solo la instrucción de buscarlo.

## Instalación y actualización

El orden de addons es `/mnt/custom-addons`, `/mnt/extra-addons` y finalmente los
addons core. Confirmá que el módulo editado no esté siendo opacado por otra copia.
Los datos XML, incluidas las plantillas ARCA almacenadas en base, no cambian en
una base hasta actualizar el módulo correspondiente.
