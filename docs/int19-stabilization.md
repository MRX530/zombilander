# INT19 — estabilización sin ampliar alcance

Base de comparación: 26f9ce37b8d243e1edb4dae5c3bb458a46c41953 (INT18 y modelos ya materializados).
Auditoría independiente aportada por el propietario: 40 pruebas ejecutadas, 73–75% de sectores sin zombis en cinco semillas, 17 supervivientes en 81 sectores para la revisión 3, pico de streaming 2702141 microsegundos en una prueba de optimización, advertencias ObjectDB al cierre. La revisión de Claude antecede al último commit; no se interpretan esos números como FPS de la versión actual.

Correcciones: acelerar inicialización remota de un sector cada 12 s a uno cada 3 s, mantener población fija y presupuesto por tick; no consumir presupuesto de evolución en sectores sin actores; registrar retraso muestreado; evaluar peligro cercano y no cualquier zombi del sector; cachear recuentos de triángulos de mallas importadas; corregir botones con salto de línea literal y ocultar las existencias de edificios desde fuera.

La prueba gráfica INT19 ejecuta la ruta D/A/D de 30 segundos con la escena real, sin teletransportar ni desactivar física, calidad alta, 1280x720, usando la misma herramienta sobre la base fijada y el nuevo commit. Conserva tres capturas y JSON por versión, logs, tiempo de arranque y métricas de CPU/memoria/streaming. Es una comparación en llvmpipe, no una certificación de FPS en una GTX 1070 o Quadro M1200. La ruta falla si no se mueve el jugador. No se presupone mejora numérica antes de ejecutar.

Pendiente: prueba física Windows, inspección humana de capturas, fugas ObjectDB al salir, ritmo de simulación al aumentar número de sectores, validación de las nuevas métricas. No se fusiona a main; no se declara estable hasta obtener evidencia.
