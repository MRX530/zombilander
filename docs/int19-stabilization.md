# INT19 — estabilización sin ampliar alcance

Base de comparación: 26f9ce37b8d243e1edb4dae5c3bb458a46c41953 (INT18 y modelos ya materializados).
Auditoría independiente aportada por el propietario: 40 pruebas ejecutadas, 73–75% de sectores sin zombis en cinco semillas, 17 supervivientes en 81 sectores para la revisión 3, pico de streaming 2702141 microsegundos en una prueba de optimización, advertencias ObjectDB al cierre. La revisión de Claude antecede al último commit; no se interpretan esos números como FPS de la versión actual.

Correcciones: acelerar inicialización remota de un sector cada 12 s a uno cada 3 s, mantener población fija y presupuesto por tick; no consumir presupuesto de evolución en sectores sin actores; registrar retraso muestreado; evaluar peligro cercano y no cualquier zombi del sector; cachear recuentos de triángulos de mallas importadas; corregir botones con salto de línea literal y ocultar las existencias de edificios desde fuera.

La prueba gráfica INT19 ejecuta la ruta D/A/D de 30 segundos con la escena real, sin teletransportar ni desactivar física, calidad alta, 1280x720, usando la misma herramienta sobre la base fijada y el nuevo commit. Conserva tres capturas y JSON por versión, logs, tiempo de arranque y métricas de CPU/memoria/streaming. Es una comparación en llvmpipe, no una certificación de FPS en una GTX 1070 o Quadro M1200. La ruta falla si no se mueve el jugador. No se presupone mejora numérica antes de ejecutar.

Pendiente: prueba física Windows, inspección humana de capturas, fugas ObjectDB al salir, ritmo de simulación al aumentar número de sectores, validación de las nuevas métricas. No se fusiona a main; no se declara estable hasta obtener evidencia.

## INT19.01 — planificador proporcional (prueba local Godot 4.7.2)

Se sustituye el presupuesto fijo de cuatro sectores por segundo para revisión 3 por un barrido proporcional al número de sectores conocidos, con objetivo de ocho segundos, cuota fraccionaria repartida entre pasos de física y avance máximo de 12 segundos por sector/actor. Se impide avanzar dos veces el mismo sector en un segundo lógico durante recuperación de deuda. Las revisiones antiguas conservan el planificador fijo; no se altera la cadencia de inicialización, densidad ni formato de guardado.

| Tiempo simulado | Retraso máximo anterior (s) | Nuevo (s) | Sectores con retraso >12 s nuevo |
|---|---:|---:|---:|
| 300 s | 7 | 7 | 0 |
| 1200 s | 339 | 7 | 0 |
| 2400 s | 1263 | 7 | 0 |
| 3600 s | 2309 | 7 | 0 |

Prueba independiente con 4096 sectores preinicializados, 1800 pasos de 1/60 s: 1398 sectores con actores, 463 humanos, 1419 zombis, retraso máximo de sectores/actores 8 s, cero sectores con retraso >12 s. Tiempo local de simulación global aislada: media 0.340 ms, P95 1.541 ms, pico 8.386 ms; máximo nueve sectores inspeccionados por llamada. Guardado/restauración válido en las cuatro muestras de tres días y en el mapa completo. La prueba de deuda antigua recupera una célula sin avanzar dos veces por segundo. Se ejecutaron también global (297), supervivientes (626), residentes (77), persistencia (62), exploración (14) y alpha de mundo abierto: cero fallos. Persistencia aún advierte seis objetos sin liberar al salir (INT19.03).

No es una medición de FPS ni de GPU física. La población tras tres días cambia de 104 a 72 humanos porque la simulación avanza con menos retraso; el equilibrio de supervivencia requiere análisis INT19.09, sin aumentar ni regenerar población artificialmente. Guardados con grandes deudas históricas se recuperan gradualmente, no se desecha tiempo remoto deliberadamente. No se garantiza el mismo retraso máximo bajo cualquier carga, pausa o mapa de 128x128. Prueba reproducible: `godot --headless --path . --script res://tests/open_world_remote_scheduler.gd`. CI añadida en Linux y Windows.
