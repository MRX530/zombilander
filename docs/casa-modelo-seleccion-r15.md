# Casa verde — versión arquitectónica seleccionada (R15)

Decisión del usuario, 4 de diciembre de 2026: utilizar la revisión que alcanzó la valoración arquitectónica de 8.1/10. Se selecciona R15 sin retocar sus archivos ya probados. La nota es una valoración visual subjetiva del modelo arquitectónico, no de la iluminación general ni de los FPS. La referencia original exacta no fue recuperada. No implica aprobación del resto del mapa.

Rama de destino: `art/casa-modelo`. Base remota comprobada: `00f3811eef8bbfc5740a34d74e065424cca9c69a`. La revisión R15 está activa en la copia local; no se ha publicado ni fusionado. No expandir a otros lotes automáticamente.

## Instalación del paquete
Extraer los contenidos de `project/` sobre una copia limpia de la base indicada. Importar en Godot 4.7.2. No copiar partidas ni caché `.godot`. Los 23 archivos incluyen modelos CC0 y texturas; verificar SHA256 con `manifest.json`. Para una copia que ya tiene R15, no es necesario reaplicar los archivos.

## Pruebas
R15: 928 comprobaciones, 0 fallos, 7 capturas reales, semilla 194, cámara normal 18.5, GL Compatibility. Repetición de contrato e interacción al seleccionar: 103+8 comprobaciones, 0 fallos. Ocho colisiones originales preservadas. No hay certificación de rendimiento en GPU física.

La iluminación global se reserva para otra fase; se conserva la luminaria local de la galería ya integrada en R15, sin más cambios en el sistema de iluminación.
