#!/usr/bin/env bash
# Lanza UN comando dentro de la jaula del ejecutor (transient unit de systemd). Requiere root y haber corrido instalar-ejecutor.sh --aplicar.
#   jaula.sh --trabajo /var/lib/ejecutor/work/T-01 [--seg 1800] [--mem 2G] -- COMANDO ARGS…
# Qué es la jaula (todo por propiedades de systemd; sin bwrap porque AppArmor lo bloquea a usuarios sin privilegios):
#   · usuario `ejecutor` sin capacidades, NoNewPrivileges, syscalls @system-service, sin namespaces propios, /proc sin ver otros procesos, /dev y /tmp privados
#   · SIN red: PrivateNetwork + solo AF_UNIX/AF_INET (para el bucle local); la única salida es el socket del gateway, montado en /run/jaula/gateway.sock y alcanzable
#     por el puente 127.0.0.1:18080 (que levanta entrada.sh). El grupo `gateway` se añade SOLO a esta unidad y /var/lib/gateway queda fuera del árbol visible.
#   · sistema de ficheros por LISTA BLANCA: /opt, /var, /run, /srv, /mnt, /media son tmpfs vacíos salvo lo que se monta a propósito (/srv/ejecutor RO, /var/lib/ejecutor RW,
#     el socket); /root y /home inaccesibles; todo lo demás (/usr, /etc…) solo lectura. Los secretos y datos sensibles del anfitrión NO EXISTEN dentro.
#   · entorno LIMPIO: solo HOME, PATH, LANG, TERM y el puerto del puente (systemd-run no hereda el entorno del llamador)
set -euo pipefail
USUARIO="${JAULA_USUARIO:-ejecutor}"; BASE=/var/lib/ejecutor
TRABAJO=""; SEG=1800; MEM=2G; CLAVE=gateway    # CLAVE = nombre del fichero de clave de consumidor en el HOME del ejecutor ($BASE/home/CLAVE.key): `gateway` o `personal`
while [ $# -gt 0 ]; do
  case "$1" in
    --trabajo) TRABAJO="$2"; shift 2;;
    --seg) SEG="$2"; shift 2;;
    --mem) MEM="$2"; shift 2;;
    --clave) CLAVE="$2"; shift 2;;
    --) shift; break;;
    *) echo "uso: $0 --trabajo DIR [--seg N] [--mem 2G] -- CMD…" >&2; exit 2;;
  esac
done
[ -n "$TRABAJO" ] && [ $# -gt 0 ] || { echo "uso: $0 --trabajo DIR [--seg N] [--mem 2G] -- CMD…" >&2; exit 2; }
[ "$(id -u)" = 0 ] || { echo "requiere root" >&2; exit 1; }
case "$CLAVE" in ''|*[!a-z0-9-]*) echo "--clave: solo minúsculas, dígitos y guiones" >&2; exit 2;; esac
T="$(realpath -m "$TRABAJO")"
case "$T" in "$BASE"/work/?*) ;; *) echo "el trabajo debe estar dentro de $BASE/work/" >&2; exit 2;; esac
[ -d "$T" ] || { echo "no existe $T (créalo y dale al usuario $USUARIO)" >&2; exit 2; }
exec systemd-run --quiet --collect --wait --pipe --service-type=exec -u "jaula-$(date +%s)-$$" \
  -p "User=$USUARIO" -p "Group=$USUARIO" -p "SupplementaryGroups=gateway" \
  -p PrivateNetwork=yes -p "RestrictAddressFamilies=AF_UNIX AF_INET" \
  -p ProtectSystem=strict -p ProtectHome=yes -p PrivateTmp=yes -p PrivateDevices=yes -p ProtectProc=invisible -p ProcSubset=pid \
  -p ProtectKernelTunables=yes -p ProtectKernelModules=yes -p ProtectKernelLogs=yes -p ProtectControlGroups=yes -p ProtectClock=yes -p ProtectHostname=yes \
  -p NoNewPrivileges=yes -p "CapabilityBoundingSet=" -p "AmbientCapabilities=" -p LockPersonality=yes -p RestrictNamespaces=yes -p RestrictSUIDSGID=yes -p RestrictRealtime=yes \
  -p "SystemCallFilter=@system-service" -p "SystemCallArchitectures=native" -p UMask=0077 \
  -p "TemporaryFileSystem=/opt:ro /var:ro /run:ro /srv:ro /mnt:ro /media:ro" \
  -p "BindReadOnlyPaths=/srv/ejecutor" -p "BindPaths=$BASE" -p "BindPaths=/run/gateway/sock:/run/jaula/gateway.sock" \
  -p "ReadWritePaths=$BASE" -p "WorkingDirectory=$T" \
  -p "MemoryMax=$MEM" -p MemorySwapMax=0 -p TasksMax=300 -p LimitNOFILE=4096 -p "RuntimeMaxSec=$SEG" \
  -E "HOME=$BASE/home" -E "PATH=/srv/ejecutor/bin:/usr/local/bin:/usr/bin:/bin" -E LANG=C.UTF-8 -E TERM=dumb -E PUENTE_PUERTO=18080 -E "GATEWAY_KEY_FILE=$BASE/home/$CLAVE.key" \
  /srv/ejecutor/entrada.sh "$@"
