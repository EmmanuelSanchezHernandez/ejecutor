#!/bin/sh
# DENTRO de la jaula: lanza OpenCode con la configuración GESTIONADA (solo lectura) y todas las variables que lo dejan sin plugins, sin descargas y sin config de proyecto.
#   jaula.sh --trabajo /var/lib/ejecutor/work/T-01 -- /srv/ejecutor/oc.sh run "tarea…"
# Medido el 3-nov (tests/opencode_sonda.py): con CUALQUIER plugin cargado OpenCode se cuelga sin red; OPENCODE_PURE=1 lo evita (no carga plugins externos).
export OPENCODE_PURE=1
export OPENCODE_DISABLE_MODELS_FETCH=1 OPENCODE_DISABLE_AUTOUPDATE=1 OPENCODE_DISABLE_LSP_DOWNLOAD=1
export OPENCODE_DISABLE_CLAUDE_CODE=1 OPENCODE_DISABLE_EXTERNAL_SKILLS=1 OPENCODE_DISABLE_DEFAULT_PLUGINS=1
export OPENCODE_DISABLE_PROJECT_CONFIG=1                      # el proyecto NO puede aflojar permisos ni proveedores
export OPENCODE_CONFIG=/srv/ejecutor/conf/opencode.json       # solo lectura (montaje de /srv/ejecutor)
export OPENCODE_AUTO_SHARE=false
[ -n "${GATEWAY_BASEURL:-}" ] || export GATEWAY_BASEURL=http://127.0.0.1:18080/v1   # el puente hacia el socket del gateway
K="${GATEWAY_KEY_FILE:-$HOME/gateway.key}"      # jaula.sh --clave personal ⇒ $HOME/personal.key (clave alternativa, con sus topes propios)
if [ -z "${GATEWAY_API_KEY:-}" ] && [ -r "$K" ]; then
  GATEWAY_API_KEY="$(cat "$K")"; export GATEWAY_API_KEY
fi
exec opencode "$@"
