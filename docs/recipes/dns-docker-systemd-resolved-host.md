---
title: DNS en contenedores (systemd-resolved + docker0)
sidebar_label: DNS en contenedores (resolved + docker0)
sidebar_position: 1.0
slug: /custom/apps/dm/recipes/dns-docker-systemd-resolved-host
tags: [recetas, docker, vpn]
---

# DNS en contenedores (systemd-resolved + docker0)

Para que servicios como `www` resuelvan dominios internos (p. ej. detrás de VPN), el contenedor usa `APPSETTING_DOCKER_HOST_DNS` (gateway de la red `bridge` / IP de `docker0` en el **host**). Ese valor se escribe en `.dm/.env` al hacer `dm.init`.

En el contenedor, el resolver del daemon Docker sigue atendiendo nombres de la red compose (`db`, `redis`, …) y reenvía el resto a esa IP. En el **host**, `systemd-resolved` debe escuchar también en esa IP (`DNSStubListenerExtra`), no solo en `127.0.0.53`.

:::info
Ejecutar estos pasos **en el host Linux** (fuera de `way_code-app` y fuera del contenedor del proyecto). Requiere `sudo`. Una vez por máquina (o tras cambiar la subred de `docker0`).
:::

## 1. Obtener la IP de `docker0`

```bash
GW=$(ip -4 -o addr show docker0 | awk '{print $4}' | cut -d/ -f1)
echo "$GW"
```

Si no hay salida, comprueba que Docker esté en marcha y que exista `docker0` (`ip link show docker0`).

## 2. Configurar systemd-resolved

```bash
sudo mkdir -p /etc/systemd/resolved.conf.d
printf '[Resolve]\nDNSStubListenerExtra=%s\n' "$GW" | sudo tee /etc/systemd/resolved.conf.d/docker.conf
sudo systemctl restart systemd-resolved
```

El fichero queda así (ejemplo con IP `172.200.0.1`):

```ini
[Resolve]
DNSStubListenerExtra=172.200.0.1
```

## 3. Comprobar en el host

```bash
resolvectl status | grep -A2 'DNS Servers'
dig @"$GW" +short repo.ejemplo.interno
```

(Sustituye el nombre por un dominio que solo resuelva con la VPN conectada.)

## 4. Regenerar `.env` del proyecto y levantar `www`

Con la VPN activa si hace falta:

```console
way @<perfil>.local dm.init -f
cd <proyecto>/.dm
docker compose up -d www
```

Verifica que `.dm/.env` incluya `APPSETTING_DOCKER_HOST_DNS="<GW>"` y que el compose del servicio `www` tenga `dns: - ${APPSETTING_DOCKER_HOST_DNS}`.

Dentro del contenedor `www`:

```bash
docker exec -it <tag>-www getent hosts <dominio-interno>
```

## Notas

- **`dm.init` y `way`**: Node corre en `way_code-app`; la IP para `.env` se obtiene con `docker network inspect bridge` (gateway), que coincide con la IP de `docker0` en el host en la configuración habitual.
- **Equipo**: cada desarrollador puede tener otra subred en `docker0`; el drop-in usa su propio `$GW`, no hace falta commitear la IP.
- **Sin VPN**: dominios públicos siguen resolviendo si el stub del host ya enruta el DNS global; los internos fallarán hasta conectar la VPN.