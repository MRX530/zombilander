# Zombilander — alpha 0.1

Juego 3D isométrico de defensa de una casa, para PC, Unity 6000.6.11f1 y C#.

## Abrir y jugar

1. Clonar el repositorio y abrir su carpeta raíz en Unity Hub con Unity 6.6.
2. Abrir Assets/Zombilander/Scenes/Arena.unity y pulsar Play. Elegir dificultad en el menú.
3. Si el editor muestra un error del sistema de entrada, seleccionar Project Settings > Player > Active Input Handling: Input Manager (Old) o Both y reiniciar el editor.

WASD: movimiento relativo a cámara. Ratón: orientación. Clic izquierdo: bate. Durante el día, recoger madera y metal acercándose a ellos. E refuerza la casa, Q mejora el bate, F repara la casa; las tres acciones requieren estar junto a la mesa de trabajo. Enter empieza la noche antes de tiempo. Esc pausa. R vuelve al menú tras derrota. El récord local de oleadas se conserva mediante PlayerPrefs.

La casa y el jugador deben sobrevivir; las oleadas aumentan en cantidad y salud. Los materiales recogidos durante la noche se conservan, y cada día aparecen nuevos recursos. El terreno se limita al patio.

## Modelos gratuitos (instalación local)

- Superviviente: [Jake the Survivor](https://grigory-petrov.itch.io/survivor-jake). El autor indica uso royalty-free en juegos; no indica permiso de redistribución de archivos originales. No subir los archivos al repositorio público ni asumir que están cubiertos por la licencia del código.
- Zombi: [Quaternius Animated Zombie Pack](https://quaternius.com/packs/animatedzombie.html), CC0 según el autor.

Descargar los FBX y texturas desde las páginas originales. Colocar ambos paquetes bajo Assets/ThirdPartyLocal (ignorado por Git). Revisar las licencias incluidas y materiales. Seleccionar el FBX en Project y, si están separados, seleccionar también sus AnimationClips con Ctrl manteniendo el FBX como objeto activo. Ejecutar Zombilander > Use selected model as Survivor o Zombie. El asistente genera un prefab local bajo Assets/Resources/Characters, normaliza la altura, desactiva root motion y crea un controlador si encuentra Idle y Walk/Run. Si las animaciones vienen en otros FBX, pueden requerir configurar manualmente el Avatar o el controlador y los clips compatibles. El FBX debe conservar su rig y materiales. Los parámetros opcionales del Animator son Speed (float), Attack (trigger), Dead (bool).

El modelo de Jake no anuncia animación de ataque. Mientras se obtiene una compatible, el golpe funciona por lógica de juego pero no necesariamente tiene animación en el modelo importado. En ausencia de assets, se usan maniquíes provisionales animados; no son los modelos descargados.

## Estado

Primera implementación, no validada en el editor Unity ni compilada en este entorno. El escenario se genera en ejecución. La IA usa aproximación y separación local, no NavMesh. Casa y escenario son provisionales. Hay menú, tres dificultades, récord local, interfaz y sonidos sintetizados provisionales. No hay guardado de partidas ni audio artístico final. No se han descargado o incorporado archivos binarios de terceros.

## Comprobación de alpha

En Unity, ejecutar Zombilander > Validate alpha (comprobaciones de reglas y escena; no sustituye Play Mode). Alternativa por CLI: `Unity.exe -batchmode -nographics -quit -projectPath <ruta> -executeMethod Zombilander.Editor.AlphaValidation.Run -logFile alpha-validation.log`.

Prueba manual: iniciar Normal; recoger materiales; verificar que E/Q/F solo funcionan cerca de la mesa; atacar a un zombi sin atravesar paredes; completar dos noches; confirmar escalada, pausa, derrota, récord y retorno al menú. Repetir con los dos modelos instalados. Exportar Windows x86_64 con Arena en Build Profiles. No declarar release validada antes de completar estas pruebas.

El menú `Zombilander > Build Windows alpha (development)` ejecuta el validador y genera `Builds/Windows/Zombilander.exe` si está instalado Windows Build Support. Los menús Download survivor / Download zombies abren las páginas oficiales; la instalación de los FBX sigue siendo local. No se ha generado un ejecutable en esta sesión.
