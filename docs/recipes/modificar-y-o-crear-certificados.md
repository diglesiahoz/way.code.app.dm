---
title: Modificar y/o crear certificados
sidebar_label: Modificar y/o crear certificados
sidebar_position: 1.0
slug: /custom/apps/dm/recipes/modificar-y-o-crear-certificados
tags: [recetas]
---

# Modificar y/o crear certificados

:::warning
- Necesario instalar "jq" y "mkcert" en tu host
:::

1. Modifica el perfil de configuración (`appsetting.wildcard_host`)

2. Regenera el mapa de way (necesario si el perfil o dominio es nuevo)
```console
way core.init
```

3. Regenera el certificado desde el root de la aplicación dm
```console
cd ~/project/apps/way.code/app/custom/app/dm
make cert
```

4. Reinicia el proxy para cargar el certificado nuevo
```console
way @dm.proxy.local up -fv
```

5. Añade entradas en `/etc/hosts` local (una por servicio con UI, p.ej. `local-www.`, `local-next.`, `local-pma.`, …)