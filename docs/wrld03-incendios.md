# WRLD03 · Incendios persistentes

En tiempo seco puede incendiarse un colmado o almacén que el mundo ya conoce. El reloj revisa candidatos a partir del segundo 96 y vuelve a hacerlo cada 108 segundos. Elige un edificio con suministros, excluye refugios propios y deja fuera el edificio ocupado por el jugador. Solo hay un incendio activo. El registro conserva hasta 32 edificios quemados y ningún sitio arde dos veces.

Un incendio dura 26 segundos. Antes de acercarte se puede ver el humo y, junto a la puerta, aparece un aviso de peligro. La entrada queda cerrada mientras arde y la proximidad al humo causa daño dentro de seis metros. El incendio emite un ruido ambiental que los infectados pueden investigar. Ese sonido no se atribuye al jugador.

Cuando se apaga, el edificio conserva marcas en su fachada. Pierde la mitad de los alimentos, madera, tela, hierbas, semillas y combustible que todavía estén almacenados, redondeando la pérdida hacia arriba. La chatarra, el agua y los medicamentos quedan disponibles. El cálculo se hace una sola vez, incluso si el edificio se descarga antes de apagarse. El diario registra el comienzo y las pérdidas. Un guardado intermedio reanuda el incendio en el mismo punto del reloj y conserva sus efectos después.

La representación reutiliza las paredes, puerta y colisiones de cada edificio. Añade una marca fija y limita el incendio activo a cinco volúmenes de humo. La simulación del incendio continúa aunque el edificio esté fuera de cámara.

## Validación

La suite de persistencia pasó 61 comprobaciones en Godot para Windows sin ventana. Verifica protección de refugios, daño por proximidad, restauración de un incendio activo, quema fuera de cámara, conservación de existencias tras volver a cargar y compatibilidad de guardados previos. La integración comprueba el límite del humo y la conservación de las marcas al apagarlo. Quedan pendientes el aspecto del humo durante una partida y las capturas de rendimiento. La migración de hordas, los asaltos y las transmisiones de radio quedan abiertos.
