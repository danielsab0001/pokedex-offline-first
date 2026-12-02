# ADR-010: Guardar solo las formas que se pueden elegir

## Contexto

Una especie puede tener muchas formas en PokeAPI: regionales, Mega, Gigamax,
cambios estéticos (gorras, cosplays) y formas Tótem. El detalle permite elegir
una forma y ver sus tipos y estadísticas (RF-DET-08). La imagen de cada forma se
pide por el id del Pokémon en PokeAPI (por ejemplo 10100), no por el de la
especie.

## Problema

¿Qué formas se guardan, dónde, y cómo se evita llenar la base de formas que se
ven idénticas a la base?

## Opciones consideradas

- **Guardar todas las formas:** completo, pero el selector mostraría opciones que
  no se distinguen en nada de lo que se enseña.
- **Mostrar solo las que PokeAPI marca por nombre (regionales, Mega, Gigamax):**
  se pierden formas útiles que cambian tipos o estadísticas sin ese sufijo.
- **Filtrar por lo que se puede ver:** quedarse con las regionales, Mega y
  Gigamax, y con cualquier otra que cambie los tipos o las estadísticas.

## Decisión

La tercera opción, aplicada al descargar el detalle (`selectableForms`).

- La clase de forma sale del final del slug (`-mega`, `-mega-x`, `-gmax`,
  `-alola`, `-galar`, `-hisui`, `-paldea`…). Esas se guardan siempre.
- Una forma de otra clase solo se guarda si su **firma** difiere de la base: los
  tipos por posición y las estadísticas por id. Dos formas con la misma firma no
  se distinguen en nada de lo que se muestra.
- Las formas Tótem (`-totem`) quedan fuera siempre.
- La forma base no se duplica: vive en las tablas de la especie. Las formas
  van en `pokemon_variant` (con su id de PokeAPI), `pokemon_variant_type` y
  `pokemon_variant_stat`.
- En cada refresco del detalle las formas de la especie se borran y se
  escriben de nuevo en la misma transacción. Sus tipos y estadísticas caen en
  cascada. Un índice (`idx_variant_species`) sirve para leerlas.

## Consecuencias

- El selector solo ofrece formas distintas entre sí.
- Una forma estética que PokeAPI cambie después a otros tipos o estadísticas
  aparecerá sola en el siguiente refresco.
- Una forma que cambie algo que no se muestra (una habilidad, por ejemplo) se
  descarta. Si el detalle mostrara ese dato, habría que ampliar la firma.
- Las formas llegan con el detalle, así que no están disponibles sin conexión
  hasta que se abra el Pokémon una vez con red.
- Como una forma tiene su propio id, también puede tener movimientos propios, y
  eso afecta al diseño de ADR-011.
