# ejecutor

**EN:** A systemd-based sandbox ("cage") for running an autonomous coding agent ([OpenCode](https://opencode.ai))
with no network except one Unix socket to an LLM gateway, a read-only config and a clean environment. Reference
implementation of the isolation layer — the gateway and the installer are **not** included, so it is not runnable
as-is.

---

Jaula para dejar correr a un agente de código **sin que pueda tocar nada fuera de su carpeta de trabajo** ni
hablar con nadie salvo con un único endpoint de modelos.

## Idea

Delegar tareas mecánicas a un modelo barato solo es sensato si el agente no puede sacar datos ni aflojar sus
propios permisos. En lugar de confiar en el agente, se aísla con propiedades de systemd (sin `bwrap`, que AppArmor
bloquea a usuarios sin privilegios en ese servidor):

```mermaid
flowchart LR
    S[jaula.sh<br/>systemd-run, root] --> J
    subgraph J[Unidad transitoria · usuario sin capacidades]
      E[entrada.sh] --> P[puente.py<br/>127.0.0.1:18080]
      E --> O[oc.sh → OpenCode<br/>config SOLO LECTURA]
    end
    O -- HTTP local --> P
    P -- socket Unix --> G[(Gateway de modelos<br/>fuera de la jaula)]
```

| Control | Cómo |
|---|---|
| Sin red | `PrivateNetwork`; solo `AF_UNIX`/`AF_INET` para el bucle local |
| Única salida | `puente.py` reenvía `127.0.0.1:18080` al socket Unix del gateway (8 conexiones máx., bytes tal cual) |
| Sistema de ficheros | lista blanca: `/var`, `/run`, `/mnt`… son `tmpfs` vacíos salvo lo montado a propósito; `/root` y `/home` inaccesibles |
| Privilegios | sin capacidades, `NoNewPrivileges`, syscalls `@system-service`, `/proc` sin otros procesos |
| Entorno | limpio: solo `HOME`, `PATH`, `LANG`, `TERM` y el puerto del puente |
| Agente | `oc.sh` desactiva plugins, descargas, auto-update, config de proyecto y LSP; modelos y permisos vienen de `conf/opencode.json` en solo lectura |

## Piezas

- `jaula.sh` — lanza **un** comando dentro de la jaula con tope de tiempo (`--seg`) y memoria (`--mem`).
- `entrada.sh` — dentro de la jaula: levanta el puente y ejecuta el comando.
- `puente.py` — reenviador TCP→socket Unix (≈40 líneas, sin interpretar nada).
- `oc.sh` — arranque de OpenCode con todas las banderas de aislamiento.
- `conf/opencode.json` — solo un proveedor permitido; el resto, deshabilitados.

## Hallazgo medido

Con **cualquier** plugin cargado, OpenCode se cuelga sin red; `OPENCODE_PURE=1` lo evita. Por eso `oc.sh` lo fija.

## Qué falta para usarlo

- Un gateway de modelos que escuche en un socket Unix (el mío filtra datos sensibles y pone topes de gasto; no está
  en este repo). Se configura con `PUENTE_SOCKET` y `GATEWAY_BASEURL`.
- El instalador que crea el usuario `ejecutor`, `/var/lib/ejecutor` y la clave del consumidor.
- OpenCode instalado aparte (probado con opencode-ai 1.19.5, sin ejecutar scripts de npm) en `/srv/ejecutor/bin`.
- Requiere root y un systemd moderno.

## Licencia

MIT — ver [LICENSE](LICENSE).
