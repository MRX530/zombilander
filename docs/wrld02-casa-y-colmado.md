# WRLD02 · Casa y colmado

Esta entrega implementa los dos arquetipos aprobados. La casa incluye despensa, armario y gabinete. El colmado tiene nevera, estantes, mostrador y almacén. Los interiores usan paredes con colisión, techo abierto, mobiliario con identificación al acercarse y un umbral con puerta. La interacción con el mobiliario requiere alcance y línea directa. Los tipos restantes conservan una sala con caja genérica.

En PC, G permite entrar o salir y E registra el contenedor al alcance. J abre o cierra, K pone o quita la tranca desde dentro y L fuerza una puerta cerrada o atrancada. Las acciones están también en la mochila. Los cambios entre interior y exterior usan un fundido breve y devuelven al jugador a la entrada exterior. Forzar la puerta emite ruido en esa entrada.

Los contenedores distribuyen las existencias finitas ya registradas para cada edificio según el tipo de mobiliario. Los recursos del exterior y del interior descuentan del mismo inventario del edificio. El guardado conserva el registro de cada contenedor y el estado de la puerta. Un guardado anterior abre con puertas cerradas y contenedores sin revisar, conservando las existencias que ya tenía.

Mientras el jugador está dentro, el reloj y la simulación remota continúan. Supervivientes y zombis del exterior avanzan a intervalos de 0.25 s y el ruido de la entrada llega al sistema de percepción. Las representaciones exteriores se vuelven a mostrar al salir.

## Validación

- **Corregido en código.** Interiores de casa y colmado, interacciones de puerta, mobiliario y vista sin techo, transición con fundido y persistencia.
- **Comprobado en Windows sin ventana.** La suite de persistencia pasó 47 comprobaciones, seis nuevas para tranca, transferencia, existencias agotadas, restauración y compatibilidad. La integración de Mundo Abierto terminó sin fallos. Ambas suites ya forman parte de CI.
- **Abierto.** Recorrido humano completo de entrada, saqueo, salida, guardado y carga. Sin cifras nuevas de FPS o tiempos de módulo, con las capturas en pausa. Los infectados de exterior investigan la puerta mediante el sistema de ruido. El encuentro con infectados dentro de habitaciones y la oclusión visual por habitación quedan fuera de estos dos arquetipos iniciales.

## Ampliación a seis interiores

La segunda entrega incorpora farmacia, ferretería, almacén y clínica. Cada uno tiene tres contenedores, mobiliario propio y una distribución diferente. La farmacia tiene un dispensario tras el mostrador, la ferretería tiene una zona de estiba y cajones de herramientas, el almacén tiene palés y despacho, y la clínica separa recepción y curas. El HUD identifica el tipo al acercarse a la entrada. G y E siguen siendo los controles de acceso y saqueo.

La especialidad se deriva del identificador existente y, cuando corresponde, del distrito de la clínica. Las huellas exteriores y los IDs se conservan. En el mundo finito, las bonificaciones de suministros se asignan al descubrir por primera vez un comercio especializado. Si el edificio ya tiene existencias guardadas, usa esas existencias. El registro antiguo de cajas del almacén sigue siendo válido.

La integración ampliada comprueba la clasificación del distrito y que cada uno de los seis interiores cubre todo el inventario del sitio sin solapamientos entre contenedores. Sigue pendiente un recorrido humano de las seis distribuciones. Las capturas gráficas siguen en pausa.
