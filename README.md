# Zombilander — alpha en estabilización

Juego 3D isométrico de defensa y supervivencia, en español. Godot 4.7.2 estable; todos los modelos CC0 necesarios están incluidos.

**Estado actual: congelación de funcionalidades.** El proyecto tiene problemas de jugabilidad reportados por el propietario. No se considera una beta estable ni listo para producción. Se reparan únicamente los sistemas existentes de hordas y mundo abierto. Consulta el [levantamiento de estabilización](docs/stabilization-audit.md) para prioridades y criterios de aceptación. Las secciones de versiones siguientes son historial, no un plan de expansión ni prueba de calidad de la versión actual.

## Jugar
Descarga el ZIP de la rama feat/godot-alpha, extráelo y abre project.godot con Godot 4.7.2. F5 inicia el juego. También puedes usar el ejecutable portable de Windows de GitHub Actions. No hace falta ejecutar Python ni descargar modelos.

### Objetivo
Sobrevive diez noches con el jugador y la casa vivos. Después de ganar puedes continuar en modo infinito. También puedes elegir modo infinito desde el menú de nueva partida. Los guardados anteriores sin objetivo se conservan como modo infinito. Tres dificultades, tres ranuras, guardado diurno automático y guardado manual diurno/nocturno. La derrota elimina únicamente la ranura activa.

### Controles
WASD (o flechas) movimiento, Shift correr, Espacio esquivar, ratón apuntar, clic atacar, rueda zoom. I inventario y base, E reforzar casa, F reparar, Q mejorar armas, B fabricar, J cambiar arma, R recargar, X munición, T trampa, H construir, Y rotar, U cancelar, L interactuar, G reclutar, C política de compañeros, V defender punto, Tab detalles, M mapa, Enter confirmar comienzo de noche, Esc pausa. F10 permite previsualizar los controles táctiles.

En móvil, dos joysticks independientes, acciones de combate, menú Acción de dos páginas y configuración de sensibilidad, autoataque y sticks. Interactuar con alijos/encargos desde Acción. No se ha validado una instalación física iOS.

### Alcance de MVP
Un distrito, tres interiores, compañeros reclutables, seis tipos de enemigos, tres armas, construcción y daño localizado, supervivencia, clima, encargos, guardados y menú de configuración. Modelos estilizados y mobiliario decorativo, no arte semirrealista definitivo. No incluye multijugador, mundo abierto de gran escala ni distribución firmada en iPhone.

### Pruebas y distribución
La CI importa recursos, ejecuta pruebas generales, física, IA, entrada táctil, supervivencia, exploración, audiovisual, guardados y un recorrido de campaña instrumentado; captura imágenes y exporta Windows. El recorrido automatizado verifica el ciclo y las reglas, no sustituye una partida humana ni una prueba física de iPhone. Las capturas están en el artefacto visual-evidence. El ZIP de fuente y el ejecutable portable se publican como artefactos de CI. Consulta ATTRIBUTION.md para licencias.

Para iOS: exporta el preset iOS Xcode en macOS con Godot 4.7.2 y templates correspondientes; configura el Team ID, firma y ejecuta desde Xcode. No hay IPA firmado disponible.

### MVP 1.0.1
HUD minimalista: tres barras sin marco, recursos separados, contador de fase, minimapa de 104 px lógicos (118 táctil), mensajes contextuales. Tab o Pausa > Estado del refugio para información detallada. M o botón Mapa oculta el minimapa.

### MVP 1.1: niveles de oleadas
Diez niveles con composición predeterminada por proporciones y orden reproducible por semilla, grupos sucesivos y descansos de 3–4 segundos tras eliminar el grupo anterior. El Coloso aparece en el último grupo de los niveles 5 y 10. El panel de confirmación muestra composición y recompensas. Las mejoras no aumentan la dificultad adaptativa; una base dañada reduce moderadamente el número de enemigos. Las partidas nocturnas anteriores sin grupos conservan su plan original. El resto de sistemas queda sin ampliaciones.

### MVP 1.2: combate
Golpes de bate/hacha con preparación de 0.10/0.18 s y dirección fija hasta el impacto, cancelación por esquiva o daño, daño reducido a objetivos secundarios, colisiones dinámicas antes de elegir blancos. Los enemigos muestran sectores de peligro reales, con recuperación tras golpear. El Coloso alterna impacto circular y barrido amplio; bajo 50% de vida se mueve y ataca más rápido. La advertencia permanece incluso con efectos reducidos. Ataques pendientes y patrones se guardan durante la noche. Valores pendientes de balance humano.

### MVP 1.3: inteligencia artificial
Selección de objetivos por visibilidad, salud, tipo, memoria y distribución de amenazas; corredores/saqueadores se acercan por carriles laterales y gritones siguen el asalto. Brutos y Colosos presionan el refugio. Compañeros reevalúan amenazas, evitan sectores de ataques anunciados, protegen al jugador, reservan botín, respetan órdenes y el médico puede atender durante la noche si la zona es segura. Facciones eligen acciones económicas por necesidades, reputación y amenazas, y sus representantes usan navegación. Se conserva la simulación económica existente; no se incorporan ejércitos físicos ni aprendizaje automático.

Modo horda: facciones reservadas para el futuro mundo abierto; sin campamentos, comercio, reputación ni saqueadores. Reclutamiento en la mesa. Roles guardados independientemente; viejos saqueadores se convierten en zombis comunes. Las pruebas de facciones quedan fuera de CI de horda.

### MVP 1.4 — animaciones
Selección de clips disponibles, preparación/contacto/recuperación, poses procedurales por arma y tipo, alternancia de bate, recarga, reacciones, ataques de jefe sincronizados y muerte con clip disponible o caída procedural. Sin nuevos archivos mocap ni cambios en la geometría de personajes.

### MVP 1.5 asset pass
Four survivors and three zombie meshes selected from the CC0 Zombie Apocalypse Kit. Bat and axe visual models replace primitives when present; knife and spear are reserved assets, not playable weapons yet. Crossbow stays procedural. Original assets are fallbacks. CI bundles verified assets; game never downloads models at runtime. Grip orientation and foot placement require visual testing.

### MVP 1.5.1 — solid environment
Replaced incomplete procedural cars with three full CC0 vehicles (pickup, sports car, truck). Shared physical and navigation footprints for cars, barrels, crates, lamps, fixed fence rails, furniture and supply chests; explicit walkable fence openings. Projectiles and melee respect obstacles. Legacy player/companion positions and loot are relocated if obstructed. Small grass/pebbles, ground markings and pickups remain non-solid intentionally. Static navigation mesh includes obstacle cutouts and cached paths. Vehicle meshes are static scenery, not drivable.

### MVP 1.6 — ambiente vivo
Viento animado en césped y copas, zonas de hierba irregular, fogata sólida con fuego/humo y luz pulsante, farolas activas al anochecer, aves diurnas y luciérnagas nocturnas, transición de luz en los últimos 22 segundos de preparación, audio ambiental original sintetizado y patrulla de compañeros sin tareas. Efectos reducidos desactiva aves, luciérnagas y humo y suaviza el viento; límites específicos móviles. Sin nuevas facciones, amenazas diurnas ni cambios en el balance de oleadas. Efectos ambientales decorativos; la fogata no quita vida ni consume recursos.

### MVP 1.6.1 — detalle ambiental
Vegetación y piedras pequeñas excluyen los obstáculos registrados y el camino norte; residuos livianos se mueven por los caminos según el viento, con límites móviles, distancia de visualización y respeto a efectos reducidos. Charcos decorativos aparecen con la lluvia y se reducen al secarse. No añaden colisiones, recursos, enemigos ni cambios de dificultad. Pruebas de integración amplían la cobertura del ambiente.

### Base del futuro mundo abierto (experimental, no jugable)
`open_world/chunk_world.gd` implementa chunks lógicos de 32 m deterministas por semilla, ventana de carga configurable y presupuesto de generación por actualización. Cada chunk genera una población finita; el ruido de personas, peleas y disparos atrae individuos existentes, sin oleadas ni regeneración por ruido. Los zombis migran entre chunks activos y las bajas se conservan al descargar y restaurar datos. Por defecto se simulan 25 chunks; radio 1 para un futuro perfil móvil (9). Los datos aún no instancian terrenos ni personajes 3D, no tienen navegación de obstáculos, guardado en disco ni simulación lejana. La precisión de coordenadas a grandes distancias requerirá origen flotante antes de un mundo realmente extenso. No afecta el modo hordas.

### Arquitectura modular del mundo abierto
Ver [plan de fases y contratos](docs/open_world_architecture.md). OW01 divide la simulación existente en módulos independientes; `chunk_world.gd` conserva la API de integración. La escena de hordas no depende del mundo abierto.

### Mundo abierto — exploración experimental
Abre `scenes/open_world_exploration.tscn` en el editor y pulsa F6. WASD o flechas, Shift para correr. Terreno, carreteras, edificios exteriores y árboles por chunks. El modo hordas sigue siendo la escena principal (F5). Sin combate abierto ni controles móviles todavía.

### OW03 — rendimiento experimental
Presupuesto de construcción por actualización, caché LRU de chunks estáticos, LOD de vegetación y fachadas, origen flotante para escena física. CI verifica límites y registra tiempos; no sustituye perfiles en equipos reales.

### OW04 — zombis experimentales
La escena de exploración incorpora zombis de población finita, visión y ruido, navegación local y combate básico (clic izquierdo). El modo hordas no cambia. Sin simulación remota ni armas de fuego en este modo todavía.

### OW05 — supervivientes experimentales
NPC autónomos con necesidades, suministros finitos, cooperación local y combate frente a zombis. La población se conserva en memoria al descargar chunks. Sin facciones hostiles ni simulación distante todavía.

### OW06 — facciones experimentales
Afiliación territorial, confianza y hostilidad, trueque finito, reclamación y captura de chunks y conflictos de supervivientes que generan ruido. Solo en exploración. Simulación distante y guardado permanente pendientes.

### OW07 — simulación global experimental
Las regiones conocidas descargadas evolucionan mediante pasos acotados, con necesidades, migraciones y encuentros simplificados. El reloj y el registro de eventos forman parte del estado en memoria; guardado en disco pendiente.

### OW08 — supervivencia experimental
En exploración, E recoge un recurso junto a la fachada, I abre la mochila, 1 come, 2 bebe, 3 usa venda, 4 fabrica venda, 5 refuerza el bate, R crea/mejora campamento, T mantenida permite descansar en zona segura. Los recursos se comparten con NPC y no se reponen al descargar. Guardado permanente y control táctil completo pendientes.

### OW09 — guardado del mundo abierto
F2 guarda la partida y F3 la carga (tambien desde la mochila). Una ranura manual `user://open_world_v1.sav`, independiente de hordas, con respaldo `.bak`. Se conserva la ultima copia valida; una carga invalida no cambia el mundo actual. Los ataques pendientes se reinician al cargar. Sin guardado automatico todavia.

### Alpha 1.7 experimental
F5 abre el selector de modos. Mundo abierto: nueva partida o continuar guardado validado. Esc vuelve al menú sin guardar; F2 guarda manualmente. Hordas conserva su escena propia.

### Controles Alpha 1.7
Mundo abierto: WASD, Shift, ratón, I, E, R, T, F2/F3. En móvil: stick izquierdo movimiento, derecho apuntar/atacar, mochila para acciones y guardar/cargar. `--touch-preview` habilita interfaz táctil en escritorio (eventos touch). Pruebas físicas y export iOS firmado pendientes.

### Corrección de controles del mundo abierto
Direcciones calculadas a partir de la cámara real, joysticks flotantes con zona muerta y respuesta progresiva, botón separado de ataque, memoria de apuntado y botones rápidos de correr/recoger. El modo hordas no cambia. Pruebas de proyección en seis direcciones y multitouch.

### AV01–AV02: primera mejora visual
Iconos SVG originales (mochila, correr, ataque, recoger, descanso, guardar/cargar), botones táctiles circulares, sprint mantenido y recoger contextual. MSAA 2x solo mundo abierto, alta densidad de pantalla habilitada, textura de microdetalle repetible con mipmaps y colores de bioma existentes. Sin alterar geometría, colisiones, semillas ni guardados. Objetivo Free Fire estándar, no equivalencia gráfica demostrada; rendimiento iPhone pendiente.

### AV03 — superficies y carreteras
Material espacial exclusivo del mundo abierto: texturas distintas de suelo y asfalto, manchas, gravilla, fisuras estilizadas, bordes de carretera definidos por distancia interpolada y pintura vial desgastada. UV local periódico para conservar continuidad con origen flotante. Misma malla de 512 triángulos y colisiones; sin cambios de semillas o población. Pruebas de continuidad y ausencia de carreteras falsas actualizadas. Pendiente CI y captura real.

### AV05 — mobiliario y vehículos
Pickup, deportivo y camión importados del paquete existente; normalización a dimensiones objetivo, ruedas conservadas, materiales apagados. Postes, señales, vallas, contenedores y barriles deterministas junto a caminos y edificios. Colisiones y obstáculos de navegación, exclusión de vegetación y cruces, límite de 12 por chunk, detalle reducido lejos. No son conducibles ni saqueables todavía. Pendiente compilación y prueba visual.

### AV06 — barrios y fachadas
Relleno urbano adicional alrededor de intersecciones, hasta ocho lotes por chunk; los cuatro lotes originales conservan sus IDs, posiciones y sorteos. Fachadas de casas, colmados, farmacias, ferreterías y almacenes con ventanas en cuatro lados, marcos, puertas, techos de concreto o inclinados, letreros y envejecimiento. Nuevos lotes pueden aparecer en guardados existentes; no se migran NPC históricos ni se habilitan interiores. Recursos de los nuevos lotes se inicializan por su ID; simulación remota reconoce hasta ocho lotes. Pendiente validación CI y visual.

### AV07 — ambiente audiovisual
Clima audiovisual reproducible por semilla y reloj guardado: despejado, viento, lluvia y tormenta; iluminación adaptada, partículas de lluvia y hojas/polvo en pools acotados, sonidos de viento/lluvia, aves/insectos, crujidos, pasos y combates reales. Reutiliza audio procedural existente y posicionamiento espacial. No altera ruido de IA ni estado de supervivencia. Sin clima físico, truenos realistas ni grabaciones; pendiente verificación audiovisual en dispositivo.

### AV08 — calidad adaptable y balance NPC
Perfiles automático/bajo/equilibrado/alto desde mochila. Densidad, partículas, sombras y presupuesto de construcción ajustables; resolución, radio de streaming y colisiones conservados. NPC del mundo abierto: golpe 10–16 HP, preparación 0.32s, recuperación 1.45s, alcance 1.55m. Daño una vez por golpe y cancelación si pierde el objetivo; simulación remota ajustada. Pruebas añadidas; CI no confirmado para las últimas revisiones.

### PERF01 — hotfix tras reporte de ~10 FPS
Render 3D dinámico (móvil 65/85/100%, PC 72/90/100%), HUD nativo, MSAA solo alto, sombras apagadas en bajo. IA y navegación a 20 Hz con delta acumulado, jugador mantiene física normal. Búsquedas de colisión sin asignaciones de esquinas, omisión de streaming si el vecindario está completo, agrupación de fachadas por material, menos sombras de vegetación. FPS en HUD. Sin medición real; perfiles requieren probar en dispositivo, IA visual a 20 Hz puede mostrar menor fluidez. Modo hordas conserva escala y MSAA al salir.

### PERF02 — diagnóstico desde móvil
Mochila → Diagnóstico FPS (30 s). Se cierra la mochila automáticamente; jugar durante la captura. Al terminar, abrir mochila y pulsar Copiar informe FPS; pegar JSON en el chat. También queda en user://performance_report.json. Registra intervalos reales entre frames, tiempos CPU por módulo, llamadas de dibujo, primitivas, nodos, memoria si disponible, chunks/actores y ajustes gráficos. No sube datos ni mide directamente tiempo GPU; algunos contadores pueden devolver cero en ciertos backends. Pruebas de agregación añadidas; pendiente ejecución real y verificación de portapapeles iOS.

### PERF03 — CPU navigation
Spatial obstacle index (8m buckets), rebuilt on chunk membership changes. Queries inspect only buckets overlapping the segment; exact existing collision test retained. Target selection skips farther candidates before line-of-sight and reuses verified visible targets. Survivor threat queries visit only cells intersecting the 9m range. No population, graphic quality or simulation frequency reductions. Tests added; device benchmark pending. Index callers changing obstacles in-place must rebuild explicitly.

### UX — pantalla de muerte
El mundo abierto detiene simulación y controles al morir y muestra un modal táctil con cargar último guardado vivo (incluida copia de seguridad), nueva partida con confirmación y menú principal. No se sobrescribe ni borra el guardado al morir. Pruebas de modal, controles, pausa y confirmación añadidas; pendiente ejecución en dispositivo.

### OPT01–04: loading, predictive generation and visual pooling
Graphical open-world entry displays actual generated chunk count, freezes simulation and controls, prepares nearby models and renders warm-up frames before unlocking. Headless tests retain synchronous initialization. Predictive worker generates mesh arrays and deterministic decoration data only, with one thread and four ready chunks; scene and physics creation remain on main thread. If prediction misses, synchronous generation remains as fallback. Reuse bounded zombie, survivor and wildlife visual pools. No new quality reduction. Initial loading and worker lifetime need on-device verification. Scene integration is not yet split into individual time-budgeted building stages; GPU warm-up is best effort, not all shaders guaranteed.

### OPT streaming and CPU follow-up
Runtime chunk assembly is staged: terrain, individual buildings/trees/props, cover, promotion; a single mobile stage per physics tick, up to three desktop stages under a soft cap. Initial loading still uses complete chunks behind the overlay. Cancel obsolete staged jobs, keep incomplete chunks out of the logical available set. Worker data is prioritized for missing chunks. Distant idle zombies >35m without noise or nearby targets are staggered across four ticks with elapsed time accumulated; near combat retains full rate. Vehicle materials and up to 128 identical collision shapes are shared. Report includes stage peaks and prediction statistics. A single indivisible mesh/collider stage or fallback can still exceed budget. No HLOD or full animation LOD in this commit. Tests added, not executed here.

### OPT07–08 / OPT11 partial: chunk vegetation batching and animation LOD
Every tree retains its exact trunk collision and deterministic crown transforms. Rendering uses up to seven MultiMesh batches per chunk (trunks, 3 crown tints, 3 lobe tints), with near/medium/far crown meshes and unchanged near geometry. NPC skeletal playback beyond 15m samples at 10 Hz except attacks; close models use normal animation. Godot built-in frustum culling still applies to each chunk batch. True building HLOD and occlusion culling are deferred until measured; no claim of completed device stress validation. Diagnostic report tracks pooled visual counts, staged work, and prediction. Regression assertions added for preserved tree collisions and batch count.

### OPT12 — repeatable performance capture
Run the diagnostic standing still and then moving continuously across new chunks at the same visual settings. The report now measures real player displacement, builds/stages/prediction hits during the capture, resets historical stage and queue peaks, and counts frame intervals over 33.34ms and 50ms. Existing headless stress tests now also compare threaded and synchronous preparation and ensure worker cleanup. These are verification tools, not completed iPhone stress results. The visual overlay, staged integration, pooling, animation changes and threaded generation must be tested on device. Building HLOD/occlusion and exhaustive physics/memory tuning are not yet complete.

### OPT05/09/10/11 follow-up
Distance tiers now include survivors and animals; near threats and attacks remain responsive. Visual interpolation is independent of logical positions. Trees share one static body per chunk with all original collision shapes. Far building clusters group matching surfaces across buildings, keeping geometry and collision unchanged. Mobile static-memory soft budget trims idle pools and detached chunks with hysteresis; it is not an OS memory guarantee. Previous CI failure was a stale instant-hit assertion; the test now checks windup then contact. Occlusion culling is not forced for the mobile compatibility renderer; chunk grouping and normal engine frustum culling are used instead. Full iPhone and new CI validation remain necessary.

### OPT closeout validation notes
Optional engine occlusion culling is now supported by inset box occluders on solid buildings when `rendering/occlusion_culling/use_occlusion_culling` is enabled before launch. Default off: CPU occlusion costs can outweigh benefits in open areas, especially with the measured CPU bottleneck; compare two device runs before enabling. Extended tests check cluster visibility and staged streaming resource bounds. Initial warmup now covers the full visual spawn budgets, and the death screen freezes visual adapters. No local Godot executable or network clone available in the authoring environment; new headless and iOS runs must confirm changes. No verified long-duration memory leak resolution or 60 FPS target claim.

### GFX01 — surface art and lighting
Shared deterministic 256px mipmapped tiles for grass/soil, asphalt, weathered plaster, roof tiles, bark and foliage. Terrain retains its three existing texture samples; no added terrain triangles, dynamic lights or draw calls for the new materials. Roof and wall resources remain cached by palette; vegetation retains its instancing. Sun and ambient colors now vary with time/weather. Procedural textures are generated once per process and shared; first-load cost and visual quality need device verification. No new photorealistic models or verified Free Fire parity claimed.

### GFX02–GFX10 art pass
Reworked building silhouettes and Caribbean facade details (paint bands, awnings, window grilles, rooftop water tanks), shared tropical palm mesh in existing tree batches, imported CC0 German shepherd and three roadside models, stable character/vehicle palettes, weather fog and wet asphalt, one bat-impact particle pool and one contact-shadow batch. Existing combat rules, collision descriptors, population and quality scale remain unchanged. Asset/particle/weather checks and a separate graphical open-world capture step added to CI. These are authored changes, not verified screenshots or measured Free Fire parity. Godot and iPhone validation required. Survivor/zombie meshes are still the original stylized kit, not new photorealistic characters.

### COMBAT01 — committed attack timing
Open-world player windup 0.30 s, recovery 0.38 s, contact once after windup using the committed aim and current position, no damage at button press; movement slowed and sprint disabled during swing. Bag/death cancel pending impact. Actor root owns aiming, visual owns imported rig correction. Slash clip manually sampled against the attack clock, provisional contact fraction 0.45 (requires visual verification). Survivor strike timing now uses its actual 0.32 s windup. Zombie hit/death visual response and bounded retirement reuse existing nodes; combat damage unchanged. Regression checks authored, not executed here. Target budget ~100 MB exported content, not arbitrary source padding; source tree was 18.7 MB before this revision. No measured export size or iPhone timing claim.

### COMBAT02 — craftable weapons
Bat/reinforced bat, axe and spear profiles include damage, reach, contact and recovery timings. Craft/equip in backpack, explicit ownership, unique inventory items and old-save defaults. Axe and spear use bundled existing CC0 models; spear selects Stab. Existing horde weapon indices preserved. Export size not yet measured; no artificial assets added to approach 100 MB. New tests authored, execution pending.

### Build-size budget
Aim around 100 MB of useful game content, not padding. The Windows and unsigned iOS Xcode export workflows now attach `size-report.json` with real build directory size, package and separate PCK size when available, and source asset totals. An unsigned Xcode project is not an installed IPA; the actual iPhone size still needs a signed export or device measurement. At COMBAT02, the repository tree was 18,750,024 bytes, including 18,033,643 bytes of assets. Budget is a planning target, not a verified export size.

### SURV01 — survival conditions and camp processing
Zombie damage now adds bleeding and infection; bandages and antiseptic treat them. Rain/wetness, temperature, sickness from unsafe consumption and inventory burden affect health or movement. Camp cooking, charcoal water purification and local rain collection are resource transactions. New fields are validated in existing saves with defaults for old saves. These are game abstractions, not real-life treatment instructions. New regressions authored; actual execution pending. The ~50 MB survival allocation is a content budget, not padding.

### SURV02 — hunting and finite foraging
Harvest branches from nearby trees and herbs from flower records; depleted resources persist and cannot be repeatedly farmed. Existing building loot includes medical/unsafe-water items. Player melee prioritizes zombies; if no zombie is hit, the same reach, facing and obstruction rules apply to pigs/chickens. Hunting yields persistent finite carcasses indexed by chunk; a nearby text marker and existing loot input collect raw meat. Inventory capacity prevents loss when full. Dogs are not hunted. No new AI simulation or high-cost meshes. Carcass presentation is a simple marker rather than a corpse model, and carcass decay/animal reproduction are not implemented. Tests added, validation pending.

### SURV03–07 / SURV09 — functional camp progression
Near a camp, build a warehouse (60 kg), workbench, garden, coop, collector, generator and clinic. Store and retrieve items transactionally, plant/water/harvest crops on saved elapsed time, tame chickens near the coop, feed and collect eggs, fuel power and use the clinic. Weapon condition reduces damage and repair restores it at a workbench. Five persistent skill XP values; combat level improves damage. Old-save defaults and strict module validation. Camp props are compact low-poly functional markers, not freely placed architectural construction. Further work needed for fully traversable interiors, drivable vehicles and advanced profession trees. Tests added; validation pending.

### SURV08 / SURV11 — instanced interiors and advanced injuries
Enter a nearby building only without a zombie threat; one compact roofless interior with physical walls and shared finite supply stock, exit back to the exterior. This initial interior pauses exterior simulation, has no interior enemies, and requires leaving before saving. Pain and trauma persist, splints reduce severe injury, one chosen profession starts a skill bonus. Existing saves default missing fields. This is not yet a seamless multiroom building system.

### SURV10 — usable utility transport
Restore one player-owned pickup at a workbench when there is free ground. Fuel, condition, parked coordinates and orientation persist. Enter/exit near it, steer with existing mobile/desktop movement, vehicle-size collision and a clearance check when turning. Travel consumes fuel/condition; repair/refuel use inventory. No attacks while driving, save only parked. This is an initial arcade utility vehicle (not a suspension/traffic simulation); the original abandoned vehicles remain decorative. No new external assets. Tests cover model state, not real on-device driving.

### SURV12 — integration and balance checks
Specific supply selection with live stock quantities, camp recipe costs in the backpack, lazy utility vehicle visual allocation, conservative vehicle streaming boundary, resource conservation over 1000 transfers and 1800 simulated seconds, and save/legacy/malformed stock checks. These tests are model-level and do not establish mobile frame rate or real steering quality. All twelve survival categories now have initial functional implementations; advanced free placement, continuous multiroom interiors, full traffic/vehicle physics, animal breeding, expanded art and long device stress testing remain outside this initial release. The 50 MB content budget is not yet filled or measured as an exported subsystem.

### INT06 — iluminación, desgaste y audio interior
Los seis tipos de interiores usan relleno suave y dos focos de ventana que responden a la hora, clima y estado de ventanas. Solo un foco proyecta sombras en calidad equilibrada/alta; bajo las desactiva. El sol y la niebla exteriores se suspenden durante la visita y se restauran al salir. Manchas, grietas y humedad deterministas en tres lotes visuales sin colisión ni cambios de botín. Pasos distintos según material, crujidos, goteos y vibraciones espaciales, y viento/lluvia amortiguados según aberturas. Se conserva el audio de combate interior; los sonidos no emiten eventos de IA adicionales. Pruebas añadidas a la suite interior y capturas diurna/nocturna. Son efectos procedurales originales, no grabaciones ni iluminación física a través de aperturas reales; evaluación visual, sonora y FPS en Windows pendiente.

### INT07 — daños interiores persistentes
En mundo abierto Windows, apunta a una silla, mesa, caja suelta o estantería decorativa y pulsa H para empujar 25 cm, con desplazamiento máximo de 1 m por eje. Tres contactos de arma destruyen un mueble elegible; un golpe rompe una ventana cerrada o atrancada. El sistema comprueba obstáculos, pasos de puertas y actores, actualiza la navegación al mover/destruir y guarda posiciones/daños por edificio. Cristales y restos son decorativos sin colisión. No se destruyen muros, ni se mueven contenedores de botín, ni se simulan fuerzas físicas; no se añaden recursos. Las partidas antiguas siguen siendo compatibles. Guardar requiere salir del edificio. Pruebas de desplazamiento, navegación, destrucción, persistencia y cristales añadidas a la suite existente; ejecución y calidad visual pendientes.

### INT08 — percepción, búsqueda y supervivientes dentro de edificios
Los infectados usan visión local con alcance/ángulo y oclusión, ruido atenuado por obstáculos, memoria de última posición, espera breve y búsqueda en habitaciones alcanzables. No conocen al jugador oculto; los ataques mantienen su blanco hasta contacto. Hasta dos supervivientes reales cercanos entran si buscan suministros, huyen o vuelven a su refugio. Buscan caras accesibles de contenedores, toman una unidad de los recursos finitos existentes, se defienden o se retiran según salud y valor. Se excluyen de la simulación de movimiento/combate exterior durante la visita; HP y recursos son los registros originales. Los infectados que recuerdan al jugador conservan un objetivo exterior al salir. No se crean poblaciones nuevas. La instancia sigue descargándose al salir: no hay todavía simulación simultánea de interiores desocupados, emboscadas humanas coordinadas ni navegación continua sin transición. Pruebas de percepción, reserva y liberación de identidades añadidas a CI; resultado y calidad jugable en Windows pendientes.

### INT09 — ocupación de edificios y refugios
Los residentes reales pueden reclamar su edificio al permanecer cerca de su entrada; facciones hostiles disputan edificios ajenos mediante 12 segundos de presencia exclusiva. Propiedad, progreso de captura y resistencia de barricada se guardan por ID de edificio, independientes del control regional. Los residentes vivos presentes se representan en el interior al visitarlo, sin generar identidades nuevas. En Windows: R dentro de un edificio libre establece refugio propio (2 madera, 1 tela), B junto a su puerta cerrada construye barricada (2 madera, 1 chatarra), T mantenida descansa en un refugio cerrado y sin infectados dentro. Una barricada reforzada aguanta tres acciones de forzar; K desde dentro o J desde fuera en refugio propio permite quitarla, sin devolver recursos. Las facciones pueden usar existencias finitas del edificio para reforzar su entrada al reclamarla. El jugador no pierde refugios mediante capturas automáticas. La simulación de propiedad usa actores y sitios activos a intervalos de dos segundos; edificios descargados conservan su último control, no ejecutan IA 3D ni combates remotos propios. Los NPC residentes que no están cerca no aparecen por arte de magia. El modo hordas no cambia. Pruebas de transacciones, captura y persistencia añadidas; CI y experiencia Windows pendientes.

### INT10 — niveles interiores
En Windows, acércate al descansillo marcado Escalera y pulsa U para subir o N para bajar. La disponibilidad es estable por tipo de edificio y semilla: planta baja, segundo piso en edificios elegibles, sótanos en una parte del mundo y azoteas. Los niveles tienen distribución, muebles, contenedores y aspecto propios; el stock es compartido y finito por edificio. Daños y ventanas superiores guardan IDs independientes. La azotea tiene parapetos y exposición meteorológica; sótanos sin luz de ventanas. La salida al exterior solo está en planta baja. Las plantas se cargan bajo demanda y se retiran del árbol cuando no se visitan; identidades de NPC quedan reservadas en todo el edificio, sin combate simultáneo en plantas inactivas. Un infectado que está cerca del descansillo y recuerda al jugador puede seguirlo al cambiar de nivel. Los peldaños son una representación de corte con transición explícita, no una escalera física continua. La altura del exterior procedural aún no representa el volumen completo de cada interior. Guardar continúa realizándose fuera del edificio. Pruebas de conectividad, llegada segura e independencia de daños añadidas; pendiente CI y prueba Windows.

### INT11 — coherencia dimensional de interiores
El perfil arquitectónico se obtiene del descriptor exterior real, incluidas medidas del piloto Scale V3, orientación de fachada, ancho/profundidad, altura útil, acceso y tipo de techo. Los interiores del mundo usan plantas generadas en metros sin escalar el personaje ni los colliders. Las plantas altas se habilitan únicamente cuando hay altura útil suficiente; los techos inclinados no ofrecen azotea. El acceso y las rutas se ajustan a la profundidad real. Los pares de ventanas principales compatibles conservan posición y dimensiones de fachada; la iluminación se ajusta a esas aberturas. Los edificios complejos (clínicas/colegios) todavía se representan con su envolvente rectangular y no con cada ala; las fachadas laterales y los daños visuales exteriores no se sincronizan todavía. Los interiores siguen siendo escenas de corte con fachada canónica +Z y transiciones, no un volumen 3D continuo en la parcela. La revisión conserva IDs, inventarios y propiedades; los muebles de la distribución anterior pueden tener posiciones incompatibles y se recupera su posición segura si ocurre. Pruebas nuevas de medidas, orientación, acceso y altura de plantas; CI y prueba visual Windows pendientes.

### INT12 — escala y detalle de modelos
Las parcelas del generador regional antiguo se amplían en un segundo paso determinista cuando su separación, pendiente, límites y distancia a las vías lo permiten; IDs y centros se conservan. Los lotes estrechos mantienen su planta compacta, y no se estiran mallas sin actualizar colisiones y descriptores. Los dos renderizadores exteriores reciben un kit de relieve agrupado (marcos, dinteles, vierteaguas, rejas, bisagras, bajantes, zócalos, ventilación y remates), y los edificios del piloto usan mapas fotográficos de superficie existentes. El mobiliario de 17 categorías utiliza mallas originales procedurales con biseles, normales suaves, patas, uniones, cojines, herrajes, cajones y electrodomésticos; recursos compartidos por tipo y materiales existentes. No se añaden descargas externas ni recursos de botín. La escena de captura usa el interior dimensional actual. Se mantienen las mallas originales CC0 disponibles para piezas restantes y referencias. La ampliación de parcelas modifica su volumen sólido y podría exigir recolocar partidas guardadas al lado de fachadas antiguas; validar Windows y carga real antes de dar por terminado el salto visual. Los interiores complejos aún requieren diseño específico y no se afirma calidad fotorealista.

Las casas del piloto usan además el tejado texturizado CC0 ya presente (si se importa correctamente), ajustado a su envolvente de techo original; el mobiliario textil incorpora un mapa normal de tejido procedural compartido. La captura gráfica genera vistas cercanas separadas de una casa del piloto y una regional, además de interiores de día y noche.

### INT13 — vehículos y mobiliario urbano
Los tres vehículos del mundo abierto (sedán deportivo, camioneta y camión) usan mallas originales compartidas con perfiles de carrocería, huecos de rueda, ejes, neumáticos, llantas, cristales inclinados, pilares, parrillas y ópticas. El contorno total se ajusta exactamente al descriptor de colisión; la camioneta restaurada utiliza 2 × 1.85 × 4.85 m. Los modelos antiguos siguen en el repositorio para el modo hordas y referencias, pero no son la ruta normal de vehículos de mundo abierto. Detalles secundarios se desactivan a distancia; no se añaden colisiones decorativas. Contenedores de basura, bidones, postes y señales se sustituyen por mallas compartidas más detalladas. Las fachadas comerciales reciben persianas y rejillas adicionales; no se modifican lotes. La CI genera evidencia de los tres vehículos y verifica límites, materiales, LOD y reutilización. Pendiente validación visual y rendimiento Windows. Los candidatos CC0 externos de Poly Haven (Covered Car, Metal Trash Can, Street Lamp 01) fueron identificados pero no se incluyen sin descarga, comprobación y aprobación visual.

### INT14 — mundo autónomo, densidad y accesos
Revisión poblacional 3: los edificios no implican habitantes; se determinan grupos escasos por semilla y tipo de sector, no por proximidad al jugador. Los actores existentes no se eliminan para reducir densidad. Los supervivientes descansan en refugios en horarios propios, consumen suministros finitos y salen por necesidad; se omiten de objetivos y presentación exterior mientras están dentro. Se inicializa como máximo un sector remoto cada 12 segundos de simulación a partir de coordenadas deterministas del mundo; los sectores no visitados que se inicializan evolucionan con el simulador existente. No se simula todavía el mapa completo a resolución de actor. Las partidas antiguas conservan su revisión poblacional; una partida nueva usa rev3. Entrada señalizada en la fachada real, E/G para entrar, L para forzar, evitando entrar a través de paredes. Se conserva la transición de interiores. Corrección de altura de colisión de camioneta y prueba de frontera ajustada a sus nuevas dimensiones. INT14 prioriza jugabilidad y autonomía a petición del usuario; la integración de nuevos assets externos queda pendiente. CI y prueba Windows pendientes.

INT14 también asigna historias ambientales deterministas a cada edificio (abandonado, evacuado, saqueado o intacto), con suministros iniciales diferentes y distribución de restos exteriores. Los inventarios ya existentes no se reinicializan; estas diferencias se aplican a los sitios nuevos. El HUD indica señales de evacuación/saqueo sin revelar población ni inventarios a distancia.

### INT15 — objetivos persistentes y ecosistema autónomo
Las partidas con revisión poblacional 3 inicializan sectores remotos en una permutación determinista serpenteante de todo el mapa, con un sector por 12 segundos de simulación y sin generar escenas. Los supervivientes pueden mantener una misión de suministro individual a través de varios sectores remotos conocidos, caminar a la entrada real del destino, conservar su ID y consumir stock solo al llegar. Objetivos guardados y validados; se invalidan si el stock se agota o caducan. Los actores locales pueden continuar misiones cuando el destino está cargado; no se simula todavía una ruta continua de actor local a sector frío. Las nuevas partidas dejan de generar caravanas visuales anónimas; las caravanas de partidas antiguas pueden finalizar. Incendios pueden iniciarse en sectores conocidos remotos, independientemente del jugador. Se conservan las reglas existentes de facciones, conflictos y comercio. La inicialización global sigue limitada y progresiva, no simula todos los habitantes desde el primer segundo. Pruebas de rutas, conservación de recursos, identidad y cobertura del mapa; pendiente CI y experiencia Windows.

INT15 limita la búsqueda de cada objetivo a 49 sectores conectados y resuelve la geometría de hasta ocho candidatos. Las misiones remotas también requieren caminar hacia el punto de entrada cuando el destino está dentro del mismo sector; no se entrega botín por estar en la misma celda. Las revisiones antiguas conservan su simulación anterior.

### INT16 — reservas comunitarias y continuidad de habitantes
Los refugios utilizan inventarios de edificios existentes: un residente deposita excedentes y retira comida o agua cuando la necesita, sin generar recursos adicionales. Los trabajadores y recolectores pueden buscar reservas para su vivienda; el regreso se realiza por desplazamiento real. Si una vivienda queda prácticamente sin suministros y el superviviente alcanza otra con reservas, puede cambiar de hogar conservando identidad, facción y mochila. El nuevo hogar se guarda y no se sobrescribe con la asignación inicial. Los objetivos cruzan sectores conocidos activos e inactivos con transferencia de identidad y sin materializar copias. Los sectores fríos sin inicializar siguen fuera de las rutas. La navegación remota es aproximada, no reproduce la física de cada edificio. El comercio colectivo sigue siendo limitado, no una economía productiva completa. Se conserva la prueba de caravanas para revisión poblacional 2 y se añaden pruebas de conservación y transferencia. CI pendiente.

### INT17 — modelos externos realistas
Se integra un catálogo de cinco modelos originales CC0 de Poly Haven (automóvil cubierto, farola, contenedor metálico, mesa y silla de madera) con texturas 1K. El descargador verifica tamaño y MD5 publicados, registra SHA256 y conserva las dependencias glTF; CI importa y verifica límites de malla. La tarea vendor-nature materializa los archivos verificados en la rama después de CI exitosa. No hay descargas en el juego. Un subconjunto de coches estacionados usa el modelo cubierto a corta distancia; farolas y contenedores tienen sustitución cercana y conservan las mallas ligeras a distancia. Mesa y silla usan los modelos externos si están presentes; se mantiene el fallback anterior. No se cambia el volumen físico de vehículos, mobiliario ni edificios. Se añade una captura comparativa. La descarga y la importación real aún deben confirmarse mediante CI; la calidad final en Windows y la sustitución de edificios completos siguen pendientes. Para descargar localmente: `python tools/fetch_realistic.py` antes de importar Godot.

La primera ejecución de CI completó la descarga y verificación de los cinco modelos externos. Las pruebas de importación y captura todavía son necesarias. Las variantes cercanas y lejanas son excluyentes desde la creación de cada objeto.

### INT18 — exploración con propósito
Edificios existentes reciben identidades deterministas: farmacia, primeros auxilios, taller, depósito, colmado, vivienda de evacuación o agrícola. Carteles físicos y detalles dentro de edificios, con suministros especializados al inicializar su inventario compartido; no se regeneran ni añaden NPC. Los edificios visitados se registran en partidas guardadas y en el minimapa local. El botín de edificios se recoge entrando por la fachada; se conserva la recolección natural. Se corrige la prueba INT17 con padre Node3D. CI y revisión visual pendientes. No se han creado edificios enteros ni misiones dirigidas al jugador.

### INT19 — estabilización
Correcciones de simulación remota, bloqueo de objetivos por zombis lejanos, coste de recuento de mallas y HUD. Comparación gráfica y de rendimiento con la base INT18 fijada y una ruta de 30 segundos en la escena real. Ver [auditoría INT19](docs/int19-stabilization.md). La validación física del PC sigue pendiente.

### Fase C (rama de desarrollo)
Antes de abrir Godot, desde la raíz ejecuta `python tools/fetch_c1_house.py assets/models/external_trial/boarded-up-house.glb build/house-review/source.json`. Descarga fijada por SHA-256; el juego no descarga recursos durante la partida. La vivienda externa utiliza CC BY 4.0 (ver ATTRIBUTION.md).

Para C2: `python tools/fetch_c2_buildings.py assets/models/external_trial build/house-review/c2-source.json` (descargas verificadas y fijadas por SHA-256).

C3: gasolinera abierta (modelo adicional en `fetch_c2_buildings.py`), hash fijado; pendiente de prueba de navegación.

C4: `python tools/fetch_c4_buildings.py assets/models/external_trial build/house-review/c4-source.json` (10 candidatos; primeros hashes pendientes de aprobación).
