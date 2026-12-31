# Economía — v1

Resumen rápido: **los kilos son puntaje, no moneda**.

## Kilos ≠ moneda

- Los kilos (`totalKg`) miden progreso y ranking. No se gastan, no se compran y no se convierten en otra moneda.
- No hay moneda interna en v1: no hay coins, gemas ni tienda con precio en especie.
- El ranking global persiste el total en centi-kg enteros (`OrderedDataStore`), solo para ordenar.

## Qué se vende

- La **única venta** son **skins cosméticas permanentes de pez** como **Game Pass** de Roblox (una por pez del catálogo `Shared/Passes/SkinCatalog`).
- Son puramente cosméticas: no dan bonus de peso, ni probabilidad, ni ventaja competitiva.
- v1 no vende ítems aleatorios pagos ni cajas/loot: no hay odds que declarar porque no hay azar pago.
- Los `passId` del catálogo son placeholders (9000001–9000003) hasta que el dueño cree los Game Pass reales en el lugar publicado.

## Verdad de ownership: en vivo

- La titularidad se resuelve **en vivo** con `GetPassOwnershipAsync`; no se usa `UserOwnsGamePassAsync` ni el flag `wasPurchased` del prompt como verdad.
- Se considera **permanente** solo si `Owned == true`, `Active == true` y sin `EndTime`.
- **Trial** (`Owned == false` y `Active == true`, con o sin `EndTime` futuro) solo da acceso temporal en runtime: se aplica la skin al capturar, pero no se persiste en `ownedSkins` ni emite `pass_purchased`.
- **`Active == false`**: la skin **no habilita** (aunque `Owned` sea `true`): pase inactivo, vencido o revocado. Ante una revocación en vivo, la skin deja de habilitarse en la próxima consulta.
- Un error de la API de ownership se trata como denegado (se niega el acceso).

## `ownedSkins` es solo cache

- `ownedSkins` en el perfil `PlayerProfiles` es una **cache** de conveniencia: solo se persiste lo que el vivo confirma como permanente (`Owned == true`).
- La cache **nunca otorga** una skin si el ownership en vivo la niega; se reconcilia contra el vivo.
- El trial **nunca** se persiste: no entra a `ownedSkins` ni emite `pass_purchased`.
- Los datos del perfil se guardan con `UpdateAsync` transform-only (sin `SetAsync`), key `Player_<UserId>`.

## Fuera de alcance en v1 (explícito)

Estas features son **v2** y no se implementan ni se prometen en este vertical:

- **cebos pagos** e ítems consumibles pagos.
- **ProcessReceipt** / recibos de Dev Products / ledger de compras (`PurchaseId`, `processedPurchases`).
- **PolicyService** y controles de cumplimiento para ítems aleatorios pagos.
- **odds** / probabilidades declaradas para cajas o sorteos pagos.
- **LogEconomyEvent** y eventos de economía de Roblox (v1 solo usa eventos custom de captura y pass).
- Cualquier moneda gastable o conversión de kg a premios.
