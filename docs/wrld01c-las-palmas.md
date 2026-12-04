# WRLD01c · Pueblo piloto de Las Palmas

Las Palmas es el núcleo inicial de una partida nueva de `finite_v3`. Las fachadas de la calle principal siguen la tangente de la carretera. Las aceras acompañan sus curvas y se abren en el cruce. El colmado ocupa una esquina disponible y los caminos conectan el parque con el atrio de la iglesia. Las casas de atrás tienen más espacio y algunas incorporan cercas y tendederos orientados hacia el patio.

Las parcelas toman dimensiones de `ScaleSpec`. Cada uno de los 21 sectores del piloto produce sus propios descriptores con IDs deterministas. Las parcelas y sus cimientos quedan dentro de su sector propietario. Las fachadas verifican la reserva vial y las colisiones se colocan junto a los módulos. El índice de asentamientos conserva la pertenencia a Las Palmas y los residentes se atan a entradas válidas.

Una partida guardada conserva el identificador de su trazado. Los archivos de `finite_v2` y los mundos legacy cargan sus parcelas anteriores. Fuera de Las Palmas, `finite_v3` todavía utiliza la distribución previa. Los exteriores nuevos mantienen los interiores jugables anteriores de casa y colmado en esta entrega. La iglesia funciona como punto de referencia y su atrio se puede recorrer.

## Generación y captura

- **Comprobado en Windows.** La suite del piloto pasó 13 comprobaciones. Incluye determinismo, continuidad del catálogo, parcelas contenidas, orientación hacia la carretera, carga de la iglesia y colisiones en los bancos del parque y lectura de guardados previos.
- Con semilla 194, Las Palmas contiene 22 casas, un colmado, una iglesia y un parque. En las semillas 1 y 999 se obtuvieron 23 y 17 casas respectivamente, con los mismos tres lugares de referencia. La media de generación de sectores del piloto osciló entre 0,159 y 0,298 ms en esas tres muestras locales.
- El recorrido de Windows a 1280 × 720 usa Godot 4.7.2, OpenGL y calidad Alta. El conductor de pruebas usa el movimiento normal del jugador y exporta cuatro capturas a una carpeta existente. Se ejecuta con `--script res://tools/wrld01c_walk.gd -- --town-capture=RUTA`.
- **Abierto.** El barrio y el distrito de la clínica pertenecen a otro paso de WRLD01c. Sigue pendiente recorrer los tres lugares en una sesión de aceptación humana y comprobar el objetivo global de rendimiento en sesiones sostenidas.

## Presupuesto del recorrido

El recorrido final de 30 s avanzó 91,71 m. En Windows, con la Quadro M1200 y 1280 × 720, registró **57,96 FPS**, **P95 de 21,00 ms** y **máximo de 437,45 ms**. La captura incluye las escrituras de las imágenes, por lo que se contrastó con una toma sin exportación. Esa toma también reprodujo el tirón al salir hacia el sector (1, −3). Los datos de la etapa identifican el montaje de un edificio del trazado anterior, después de generar sus datos.

| CPU por módulo | Media por fotograma | Máximo por llamada |
|---|---:|---:|
| Streaming | 0,337 ms | 300,203 ms |
| IA de supervivientes | 0,535 ms | 3,114 ms |
| IA de zombis | 0,252 ms | 1,788 ms |
| Física de scripts completa | 2,158 ms | 300,716 ms |

Preparar texturas de arquitectura y tejas durante el arranque redujo el pico de la etapa de montaje hasta 297,553 ms frente a 983,733 ms en la toma anterior con capturas. El tirón sigue abierto. Estas tomas no establecen el coste aislado de cada textura ni el tiempo añadido a la pantalla de carga.
