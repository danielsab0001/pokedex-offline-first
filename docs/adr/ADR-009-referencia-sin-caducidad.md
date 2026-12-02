# ADR-009: La referencia se pide completa en cada disparo y no caduca

## Contexto

Hay datos que no pertenecen a ningún Pokémon: la tabla de eficacias entre tipos
(para las debilidades), los tipos y los grupos de versión (los juegos). Son
pocos datos, casi nunca cambian, y el detalle los necesita incluso sin conexión.
El enunciado pide que lo alterado en la base se restaure desde PokeAPI.

## Problema

¿Cómo mantener esos datos sin cursor, sin llamadas de más y sin que una
respuesta mala los borre?

## Opciones consideradas

- **Descargarlos una sola vez y no volver a tocarlos:** la más barata, pero un
  dato alterado en local nunca se restauraría (OF-19).
- **Una fecha de caducidad (por ejemplo, 24 horas) y volver a pedirlos solo
  entonces:** exige guardar y comparar fechas, y deja datos alterados sin
  restaurar hasta que caduquen.
- **Pedirlos completos junto con cada sincronización del catálogo y
  reemplazarlos:** una llamada más por disparo y ningún estado que mantener.

## Decisión

La tercera opción: la referencia no caduca, porque se vuelve a pedir en cada
disparo.

- `CatalogSync.syncNow` llama a `ReferenceSync.syncNow` después del catálogo.
  Es una sola consulta, sin cursor, y su recurso en `sync_metadata` es
  `reference_data`.
- Se escribe en **una transacción**: los tipos con «insertar o actualizar», y
  `type_efficacy` y `version_group` borrándolos y escribiéndolos de nuevo. La
  marca de éxito va en la misma transacción.
- Si falta alguna de las tres partes (tipos, eficacias o grupos de versión), la
  respuesta se considera inválida y no se guarda nada. Un fallo, o una respuesta
  vacía, conserva lo que ya había (OF-04).
- Solo se piden los tipos con id hasta 18. Un disparo de
  fondo con pausa por 429 o sin presupuesto no hace nada y no marca error.
- `type` se comparte con el catálogo, así que no se borra nunca: borrarlo
  fallaría por las filas de `pokemon_type` que lo usan.

## Consecuencias

- Una instalación limpia gasta unas 12 llamadas (11 del catálogo y 1 de la
  referencia), y cada disparo posterior gasta 2.
- Un dato alterado de la referencia se restaura en el siguiente disparo, que
  como mucho tarda 15 minutos con la app abierta.
- Se pide siempre completa aunque no haya cambiado. Es poco dato y una llamada,
  y a cambio no hay fechas que comparar.
- `version_group` y `type_efficacy` se reescriben con borrado, y por eso las
  tablas que apuntan a ellos no llevan clave foránea (ADR-011).
- El detalle muestra debilidades solo si la referencia ya llegó; mientras no,
  esa sección no aparece.
