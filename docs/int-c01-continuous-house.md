# INT-C01 — entrada continua, prototipo de planta baja

Base: `art/casa-modelo` (186aab29a55c5602c4a1fc8d3020a010b736e742). Solo seed 194, `building:-1:0:3`. Activado con `continuous_green_enabled` en la escena de exploración. El resto de edificios conserva su implementación previa. No cambia ningún archivo de los modelos aprobados.

- Interior físico de 6 × 8 m, hijo de la vivienda, transformación y elevación reales. Se prepara a 9 m del acceso y se libera a más de 13 m, fuera del interior.
- E/G abre la puerta. El motor del jugador cruza el umbral de 0.90 m sin cambiar coordenadas de forma instantánea. La rampa de acceso de pendiente real salva el desnivel de terreno. Los estados y el identificador de sitio anteriores se reutilizan.
- Recorte de cubierta y muros próximos a cámara; mallas de fachadas lejanas derivadas del modelo R15. Se restaura la arquitectura al salir. Se separa la hoja horneada de la puerta interactiva al preparar la vivienda y se restauran los recursos originales al liberarla.
- La calle, los actores exteriores y el sol siguen visibles. La dirección de ataque se transforma a coordenadas locales del interior. Los actores admitidos en el encuentro no se duplican en su presentador exterior.
- Prueba reproducible: `godot --headless --path . --script res://tests/continuous_house_play.gd`. 37 comprobaciones, 0 fallos; máximo desplazamiento de 0.059 m por paso físico. Prueba GL Compatibility con 3 capturas: 24 comprobaciones, 0 fallos (antes de ampliar el contrato de pruebas; mismo código del juego). Regresiones: `house_model_play` (modo legado explícito), `house_tile_variant_play`, `open_world_interior_combat`, `open_world_interior_play` sin fallos.

## Límites de esta etapa

No incluye navegación continua de NPC/zombis: todavía se admiten mediante el adaptador de encuentros existente. No incluye escaleras, niveles superiores ni todas las viviendas. El recorte está preparado para la cámara fija actual; la visibilidad del jugador detrás de una vivienda desde la calle y el acabado de los cortes requieren refinamiento. La rampa es una solución de prototipo, no una aprobación artística final. Las ventanas exteriores no tienen sincronización visual completa con el estado de sus fixtures interiores. El guardado sigue permitido desde fuera (se conserva el contrato anterior). Rendimiento en GTX 1070 y Windows todavía no medido; pruebas gráficas en llvmpipe/OpenGL.
