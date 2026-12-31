# Game Design Document (GDD) — Pesca Divertida

Resumen de una página del vertical v1. La economía se detalla en [economy.md](economy.md) y cómo se valida en [validation.md](validation.md).

## Loop principal

1. **Lanzar** la caña.
2. **Picada**: cada tirada puede no picar nada (25 % de no-picada); si pica, se decide rareza y peso.
3. **Rareza**: normal, raro o épico, con peso en kg dentro del rango de la rareza.
4. **Peso (kg)**: se suma al total del jugador y al conteo de su rareza; el total define el ranking.
5. Volver a lanzar: el ranking local se actualiza al instante y el perfil se guarda en el flush periódico.

## Rarezas y pesos

La tabla de `FishingRules` es la única fuente de verdad. Probabilidades condicionadas a que pique (suman 1):

| Rareza | Probabilidad | Peso mínimo | Peso máximo |
| --- | --- | --- | --- |
| normal | 60 % | 0.5 kg | 2.5 kg |
| raro | 30 % | 2.5 kg | 5.0 kg |
| épico | 10 % | 5.0 kg | 10.0 kg |

Una tirada sin picada no devuelve rareza ni peso, no emite eventos y no toca el perfil.

## Skins (Game Pass)

Cada pez (rareza) tiene una skin cosmética asociada, vendida como **Game Pass** permanente. Si el jugador posee la skin en vivo al capturar ese pez, la captura lleva esa skin; si no, ninguna. El catálogo compartido vive en `Shared/Passes/SkinCatalog` y no contiene lógica de recibos.

Detalle de monetización, trial y revocación en [economy.md](economy.md).

## Leaderboards

- **Local (server actual)**: ranking en memoria de los jugadores presentes, ordenado por kg descendente (empate: UserId ascendente). Refleja cada captura al instante y se actualiza al salir un jugador.
- **Global (universo)**: `OrderedDataStore` con valores enteros en centi-kg (3.5 kg = 350, que rankea sobre 3.4 kg = 340). Se escribe **solo** en las ventanas de flush (nunca por captura) y se lee descendente.

## Analytics

- `fish_caught`: una captura aplicada con rareza, peso y total. Una tirada sin picada no emite.
- `pass_purchased`: una sola vez por jugador y pase cuando el ownership permanente pasa a poseído durante la sesión; el ownership preexistente al entrar no emite y el trial no emite.
- Un sink caído nunca afecta gameplay ni guardado.
