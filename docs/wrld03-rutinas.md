# WRLD03 · Rutinas de día y noche

Los residentes asignados por SET02 siguen el reloj de la partida. A partir de las 06:00, trabajadores, comerciantes y médicos se desplazan al frente de su edificio. Los recolectores buscan existencias reales en otros sitios. Desde las 18:00, los residentes que están fuera de servicio vuelven a su entrada. Desde las 20:00 descansan allí. Los guardias mantienen su ronda cerca de casa y responden a las amenazas. El hambre, la sed, el cansancio y el peligro pueden alterar la rutina.

Al acercarse, hasta tres residentes muestran su actividad. Las balizas de los refugios del jugador se encienden entre las 18:00 y las 06:00 mediante material sin iluminación dinámica ni sombras adicionales. La rutina usa el planificador existente, los mismos IDs de residentes y el reloj ya persistido. El descanso se representa en el exterior, junto a la entrada.

## Validación

La suite de residentes comprueba salida de día, vuelta al anochecer, descanso, prioridad del regreso sobre el comercio y guardias de noche. La regresión de movimiento hace avanzar un residente de día y comprueba su regreso tras el cambio de hora. La suite queda incluida en CI de Linux y en la comprobación nativa de Windows.

Las capturas de rendimiento siguen en pausa. Queda pendiente observar el ciclo completo jugando y medir FPS, P95 y tiempos por módulo. Esta entrega abarca rutinas y balizas de refugios. Los recorridos de caravanas, el indicador de ruido y los eventos persistentes corresponden a otras entregas de WRLD03.

En Windows con Godot 4.7.2 sin ventana, la suite de residentes registró 68 comprobaciones y la de supervivientes registró 626, ambas con cero fallos. La integración de Mundo Abierto también terminó sin fallos. Godot indicó que quedaron seis objetos pendientes al salir de la integración.
