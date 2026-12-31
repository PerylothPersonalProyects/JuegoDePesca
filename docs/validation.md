# Validación — escalera V0–V3

Cada barra dice qué se puede probar y si necesita un place de Roblox. **La barra mínima de merge es V0 + V1**: todo lo demás requiere place y se valida aparte.

## Escalera

| Barra | Qué es | ¿Requiere place? | Cubre |
| --- | --- | --- | --- |
| V0 | Specs Lune con fakes | No | Core puro y flujos vía puertos fake (reglas de pesca, schema/política de perfiles, ownership, ranking, analytics, store de perfiles) |
| V1 | Estático offline | No | `rojo build`, `selene`, `stylua --check`, guards de pureza multi-root y anti-replicación, chequeo de contenido de docs |
| V2 | Playtest en Studio | Sí | Adaptadores reales: DataStore, `GetPassOwnershipAsync` / `PromptGamePassPurchase`, `OrderedDataStore` global, wiring real del `Bootstrap` |
| V3 | Publicado | Sí | `AnalyticsService` real (no emite desde Studio), Game Pass real (compra, trial y revocación) |

## Comandos offline (V0 + V1)

```bash
lune run tests/run.luau      # V0: specs con fakes + guards V1
selene src tests             # lint
stylua --check src tests     # formato
rojo build -o build/JuegoDePesca.rbxlx  # compila el place y valida el manifiesto
```

## Requiere place (fuera de la barra mínima)

| Qué | Barra | Cómo se valida con place |
| --- | --- | --- |
| Adaptadores de DataStore (`PlayerProfiles`, `UpdateAsync`, key `Player_<UserId>`) | V2 | Playtest en Studio con API Services / DataStore reales |
| `GetPassOwnershipAsync` y `PromptGamePassPurchase` (`GamePassClient`) | V2 | Playtest con Game Pass reales creados en el lugar |
| `OrderedDataStore` global (`PlayerTotals`, centi-kg) | V2 | Playtest con el ranking global entre sesiones |
| `AnalyticsService` (`LogCustomEvent`, `fish_caught` / `pass_purchased`) | V3 | Publicado: los eventos no se emiten desde Studio |
| Wiring real del `Bootstrap` (PlayerAdded/Removing, flush, BindToClose, RemoteEvent) | V2 | Playtest de un servidor real con jugadores entrando y saliendo |

## Regla de merge

- Un slice puede mergearse con **V0 + V1 en verde**.
- Las filas de "requiere place" no bloquean el merge offline; quedan registradas para el playtest (V2) y la publicación (V3).
