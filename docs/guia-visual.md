# Zombilander — Guía visual: El barrio olvidado

Dirección elegida: realismo tropical (1). Referencias de estudio: Project Zomboid (lectura isométrica), Kenshi (atmósfera), barrios dominicanos reales. No copiar diseños ni recursos de otros juegos. Godot 4.7.2, GL Compatibility, Windows; GTX 1070 como equipo objetivo. No alterar sistemas de juego.

## Paleta y escala
| Uso | Color sRGB orientativo |
|---|---|
| Oliva profundo | #394331 |
| Follaje medio | #68734C |
| Paja y tierra | #A09677 |
| Óxido | #8D6049 |
| Asfalto y metal | #555957 |
| Cemento y pintura envejecida | #C1B8A0 |
| Pintura verde apagada | #85978A |
| Pintura azul gris | #788C94 |
| Sombra nocturna | #293744 |
| Luz doméstica cálida | #C8A477 |

Los colores son objetivos de material, no filtros uniformes. Contraste local entre figura y suelo; no aplastar negros ni teñir todos los materiales de verde. Una unidad Godot = un metro. Persona de referencia 1,75 m, puertas 2,0–2,2 m de alto, ventanas 0,8–1,4 m de ancho, bordillo 0,10–0,15 m, tinaco 0,9–1,2 m de diámetro, poste 6–9 m. Conservar dimensiones físicas existentes; cualquier incompatibilidad se documenta en vez de escalar colisiones.

## Composición y presupuesto
Cuadra piloto: tres lotes contiguos de la fachada residencial occidental y comercio existente, sin mover edificios ni accesos. Diferenciar cada lote por silueta de cubierta, estado de pintura, galería y objetos cotidianos. Usar un foco visual principal por lote, 2–4 grupos secundarios, áreas de descanso visual y espacio de paso libre. No llenar uniformemente cada metro cuadrado. Materiales compartidos y atlas; máximo orientativo de 2.500 triángulos adicionales de detalle por lote cercano, simplificar a distancia. Comparar misma resolución 960x540, calidad 2, semilla 194, mismo recorrido y cámaras. No aumentar p95 de frame time más de 5% ni reducir FPS medio más de 5% en GPU física; si no hay GPU, queda sin verificar (no afirmar equivalencia por triángulos). Registrar picos de carga y draw calls. Evitar luces nuevas con sombras salvo presupuesto comprobado.

## Reglas por categoría
- Vegetación: tres estratos (césped corto 0,08–0,18 m, media 0,18–0,35 m, maleza 0,35–0,65 m fuera de líneas de paso), hojas con variación de inclinación y tono, palmas y copas anchas caribeñas, raíces y sombras coherentes, tierra bajo árboles y pisadas. Agrupar cerca de límites, no invadir accesos. LOD sin saltos perceptibles.
- Suelo: textura fotográfica a escala métrica, mezcla continua tierra/grama; nada de manchas geométricas o repetición visible. Acera de hormigón con juntas finas; asfalto gris, bordes firmes y erosión localizada. Grietas estrechas ramificadas, no cordones. Parches enrasados.
- Viviendas: tipologías dominicanas (hormigón con pretil y tinaco, cubierta de zinc, colmado con letrero original); galerías con pilares, rejas y dinteles con profundidad. Desgaste por agua bajo aleros, base húmeda, óxido en metal. Daños reales con espesor, no polígonos superpuestos. Puertas y ventanas conservan interacción y colisión.
- Objetos: mobiliario, bidones, cubetas, cableado, macetas y residuos reconocibles, apoyados y a escala. Agrupar por historia de uso; ningún objeto decorativo bloquea rutas existentes. Vehículos con ruedas y cristales reconocibles.
- Personajes: diferenciación de silueta, ropa y equipo respecto al jugador; pies legibles; no cambiar IA ni atributos. Interior sin oclusión de cámara ni materiales transparentes accidentales.
- Luz: día tropical difuso, sombras con contacto; noche azul gris oscura pero siluetas y obstáculos legibles, fuente cálida localizada solo si tiene soporte visible. No cambiar reloj ni clima lógico.
- Identidad: letreros originales en español, arquitectura, vegetación y objetos del contexto dominicano; abandono localizado con narrativa ambiental, no destrucción arbitraria.

## Prohibido
Arbustos de esferas facetadas; patrones repetidos; piezas flotantes; daño tipo calcomanía; personajes clonados; texturas estiradas; colores neón; props que invadan puertas; degradar FPS arbitrariamente; copiar assets de juegos; recursos sin licencia comprobada.

## Evidencias y criterio de aprobación
Usar tools/visual_review.gd (semilla 194) y vistas de la misma cuadra: calle, patio, vegetación cercana, amplia, 21:00, interior. Abrir cada captura. Puntuar 1–10 por vegetación, suelo, calles, casas, objetos, personajes, luz, coherencia y ambiente dominicano. 8 = convincente a cámara de juego sin defecto dominante; 10 = calidad de producción consistente incluso en vistas cercanas. Cada nota inferior a 8 requiere defecto visible, evidencia y corrección. Máximo cinco rondas; si queda algún apartado <8, detener extensión y documentar límite. Pruebas de guardado, colisiones, entradas y determinismo aparte. Las notas visuales no prueban rendimiento. Un commit por fase/bloque; no tocar main.

## Fuentes y licencia
- Estudio: https://projectzomboid.com/ ; https://lofigames.com/press/ ; https://www.dominicanaonline.org/en/cultura/arquitectura/ ; https://traphil.com/2021/04/22/abandoned-premises-in-the-dominican-republic-old-fishing-camp-at-playa-teco-maimon/ . No redistribuir imágenes de referencia.
- Assets CC0: https://polyhaven.com/license ; https://polyhaven.com/a/island_tree_02 ; https://polyhaven.com/a/palm_tree_bark ; https://polyhaven.com/a/fern_02 ; https://polyhaven.com/a/covered_car ; https://polyhaven.com/a/old_tyre ; https://polyhaven.com/a/concrete_road_barrier_02 . Recursos existentes: ATTRIBUTION.md y assets/textures/terrain_cc0/CREDITS.md. Documentar cada incorporación, incluyendo derivados y origen. Candidato botánico local no equivale a un cambio publicado.
