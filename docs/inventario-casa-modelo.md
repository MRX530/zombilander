# Casa modelo — inventario y línea base

Piloto archivado sin fusión en f8167c25e32143bb0b8cbd7fd357f769eeebe1c1. 34 blobs idénticos. Nueva rama art/casa-modelo. Semilla 194, GL Compatibility, calidad 2, resolución 960x540. Cámara de evaluación fija (13,15.5,13), size 18.5, look_at(target+Vector3.UP*0.5). La cámara interior se fuerza a los mismos parámetros solo para la revisión. No se modifica la cámara de producción. Capturas de apoyo no aprueban.

Línea base: vegetación 5, suelo 5, calles 6, casas 4, objetos 4, personajes sin verificar, luz 5, coherencia 5, identidad 4. Vista casa: 539465 primitivas, 1083 draw calls del fotograma completo (llvmpipe, no GTX 1070). 7/7 capturas, 21:00 noche.

Herramientas: Godot 4.7.2 local y visor de imágenes verificados; Blender remoto comprobado por guardado de .blend en Actions run 47306048821; descarga local directa no disponible, adquisición remota mediante GitHub Actions probada previamente. GPU física no disponible.

| Pieza | Fuente | Licencia |
|---|---|---|
| Muros, pretil, columnas | Modelado Blender original; https://polyhaven.com/a/worn_plaster_wall | CC0 textura |
| Hormigón | https://polyhaven.com/a/worn_concrete_floor | CC0 |
| Ladrillo | https://ambientcg.com/view?id=Bricks097 (existente) | CC0 |
| Zinc | https://polyhaven.com/a/worn_corrugated_iron | CC0 |
| Madera | https://ambientcg.com/view?id=Planks039 (existente) | CC0 |
| Rejas y tinaco | Blender original | Original del proyecto |
| Árbol | https://polyhaven.com/a/island_tree_02 (candidato a decimación; no aprobado) | CC0 |
| Helechos | https://polyhaven.com/a/fern_02 (existente) | CC0 |
| Silla | https://polyhaven.com/a/painted_wooden_chair_02 (existente) | CC0 |
| Residuos | https://polyhaven.com/a/metal_trash_can y https://polyhaven.com/a/old_tyre (existentes) | CC0 |

Elegido el sitio building:-1:0:3, huella 6x8 m y altura nominal 3.6 m, yaw -3.09444154853018, entrada local +Z, ancho libre 0.90 m. Prioridad: reconstruir visualmente en Blender, conservar las estructuras físicas existentes, colocación manual .tscn. No modificar otros sitios ni fusionar. Si se añaden postes o troncos físicos, comprobar acceso y registrar su volumen en la navegación. Sin sistemas nuevos. Medir triángulos y draw calls por separado; comparación de rendimiento física queda pendiente. Referencias de arquitectura: https://www.dominicanaonline.org/en/cultura/arquitectura/ y https://traphil.com/2021/04/22/abandoned-premises-in-the-dominican-republic-old-fishing-camp-at-playa-teco-maimon/ (solo estudio).