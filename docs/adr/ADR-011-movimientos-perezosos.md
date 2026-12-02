# ADR-011: Movimientos descargados al pedirlos, con 30 s de espera y sin claves foráneas hacia otras tablas

## Contexto

La lista de movimientos de un Pokémon es, con mucha diferencia, la respuesta más
pesada de PokeAPI: muchas filas por especie, en varios juegos y cuatro
métodos de aprendizaje (nivel, huevo, tutor y máquina). Pedirla para cada
Pokémon al sincronizar el catálogo gastaría la cuota de 100 llamadas por hora.

## Problema

¿Cuándo se descargan los movimientos, cuánto se espera la respuesta y cómo se
guardan sin atarlos a datos que pueden llegar después?

## Opciones consideradas

- **Descargarlos con el detalle:** una sola llamada menos, pero hace más lenta
  la apertura de todos los detalles, aunque nadie mire los movimientos.
- **Descargarlos todos en segundo plano:** más de mil llamadas, imposible con
  100 por hora.
- **Descargarlos al llegar a la sección de movimientos, de a un Pokémon.**
- **Claves foráneas hacia `pokemon`, `type` y `version_group`:** integridad
  completa, pero obliga a que esas tablas lleguen antes.

## Decisión

La tercera opción y, para el guardado, sin claves foráneas hacia esas tablas.

- **Perezosos:** `movesRefreshProvider` solo se observa cuando la sección se
  construye, así que la descarga empieza al llegar a ella y no al abrir el
  detalle.
- **Una vez por sesión:** `MovesSync` recuerda qué ids ya comprobó. La primera
  vez que se piden, y una vez más en cada sesión, se vuelve a descargar para
  restaurar lo alterado (OF-19). Un fallo no marca el id, así que se reintenta.
- **Espera de 30 segundos,** el doble que el resto (`movesRequestTimeout`),
  por el tamaño de la respuesta. Sigue pasando por `ApiGate`.
- **Una transacción por Pokémon:** si la respuesta trae movimientos, se borran
  los del Pokémon y se escriben los nuevos; una respuesta vacía no borra lo
  guardado. La marca `moves:<id>` va en la misma transacción.
- **Formas:** una forma sin movimientos propios (Gigamax, por ejemplo) usa los
  de su especie base, y se descargan también.
- **Sin clave foránea entre `pokemon_move` y las demás tablas** salvo hacia
  `move`:
  - `pokemon_move.pokemon_id` guarda el id de una especie o el de una forma, y
    una clave foránea solo apunta a una tabla.
  - `move.type_id` y `version_group_id` pueden llegar antes que la referencia
    (ADR-009), y hay grupos de versión que la referencia no conoce (los
    exclusivos de Japón); esos simplemente no se muestran.
  - La referencia se reescribe con borrado, y una clave foránea lo impediría.
- La clave primaria de `pokemon_move` va en el orden (Pokémon, versión, método,
  nivel, movimiento), así que la lista se filtra y sale ordenada sin índice
  aparte.

## Consecuencias

- Abrir un detalle sigue costando una llamada; los movimientos suman otra la
  primera vez que se llega a esa sección.
- Sin conexión solo se ven los movimientos de los Pokémon cuya sección se abrió
  antes con red. Los demás muestran «descargando» o el motivo del fallo.
- Sin claves foráneas, la base no impide una fila huérfana. La app lo tolera:
  un movimiento sin tipo conocido se muestra sin el chip del tipo, y un grupo
  de versión sin referencia no se ofrece.
- Los movimientos de una especie que desaparezca de PokeAPI no se borran.
