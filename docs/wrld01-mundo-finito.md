# WRLD01 · Mundo finito y zonas

El menú abre Mundo Abierto primero. Las partidas nuevas usan el perfil finite_v2, con 64 × 64 chunks de 32 m y un tamaño configurable de 12 a 128 chunks por lado. Las partidas existentes sin perfil se cargan con la generación legacy. El formato binario, los IDs antiguos y el contenido de esos guardados conservan su esquema. El perfil finito guarda el tamaño y las zonas descubiertas. Un perfil desconocido, una coordenada de jugador inválida o una población fuera del perímetro se rechazan durante la restauración.

La semilla desplaza los límites interiores. Las doce zonas controlan el color continuo del terreno, el peligro mostrado, la densidad y tipos de edificios, los grupos de residentes de asentamientos, la cantidad inicial de zombis y los recursos de los edificios. El catálogo SET01/SET01.1 y los residentes SET02 comparten el mismo generador de edificios acotado. Se conserva una sola población por coordenada. Un chunk vacío tras eliminar su población continúa vacío al regresar.

El perímetro usa un malecón de hormigón con franja visible, colisión y mar exterior. Las celdas exteriores no se generan, no se incorporan al streaming ni se usan para simular población. La vista regional con M muestra la niebla de guerra por zona, los refugios propios y la ubicación del jugador. El nombre y el peligro actual aparecen en el HUD.

## Estado de validación

- **Corregido en código.** Perfil finito, 12 zonas, mapa, progreso de descubrimiento, borde con colisión, densidad de zombis por zona y tipo de edificio, y compatibilidad con guardados.
- **Comprobado en Windows sin ventana.** La suite de persistencia pasó 41 comprobaciones. Incluye cobertura de las 4096 celdas por las 12 zonas, determinismo, un streaming de esquina con 9 celdas, restauración del descubrimiento y una población eliminada, y rechazo de coordenadas fuera del mapa. La integración de Mundo Abierto terminó con cero fallos. Godot emitió una advertencia de objetos pendientes al salir de la suite de persistencia.
- **Abierto.** Recorrido visual de borde a borde, aceptación artística de cada zona, FPS promedio, P95, máximo y tiempos por módulo. Las capturas de rendimiento están en pausa. La fase actual reutiliza los modelos de casa, colmado y almacén para todas las zonas. La clínica y el puerto se identifican por zona, paleta y densidad de edificios y no tienen modelos propios en esta entrega.
