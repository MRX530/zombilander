# WRLD00 · Estabilidad de Mundo Abierto

Base GFX12b + cf11d63, Windows, Godot 4.7.2 estable, OpenGL Compatibility, Quadro M1200, 1280×720. Semilla 194, aparición (16,16), calidad Alta manual. Ruta automatizada con el controlador físico habitual: D durante 10 s, A durante 10 s y D durante 10 s. Para repetir desde el proyecto: godot --windowed --resolution 1280x720 --rendering-method gl_compatibility --script res://tools/wrld00_capture.gd. La línea WRLD_CAPTURE contiene fotogramas, secciones de CPU y muestras de población. Los contadores de navegación corresponden a la última muestra de un segundo.

| Captura | FPS | P95 ms | Máximo ms | Distancia m | Grafos | Aciertos | Grafos fallidos |
|---|---:|---:|---:|---:|---:|---:|---:|
| Base | 59.32 | 30.48 | 135.50 | 89.53 | 231 | 1383 | 0 |
| 1 | 59.48 | 30.57 | 126.01 | 89.21 | 138 | 3026 | 0 |
| 2 | 59.60 | 29.30 | 121.87 | 89.44 | 133 | 3045 | 0 |
| 3 | 59.40 | 30.56 | 157.53 | 89.34 | 139 | 2989 | 0 |

| CPU media por fotograma, ms | 1 | 2 | 3 |
|---|---:|---:|---:|
| Streaming | 0.299 | 0.303 | 0.296 |
| Supervivientes | 2.097 | 1.915 | 2.068 |
| Zombis | 1.422 | 1.193 | 1.448 |
| Física de scripts completa | 5.248 | 4.844 | 5.231 |

**Verificado en dispositivo.** El promedio ronda los 60 FPS. El streaming alcanzó 114.61, 113.14 y 127.00 ms en su llamada más lenta. La puerta ST08 sigue abierta. En la ruta de referencia actual no se reprodujeron los 560 fallos históricos. Se contaron respectivamente 871/874/908 solicitudes con destino sólido, 397/400/392 cambios de objetivo de rutas positivas y 98/94/98 entradas invalidadas por reconstrucción del índice. Son solicitudes y entradas de caché, no agentes únicos. Ningún intento de búsqueda devolvió un camino vacío. Estas cifras no permiten reasignar causas a la captura histórica.

**Corregido en código.** La predicción se calcula con la intención original; el alcance pasa de 20 m a 32 m a pie o 48 m conduciendo. Ante un borde frío, el controlador modula la velocidad según el espacio preparado y muestra «Cargando terreno…». Conserva la comprobación de rotación y de colisiones del vehículo. Un objetivo móvil puede conservar la ruta si siguen libres tanto el primer segmento como el tramo hasta el objetivo actualizado. No cambian las cuotas de población ni la frecuencia de IA.

**Reutilización.** SET01 (f9e240f), SET01.1 (ba0ea92) y SET02 (b4975d1) son antecesores de la rama. Se conservan settlement_catalog y settlement_layout para identidad, anclas y pertenencia, y settlement_residents y resident_routine para hogares, residentes y ocupaciones. Sigue vigente la puerta ST00–ST08. La ampliación autorizada se limita a Mundo Abierto, por fases y con revisión del propietario. Hordas continúa congelado.

**Pruebas.** open_world_alpha comprueba ralentización positiva, aviso, giro de vuelta y recuperación del paso; open_world_survivors verifica un cambio de destino con segmentos válidos, invalidaciones y metas sólidas. Ambas suites se ejecutan en CI, y se incorpora survivors al trabajo nativo de Windows. En el equipo local pasaron integración de Mundo Abierto, 626 comprobaciones de supervivientes, 64 de optimización y 34 de persistencia.

**Abierto.** P95 ≤20 ms, ausencia de tirones graves, reproducción de la ruta histórica y aceptación humana del comportamiento con vehículo. Un panel de diagnóstico o un ensayo sintético de colisión no acreditan la sensación de una partida humana.

## Cruces diagonales y vehículos

El límite de velocidad inspecciona todo el recorrido de la huella del personaje o del vehículo. Esto incluye un chunk lateral que la huella puede tocar brevemente en una diagonal aunque el inicio y el destino estén en chunks listos. Para el vehículo se usa un rectángulo conservador alineado con la cuadrícula que incluye el largo del parachoques según el giro. La suite open_world_alpha comprueba los dos casos.

## Tirones al incorporar personajes

Medición en Windows con Godot 4.7.2, OpenGL Compatibility, Quadro M1200, 1280 × 720, semilla 194, calidad Alta manual y la misma ruta D/A/D de 30 segundos. La referencia bd13097 solo incorpora marcadores de diagnóstico. La preparación de variantes de infectados y supervivientes se distribuye durante la pantalla de carga de escritorio y reutiliza el límite existente de modelos. La simulación de población conserva sus límites y su cadencia.

| Captura | FPS | P95 ms | Máximo ms | Fotogramas >50 ms |
|---|---:|---:|---:|---:|
| Referencia instrumentada | 59.84 | 23.50 | 103.83 | 1 |
| Variantes preparadas 1 | 60.00 | 21.93 | 29.58 | 0 |
| Variantes preparadas 2 | 59.97 | 22.23 | 35.46 | 0 |
| Variantes preparadas 3 | 59.99 | 21.83 | 29.25 | 0 |

| CPU por módulo | Referencia, media ms/fotograma | Preparado, rango de medias | Referencia, máximo por llamada | Preparado, mayor máximo |
|---|---:|---:|---:|---:|
| Presentación de infectados | 0.092 | 0.035–0.038 | 81.478 | 0.625 |
| Presentación de supervivientes | 0.042 | 0.021–0.023 | 27.535 | 0.633 |
| Audio de encuentros | 0.003 | 0.002–0.003 | 0.069 | 0.178 |
| Sombras de contacto | 0.031 | 0.026–0.028 | 0.231 | 0.278 |
| Streaming | 0.335 | 0.259–0.324 | 10.501 | 10.675 |
| Física completa de scripts | 3.190 | 2.402–2.611 | 88.340 | 16.198 |

Una toma posterior terminó antes de tiempo y se reemplazó. El máximo de memoria estática de Godot durante el recorrido pasó de 79.1 a 82.5 MiB. La preparación añade trabajo durante el arranque y no se cronometró el tiempo de esa pantalla. El criterio P95 de 20 ms y la prueba sostenida de 30 minutos siguen abiertos.
