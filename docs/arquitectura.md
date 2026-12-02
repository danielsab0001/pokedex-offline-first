# Arquitectura de la solución

Todos los diagramas están escritos en Mermaid, que GitHub dibuja directamente.
Reflejan el código de este repositorio (esquema de la base en la versión 7), y
deben actualizarse si el código cambia.

| Requisito del enunciado | Dónde está |
|---|---|
| ENT-06: diagrama de arquitectura de la solución implementada | [1. Arquitectura general](#1-arquitectura-general) |
| ENT-07: modelo de datos local implementado | [5. Modelo de datos local](#5-modelo-de-datos-local) |
| ENT-08: flujo de sincronización implementado | [4. Sincronización](#4-sincronización) |
| ENT-10: decisiones de arquitectura (ADR) | [`docs/adr/`](adr/) |

1. [Arquitectura general](#1-arquitectura-general)
2. [Estructura del proyecto](#2-estructura-del-proyecto)
3. [Flujo online y offline](#3-flujo-online-y-offline)
4. [Sincronización](#4-sincronización)
5. [Modelo de datos local](#5-modelo-de-datos-local)
6. [Cómo se calcula el indicador de conectividad](#6-cómo-se-calcula-el-indicador-de-conectividad)
7. [Trivia sin conexión](#7-trivia-sin-conexión)
8. [Herramientas de depuración](#8-herramientas-de-depuración)

## 1. Arquitectura general

La pantalla solo **lee** de la base de datos local. La red solo **escribe** en
ella. Las flechas punteadas indican qué clase implementa cada contrato.

```mermaid
flowchart TB
  subgraph appLayer["app/ (composición)"]
    boot["app.dart: arranque tras el primer cuadro"]
    di["di/providers.dart"]
    triggers["ReconnectTrigger y PeriodicSyncTrigger"]
  end

  subgraph presentationLayer["Presentation (una carpeta por funcionalidad)"]
    catalog["Catálogo: CatalogPage"]
    detail["Detalle: DetailPage y tarjeta para compartir"]
    favorites["Favoritos: FavoritesPage"]
    trivia["Trivia: TriviaHomePage y TriviaPlayPage"]
    chip["Indicador: ConnectivityChip"]
    debugUi["Depuración: DebugToolsPage (solo en debug)"]
  end

  subgraph domainLayer["Domain"]
    contracts["Contratos: PokemonRepository, PokemonDetailRepository, FavoritesRepository, TriviaRepository, ConnectivityRepository, CatalogFiltersRepository, DebugToolsRepository"]
    rules["Reglas puras: tabla de tipos, árbol de evolución, juego y logros de la trivia"]
  end

  subgraph dataLayer["Data"]
    repos["Implementaciones de los repositorios"]
    subgraph syncs["Sincronización"]
      catalogSync["CatalogSync"]
      referenceSync["ReferenceSync"]
      detailSync["PokemonDetailSync"]
      movesSync["MovesSync"]
    end
    remote["PokemonRemoteDataSource y DTO"]
    locals["Fuentes de datos locales"]
    spriteCheck["CacheSpriteAvailability"]
    network["NetworkMonitor"]
    debugData["SimulatingHttpClient, LoggingHttpClient y DebugToolsRepositoryImpl"]
  end

  subgraph infra["core/ y servicios externos"]
    gate["ApiGate: reintentos, pausa por 429 y presupuesto"]
    health["ServiceHealth"]
    db[("SQLite con Drift: 23 tablas")]
    api["PokeAPI GraphQL"]
    sprites["Sprites de PokeAPI y caché de disco"]
    plugin["connectivity_plus"]
  end

  catalog --> contracts
  detail --> contracts
  favorites --> contracts
  trivia --> contracts
  chip --> contracts
  debugUi --> contracts
  repos -.->|implementa| contracts

  repos -->|"lee y observa"| locals
  repos -->|"refresh"| syncs
  syncs -->|"toda llamada pasa por"| gate
  gate -->|"llama"| remote
  syncs -->|"guardan en transacción"| locals
  locals --> db
  gate -->|"pausa y registro de llamadas"| db
  remote --> api
  remote -->|"informa éxito o fallo"| health
  network --> plugin
  spriteCheck --> sprites
  debugData -.->|"se interpone antes de llegar a la red"| api

  di -.->|"crea e inyecta"| dataLayer
  boot --> catalogSync
  triggers -->|"al volver la red y cada 15 minutos"| catalogSync
```

Por dónde sale una llamada a PokeAPI. Los dos pasos marcados «solo debug» se
añaden únicamente cuando `debugToolsEnabled` es verdadero. La simulación queda
antes del contador, así que una caída simulada no gasta cuota.

```mermaid
flowchart LR
  syncs["CatalogSync, ReferenceSync, PokemonDetailSync y MovesSync"] --> gate["ApiGate.run: pausa por 429, presupuesto y reintentos"]
  gate --> remote["PokemonRemoteDataSource: espera máxima y traducción de errores"]
  remote --> gql["GraphQLClient sin caché"]
  gql --> log["LoggingHttpClient (solo debug)"]
  log --> sim["SimulatingHttpClient (solo debug)"]
  sim --> count["CountingHttpClient: anota la llamada en api_call"]
  count --> http["http.Client"]
  http --> api["PokeAPI"]
  remote -->|"éxito o fallo"| health["ServiceHealth"]
  gate -.->|"lee"| budget["CallBudget y ApiCallLog"]
  gate -.->|"lee y guarda retry_at"| meta["sync_metadata, fila api_gate"]
```

Las imágenes no pasan por GraphQL ni por `ApiGate`: se descargan de los sprites
de PokeAPI con `cached_network_image` y se guardan en una caché de disco
(`spriteCache`, hasta 1100 archivos y 90 días sin usarse). La trivia comprueba
esa misma caché para saber qué imágenes tiene disponibles (sección 7).

Reglas que se cumplen:

- Presentation no importa la capa data ni `drift`, `graphql` o `core/database`.
  Un test automático lo comprueba (`test/architecture/layer_dependencies_test.dart`).
- Domain no importa Flutter ni infraestructura.
- Solo `app/` y `features/debug_tools/` conocen las herramientas de depuración.
  Otro test lo comprueba (`test/architecture/debug_tools_isolation_test.dart`).
- Las cuatro clases que llaman a PokeAPI reciben el `ApiGate` y lo usan en cada
  llamada (ADR-006).
- Limitación: el test de capas solo ve imports directos. Presentation llega a
  data a través de `app/di`, y eso no lo detecta.

## 2. Estructura del proyecto

```
lib/
├── main.dart
├── app/                               arranque y composición
│   ├── app.dart                       lanza la sincronización tras el primer cuadro
│   ├── di/providers.dart              único lugar que conoce las implementaciones
│   ├── router/                        app_router.dart (rutas) y app_shell.dart (pestañas)
│   ├── sync/                          reconnect_trigger.dart y periodic_sync_trigger.dart
│   └── theme/app_theme.dart           tema claro y oscuro
├── core/                              solo infraestructura compartida
│   ├── database/                      app_database.dart (esquema 7 y migraciones),
│   │                                  tables.dart (+ .g.dart generado)
│   ├── debug/debug_flags.dart         debugToolsEnabled
│   ├── error/failure.dart             tipos de error propios
│   ├── images/sprite_cache.dart       caché de disco de los sprites
│   ├── live_value.dart                valor observable simple
│   ├── localization/                  nombre en español con respaldo al inglés
│   ├── network/                       graphql_client, service_health,
│   │                                  counting_http_client, json_readers
│   ├── preferences/                   preferencias del usuario (user_preference)
│   ├── sync/                          api_gate, call_budget, api_call_log, single_flight,
│   │                                  sync_runner, sync_status, sync_error_kind,
│   │                                  sync_metadata_local_data_source
│   └── widgets/                       state_message.dart, titled_section.dart
├── features/
│   ├── pokemon/
│   │   ├── presentation/
│   │   │   ├── catalog/               página, barra de herramientas, hoja de filtros,
│   │   │   │                          estado y providers
│   │   │   ├── detail/                página, cabecera y secciones (datos, estadísticas,
│   │   │   │                          habilidades, formas, evoluciones, tipos, juegos,
│   │   │   │                          movimientos), avisos y botón de compartir
│   │   │   ├── card/                  tarjeta para compartir como imagen
│   │   │   └── widgets/               tarjeta, chip de tipo, imágenes y animación hero
│   │   ├── domain/                    pokemon, pokemon_detail, evolution_tree,
│   │   │                              type_matchups, moves, catalog_filters y los
│   │   │                              contratos de repositorio
│   │   └── data/                      sincronización (catalog_sync, reference_sync,
│   │                                  pokemon_detail_sync, moves_sync), fuentes local
│   │                                  y remota, DTO, consultas GraphQL,
│   │                                  evolution_link_reader y los repositorios
│   ├── connectivity/
│   │   ├── presentation/              chip, hoja de detalles, barra con indicador, providers
│   │   ├── domain/                    modelos, resolver, connectivity_repository
│   │   └── data/                      network_monitor, connectivity_repository_impl
│   ├── favorites/
│   │   ├── presentation/              botón del corazón, pantalla y providers
│   │   ├── domain/                    favorites_repository
│   │   └── data/                      fuente local y repositorio
│   ├── trivia/
│   │   ├── presentation/              inicio, partida, resultado, silueta, logros, sesión
│   │   ├── domain/                    juego, preguntas, puntaje, logros, configuración
│   │   └── data/                      fuente local, disponibilidad de sprites, repositorio
│   └── debug_tools/                   solo existe con debugToolsEnabled
│       ├── presentation/              DebugToolsPage y providers
│       ├── domain/                    ApiSimulation y contrato del repositorio
│       └── data/                      SimulatingHttpClient, LoggingHttpClient
│                                      y el repositorio de depuración
└── l10n/                              app_es.arb y app_en.arb (+ localizaciones generadas)

test/                                  refleja la estructura de lib/; además:
│                                      architecture/ (reglas de capas), support/ (dobles de
│                                      prueba y datos de ejemplo) y generated_migrations/
drift_schemas/                         esquema de cada versión (1 a 7), para probar migraciones
docs/                                  ADR, esta arquitectura y las evidencias
```

## 3. Flujo online y offline

La interfaz aparece de inmediato y lee de la base. La sincronización trabaja
aparte, y la pantalla se entera de los cambios porque observa la base.

```mermaid
flowchart TD
  start(["Se abre la app"]) --> ui["Se muestra la interfaz de inmediato"]
  ui --> read["El catálogo observa la base local"]
  read --> hasData{"¿Hay datos locales?"}
  hasData -->|"Sí"| list["Lista con los datos guardados"]
  hasData -->|"No"| empty["Carga, o error con Reintentar"]

  ui --> boot["Tras el primer cuadro: CatalogSync.start y arranque de los disparadores"]
  boot --> orphan["Un syncing huérfano pasa a interrupted"]
  orphan --> complete{"¿Índice completo?"}
  complete -->|"No"| resume["Continúa desde el cursor guardado"]
  complete -->|"Sí"| verify["Revisa una página"]
  resume --> gate
  verify --> gate{"ApiGate: ¿hay pausa por 429 o se acabó el presupuesto?"}
  gate -->|"Sí, en segundo plano"| skip["No llama: los datos locales quedan intactos"]
  gate -->|"Sí, pedido por el usuario"| gateFail["Se registra el fallo en sync_metadata"]
  gate -->|"No"| ask["Pide una página a PokeAPI"]

  ask --> health["ServiceHealth guarda si respondió o falló"]
  health --> indicator["El indicador se actualiza"]
  ask --> valid{"¿Respuesta válida?"}
  valid -->|"Sí"| save["Guarda en una transacción"]
  save --> emit["La base avisa del cambio"]
  emit --> list
  save --> reference["Después, ReferenceSync pide la referencia completa"]
  valid -->|"No"| failed["Registra el fallo en sync_metadata"]
  gateFail --> keep
  failed --> keep["Los datos locales quedan intactos"]

  back(["Vuelve la red tras un corte"]) --> reset["ReconnectTrigger olvida el estado de la API"]
  reset --> gate
  tick(["Pasan 15 minutos con red"]) --> gate
```

Sin conexión la app sigue igual: la lista sale de la base y las imágenes ya
guardadas salen de la caché de disco. Lo único que falla es la petición a la
API, y su fallo se registra sin afectar a los datos. Lo mismo vale para el resto
de pantallas:

- **Detalle:** un Pokémon que ya se abrió antes se muestra completo desde la
  base. Uno que nunca se abrió muestra lo que trae el catálogo (nombre, tipos y
  estadísticas) y un aviso en el lugar de las habilidades y los datos que
  faltan. Si la especie ni siquiera está en el catálogo, la pantalla dice que no
  está disponible.
- **Debilidades y juegos:** se leen de la base y su sección no aparece mientras
  no haya nada guardado. Se llenan solas cuando llegan los datos.
- **Movimientos:** muestran «descargando» o el motivo por el que la descarga
  falló, y una vez guardados salen de la base.
- **Favoritos y trivia:** no necesitan la red (sección 7).

## 4. Sincronización

Hay cuatro tipos de sincronización: catálogo, referencia, detalle de una especie
y movimientos. Todas guardan en la base (la pantalla solo observa la base) y
todas pasan por `ApiGate`.

### 4.1 Quién dispara qué

| Disparador | Qué corre | Prioridad | Llamadas |
|---|---|---|---|
| Abrir la app (tras el primer cuadro) | `CatalogSync.start`: el índice si está incompleto, o una página de verificación; después la referencia | Fondo (el índice, usuario) | 12 en una instalación limpia; después 2 |
| Volver la red | Lo mismo que al abrir, tras olvidar el estado de la API | Fondo | 2 |
| Cada 15 minutos con red | Lo mismo. Con el servicio caído, a los 30 s, 1, 2 y 4 min y luego cada 5 | Fondo | 2 |
| «Sincronizar ahora» y «Reintentar» | `CatalogSync.syncNow` | Usuario | 2 |
| Abrir el detalle de un Pokémon | `PokemonDetailSync.refresh` | Usuario | 1 |
| Llegar a la sección de movimientos | `MovesSync.refresh` | Usuario | 1 (2 si es una forma sin movimientos propios) |
| Herramientas de depuración | `CatalogSync.verifyAll` o `PokemonDetailSync.refresh` | Usuario | Hasta 11 por ronda, o 1 |

El índice se descarga con prioridad de usuario aunque lo lance el arranque,
porque sin él no hay nada que mostrar. Las verificaciones de fondo, en cambio,
se frenan a las 80 llamadas por hora (ADR-006) y no hacen nada si hay una pausa
por 429.

### 4.2 Una página del catálogo, paso a paso

```mermaid
sequenceDiagram
  participant S as CatalogSync
  participant G as ApiGate
  participant R as PokemonRemoteDataSource
  participant A as PokeAPI
  participant H as ServiceHealth
  participant L as PokemonLocalDataSource
  participant D as SQLite

  S->>S: SyncRunner marca el recurso como syncing
  S->>G: run(fetchCatalogPage, prioridad)
  G->>D: ¿pausa por 429? ¿presupuesto de la hora?
  alt hay pausa o no hay presupuesto
    G-->>S: RateLimitFailure o BudgetExhaustedFailure
    S->>S: marca failed, el cursor no cambia
  else puede llamar
    G->>R: fetchCatalogPage con el cursor guardado
    R->>A: consulta GraphQL con límite de 15 segundos
    alt respuesta válida
      A-->>R: página y total de especies
      R->>H: reportSuccess
      R-->>S: página validada
      S->>L: savePage con el cursor siguiente
      L->>D: inicia la transacción
      L->>D: actualiza los tipos
      L->>D: actualiza el Pokémon y reemplaza sus tipos y estadísticas
      L->>D: guarda cursor, total y fecha en sync_metadata
      L->>D: confirma la transacción
      S->>S: al terminar el recurso, lo marca completed
    else fallo
      A-->>R: error, tiempo agotado o respuesta inválida
      R->>H: reportFailure
      R-->>G: Failure
      G-->>S: reintenta si fue tiempo agotado o 5xx, y si no, lo devuelve
      S->>S: marca failed y suma uno al contador, el cursor no cambia
    end
  end
```

### 4.3 Qué decide `ApiGate` en cada llamada

```mermaid
flowchart TD
  call["Llega una llamada con su prioridad"] --> cooldown{"¿Hay una pausa por 429 vigente en sync_metadata?"}
  cooldown -->|"Sí"| blocked1["Falla con RateLimitFailure, sin llamar"]
  cooldown -->|"No"| budget{"¿Se llegó al límite de la hora? Fondo: 80. Usuario: 100"}
  budget -->|"Sí"| blocked2["Falla con BudgetExhaustedFailure, sin llamar"]
  budget -->|"No"| run["Hace la llamada"]
  run --> result{"Resultado"}
  result -->|"Éxito"| ok["Devuelve la respuesta"]
  result -->|"429"| setCooldown["Guarda retry_at: lo que diga el servidor, o 15 minutos. Falla"]
  result -->|"Tiempo agotado o 5xx"| more{"¿Va por debajo del intento 4?"}
  more -->|"Sí"| wait["Espera 2, 4 u 8 s, con variación al azar"]
  wait --> cooldown
  more -->|"No"| fail["Falla con el último error"]
  result -->|"Sin red, error de GraphQL, respuesta inválida u otro HTTP"| fail
```

### 4.4 La referencia (tipos, eficacias y juegos)

Se pide completa, con una sola llamada, después de cada sincronización del
catálogo. No tiene cursor ni caducidad (ADR-009).

```mermaid
sequenceDiagram
  participant C as CatalogSync
  participant S as ReferenceSync
  participant G as ApiGate
  participant R as PokemonRemoteDataSource
  participant L as ReferenceLocalDataSource
  participant D as SQLite

  C->>S: syncNow con la misma prioridad
  alt de fondo y con pausa o sin presupuesto
    S-->>C: no hace nada y no marca error
  else puede llamar
    S->>S: SyncRunner marca reference_data como syncing
    S->>G: run(fetchReferenceData)
    G->>R: fetchReferenceData
    R-->>S: tipos, eficacias y grupos de versión
    Note over R,S: si llega alguno vacío es una respuesta inválida y no se guarda nada
    S->>L: saveReference
    L->>D: inicia la transacción
    L->>D: actualiza los tipos
    L->>D: borra y vuelve a escribir type_efficacy y version_group
    L->>D: marca el éxito en sync_metadata
    L->>D: confirma la transacción
    S->>S: marca reference_data como completed
  end
```

### 4.5 El detalle de un Pokémon

Una comprobación por apertura de la pantalla. La pantalla no muestra la
respuesta: observa la base, y la respuesta solo la escribe.

```mermaid
sequenceDiagram
  participant P as DetailPage
  participant X as detailRefreshProvider
  participant S as PokemonDetailSync
  participant G as ApiGate
  participant R as PokemonRemoteDataSource
  participant L as PokemonLocalDataSource
  participant D as SQLite

  P->>D: observa watchDetail(id) y muestra lo guardado, si hay algo
  P->>X: al abrirse pide una comprobación
  X->>S: refresh(id), una sola a la vez por especie
  S->>G: run(fetchDetail, prioridad de usuario)
  G->>R: fetchDetail(id)
  alt respuesta válida
    R-->>S: especie, formas, evolución, juegos, habilidades y grupos huevo
    S->>L: saveDetail
    L->>D: una sola transacción con todo lo siguiente
    Note over L,D: núcleo de la especie, tamaño y fecha, habilidades, grupos huevo, formas, cadena de evolución y juegos
    D-->>P: la base avisa y la pantalla se redibuja
  else fallo o la especie no existe
    R-->>S: Failure
    S-->>X: tipo de error
    X-->>P: aviso en la pantalla, y lo guardado se conserva
  end
```

Esta sincronización no deja fila en `sync_metadata`: su marca de vigencia es
`pokemon.detail_synced_at`. Como reescribe el núcleo de la especie (nombre,
tipos y estadísticas), también restaura lo que se haya alterado a mano (OF-19).

### 4.6 Los movimientos

La descarga empieza al llegar a la sección de movimientos, no al abrir el
detalle: es la respuesta más pesada, y por eso tiene 30 segundos de espera
(ADR-011).

```mermaid
sequenceDiagram
  participant P as Sección de movimientos
  participant S as MovesSync
  participant G as ApiGate
  participant R as PokemonRemoteDataSource
  participant L as MovesLocalDataSource
  participant D as SQLite

  P->>D: observa las versiones y los movimientos del Pokémon o forma
  P->>S: refresh(pokemonId, speciesId) al construirse la sección
  alt el id ya se comprobó en esta sesión
    S-->>P: no sale a la red
  else primera vez, o sesión nueva
    S->>G: run(fetchMoves)
    G->>R: fetchMoves con límite de 30 segundos
    R-->>S: movimientos validados
    S->>L: saveMoves
    L->>D: inicia la transacción
    L->>D: si la respuesta trae movimientos, borra los del Pokémon y escribe los nuevos
    L->>D: marca moves:id en sync_metadata y confirma
    S->>S: marca el id como comprobado
    opt es una forma sin movimientos propios
      S->>G: repite todo para la especie base
    end
  end
```

Un fallo no marca el id como comprobado, así que la siguiente vez se reintenta.
Una respuesta sin movimientos no borra los que ya estaban.

### 4.7 Estados de un recurso en `sync_metadata`

```mermaid
stateDiagram-v2
  direction LR
  [*] --> syncing: primera vez
  syncing --> completed: sin errores
  syncing --> failed: un Failure
  syncing --> interrupted: app cerrada
  completed --> syncing: nueva sync
  failed --> syncing: reintento
  interrupted --> syncing: app abierta
```

El cursor solo avanza cuando la página se guardó, dentro de la misma
transacción. Por eso `failed` e `interrupted` conservan el progreso, y la
siguiente sincronización continúa donde quedó.

Qué fila escribe cada sincronización:

| `resource_key` | Quién la escribe | Qué guarda |
|---|---|---|
| `catalog_index` | `CatalogSync` | Estado, cursor de la descarga y total de especies |
| `catalog_verify` | `CatalogSync` | Estado y cursor de la verificación (vuelve a 0 al dar la vuelta) |
| `reference_data` | `ReferenceSync` | Estado y fecha del último éxito |
| `moves:<id>` | `MovesLocalDataSource` | Solo la fecha del último éxito, una fila por Pokémon o forma |
| `api_gate` | `ApiGate` | Solo `retry_at`: la pausa por 429 |

Ninguna de estas sincronizaciones escribe en `favorite`, `user_preference` ni
en las tablas de la trivia. Una prueba lo comprueba para favoritos y
preferencias en siete casos, entre ellos el refresco del detalle, un fallo de
red y un límite de peticiones (`test/features/pokemon/user_data_untouched_test.dart`).

## 5. Modelo de datos local

SQLite con Drift, una sola base (`AppDatabase`), versión 7 del esquema, 23
tablas. Primero la vista completa, solo con las relaciones. La línea continua es
una clave foránea; la punteada es una referencia por número, **sin** clave
foránea, a propósito.

```mermaid
erDiagram
  POKEMON ||--o{ POKEMON_TYPE : tiene
  TYPE ||--o{ POKEMON_TYPE : clasifica
  POKEMON ||--o{ POKEMON_STAT : tiene
  POKEMON ||--o{ POKEMON_ABILITY : tiene
  ABILITY ||--o{ POKEMON_ABILITY : describe
  POKEMON ||--o{ POKEMON_EGG_GROUP : tiene
  EGG_GROUP ||--o{ POKEMON_EGG_GROUP : agrupa
  POKEMON ||--o{ POKEMON_VARIANT : "tiene formas"
  POKEMON_VARIANT ||--o{ POKEMON_VARIANT_TYPE : tiene
  TYPE ||--o{ POKEMON_VARIANT_TYPE : clasifica
  POKEMON_VARIANT ||--o{ POKEMON_VARIANT_STAT : tiene
  POKEMON ||--o| EVOLUTION : "destino (to)"
  POKEMON ||--o{ EVOLUTION : "origen (from)"
  POKEMON ||--o{ POKEMON_GAME : "aparece en"
  TYPE ||--o{ TYPE_EFFICACY : ataca
  TYPE ||--o{ TYPE_EFFICACY : defiende
  MOVE ||--o{ POKEMON_MOVE : "se aprende"
  TRIVIA_RESULT ||--o{ TRIVIA_ANSWER : contiene
  POKEMON ||--o{ TRIVIA_ANSWER : "se pregunta"

  POKEMON ||..o{ POKEMON_MOVE : "sin FK"
  POKEMON_VARIANT ||..o{ POKEMON_MOVE : "sin FK"
  VERSION_GROUP ||..o{ POKEMON_MOVE : "sin FK"
  VERSION_GROUP ||..o{ POKEMON_GAME : "sin FK"
  TYPE ||..o{ MOVE : "sin FK"
  POKEMON ||..o| FAVORITE : "sin FK"

  USER_PREFERENCE
  SYNC_METADATA
  API_CALL
```

Los tres bloques sueltos (`USER_PREFERENCE`, `SYNC_METADATA` y `API_CALL`) no se
relacionan con ninguna tabla.

### 5.1 Catálogo y detalle de la especie

```mermaid
erDiagram
  POKEMON ||--o{ POKEMON_TYPE : tiene
  TYPE ||--o{ POKEMON_TYPE : clasifica
  POKEMON ||--o{ POKEMON_STAT : tiene
  POKEMON ||--o{ POKEMON_ABILITY : tiene
  ABILITY ||--o{ POKEMON_ABILITY : describe
  POKEMON ||--o{ POKEMON_EGG_GROUP : tiene
  EGG_GROUP ||--o{ POKEMON_EGG_GROUP : agrupa

  POKEMON {
    int id PK "Número de la Pokédex nacional"
    string name_en
    string name_es "Puede faltar"
    int generation_id
    int base_stat_total "Copia para ordenar; puede faltar"
    int height "Decímetros; llega con el detalle"
    int weight "Hectogramos; llega con el detalle"
    datetime detail_synced_at "Cuándo se abrió el detalle por última vez"
    int evolution_chain_id "Llega con el detalle"
    datetime synced_at
  }
  TYPE {
    int id PK
    string slug
  }
  POKEMON_TYPE {
    int pokemon_id PK, FK
    int slot PK
    int type_id FK
  }
  POKEMON_STAT {
    int pokemon_id PK, FK
    int stat_id PK
    int base_stat
  }
  ABILITY {
    int id PK
    string slug
    string name_en
    string name_es "Puede faltar"
    string effect_en "Puede faltar"
    string effect_es "Texto descriptivo; puede faltar"
  }
  POKEMON_ABILITY {
    int pokemon_id PK, FK
    int slot PK
    int ability_id FK
    bool is_hidden
  }
  EGG_GROUP {
    int id PK
    string slug
  }
  POKEMON_EGG_GROUP {
    int pokemon_id PK, FK
    int egg_group_id PK, FK
  }
```

### 5.2 Formas, evolución y juegos

```mermaid
erDiagram
  POKEMON ||--o{ POKEMON_VARIANT : "tiene formas"
  POKEMON_VARIANT ||--o{ POKEMON_VARIANT_TYPE : tiene
  TYPE ||--o{ POKEMON_VARIANT_TYPE : clasifica
  POKEMON_VARIANT ||--o{ POKEMON_VARIANT_STAT : tiene
  POKEMON ||--o| EVOLUTION : "destino (to)"
  POKEMON ||--o{ EVOLUTION : "origen (from)"
  POKEMON ||--o{ POKEMON_GAME : "aparece en"

  POKEMON_VARIANT {
    int id PK "Id del Pokémon en PokeAPI, por ejemplo 10100"
    int species_id FK
    string slug "Dice qué clase de forma es"
  }
  POKEMON_VARIANT_TYPE {
    int variant_id PK, FK
    int slot PK
    int type_id FK
  }
  POKEMON_VARIANT_STAT {
    int variant_id PK, FK
    int stat_id PK
    int base_stat
  }
  EVOLUTION {
    int to_species_id PK, FK "Solo tiene un padre"
    int from_species_id FK
    string trigger_kind "level-up, use-item, trade, otro o unclassified"
    int min_level "Puede faltar"
    int min_happiness "Puede faltar"
    string time_of_day "Puede faltar"
    string item_slug "Puede faltar"
    string item_name_en "Puede faltar"
    string item_name_es "Puede faltar"
  }
  POKEMON_GAME {
    int species_id PK, FK
    int version_group_id PK "Sin FK"
  }
```

### 5.3 Referencia y movimientos

```mermaid
erDiagram
  TYPE ||--o{ TYPE_EFFICACY : ataca
  TYPE ||--o{ TYPE_EFFICACY : defiende
  MOVE ||--o{ POKEMON_MOVE : "se aprende"
  VERSION_GROUP ||..o{ POKEMON_MOVE : "sin FK"
  TYPE ||..o{ MOVE : "sin FK"

  TYPE_EFFICACY {
    int attacker_type_id PK, FK
    int defender_type_id PK, FK
    int damage_factor "0, 50, 100 o 200"
  }
  VERSION_GROUP {
    int id PK
    string slug
    int generation_id
    int sort_order "Mayor es más reciente"
    string name_en
    string name_es "Puede faltar"
  }
  MOVE {
    int id PK
    string slug
    string name_en
    string name_es "Puede faltar"
    int type_id "Sin FK"
  }
  POKEMON_MOVE {
    int pokemon_id PK "Especie o forma. Sin FK"
    int version_group_id PK "Sin FK"
    int method_id PK "1 nivel, 2 huevo, 3 tutor, 4 máquina"
    int level PK "0 si el método no tiene nivel"
    int move_id PK, FK
    int sort_order "Puede faltar"
  }
```

### 5.4 Datos del usuario y control de la sincronización

```mermaid
erDiagram
  TRIVIA_RESULT ||--o{ TRIVIA_ANSWER : contiene
  POKEMON ||--o{ TRIVIA_ANSWER : "se pregunta"
  POKEMON ||..o| FAVORITE : "sin FK"

  FAVORITE {
    int pokemon_id PK "Sin relación con el catálogo"
    datetime created_at
  }
  USER_PREFERENCE {
    string key PK
    string value "JSON como texto"
    datetime updated_at
  }
  TRIVIA_RESULT {
    int id PK "Autoincremental"
    int score
    int correct_answers
    int total_questions
    datetime played_at
  }
  TRIVIA_ANSWER {
    int id PK "El orden de los id es el orden de respuesta"
    int trivia_result_id FK
    int pokemon_id FK "Sin cascada"
    bool correct
  }
  SYNC_METADATA {
    string resource_key PK
    string status
    int cursor
    int remote_total
    datetime last_success_at
    datetime last_attempt_at
    int failure_count
    string last_error
    datetime retry_at "Pausa por 429"
  }
  API_CALL {
    int id PK "Autoincremental"
    datetime called_at
  }
```

### 5.5 Las 23 tablas

| Tabla | Grupo | Clave primaria | Claves foráneas | La escribe |
|---|---|---|---|---|
| `pokemon` | Catálogo | `id` | | `CatalogSync`, `PokemonDetailSync` |
| `type` | Catálogo | `id` | | `CatalogSync`, `ReferenceSync`, `PokemonDetailSync` |
| `pokemon_type` | Catálogo | `pokemon_id`, `slot` | `pokemon` (cascada), `type` | `CatalogSync`, `PokemonDetailSync` |
| `pokemon_stat` | Catálogo | `pokemon_id`, `stat_id` | `pokemon` (cascada) | `CatalogSync`, `PokemonDetailSync` |
| `ability` | Detalle | `id` | | `PokemonDetailSync` |
| `pokemon_ability` | Detalle | `pokemon_id`, `slot` | `pokemon` (cascada), `ability` | `PokemonDetailSync` |
| `egg_group` | Detalle | `id` | | `PokemonDetailSync` |
| `pokemon_egg_group` | Detalle | `pokemon_id`, `egg_group_id` | `pokemon` (cascada), `egg_group` | `PokemonDetailSync` |
| `pokemon_variant` | Formas | `id` | `pokemon` (cascada) | `PokemonDetailSync` |
| `pokemon_variant_type` | Formas | `variant_id`, `slot` | `pokemon_variant` (cascada), `type` | `PokemonDetailSync` |
| `pokemon_variant_stat` | Formas | `variant_id`, `stat_id` | `pokemon_variant` (cascada) | `PokemonDetailSync` |
| `evolution` | Evolución | `to_species_id` | `pokemon` por `to_species_id` y por `from_species_id` (cascada ambas) | `PokemonDetailSync` |
| `pokemon_game` | Juegos | `species_id`, `version_group_id` | `pokemon` (cascada) | `PokemonDetailSync` |
| `type_efficacy` | Referencia | `attacker_type_id`, `defender_type_id` | `type` (las dos) | `ReferenceSync` |
| `version_group` | Referencia | `id` | | `ReferenceSync` |
| `move` | Movimientos | `id` | | `MovesSync` |
| `pokemon_move` | Movimientos | `pokemon_id`, `version_group_id`, `method_id`, `level`, `move_id` | `move` | `MovesSync` |
| `favorite` | Usuario | `pokemon_id` | Ninguna | El corazón de cada Pokémon |
| `user_preference` | Usuario | `key` | Ninguna | El catálogo, al guardar búsqueda, filtros y orden |
| `trivia_result` | Usuario | `id` | Ninguna | La trivia, al terminar una partida |
| `trivia_answer` | Usuario | `id` | `trivia_result` (cascada), `pokemon` (sin cascada) | La trivia, al terminar una partida |
| `sync_metadata` | Control | `resource_key` | Ninguna | Las sincronizaciones y `ApiGate` |
| `api_call` | Control | `id` | Ninguna | `CountingHttpClient` |

Las herramientas de depuración también escriben en `pokemon` y `pokemon_type`,
pero solo para alterar un dato a propósito (PA-16).

Qué no tiene clave foránea, y por qué:

- **`favorite`, `user_preference`:** sincronizar el catálogo no puede tocarlos
  (ADR-002).
- **`trivia_answer.pokemon_id`:** sí apunta a `pokemon`, pero sin cascada: ninguna
  acción sobre el catálogo puede borrar el historial (PS-11). La sincronización
  nunca borra filas de `pokemon`, así que la restricción no estorba.
- **`pokemon_move.pokemon_id`:** guarda el id de una especie o el de una forma, y
  una clave foránea solo puede apuntar a una tabla (ADR-011).
- **`move.type_id`, `pokemon_move.version_group_id` y
  `pokemon_game.version_group_id`:** los movimientos y los juegos pueden llegar
  antes que la referencia, y hay grupos de versión que la referencia no conoce
  (los exclusivos de Japón). Además, `ReferenceSync` reescribe `version_group` y
  `type_efficacy` borrando y escribiendo de nuevo, y una clave foránea impediría
  ese borrado.

### 5.6 Índices

| Índice | Tabla | Columnas | Para qué |
|---|---|---|---|
| `idx_pokemon_name_en` | `pokemon` | `name_en` | Consultas por nombre exacto. La búsqueda «contiene» del catálogo no lo usa (ADR-008) |
| `idx_pokemon_generation` | `pokemon` | `generation_id`, `id` | Filtrar por generación |
| `idx_pokemon_base_stat_total` | `pokemon` | `base_stat_total` | Ordenar por total de estadísticas base |
| `idx_pokemon_type_by_type` | `pokemon_type` | `type_id`, `pokemon_id` | Filtrar por tipo |
| `idx_variant_species` | `pokemon_variant` | `species_id` | Leer las formas de una especie |
| Clave primaria de `pokemon_move` | `pokemon_move` | `pokemon_id`, `version_group_id`, `method_id`, `level`, `move_id` | Listar los movimientos: se filtra por las tres primeras columnas y sale ya ordenado por nivel |

Un test (`test/core/database/indexes_test.dart`) comprueba con `EXPLAIN QUERY
PLAN` que cada consulta usa su índice, que la búsqueda «contiene» recorre la
tabla (decisión documentada) y que la lista de movimientos no necesita ordenar
aparte.

### 5.7 Versiones del esquema

| Versión | Qué cambió | Tablas |
|---|---|---|
| 1 | `pokemon`, `type`, `pokemon_type`, `favorite`, `sync_metadata`, `user_preference` | 6 |
| 2 | `sync_metadata.retry_at`: la pausa por 429 | 6 |
| 3 | `api_call`: el registro de llamadas | 7 |
| 4 | `pokemon_stat` y `pokemon.base_stat_total` con su índice. El catálogo se descarga otra vez, una sola vez | 8 |
| 5 | Detalle: tamaño, `detail_synced_at`, habilidades y grupos huevo | 12 |
| 6 | Trivia: `trivia_result` y `trivia_answer` | 14 |
| 7 | Evolución, formas, juegos, tabla de tipos, movimientos y `evolution_chain_id` | 23 |

Un test migra desde cada versión anterior y comprueba el esquema contra el
archivo de `drift_schemas/` (`test/core/database/migration_test.dart`).

## 6. Cómo se calcula el indicador de conectividad

La disponibilidad del servicio y la actividad de sincronización son dos
dimensiones independientes. "Hay red" no basta: sin una llamada exitosa a la API
nunca se muestra "En línea".

```mermaid
flowchart LR
  net["NetworkMonitor: ¿hay red? con espera de 2 s"] --> availability
  api["ServiceHealth: resultado de la última llamada"] --> availability
  availability["resolveAvailability"] --> kind
  activity["sync_metadata: ¿catalog_index o catalog_verify sincronizando?"] --> kind
  kind["resolveIndicatorKind"] --> chip["Chip y hoja de detalles"]
```

`ServiceHealth` se alimenta de cualquier llamada a PokeAPI, también las del
detalle, los movimientos y la referencia. La actividad de sincronización mira
solo los dos recursos del catálogo.

Disponibilidad del servicio:

| Red del dispositivo | Última llamada a la API | Resultado |
|---|---|---|
| No hay | cualquiera | Sin conexión |
| Hay | ninguna todavía | Verificando |
| Hay | respondió bien | En línea |
| Hay | falló por conexión | Sin conexión |
| Hay | falló por otro motivo | Servicio no disponible |

Lo que muestra el chip cuando se combinan las dos dimensiones, de mayor a menor
prioridad: **Sin conexión**, **Sin servicio**, **Sincronizando**,
**Verificando**, **En línea**. La hoja de detalles explica ambas cosas por
separado.

Cada estado tiene un ícono y una palabra distintos, así que el color no es la
única forma de distinguirlos.

## 7. Trivia sin conexión

La trivia no hace ninguna llamada GraphQL. Se arma con lo que ya hay en la base
y en la caché de imágenes, y guarda su resultado en la base, así que funciona
sin conexión (OF-09). Con conexión, además, puede descargar los sprites que le
falten.

```mermaid
flowchart TD
  enter["Se entra a la partida: prepareGame"] --> pool{"¿Hay al menos 20 Pokémon en la base?"}
  pool -->|"No"| notPokemon["Mensaje: no hay suficientes Pokémon guardados"]
  pool -->|"Sí"| find["Busca, en orden al azar, Pokémon con sprite en la caché de disco"]
  find --> cached{"¿Está en caché?"}
  cached -->|"Sí"| playable["Cuenta como jugable"]
  cached -->|"No"| download{"¿Se puede descargar? Se intenta mientras no haya fallado una descarga"}
  download -->|"Sí"| playable
  download -->|"No"| skip["Se descarta y no se vuelve a intentar descargar"]
  playable --> enough{"¿Hay al menos 10 jugables?"}
  skip --> enough
  enough -->|"No"| notImages["Mensaje: no hay suficientes imágenes"]
  enough -->|"Sí"| questions["10 preguntas con 4 opciones. Las respuestas salen de los jugables y los distractores de toda la base"]
  questions --> play["Cada pregunta: silueta y 15 s. Acierto: 100 puntos más hasta 50 de bonus por tiempo"]
  play --> save["Se guarda el resultado y sus respuestas en una transacción"]
  save --> rank["El ranking (10 mejores) y los logros se calculan del historial guardado"]
```

Los logros no tienen tabla propia: se calculan cada vez desde el historial
(`trivia_result` y `trivia_answer`), para que no haya una segunda fuente que
pueda quedar desfasada.

## 8. Herramientas de depuración

Existen para demostrar los escenarios de aceptación (PA-08, PA-09, PA-13 y PA-16).
Solo están activas cuando `debugToolsEnabled` es verdadero: en modo debug, o con
`--dart-define=DEBUG_TOOLS=true`. Sin eso, ni la ruta `/debug` ni los dos
clientes HTTP de depuración se crean.

| Sección de la pantalla | Qué hace | Escenario |
|---|---|---|
| Simulación de la API | Cinco modos: apagada, no disponible (503), límite de peticiones (429 con espera de 20 s), lenta (3 s de retraso) y sin respuesta | PA-08 |
| Cuota de PokeAPI | Llamadas gastadas en la última hora, de las 100 permitidas | PA-08 |
| Sincronización completa | Recorre todo el catálogo una o varias veces, si alcanza la cuota | PA-13, PA-16 |
| Registros por entidad | Cuenta las filas de cada tabla (menos `api_call`) y las compara con una referencia guardada | PA-13 |
| Alterar un dato del catálogo | Cambia el nombre o el primer tipo de un Pokémon en la base y lo restaura con una llamada | PA-16 |
| Metadatos de sincronización | Muestra las filas de `sync_metadata` tal como están | PA-09 |

`LoggingHttpClient` deja en consola cada consulta GraphQL con su resultado y su
duración (PA-02), y marca como «simulada» la respuesta que no salió a la red.
Solo `app/` y `features/debug_tools/` conocen estas piezas.
