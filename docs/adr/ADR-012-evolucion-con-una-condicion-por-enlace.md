# ADR-012: Cada enlace de evolución guarda una sola condición

## Contexto

El detalle muestra la cadena de evolución y lo que hace falta para pasar de una
especie a la siguiente (RF-DET-04). PokeAPI describe cada paso con una lista de
condiciones alternativas: Leafeon, por ejemplo, trae ocho (varias por
nivel y otras con la Piedra Hoja). Una condición puede combinar varias
cosas a la vez, como amistad y hora del día (Espeon).

## Problema

¿Cómo guardar y mostrar una cadena que se ramifica, con condiciones que son una
lista, sin que la pantalla sea ilegible?

## Opciones consideradas

- **Guardar todas las condiciones de cada paso** en una tabla aparte: es fiel
  a PokeAPI, pero la pantalla tendría que explicar ocho maneras de evolucionar a
  una misma especie.
- **Guardar solo el texto ya redactado:** simple, pero no se traduce ni se puede
  consultar.
- **Una fila por especie evolucionada, con la mejor condición.**

## Decisión

La tercera opción. La tabla `evolution` tiene una fila por especie evolucionada
(`to_species_id` es la clave primaria) y apunta a su origen con
`from_species_id`.

- Una especie solo tiene un padre, así que una cadena ramificada (Eevee) son
  varias filas con el mismo origen. El árbol se arma al leer
  (`buildEvolutionTree`); las ramas salen ordenadas por número de Pokédex.
- Entre varias condiciones se elige una por prioridad: objeto, intercambio,
  nivel, amistad y hora, en ese orden. Las columnas de esa fila (nivel,
  amistad, hora, objeto) pueden sumarse: amistad y hora van juntas.
- El disparador (`level-up`, `use-item`, `trade`) se guarda aparte. Sin ninguna
  condición, el enlace queda como `unclassified`, y la pantalla lo presenta como
  condición especial.
- El nombre del objeto se guarda en español e inglés. Sin nombre en inglés, se
  usa el slug.
- Las especies de la cadena se escriben junto con la especie que se abrió, aunque
  todavía no estén en el catálogo local (`evolution_chain_id` las marca). Un
  enlace a una especie desconocida se ignora al armar el árbol.
- Se reescribe en cada refresco del detalle, en la misma transacción. Las dos
  claves foráneas hacia `pokemon` borran en cascada.

## Consecuencias

- La pantalla explica una sola manera de evolucionar. Gana la que mejor se
  puede explicar; las alternativas de PokeAPI se pierden (Leafeon se muestra
  con la Piedra Hoja, y las variantes por nivel no se enseñan). La app tampoco
  lee condiciones de lugar.
- Si PokeAPI cambia una condición, el enlace se corrige en el siguiente refresco
  de esa especie.
- Agregar otra condición sería una columna nueva con migración, o cambiar a una
  tabla de condiciones.
- La cadena de una especie solo está en la base después de abrir su detalle
  una vez con conexión.
