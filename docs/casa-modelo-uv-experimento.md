# Casa verde: atlas UV y AO horneada (experimento)

Base solicitada: `00f3811eef8bbfc5740a34d74e065424cca9c69a`. Rama experimental separada de R15 (`264ab9b`), sin sustituirla ni expandir a otros lotes. El GLB original se conserva. `tools/bake_house_atlas.py` genera otro GLB con UV2 por triángulo y un atlas de 2304 x 2304 px con nueve cartas (cuatro fachadas, techo, dos caras del zinc, remates horizontales). Las cartas exteriores son proyecciones métricas por plano; no es un unwrap único de cada pieza interior o de cada bisel. Conserva UV0, geometría y materiales de origen. AO calculada offline, 20 rayos hemisféricos por muestra sobre una voxelización conservadora del modelo, radio 1.25 m, paso 6.5 cm; la cubierta de zinc actual se aproxima por planos. No incluye oclusión dinámica, vegetación ni iluminación global. La grieta del techo pasa a albedo/relieve normal, no abre un hueco físico en la losa. Las texturas son derivadas de las fotografías CC0 existentes, no nuevos recursos licenciados.

## Comparación reproducible
Godot 4.7.2; resolución 960x540, semilla 194, calidad 2, posición y cámara de `tools/house_model_review.gd` (tamaño 18.5, offset 13,15.5,13). Ejecutar con `--rendering-method gl_compatibility` y `--rendering-method forward_plus` en la misma revisión. Las imágenes de apoyo a zoom 9.5 no sirven para aprobar el encuadre de juego. Capturas PNG directas del motor, sin edición. Forward+ requiere Vulkan (o D3D12 compatible), y su apariencia puede variar por diferencias en la iluminación existente. No se ajusta el entorno global para igualarlas.

## Medir en GTX 1070 (Windows)
En PowerShell, situarse en el proyecto importado, usar el mismo ejecutable de Godot 4.7.2 para ambos renderers. Ejecutar, por separado:

```powershell
& 'C:\Godot\Godot_v4.7.2-stable_win64.exe' --path . --rendering-method gl_compatibility --resolution 1920x1080 --disable-vsync --max-fps 0
& 'C:\Godot\Godot_v4.7.2-stable_win64.exe' --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --disable-vsync --max-fps 0
```

Seleccionar mismo modo, semilla, partida y calidad. Comprobar que la consola indica NVIDIA GTX 1070 y el renderer real (no fallback). Si `--disable-vsync` no logra desactivarlo, hacerlo en los ajustes del juego/controlador. Calentar 60 s; capturar con CapFrameX/PresentMon 60 s, tres repeticiones del mismo recorrido (misma entrada a casa, desplazamiento y condiciones). Comparar mediana de FPS medio, p95 de frametime, 1% low, picos de streaming y VRAM. Objetivo 60 FPS; el p95 no debería aumentar más del 5% ni el FPS medio caer más del 5% respecto a Compatibility. Registrar CPU/GPU y resolución. No usar resultados de llvmpipe/lavapipe como FPS de la GTX 1070.
