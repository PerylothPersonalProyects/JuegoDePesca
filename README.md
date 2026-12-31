# Pesca Divertida · JuegoDePesca

Juego de pesca para Roblox. Lanzás la caña, pescás, juntás Coins y volvés a probar.

- **Sitio del proyecto (inversores):** https://perylothpersonalproyects.github.io/JuegoDePesca/
- **Bitácora técnica (equipo y due diligence):** https://perylothpersonalproyects.github.io/JuegoDePesca/tech.html
- **Repo:** https://github.com/PerylothPersonalProyects/JuegoDePesca

## Estado

| Dato | Valor |
| --- | --- |
| Versión | `0.1.0` |
| Etapa | Base del proyecto lista; economía y pesca en camino |
| Place de Roblox | `72675962385638` («Pesca divertida») |

Hoy el repo tiene los cimientos: toolchain, manifiesto Rojo, bootstraps de servidor y cliente, configuración compartida y tests offline. La hoja de ruta completa está en el [sitio del proyecto](https://perylothpersonalproyects.github.io/JuegoDePesca/).

## Stack

- **Luau** estricto (`--!strict` en todos los módulos).
- **Rojo** 7.8.1 — sincroniza `src/` con Roblox Studio a partir de `default.project.json`.
- **Lune** 0.11.2 — corre los tests offline, sin abrir Studio.
- **Selene** 0.33.0 y **StyLua** 2.7.0 — lint y formato.
- **Rokit** — fija las versiones del toolchain en `rokit.toml`.

## Empezar

Requisitos: [Rokit](https://github.com/rojo-rbx/rokit) y Roblox Studio con el plugin de Rojo.

```bash
rokit install   # instala las versiones fijadas de rojo, lune, selene y stylua
rojo serve      # sirve el proyecto en localhost:34872 para conectarlo desde Studio
```

## Comandos

| Qué | Comando |
| --- | --- |
| Servir a Studio | `rojo serve` |
| Compilar el place a archivo | `rojo build -o build/JuegoDePesca.rbxlx` |
| Tests | `lune run tests/run.luau` |
| Lint | `selene src tests` |
| Revisar formato | `stylua --check src tests` |
| Aplicar formato | `stylua src tests` |
| Ver el sitio localmente | abrí `site/index.html` en el navegador |

## Estructura

```text
src/
  ReplicatedStorage/Shared/GameConfig.luau              # config compartida, pura
  ServerScriptService/Bootstrap.server.luau              # único Script de servidor
  StarterPlayer/StarterPlayerScripts/Bootstrap.client.luau  # único LocalScript de cliente
tests/
  run.luau                  # runner: descubre tests/specs/*.spec.luau
  lib/harness.luau          # harness mínimo de asserts
  specs/                    # specs de dominio y guardas de pureza
site/                       # sitio del proyecto (HTML/CSS/JS estático)
.github/workflows/pages.yml # despliegue del sitio a GitHub Pages
default.project.json        # manifiesto Rojo → árbol de servicios de Roblox
rokit.toml                  # toolchain fijado
```

## Convenciones

- **Un composition root por lado.** `Bootstrap.server.luau` y `Bootstrap.client.luau` solo cablean; la lógica vive en módulos.
- **`Shared` es puro.** Los módulos de `src/ReplicatedStorage/Shared` no tocan APIs de Roblox, reloj ni aleatoriedad. `tests/specs/shared_purity.spec.luau` falla si aparece un token prohibido; así el mismo código corre en Roblox y en Lune.
- **Lo sensible vive en el servidor.** La economía y las reglas de dinero van en módulos server-only (por ejemplo `ServerStorage`), nunca en `ReplicatedStorage`. Esa capa todavía no existe: llega con el próximo vertical.
- **Los tests se descubren solos.** Cada `tests/specs/*.spec.luau` exporta `run(harness)` y el runner lo levanta sin registrarlo a mano.

## Sitio del proyecto (GitHub Pages)

El sitio es estático y vive en `site/`. Tiene dos páginas con propósitos distintos:

- **`site/index.html`** — sitio para inversores. Nada técnico y sin enlaces al repo: propuesta del juego, ficha de captura, «Lo que estamos cocinando», «Zona de pesca» interactiva (caña + balde de 8 capturas) y hoja de ruta.
- **`site/tech.html`** — bitácora técnica para el equipo y la due diligence: diagrama de arquitectura en SVG (implementado vs. planificado), funcionalidades formuladas con su estado, stack y comandos, y estructura del repo.
- `site/styles.css` + `site/main.js` — estilos e interacción de la página principal.
- `site/tech.css` — estilos de la bitácora técnica.
- `site/assets/` — fuentes autoalojadas e ícono.

Se publica con GitHub Actions mediante `.github/workflows/pages.yml`: cada push a `main` que toque `site/` o el workflow empaqueta `site/` y lo despliega en Pages. También se puede correr a mano desde **Actions → «Publicar sitio (GitHub Pages)» → Run workflow**.

Configuración del repo: **Settings → Pages → Source: GitHub Actions**.

## Documentación

El GDD, el diseño de economía y los criterios de validación van a vivir versionados en `docs/` (próximo cambio). Por ahora, el punto de entrada para el equipo es la [bitácora técnica](https://perylothpersonalproyects.github.io/JuegoDePesca/tech.html) y este README.
