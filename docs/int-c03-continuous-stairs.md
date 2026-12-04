# INT-C03 — escalera física (prototipo parcial)

Base: `3b2a108122b6ef3d4684c45010f25ec2cf8841b7`, `feat/continuous-interiors`. La opción `continuous_vertical_enabled` es **false** por defecto: la casa verde R15 de una planta se mantiene intacta. El ensayo activa el prototipo en la escena real, semilla 194, propiedad `building:-1:0:3`.

- Una escalera de 18 peldaños, 1.24 m de ancho, 4.80 m de recorrido horizontal y 3.10 m de desnivel. Peldaños visuales y un plano de colisión continuo inclinado para el motor de cápsula existente. La planta superior dispone de losas separadas alrededor de un hueco físico y protección lateral. La escalera conserva los pisos en el mismo árbol de escena, sin mover instantáneamente al jugador.
- El piso activo se actualiza por elevación con histéresis. El techo original se desactiva únicamente en el prototipo y se restaura al descargarlo. No se modifican archivos de mallas aprobadas. El recorte conserva la calle y muestra la planta superior al alcanzar su nivel.
- Se evita el combate proyectado entre el jugador en tránsito y actores de planta baja; las rutas de planta superior excluyen el hueco. **No** existe todavía transición vertical de NPC, combate sobre la escalera ni vivienda exterior de dos plantas terminada. La geometría es de ingeniería, no de aprobación artística.

## Prueba reproducible

`godot --headless --path . --script res://tests/continuous_stairs_play.gd`

21/21 comprobaciones, sin fallos en Godot 4.7.2 Linux. Trayectoria completa desde la calle, por la puerta, ascenso, descenso, salida y descarga; el ensayo usa entradas de movimiento y el motor de física, sin reasignar posición durante el recorrido. Máximo desplazamiento observado por paso: 0.064575 m. Posición Y local superior: 3.100837 m. Regresiones C01 37/37 y C02 22/22, ejecutadas antes de la última corrección de exclusión de combate/rutas. Validación gráfica parcial; sin medición Windows/GTX 1070.

Pendiente antes de cerrar C03: navegación de zombis y supervivientes por el enlace vertical con conservación de identidad, combate por alturas, revisión visual completa y ajuste de una vivienda de dos plantas real. No activar el prototipo en producción ni fusionar a main.
