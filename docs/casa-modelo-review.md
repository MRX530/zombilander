# Paso 2 — revisión de una casa modelo

Rama aislada art/casa-modelo. Base: piloto f8167c25e32143bb0b8cbd7fd357f769eeebe1c1 e inventario a555e342214efaca98dab68761e5201e4d9e1214. Sin fusión ni expansión. Sitio building:-1:0:3, semilla 194, 6 x 8 m. Arquitectura original Blender, escena manual, azotea y zinc, rejas, tinaco y profundidad de daños. Se conserva el patio y el muro existente. El archivo .blend se guarda bajo art_source/.gdignore para no exigir Blender en el equipo que ejecuta Godot.

## Evaluación visual
Cámara real: desplazamiento (13,15.5,13), tamaño 18.5, 960x540, GL Compatibility, calidad 2; misma posición del personaje (-3,29.1) y mismo reloj. Día 12:00 y noche 21:00. Acercamiento 9.5 solo como apoyo, no para aprobar. Capturas observadas: superior de la casa parcialmente recortado por cámara real; no cambiar la evaluación a otro ángulo. Referencia de dirección artística: docs/guia-visual.md y el briefing del usuario. Nota provisional de la casa 6.5/10, no aprobación. Defectos visibles: hormigón con manchas uniformes demasiado contrastadas, copa del árbol escasa, transición del zócalo muy lisa, pocos objetos que narran abandono. No se reconstruyó el interior; se mantiene la habitación existente. Las demás casas y elementos del piloto no se califican como aprobados.

## Medición real (Godot, Mesa llvmpipe, sin GTX 1070)
| Vista | Primitivas antes | Primitivas después | Draw calls antes | Draw calls después |
|---|---:|---:|---:|---:|
| Día | 529799 | 574517 | 1290 | 1280 |
| Noche | 673445 | 718163 | 1216 | 1206 |
| Apoyo | 320548 | 374650 | 841 | 828 |

Son contadores del fotograma entero, no solo de la propiedad. El edificio contiene 12700 triángulos de fuente (13 grupos de malla); árbol: 18000 (original 1072212). El incremento de primitivas de día es 8.44%; esto no demuestra equivalencia de FPS. Se debe probar en GPU física antes de multiplicar el asset; el árbol aún no tiene LOD propio reducido, solo usa el mecanismo de ocultación de cámara existente.

## Pruebas
35 comprobaciones específicas de contrato, 8 de interacción (entrada/salida por el handler real desde posición de prueba junto a la puerta, guardado y lectura), 62 persistencia, 31 sectores/determinismo, 301 arte residencial, 359 patios, 64 optimización. Total 860, sin fallos. No se afirma recorrido físico completo desde el spawn a esta puerta; las ocho colisiones originales permanecen iguales y cuatro obstáculos nuevos se incorporan a navegación. No se realizó una sesión manual completa en Windows. Pruebas de render en antes/después: 3 imágenes cada uno, 25 sectores, salud 100.

## Verificación en Windows
Abrir la rama art/casa-modelo en Godot 4.7.2, calidad 2, 960x540, GL Compatibility. Ejecutar tools/house_model_review.gd por CLI con --before (piloto) y sin --before (casa), manteniendo los mismos ajustes. Para medir fluidez real ejecutar una partida por cada variante (o comparar rama piloto con rama casa); usar CapFrameX/PresentMon o monitores de Godot y recorrer la misma ruta de 60 segundos tres veces, con igual resolución, ajustes, límite de FPS y V-Sync, tras precargar sectores. Comparar FPS medio y p95 de tiempo de fotograma, además de picos de streaming. Criterio de la guía: no bajar FPS medio ni aumentar p95 más de 5%. No se ha medido aún.

No extender a tres casas, colmado ni resto del pueblo hasta aprobación explícita del usuario.
