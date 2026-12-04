# WRLD01b · Contrato de escala

El recurso **ScaleSpec** de `resources/open_world/scale_v3.tres` declara todas las dimensiones de la escena y de los módulos de referencia de `finite_v3`. Las unidades son metros y los ejes locales son X ancho, Y altura y Z fondo. Los vehículos se miden sobre el exterior de la carrocería y las ruedas. Las puertas se miden dentro del marco y los edificios hasta su cubierta o torre. La cápsula del jugador mide 0,62 × 1,75 m. La caja de su malla en pose de enlace también abarca los brazos extendidos.

| Elemento | Dimensiones nominales, ancho × altura × fondo |
|---|---|
| Jugador | 0,62 × 1,75 × 0,62 m de cápsula |
| Paso de puerta simple y doble | 0,90 × 2,10 m y 1,80 × 2,20 m de paso libre |
| Auto | 1,80 × 1,50 × 4,40 m |
| Camioneta | 1,95 × 1,90 × 5,30 m |
| Guagua | 2,45 × 3,20 × 9,50 m |
| Árbol | 5,40 × 8,00 × 5,20 m |
| Valla y valla perimetral | 3,00 × 1,10 × 0,16 m y 3,00 × 1,80 × 0,16 m |

Las seis clases de edificio tienen cinco alturas y huellas distintas. La tabla resume la primera y la última variante. El recurso contiene las dimensiones exactas de las treinta variantes.

| Clase | Primera | Última | Geometría característica |
|---|---|---|---|
| Casa | 6 × 3,60 × 8 | 10 × 7,10 × 12 | Cubierta a dos aguas, zócalo y ventanas de vivienda |
| Colmado | 6 × 3,70 × 7 | 11 × 7,40 × 13 | Acceso doble, vitrinas y franja de fachada |
| Almacén | 15 × 6 × 18 | 22 × 9 × 28 | Nave, acceso alto y puertas de carga |
| Clínica | 18 × 7,40 × 24 | 24 × 9 × 29 | Núcleo de recepción, dos alas y señal médica |
| Escuela | 20 × 7 × 26 | 28 × 9 × 34 | Alas de aulas, patio y galería |
| Iglesia | 12 × 12 × 22 | 17 × 16 × 28 | Nave y torre lateral |

Los sólidos de los módulos se construyen con los mismos parámetros que las piezas visuales y mantienen libres los umbrales. La huella de navegación calcula la caja horizontal en función del giro. `fits_parcel` comprueba si esa huella cabe en la parcela asignada. Los huecos dentro de edificios de varias habitaciones y el uso de las huellas por el generador se integran con la distribución de WRLD01c y los interiores a escala de WRLD02.

## Escena de revisión

Abre `scenes/debug/scale_lineup.tscn` desde Godot. Las teclas 1, 2 y 3 alternan la fila general, el detalle de vehículos y la fila de edificios. La regla marca cada metro, con números cada cinco metros. La cámara conserva el ángulo exterior isométrico del juego y cada toma ajusta el encuadre. La escena reutiliza los modelos del jugador, la camioneta, el auto y el árbol. La guagua y las seis clases arquitectónicas usan piezas originales del proyecto.

Para repetir las capturas, pasa una carpeta existente y escribible después de `--scale-capture=`. Ejemplo de comando desde el proyecto con la ruta de salida correspondiente a tu equipo.

```text
godot --windowed --resolution 1280x720 --rendering-method gl_compatibility res://scenes/debug/scale_lineup.tscn -- --scale-capture=C:/capturas
```

## Resultados y alcance

**Verificado en Windows.** Godot 4.7.2 en la Quadro M1200 renderizó las tres capturas a 1280 × 720. La suite de escala pasó 98 comprobaciones de envolventes, dimensiones distintas por clase, colisiones, vanos libres y ajuste de huellas rotadas dentro de una parcela. La prueba se añadió a los trabajos de Linux y Windows de CI.

**Abierto.** Las treinta variantes todavía se prueban como módulos de la escena de escala. Aún falta colocarlas en parcelas jugables de `finite_v3`, unir sus huellas a la navegación exterior y medir FPS, P95 y tiempos por módulo con manzanas completas. Las dimensiones de los guardados `finite_v2` se conservan en su generador actual. WRLD00 mantiene pendiente el criterio de rendimiento y la prueba de 30 minutos.
