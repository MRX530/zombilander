# M8 C7.7 — rendimiento y streaming de arquitectura

Estado: C7.7.5 medida; C7.7.6 regresiones funcionales aprobadas (111 comprobaciones, 0 fallos). Meta de draw calls abierta. C7.6: aprobación visual comunicada explícitamente por el usuario el 6 de diciembre de 2026, sin recapturas. No constituye cierre de rendimiento en GPU física.

## Evidencia

- Baseline original: [47627630285](https://github.com/MRX530/zombilander/actions/runs/47627630285).
- Auditoría inicial: [47628977885](https://github.com/MRX530/zombilander/actions/runs/47628977885), 1921 llamadas, 1104 atribuibles a 17 ScaleAssembly.
- Streaming de casa modelo: [47639862882](https://github.com/MRX530/zombilander/actions/runs/47639862882), pico de trabajo 306.274 a 29.569 ms.
- Casa de tejas: [47641715094](https://github.com/MRX530/zombilander/actions/runs/47641715094), perfil aprobado; contrato antiguo falló. Pico 46.236 a 32.705 ms; [47642516179](https://github.com/MRX530/zombilander/actions/runs/47642516179) verifica equivalencia de geometría, colisiones y navegación contra la versión anterior con la vivienda habilitada.
- Comparación integral: [47642852732](https://github.com/MRX530/zombilander/actions/runs/47642852732). Baseline 8577ac20ebf0d8508923ece9cb790fc074ba03e1 frente a 62c7768f2254474eaab4bee654d20b46aadda84b.

## Comparación controlada

Mismo runner AMD EPYC 9V74 (4 hilos), Mesa llvmpipe LLVM 22.1.2, OpenGL 4.6, Godot 4.7.2, GL Compatibility, 1920×1080, calidad 2, semilla 194, 180 frames por fase. No hubo capturas ni evaluación visual. No equivale a una GTX 1070.

| Fase | FPS antes → después | p95 ms | Draw calls | Nodos pico | Memoria estática MiB |
|---|---:|---:|---:|---:|---:|
| Estacionaria | 0.925 → 1.033 | 1095.136 → 997.925 | 1923 → 1540 | 3063 → 3096 | 120.270 → 120.784 |
| Recorrido urbano | 1.174 → 1.335 | 1479.093 → 1286.854 | 2021 → 1611 | 3063 → 3096 | 129.505 → 130.019 |
| Estabilizada | 9.780 → 10.731 | 115.772 → 100.452 | 679 → 536 | 2434 → 2455 | 121.240 → 121.807 |

Las seis fases terminaron con 25 chunks presentados. El pico de frame estabilizado empeoró de 135.170 a 158.208 ms (+17.0%); la memoria estática creció menos de 0.5% y los nodos hasta 1.08%. Los FPS aumentaron entre 9.7% y 13.7%. Las llamadas disminuyeron aproximadamente 20%, pero el objetivo inicial de menos de 1200 no se alcanzó en las dos fases urbanas. No afirmar cumplimiento del objetivo ni estabilidad absoluta.

## Regresiones y límites

C7.7.6 aprobó los contratos específicos en [47644522528](https://github.com/MRX530/zombilander/actions/runs/47644522528), commit 41100a6a61d90600172772cfe3855605a5a6bd12: streaming/LOD 64 comprobaciones, ocultación de cámara 6, parcelas multichunk 41; cero fallos. Pruebas headless: la ocultación de instancias que exige renderizador real queda pendiente. El hospital y la estación conservaron dos chunks ocupados, escala 1.0 y huellas 26.2×16.1 y 12.0×16.4 m respectivamente. Límites observados: caché 8/8, preparados 4, campos en preparación 6. No se repiten los perfiles previamente aprobados. La meta de 1200 llamadas sigue abierta; el cierre funcional no equivale al cierre de optimización. No se reducen edificios ni se cambia el catálogo de modelos para cumplir una cifra. El usuario comunicó su visto bueno de C7.6; no se repite la evaluación visual ni se realizan capturas. No se modifica main ni la rama regional.

## Validación local pendiente

En Windows con GTX 1070, ejecutar la misma prueba del workflow C7.7.5 con ambas revisiones, mismos recursos, resolución 1080p y calidad 2; registrar adaptador real, driver, FPS, p95, máximo, draw calls, nodos, memoria y chunks. Repetir si existe variación por carga externa. Verificar que las nuevas optimizaciones conservan la ocultación de cámara, entradas y techos. La meta <1200 sigue abierta; cualquier optimización adicional debe preservar materiales, transformaciones, sombras y colisiones y partir de evidencia.

## C7.7.7–C7.7.9

- C7.7.7: agrupación entre edificios descartada (1538 → 1536, restauración 1538, run 47645010360).
- C7.7.8b: fachadas de dos plantas, 144 fuentes agrupadas en 47 lotes, 1538 → 1484 llamadas en llvmpipe (run 47648804818); mezcla general descartada por reducción nula.
- C7.7.9: integración por piso, orientación, material, tamaño y semántica; puerta y techo independientes. Validación de producción y de entrada/escaleras/salida en curso. No se declara alcanzada la meta de 1200.

- C7.7.9b aprobada: run 47665189933, commit 5bce721. 265 comprobaciones de equivalencia y 24 de tránsito físico, cero fallos. Misma escena llvmpipe: 1538→1484 draw calls, p95 871.857→870.210 ms, FPS 1.15258→1.15363, memoria 121.310→121.300 MiB. Meta <1200 y GPU física pendientes.
- C7.7.10: experimentos reversibles para normalizar cajas de fachadas y agrupar accesorios estáticos de carretera; no se cambia producción hasta verificar beneficio y equivalencia.

- C7.7.10 run 47665961511: normalización de fachadas descartada (1484→1482). Accesorios estáticos de carretera: 19 mallas→6 lotes, 1484→1456, restauración 1484; llvmpipe, no GTX1070.
- C7.7.11: agrupación local por chunk después de LOD, sin vehículos; restaura fuentes antes de cambiar nivel y reconstruye lotes con materiales/sombras actuales. Validación de equivalencia y rendimiento pendiente.

- C7.7.11 run 47666926315, 149/0 checks: 1484→1456 llamadas; FPS 1.2934→1.2806, p95 791.996→819.042 ms, memoria 121.401→121.442 MiB; mejora de llamadas, no de tiempo de cuadro en llvmpipe.
- C7.7.12: agrupar únicamente superficies públicas estáticas por material y chunk, conservar vértices, normales, UV de mundo, sombras desactivadas y patios privados independientes; mide costo de construcción y atribución residual. Pendiente CI.

- C7.7.12 falló: run 47667620364, 720/759 discrepancias de equivalencia, 1456→1458 llamadas. Descartado; town_dressing.gd restaurado exactamente a 74aba06. No se flexibiliza el contrato fallido. Inventario residual: 11 historias ambientales, 121 mallas/superficies, todas con sombras.
- C7.7.12b: agrupa cajas idénticas de historias estáticas por material/sombra/capa dentro de cada raíz, mantiene los colliders y recursos originales. Prueba A/B y equivalencia pendientes.

- C7.7.12b run 47668279030: 124 cajas / 39 lotes, 216/0 checks; 1456→1347 llamadas, FPS 1.0392→1.0267, p95 968.474→1013.406 ms, restauración 1347. No mejora de frame demostrada en llvmpipe.
- C7.7.13: agrupa árboles de calle con malla idéntica en todos los LOD; excluye árboles especiales y de parque. Conserva recursos, sombras y colliders. Cámara compacta instancias visibles según intersección individual y restaura transformaciones CPU. Validación pendiente.
