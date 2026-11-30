#!/usr/bin/env python3
"""Reenviador TCP 127.0.0.1:PUERTO → socket Unix del gateway. Vive DENTRO de la jaula (netns sin más red que el bucle local): OpenCode habla HTTP por TCP y el gateway
por socket Unix. No interpreta nada (bytes tal cual), escucha SOLO en 127.0.0.1 y solo conecta al socket configurado; máx. 8 conexiones."""
import asyncio
import os

SOCK = os.environ.get('PUENTE_SOCKET', '/run/jaula/gateway.sock')
PORT = int(os.environ.get('PUENTE_PUERTO', '18080'))
MAX = 8
activos = 0


async def tubo(r, w):
    try:
        while True:
            b = await r.read(65536)
            if not b:
                break
            w.write(b)
            await w.drain()
    except Exception:
        pass
    finally:
        try:
            w.close()
        except Exception:
            pass


async def conectar(r, w):
    global activos
    if activos >= MAX:
        w.close()
        return
    activos += 1
    try:
        ur, uw = await asyncio.open_unix_connection(SOCK)
        await asyncio.gather(tubo(r, uw), tubo(ur, w))
    except Exception:
        w.close()
    finally:
        activos -= 1


async def main():
    srv = await asyncio.start_server(conectar, '127.0.0.1', PORT)
    async with srv:
        await srv.serve_forever()


asyncio.run(main())
