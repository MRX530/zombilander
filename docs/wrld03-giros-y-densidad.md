# WRLD03 · Giros de personajes y densidad

Los modelos de supervivientes e infectados mantienen la orientación ante un cambio breve de sentido. Un cambio sostenido se muestra con un giro progresivo. El combate y la vigilancia pueden cambiar la orientación de inmediato en la simulación. El modelo conserva una velocidad máxima de giro.

Un infectado mantiene su objetivo visible cuando dos personas están casi igual de cerca. Tras perderlo de vista, conserva durante 0,75 s la última dirección antes de distraerse con ruido. Los infectados sin objetivo hacen pausas entre desplazamientos y cambian de rumbo si quedan bloqueados. El sistema de presentación conserva durante un margen corto las figuras que ya estaban visibles, para evitar reemplazos al pasar cerca del límite.

La revisión 2 de población del mundo finito concentra más infectados en sectores peligrosos y deja tramos tranquilos vacíos. En sectores nuevos aparecen menos supervivientes, con prioridad para conservar comercios atendidos. Los infectados nuevos evitan aparecer dentro de edificios. Los guardados finitos previos adoptan esta densidad al generar sectores nuevos. Conservarán sus habitantes guardados y los sectores ya despejados. El perfil de generación legacy conserva sus densidades originales.

## Medición

Con semilla 194 en 81 sectores alrededor del inicio, la población inicial pasó de 225 a 45 infectados y de 131 a 64 supervivientes. Quedaron 51 sectores sin infectados al generarse. Es una muestra de generación en Windows, sin una partida de recorrido, y no representa todas las zonas del mapa.

Las suites comprueban las inversiones de orientación, la selección estable de objetivo, el reparto por sectores, los IDs y los guardados. Sigue abierta la comprobación visual del movimiento durante combate y la sensación de densidad durante una partida larga.
