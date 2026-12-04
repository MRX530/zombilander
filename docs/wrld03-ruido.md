# WRLD03 · Ruido del jugador

El HUD muestra el alcance actual en metros y la acción que produjo el ruido más fuerte del jugador. El alcance baja hasta que el sonido se extingue. Los infectados consultan esos mismos eventos en coordenadas del mundo. Las acciones de supervivientes y grupos conservan su canal de ruido y quedan fuera del indicador personal.

| Acción | Alcance inicial |
|---|---:|
| Caminar | 6 m |
| Correr | 13 m |
| Pasos desde el interior | 3 m alrededor de la entrada |
| Motor al ralentí | 10 m |
| Vehículo en movimiento | 23 m |
| Claxon | 52 m |
| Ataque cuerpo a cuerpo | 21 m |
| Abrir, cerrar o atrancar | 9 m alrededor de la puerta |
| Forzar una puerta | 39 m alrededor de la puerta |

El ruido de pasos depende del desplazamiento real. Empujar una pared sin avanzar no genera pasos. Conducir no reproduce el audio de pisadas. El claxon se maneja con H o desde la mochila, con una pausa breve entre toques. El saqueo y la construcción también producen ruido. Una puerta forzada tiene su propio evento y sonido. Los zombis lejanos que no alcanzan a oír el evento siguen usando su cadencia habitual de reposo.

La integración en Windows comprobó que el indicador del claxon muestra los mismos metros que usa la simulación y vuelve a calma al extinguirse. Las pruebas de chunks cubren la diferencia entre caminar y correr y la reducción del alcance con el tiempo. Quedan pendientes la calibración jugando, las capturas de rendimiento y una fuente específica de sirenas del mapa. La audición de disparos conserva su comportamiento para las fuentes existentes.
