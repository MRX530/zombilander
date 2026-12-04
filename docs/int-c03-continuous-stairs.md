# INT-C03 — escalera y navegación vertical continua

Base del cierre: `99295665b262acbef986a4db16d3a4cdd22b1a40`, `feat/continuous-interiors`. El prototipo se prueba en la escena real, semilla 194, propiedad `building:-1:0:3`. La opción `continuous_vertical_enabled` sigue siendo false por defecto para no convertir la vivienda verde R15, aprobada como una sola planta, en un edificio de dos plantas sin su exterior correspondiente.

## Contrato técnico

- Escalera de 18 peldaños, ancho de 1.24 m, recorrido horizontal 4.80 m, desnivel 3.10 m. Peldaños visuales, plano inclinado físico, hueco en el entrepiso, barandillas y apoyo continuo. El jugador no cambia de posición instantáneamente; la elevación determina el piso activo con histéresis. Las plantas coexisten y el exterior permanece visible.
- Un enlace vertical acotado conecta los dos grafos locales de navegación. Los infectados persiguen al jugador recordado a través de él; los supervivientes buscan recursos arriba si no tienen una ruta de suministro abajo y vuelven por la escalera cuando se retiran. Los NPC conservan su nodo, identidad, salud, inventario y reserva de simulación durante el ascenso/descenso. Sólo el controlador del enlace actualiza al viajero. La admisión exterior respeta el límite global y las reservas de ambos pisos, incluso al salir el jugador.
- El enlace usa un viajero simultáneo en el tramo estrecho. Los demás esperan, sin atravesar al jugador, el hueco o las barandillas. Una aproximación estancada se libera y se reintenta; un actor sobre la rampa espera sin teleportarse. Las rutas de planta baja excluyen la proyección de la escalera y las superiores excluyen el hueco.
- El alcance de combate del enlace y los golpes del jugador se evalúan en 3D con rayos contra la geometría física, no por la coincidencia de sus coordenadas horizontales. Hay golpes válidos sobre la escalera y en el descansillo abierto. Los ataques mantienen su tiempo de preparación, recuperación y objetivo. Si un oponente entra en combate con el viajero, comparte temporalmente ese controlador y se impide avanzar dos veces su reloj de ataque. La muerte libera la reserva del enlace y devuelve el defensor vivo a su IA de planta.
- No se modifican las mallas de las viviendas aprobadas, los mapas ni `main`. La decoración y el exterior de una vivienda de dos plantas real corresponden a INT-C04; el rendimiento Windows y el guardado/streaming exacto de NPC por planta quedan para INT-C05. No se afirma navegación de hordas grandes ni persistencia de posición en pisos descargados.

## Validación reproducible (Godot 4.7.2)

```sh
godot --headless --path . --script res://tests/continuous_vertical_ai_play.gd
godot --headless --path . --script res://tests/continuous_vertical_live_play.gd
godot --headless --path . --script res://tests/continuous_stairs_play.gd
```

El contrato de IA pasa 28/28, incluyendo cuatro transferencias completas, búsqueda y consumo de un recurso real, bloqueo en la escalera, daño temporizado al jugador, combate NPC-NPC en el descansillo y liberación al morir. Máximo desplazamiento 3D del infectado por paso de 1/60 s: 0.0248005 m. La prueba de escena completa, con movimiento físico del jugador y un infectado inicialmente en la calle, pasa 17/17 sin reasignar la posición de ese infectado durante el trayecto. La escalera física del jugador pasa 21/21. La captura gráfica se obtiene del mismo viewport Godot mediante `--output=...`; `--final-only` en la prueba live suspende dibujo durante el recorrido y lo reactiva para la captura final, sin alterar las reglas de física.

Regresiones: `continuous_house_play` (37), `continuous_portal_play` (22), `house_model_play` (8), `house_tile_variant_play` (10), `open_world_interior_combat` (sin fallos). Las pruebas son Linux/Godot; el render usa OpenGL por software. El piloto queda cerrado como infraestructura técnica, no como casa terminada artísticamente.
