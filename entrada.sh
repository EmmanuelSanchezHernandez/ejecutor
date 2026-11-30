#!/bin/sh
# DENTRO de la jaula: levanta el puente y ejecuta el comando; al salir mata el puente. El código de salida es el del comando.
python3 -s /srv/ejecutor/puente.py &
P=$!
trap 'kill $P 2>/dev/null' EXIT INT TERM
i=0
while [ $i -lt 30 ]; do
  python3 -s -c "import socket;socket.create_connection(('127.0.0.1',${PUENTE_PUERTO:-18080}),0.2)" 2>/dev/null && break
  i=$((i+1)); sleep 0.1
done
"$@"
exit $?
