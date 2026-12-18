# Perfilado

Herramientas de medición de rendimiento. No forman parte del juego: ninguna
escena ni script de `scripts/` las referencia.

## `medir_escena.gd`

Carga una escena, la calienta y mide durante N segundos. Escribe un JSON con
mediana, p95 y máximo de frame time, FPS, proceso, física, draw calls,
primitivas, memoria y recuentos de nodos.

Ventana real (métricas de GPU válidas):

```sh
godot --path . --script tools/perfil/medir_escena.gd -- \
  --escena=valle_p1 --segundos=20 --calentamiento=2 \
  --salida=informes/rendimiento/base-valle.json
```

Solo lógica/carga (GPU no válida):

```sh
godot --headless --path . --script tools/perfil/medir_escena.gd -- \
  --escena=valle_p1 --segundos=5 --salida=informes/rendimiento/headless-valle.json
```

Parámetros:

| Parámetro | Defecto | Descripción |
|---|---|---|
| `--escena` | `valle_p1` | Nombre en `scenes/` o ruta `res://` |
| `--segundos` | `20` | Ventana de medición |
| `--calentamiento` | `2` | Segundos antes de medir |
| `--salida` | `informes/rendimiento/base-<fecha>.json` | Ruta del JSON |
| `--vsync` | `0` | `1` para medir con vsync; por defecto off |
| `--escala-cuerpos` | `1.0` | Escala la resolución de los `SubViewport` de personaje (0.667 ≈ resolución 2,0) |
| `--msaa-cuerpos` | sin cambios | `0`, `1` (2x), `2` (4x) u `8`; cambia el MSAA de los cuerpos |
| `--ocultar-cuerpos` | `0` | `1` oculta y desactiva los cuerpos 3D para medir su coste |
| `--sin-oclusion` | `0` | `1` desactiva `_process` de la escena (mide el coste de la oclusión) |

Si la escena entra en bucle de errores, añade `--log-file <ruta temporal>` y
mantén `--segundos` bajo. No lances varias instancias a la vez: contaminan la
medición.
