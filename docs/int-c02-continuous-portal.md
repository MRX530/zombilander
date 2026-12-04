# INT-C02 — navegación continua del piloto R15

Base: `feat/continuous-interiors` (`05d59276ac9a44edb21d15ae3b3bafbab281b097`). Alcance: casa verde `building:-1:0:3`, semilla 194, planta baja. No modifica mallas, texturas, viviendas aprobadas ni main.

## Implementación

- Dominio local del corredor de 1,80 m, conectado a la rampa y al vano real de 0,90 m. El AStarGrid2D incorpora el corredor únicamente en la vivienda continua; el resto mantiene las reglas anteriores. El radio de movimiento y la puerta limitan el paso; las paredes laterales no son transitables.
- Admisión en la coordenada plana real de un actor existente, con altura interpolada sobre la rampa. No hay creación de nuevas identidades de población. Las reservas excluyen los actores de la IA y presentación exteriores; al cruzar el punto de salida se actualiza la posición autoritativa y se devuelve la identidad a la población exterior.
- El encuentro permanece activo al salir el jugador. Los zombis siguen la puerta si persiguen al jugador exterior y no hay supervivientes dentro; los supervivientes que se retiran recorren el corredor en lugar de desaparecer en el descansillo. La puerta cerrada bloquea ambos sentidos, y no puede cerrarse sobre un actor del encuentro.
- La navegación exterior redirige metas que ya apuntan a esta vivienda hacia el acceso; no se crea un objetivo de ataque ficticio. Los ataques de jugador desde fuera usan el corredor cuando corresponde y excluyen identidades reservadas del combate exterior legado.
- Se conserva la simulación de HP, necesidades y muerte de las identidades existentes. Las vistas exteriores reservadas se retiran del presentador y se reciclan.

## Pruebas realizadas

`godot --headless --path . --script res://tests/continuous_portal_play.gd`: 22 comprobaciones, 0 fallos. Usa identidades reales ya presentes en el modelo de población, con colocación inicial controlada para cada escenario. Verifica entrada/salida del infectado y del superviviente, puerta cerrada, paredes, reserva, altura de rampa, y recorrido autónomo del zombi desde fuera mediante el bucle de física normal de la escena (sin asignar su posición durante el recorrido). El escenario de persecución se aísla de supervivientes que desviarían legítimamente al zombi. Desplazamiento plano máximo medido durante el corredor: 0,025834 m por paso de 1/60 s.

Regresiones headless: `continuous_house_play` 37/37, `house_model_play` 8/8, `house_tile_variant_play` 10/10, `open_world_interior_combat` sin fallos. Entorno Godot 4.7.2, Linux. Las capturas de revisión se generan con `--output=...` y GL Compatibility.

## Límites del piloto

- No es una migración de todas las casas ni una malla vertical. No hay escaleras físicas ni navegación por ventanas. El corredor está limitado a tres zombis y dos humanos. La persecución desde la calle se validó con un zombi aislado; la ruta exterior de supervivientes hacia el acceso no se probó de extremo a extremo.
- Durante el encuentro activo se conserva el actor autoritativo, pero la posición interior local no está serializada en el esquema de guardado. Al descargar el chunk se vuelve al mecanismo de liberación legado: la persistencia exacta de NPC en interiores lejanos o tras recargar partida sigue pendiente. No equivale a simulación continua de interiores descargados.
- No se validó el rendimiento real en Windows/GTX 1070 ni la circulación de una horda grande por el umbral. La entrega es una base experimental en una rama separada.
