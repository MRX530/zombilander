# Zombilander: arquitectura del mundo abierto

Monolito modular. El modo hordas conserva su escena, director y guardados. El mundo abierto tiene una raíz de composición propia; no importa el director de oleadas.

## OW01 — núcleo
- OW01.1: core/chunk_coordinates.gd — tamaño de celda y conversión espacial, sin estado.
- OW01.2: generation/chunk_generator.gd — generación reproducible de metadatos y población inicial por semilla.
- OW01.3: persistence/chunk_state.gd — propietario único de chunks activos, cambios y snapshots en memoria.
- OW01.4: streaming/chunk_streamer.gd — selección y presupuesto de carga, descarga.
- OW01.5: perception/noise_field.gd — eventos temporales acotados de actividad humana.
- OW01.6: population/zombie_population.gd — movimiento y migración de individuos existentes.
- OW01.7: chunk_world.gd — fachada de composición, pruebas unitarias e integración.

Estado: OW01 aprobado en CI (commit 1c7e37d). No hay todavía escena abierta jugable.

## Dependencias
Grid no depende de nadie. Generator depende de Grid. State depende de Grid y Generator. Streamer depende de State y Grid. Noise no depende de nadie. Population depende de State, Noise y Grid. La fachada compone los módulos. Ningún módulo depende de la fachada ni de las hordas.

## Fases siguientes
| Fase | Subfases | Criterio de aceptación |
| --- | --- | --- |
| OW02 Terreno | 01 malla, 02 biomas, 03 carreteras coherentes, 04 estructuras, 05 colisiones | bordes sin grietas; escena de exploración independiente |
| OW03 Rendimiento | 01 cola de construcción, 02 pooling, 03 LOD, 04 origen flotante | presupuesto medido; memoria activa acotada |
| OW04 Zombis | 01 actores y vida, 02 percepción visual y sonora, 03 navegación, 04 combate, 05 migración | ruido atrae existentes; bajas persistentes, sin oleadas |
| OW05 Supervivientes | 01 necesidades, 02 personalidad, 03 tareas, 04 grupo y combate | agentes autónomos con actividad sin jugador |
| OW06 Facciones | 01 membresía, 02 relaciones, 03 territorios, 04 economía, 05 conflictos | conflictos causales, sin intervención obligatoria del jugador |
| OW07 Simulación global | 01 reloj, 02 simulación distante, 03 migración remota, 04 eventos | resultados reproducibles y coste limitado |
| OW08 Supervivencia | 01 recursos, 02 inventario, 03 fabricación, 04 refugio | bucle de supervivencia jugable |
| OW09 Persistencia | 01 formato y versión, 02 escritura atómica, 03 recuperación, 04 migración | guardar/reanudar sin pérdidas ni duplicación |
| OW10 Integración | 01 menú y modo, 02 controles, 03 QA, 04 pruebas de rendimiento PC/iOS | exploración jugable; rendimiento medido, no supuesto |

## Reglas de trabajo
Una subfase por cambio revisable cuando sea viable. Tests de módulo más integración, sin romper regresiones del modo hordas. No introducir facciones en hordas. No activar sistemas experimentales en producción sin validación. Priorizar comportamiento y legibilidad sobre realismo gráfico.

## OW02.1 — terreno base
- `terrain/height_field.gd`: campo continuo de elevaciones por semilla.
- `terrain/chunk_mesh.gd`: malla local indexada de 289 vértices, 512 triángulos; normales en coordenadas globales para bordes continuos. La colisión usa los mismos triángulos.
- `terrain/terrain_chunk.gd`: adaptador visual y físico, sin lógica de streaming.
- `tests/open_world_terrain.gd`: determinismo, bordes, normales, índices, geometría y raycast físico.
Estado: aprobado en CI (commit 25ab889). No hay todavía escena de exploración conectada al streamer ni biomas, carreteras o estructuras. Resolución fija de 2 m; no se ha medido rendimiento móvil.

## OW02.2 — biomas y distribución regional
- `generation/biome_field.gd`: tres regiones iniciales (pradera, arbolado y zona apta para asentamientos), pesos continuos, densidad vegetal y aptitud de construcción.
- El generador consulta la región en el centro del chunk; conserva la secuencia aleatoria anterior de población para no alterar IDs ni posiciones existentes.
- La malla colorea vértices en coordenadas mundiales y usa un material compartido; bordes coincidentes, sin aumentar triángulos ni cambiar relieve.
- `tests/open_world_biomes.gd`: diversidad, reproducibilidad, continuidad, compatibilidad de población y material.
Estado: aprobado en CI (commit da605c9). Densidad y aptitud son datos para módulos posteriores; aún no instancian árboles o edificios. Las tres regiones iniciales y sus umbrales son provisionales.

## OW02.3 — carreteras conectadas
- `generation/road_network.gd`: corredores norte-sur y este-oeste cada 128 m, curvatura leve reproducible, intersecciones, calzada de 6 m y arcenes de 1.5 m. Identificadores y extremos coinciden entre chunks; sin dependencia de orden de carga.
- El generador entrega los metadatos de rutas y conserva la distribución previa de población. `reserved()` permite reservar las vías para futuras estructuras y vegetación.
- Las carreteras se dibujan sobre la malla del terreno usando colores continuos; no añaden triángulos ni colisiones superpuestas.
- Pruebas de continuidad, intersecciones, determinismo, exclusión y color de malla.
Estado: aprobado en CI (commit f687aa9). Red inicial en cuadrícula con curvas suaves; aún no adapta rutas a pueblos, no incluye puentes, nivelación de pendientes, marcas viales ni navegación vehicular. No se modifica el modo hordas.

## OW02.4 — asentamientos y edificios
- `generation/settlement_layout.gd`: parcelas independientes por semilla, ID estable, casas, comercios y almacenes; probabilidad regional, proximidad a vías, exclusión conservadora de carreteras, límites del chunk y pendiente máxima.
- `terrain/building_visual.gd`: representación exterior ligera, materiales compartidos, base adaptada al relieve muestreado y fachada orientada a la vía. La posición es local al chunk.
- El generador entrega descriptores de edificios sin cambiar el RNG de población. Las fachadas son decorativas y las cimentaciones aproximadas. No se crean ocupantes, inventarios, interiores transitables ni colisiones todavía.
- Pruebas de semilla, distribución, IDs, separación, vías, datos y representación.
Estado: aprobado en CI (commit 497654d). El adaptador visual se conectará al streaming en OW02.5; no se modifica el modo hordas.

## OW02.5 — escena de exploración experimental
- `generation/vegetation_layout.gd`: árboles deterministas por parcela, excluyendo vías y construcciones.
- `terrain/chunk_presenter.gd`: sincroniza nodos y cuerpos físicos con chunks activos; colisión de terreno, edificios exteriores y troncos. Materiales y mallas de árboles compartidos.
- `exploration_player.gd` y `exploration.gd`: controlador físico y cámara isométrica, escena separada `scenes/open_world_exploration.tscn` (F6 desde el editor). WASD/flechas, Shift.
- Pruebas de carga/descarga, vegetación, movimiento físico, colisión de edificios y modo hordas intacto.
Estado: implementado, pendiente de CI. La escena no está en el menú, utiliza un jugador provisional, no tiene combate, zombis visuales, interiores ni controles táctiles. Sin origen flotante ni medición de FPS. La generación de nodos es síncrona; OW03 medirá y limitará su coste.

## OW03 — rendimiento
- OW03.1 `streaming/chunk_build_queue.gd`: prioridad por distancia, límite estricto de cantidad, presupuesto temporal blando, descarte de trabajos obsoletos, telemetría. En exploración: 2 chunks/4 ms PC; 1 chunk/2.5 ms móvil; el primer trabajo siempre avanza. La generación de datos y una sola construcción pueden exceder el objetivo, no son garantías de FPS.
- OW03.2 `streaming/chunk_node_cache.gd`: caché LRU acotada de árboles de escena estáticos desconectados; 8 PC/4 móvil; reutilización al volver, eliminación al salir. No contiene actores ni botín.
- OW03.3 `terrain/detail_policy.gd`: 3 niveles para copas, sombras y detalles de fachadas. Se conserva la malla y colisión del terreno para evitar grietas; no se implementa todavía decimación del terreno ni pooling genérico de actores.
- OW03.4 `core/floating_origin.gd`: origen entero por chunk, rebasing cada 256 m, desplazamiento de terreno/jugador y cámara relativa. El modelo lógico sigue usando Vector2 absoluto: precisión extrema pendiente de celda+offset.
- OW03.5 `tests/open_world_optimization.gd`: presupuestos, prioridad, caché, LOD, origen, telemetría y estrés de carga/descarga. Se corrige el presupuesto insuficiente del test OW02.5 (24 cargas para 25 chunks).
Estado: implementado, pendiente de CI. No se ha medido FPS, RAM ni latencia real en PC/iPhone. La escena de hordas permanece sin cambios.

## OW04 — zombis del mundo abierto
- OW04.1: registros con salud, `zombie_actor.gd` y `zombie_presenter.gd` reutilizan modelos y animaciones importados, con representación limitada a 24 PC/12 móvil y 2 altas por actualización. No hay un segundo registro de población.
- OW04.2: `zombie_senses.gd` añade visión, cono, oclusión por obstáculos y prioridad visual sobre ruido; actividad y peleas atraen existentes. Deambulación local determinista en escena.
- OW04.3: `navigation/local_routes.gd` evita rectángulos de edificios/troncos y conserva un punto de desvío. Navegación local, no ruta global ni separación física entre zombis.
- OW04.4: `zombie_combat.gd` salud, golpes con preparación/contacto/recuperación, daño condicionado por alcance y visión; ataque básico del jugador con clic y ruido; muerte elimina el registro. No hay todavía animación de ataque del jugador, armas de fuego ni cadáveres persistentes.
- OW04.5: simulación conectada a escena, migración entre chunks presentados, salud y bajas en snapshots compatibles, representación se retira al morir o salir del radio. Pruebas en `tests/open_world_zombies.gd`.
Estado: implementado, pendiente de CI. Sin oleadas infinitas; la población distante no se simula todavía, la navegación es local y los parámetros son provisionales. No se ha comprobado visualmente ni medido rendimiento real. Modo hordas intacto.

## OW05 — supervivientes autónomos
- OW05.1 `survivors/needs.gd`: hambre, sed, fatiga, salud, consumo y descanso.
- OW05.2 `survivors/survivor_traits.gd`: rol, valor, generosidad y habilidad determinados por semilla e identidad.
- OW05.3 `survivors/supply_sites.gd`, `survivor_decisions.gd`: recursos finitos, patrulla, búsqueda de suministros, descanso, huida o defensa; sitios accesibles en exteriores.
- OW05.4 `survivors/survivor_population.gd`: grupos locales, compartir recursos y ayuda médica, defensa contra zombis, migración de registros, actividad sonora agrupada. Los zombis eligen objetivos humanos visibles, incluido el jugador; el daño se dirige a la víctima seleccionada.
- `survivor_presenter.gd`: personajes importados, visuales acotados (10 PC/5 móvil), integración con exploración. `tests/open_world_survivors.gd` verifica necesidades, decisiones, recursos, cooperación, ruido, combate y streaming.
Estado: implementado, pendiente de CI. Los supervivientes descargados quedan dormidos; no hay facciones hostiles, guerra entre humanos, economía global, interiores ni persistencia en disco. Roles de trabajador/recolector aún no tienen progresión de habilidades. La cooperación médica no consume botiquines todavía. El modo hordas no cambia.

## OW06 — facciones territoriales
- OW06.1 `factions/membership.gd`: identidad regional estable, afiliación registrada por hogar, grupos locales conservados y bajas registradas.
- OW06.2 `factions/diplomacy.gd`: relaciones simétricas entre -100 y 100, neutrales de inicio; comercio mejora confianza, presión sostenida empeora relaciones.
- OW06.3 `factions/territory.gd`: reclamación de hogares por chunk, captura por ocupación hostil exclusiva durante 15 s simulados, sin sobrescritura instantánea.
- OW06.4 `factions/barter.gd`: trueque complementario de alimento/agua sin creación de recursos; búsqueda de contraparte y reservas pequeñas de recolectores.
- OW06.5 `factions/conflict.gd` y `faction_system.gd`: escasez en territorio ajeno genera presión, hostilidad permite combate autónomo con daño diferido y ruido. El ruido atrae zombis existentes. Estado de facciones en snapshot y pruebas de integración.
Estado: implementado, pendiente de CI. Facciones locales regionales, sin reclutamiento del jugador, negociación UI, rutas comerciales largas, producción, facciones remotas activas ni guardado en disco. La política regional es descriptiva por ahora. Modo hordas intacto.

## OW07 — simulacion global
- OW07.1 `simulation/world_clock.gd`: pasos fijos de un segundo, deuda de tiempo conservada, máximo cuatro pasos por actualización; día de juego de 20 minutos.
- OW07.2 `remote_regions.gd`: simulación por turnos de chunks previamente conocidos y descargados, sin nodos gráficos. Necesidades, consumo, descanso, encuentros, trueque, rivalidades y captura territorial simplificados.
- OW07.3 migración entre regiones conocidas, sin duplicar IDs, sin generar nuevas poblaciones; las existencias son finitas. El estado de chunks descargados incluye también poblaciones vacías. Activos excluidos de simulación remota.
- OW07.4 `event_journal.gd`: registro circular de 64 eventos causales, encuentros, muertes, migraciones, comercio y captura. `global_simulation.gd` coordina reloj y presupuesto.
- OW07.5 pruebas de reloj, conservación, streaming, recursos y presupuesto. PC 4 regiones/segundo, móvil 2; se escanea como máximo cuatro veces ese presupuesto por tick. Cada región recupera hasta 12 segundos de atraso por turno. Los datos históricos crecen con la exploración; la persistencia en disco y compactación quedan para OW09. No se simulan regiones jamás conocidas ni transcurso con la aplicación cerrada. Los resultados remotos son aproximados; no equivalen a navegación o combate detallado. No hay ciclo de luz diurna todavía.
Estado: implementado, pendiente de CI.

## OW08 — supervivencia del jugador
- OW08.1 recursos finitos compartidos con NPC, alimento/agua/madera/chatarra/tela por edificio; alcance y capacidad verificados antes de recoger.
- OW08.2 inventario de peso limitado (15 kg inicial), cantidades enteras, transacciones atómicas.
- OW08.3 fabricación de vendas y bate reforzado, sin duplicación; bate reforzado incrementa daño a 45.
- OW08.4 campamentos exteriores de dos niveles junto a edificios, coste material, representación visual y recuperación mejorada de fatiga; descanso interrumpido por amenazas. No son interiores ni muros defensivos funcionales todavía.
- OW08.5 hambre, sed, fatiga, salud y resistencia del jugador; comida, agua y vendas consumibles, agotamiento y daño por necesidades críticas. HUD sencillo y mochila con botones. E recoger, I mochila, 1–3 consumir, 4–5 fabricar, R refugio, mantener T descanso. Solo modo abierto; guardado en disco OW09. Parámetros provisionales, no se ha hecho una prueba jugable ni balanceado duración.
Estado: implementado, pendiente de CI.

## OW09 — persistencia
- OW09.1 `persistence/save_codec.gd`: formato binario Variant v1, magic, longitud, SHA-256, limite 64 MiB y decodificacion sin objetos. Conserva claves Vector2i.
- OW09.2 `session_snapshot.gd`: captura poblaciones conocidas (incluidas vacias), supervivientes, recursos, facciones, territorios, reloj, eventos, inventario, necesidades, refugios y posicion global. Valida en modelos nuevos; los actores activos se reactivan por streaming y los ataques pendientes se reinician.
- OW09.3 `save_store.gd`: archivo temporal validado, promocion por rename, copia .bak de la ultima partida valida. No es garantia de durabilidad ante fallo fisico de disco; escritura sincrona y limite de tamano.
- OW09.4 rechazo de corrupcion, versiones no soportadas e invariantes invalidas; fallback a copia anterior. Primera version de guardado en disco, no existe formato anterior para migrar. Hash no autentica archivos manipulados.
- OW09.5 F2 guarda, F3 carga, botones en mochila; reconstruye escena para restaurar estado sin referencias antiguas. Pruebas de roundtrip, datos invalidos, copia y recuperacion. Modo hordas intacto. Guardado manual de una ranura; no guardado automatico ni pruebas reales en iPhone. Corregida indentacion de descarga en OW07. Estado: implementado, pendiente de CI.

## OW10.1 — lanzador de modos
Escena principal `main_menu.tscn`, selección de hordas, mundo abierto nuevo y continuación validada. Salida de exploración sin guardado implícito. OW10.2–5 pendientes de validación e implementación adicional. El fallo de parseo de OW07/08 se corrigió en OW09; pendiente confirmar CI.

## OW10.2–5 — integración alpha
HUD compacto, mochila desplazable, jugador con modelo importado, orientación de cámara corregida, luz según reloj, controles dual-stick separados de hordas, limpieza de entrada al cerrar mochila, retorno desde menú de hordas. Prueba de lanzador y multitouch en CI; export Windows existente actualizado a 1.7.0. OW07–09 aprobadas en run 46924223537. OW10 pendiente de CI y pruebas manuales PC/iPhone; no se declara release estable ni export iOS firmado.

## AV03 — materiales de superficie
`chunk_mesh.gd` conserva topología, normales y colisiones; COLOR codifica bioma y UV2 distancias firmadas a los ejes de carretera dentro del chunk. `open_world_surface.gdshader` combina suelo, grava, asfalto y pintura antialias con desgaste. Dos texturas procedurales compartidas de 128x128 con mipmaps. La continuidad longitudinal usa periodicidad de 8m/32m; el eje ausente utiliza distancia 64m (fuera de la carretera). No se promete calidad equivalente a Free Fire ni rendimiento medido.

### AV04 — vegetación ambiental
Hierba, arbustos y flores pequeñas por bioma, distribución determinista en grupos, exclusión de carreteras y edificios, tres lotes MultiMesh por chunk, viento suave y reducción de densidad por LOD. Copas de árboles variadas y lobos adicionales cercanos; árboles, colisiones y partidas existentes conservados. Pruebas automatizadas de distribución, límites y LOD ampliadas. Pendiente CI y validación visual/física.

## AV05 — mobiliario urbano
`roadside_layout.gd` genera props estables con huella rectangular, prueba de pendiente, separación de edificios/árboles y límites de chunk; deja intersecciones libres. `roadside_visual.gd` reutiliza vehículos ya incluidos y materiales/mallas simples; los sólidos se registran también en rutas locales. La cobertura vegetal excluye las huellas. Sin alterar el formato de guardado ni crear nuevos inventarios. Postes sin tendido eléctrico y vehículos estáticos; CI y revisión de alineación/colisiones reales pendientes.

## AV06 — asentamientos
Se mantienen los sorteos de los cuatro lotes originales y se añaden candidatos 4–7 próximos a núcleos viales, con separación, pendiente y reserva de carretera. Las fachadas tienen materiales y mallas compartidos, variantes de techo, detalles visibles en elevaciones laterales y letreros comerciales; la geometría sólida sigue siendo la caja exterior original. Se amplía la búsqueda de suministros remotos a MAX_BUILDINGS. Los guardados v1 pueden encontrar edificios nuevos; las posiciones de actores históricos no se migran y se resuelven por navegación local. Sin interiores ni prueba de calidad gráfica en dispositivo.

## AV07 — ambiente desacoplado
`ambient_conditions.gd` calcula condiciones audiovisuales cada 150 segundos simulados a partir de semilla/reloj; no agrega campos al guardado. `ambient_world.gd` reutiliza SFX, escucha centrada en el jugador, máximo 96 gotas/22 hojas en escritorio y 48/10 en móvil; dos lotes y actualización a 20 Hz. Los sonidos de encuentros se limitan a tres eventos por paso, derivan de ataques reales. Ninguna llamada a report_activity desde ambiente; clima no modifica combate ni necesidades. Pendiente CI y prueba de sonido/imagen real.

## AV08
QualityProfile usa ventanas de 2s con histéresis, sin cambios de resolución ni IA. Reaplica LOD a nodos recuperados de caché. NPC combat independiente: impacto al completar preparación y confirmar objetivo/rango; pendientes transitorios se descartan al descargar, morir o interrumpir. Simulación remota usa tasa aproximada coherente. El modo hordas no se modifica. FPS y compilación de las revisiones AV requieren ejecución real.

## PERF01
No se reduce población ni radio lógico. La simulación activa pasa a intervalo de 50 ms con acumulador; movimiento del jugador no cambia. El perfil bajo reduce solo el búfer 3D, no CanvasLayer. UI reporta FPS reales. LOD de detalle y sombras evita pasos gráficos redundantes. Las pruebas añadidas aún no han sido ejecutadas en CI; es una corrección dirigida, no una garantía de FPS.

## SET01 — catálogo de asentamientos
- `generation/settlement_catalog.gd` (`RefCounted`): catálogo derivado y sin estado mutable. `id_for_building(descriptor)` asigna exclusivamente a un núcleo vial si `neighborhood_at(position)>0`, de lo contrario a un paraje del propio chunk. Núcleo nominal `(16,16)+128*(x,y)` con coordenadas negativas admitidas; IDs `settlement:junction:x:y` y `settlement:paraje:cx:cy`. No modifica `settlement_layout.gd` ni el RNG de los lotes. Nombre dominicano mediante flujo `hash([seed, tipo, x, y, salt])` independiente. Nombres pueden repetirse; el ID es la identidad.
- `chunk_generator.gd`: `settlement_membership` es un índice `{building_id: settlement_id}` del chunk; descriptores previos intactos. `describe(id)` devuelve `{version,id,name,kind,anchor,center,bounds,size,building_ids,cells,counts}` en orden canónico; `size` cuenta edificios, no residentes. Descriptor vacío/ID inválido devuelve `{}`. Un núcleo reúne edificios de varios chunks; los parajes pueden contener un solo edificio. Los parajes de chunks adyacentes no se fusionan; el criterio no representa límites administrativos reales.
- Presupuesto PC/móvil: máximo ocho asignaciones por generación de chunk (una consulta adicional a `neighborhood_at` por edificio); una consulta completa explícita revisa máximo 25 chunks/200 candidatos de lote por núcleo, un chunk/ocho candidatos por paraje. Sin consulta completa automática, sin caché persistente, sin nodos ni procesamiento por frame. Costo temporal todavía no medido. No cambia presupuesto remoto (4 PC/2 móvil por segundo), población, economía, render ni pools. Futuras fases deben escalonar las consultas completas; no invocarlas por frame.
- Persistencia: descriptor derivado versión 1; no se añade ni se cambia ningún bloque serializado (world, session, factions conservan v1). El guardado anterior se carga tal cual y genera el índice de nuevo; no procede incrementar versión de persistencia sin cambio de esquema. `tests/open_world_settlement_catalog.gd`: determinismo, orden inverso, multi-chunk, cobertura, negativos, invariantes de descriptores, IDs inválidos, roundtrip de snapshot v1 y corrupción. CI headless con timeout 120 s; suites previas conservadas. Sin residentes, oficios, economía, reputación ni facciones nuevas (SET02+ fuera de alcance).

## AV04 — vegetación por instancias
`ground_cover_layout.gd` genera 256 candidatos de hierba, 36 de arbustos y 48 de flores por chunk; no muta estado lógico. `ground_cover_visual.gd` reutiliza tres mallas/materiales, tres MultiMesh como máximo, sin sombras ni colisión para vegetación baja. Cada arbusto usa tres lóbulos. Nivel medio mantiene 38% de hierba, sin flores; lejano oculta hierba/flores y reduce arbustos. Las copas de árboles conservan su collider original y agregan dos lóbulos visuales solo cerca. No se han medido FPS ni validado el aspecto en iPhone.

## SET01.1 — catálogo v2
Parajes con menos de dos lotes asignados quedan fuera (`settlement_membership[building_id] == ""`); núcleos y otros IDs/nombres conservados. `anchor_position` es el centro nominal del cruce o del chunk, en coordenadas mundiales. `describe(id,use_cache=true)` usa LRU de 64 descriptores positivos por instancia y devuelve copias profundas; `false` permite comparación sin caché. El índice por chunk requiere lista completa de lotes y cuesta hasta 8 asignaciones + 8 comprobaciones, sin escanear vecinos. Consulta fría: hasta 25 chunks/200 candidatos, caliente: copia de hasta 200 IDs y 25 celdas; sin trabajo por frame, mismos límites PC/móvil. Descriptor derivado v2, guardados v1 sin modificación. Suite SET01 amplía pruebas de lotes aislados, nombres, posición del ancla, caché, mutación y expulsión. Se traslada la sección AV04 histórica del archivo accidental `undefined` y se elimina dicho archivo. Sin cambio de población.

## SET02 — padrón y rutinas
- `survivors/settlement_residents.gd`: padrón inicial derivado, LRU 64 planes, máximo 24 residentes/asentamiento y 10 plazas/chunk (más hasta 2 supervivientes legados sin plaza). Prioridad tienda (1 comerciante), primera plaza de cada casa, luego plazas opcionales (1–3 por casa por hash, almacén 0–1 guardia/trabajador). El límite prevalece si no caben todos los candidatos; no promete ocupar todas las casas de un asentamiento demasiado grande. `human:cx:cy:0/1` conserva generación, posición y atributos legados; los nuevos IDs usan `2+3*lote+plaza`. Se amplía solo la población inicial de chunks nunca visitados, porque el generador anterior (65% de chunks con edificios, 1–2 personas) no cubre los oficios. Nuevos residentes sin comida/agua inicial, no se crean existencias. Los legados sin plaza siguen independientes. Las casas tienen hogar en su entrada, comerciantes y almacenes usan su entrada como alojamiento/trabajo cuando no hay vivienda asignada. `supply_sites.entrance()` comparte fórmula; roles previos se conservan como rasgos; `job` derivado es el oficio efectivo.
- `survivor_population.gd`: `residents_of(id)` retorna IDs vivos materializados (no plazas futuras), `settlement_of(actor_id)` y `job_of(actor_id)` retornan cadena o vacío; padrón planificado separado. Usa índice de miembros vivos existente, sin escanear el mundo. Asignación se conserva en activo y se deriva al despertar; el hogar usa el campo ya persistido. `visited` impide añadir población a celdas previamente visitadas o resucitar muertos. Guardados v1 sin cambio de esquema; hogares de legados restaurados se reasignan al activar el chunk (no se recorren todos los dormidos durante carga); simulación remota existente mantiene hogar persistido hasta despertar, no ejecuta nuevas rutinas remotas. Sin migración de facciones ni economía.
- `resident_routine.gd` y `survivor_decisions.gd`: amenazas primero, necesidades urgentes y fatiga; horario según `world_clock.hour()` (06–18 trabajo, 18–20 retorno, 20–06 descanso o patrulla nocturna de guardia), médico/comerciante/trabajador permanecen cerca de su entrada salvo necesidades; recolector usa suministros finitos existentes y vuelve. Rutina en decisiones existentes, sin nodos o bucles nuevos por frame. Se conserva el tratamiento de actores no residentes.
- Coste esperado: cola de hasta 25 celdas activas, resolución fría hasta 2 planes por evento/cadencia de actividad PC y 1 móvil; máximo 25 chunks del descriptor + 25 de lotes por plan, 200 candidatos antes de recorte. Se procesa en cambios de streaming y cada 0.9 s si queda cola; sin consultas frías por residente por tick normal. Los agentes dormidos no consultan catálogo. Máximo inicial 12 humanos por chunk, ventanas de 25/9 => 300/108 iniciales en caso extremo (migraciones existentes pueden variar la densidad); coste AI mayor potencial, requiere medición; presupuesto remoto 4/2 y presentación 10/5 intactos. No se ha medido tiempo real en móvil. Tests: padrón, límites, orden de streaming, horario, API, v1 roundtrip y muerte, contadores de consultas. No SET03 ni posteriores.
