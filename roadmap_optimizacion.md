# Roadmap de optimización

Documento vivo del rendimiento de Mitologika. Lo mantiene el agente
`optimizacion` (`/optimizar [alcance]`). Regla: **medir antes y después** y no
aplicar cambios sin permiso explícito.

## Objetivo

Mantener 60 FPS estables en la arena y en combate, reducir tiempos de carga y
memoria, y dejar margen para GPU débiles, sin cambiar jugabilidad ni aspecto.

## Presupuestos

Propuesta inicial, revisable con el usuario. Ninguno se da por cumplido sin
medirlo con `tools/perfil/medir_escena.gd`.

| Presupuesto | Objetivo |
|---|---|
| Frame en la arena a 1344×756 | 60 FPS estables (16,6 ms) |
| Frame p95 en combate | < 16,6 ms |
| CPU de física | < 2 ms |
| Draw calls en la arena | < 300 |
| Carga de escena | < 0,8 s |
| VRAM | < 512 MB |
| RAM del proceso | < 1,5 GB |
| Assets importados | < 1 GB, sin assets muertos |

## Arnés

- `tools/perfil/medir_escena.gd` + `tools/perfil/README.md`.
- Salidas en `informes/rendimiento/*.json`.
- Ventana real y vsync off para GPU; `--headless` solo para carga/lógica.

## Línea base (2026-12-13, árbol en trabajo)

| Configuración | Frame | FPS | Draw | Prims | VRAM |
|---|---:|---:|---:|---:|---:|
| Escena 2D antigua (histórica) | 5,54 ms | 177 | 530 | 56.536 | 186 MB |
| Sin cuerpos 3D | 4,48 ms | 217 | 500 | 8.262 | 100 MB |
| Sin oclusión | 4,28 ms | 226 | 530 | 56.536 | 186 MB |
| Cuerpos res. 2,0 | 5,36 ms | 184 | 530 | 42.998 | 141 MB |
| Cuerpos MSAA 2x | 5,38 ms | 176 | 530 | 56.536 | 161 MB |

Informe: `informes/2026-12-13-1745-rendimiento-linea-base.md`.

## Palancas

| # | Palanca | Coste medido | Estado |
|---|---|---|---|
| 1 | Oclusión de `scripts/escena.gd` | 1,26 ms/frame | Pendiente de propuesta |
| 2 | Cuerpos 3D (3 SubViewport 536², MSAA 4x) | 1,06 ms / 86 MB VRAM | Medido; sin cambio aplicado |
| 3 | Resolución de cuerpos 3,0 → 2,0 | 0 ms / −45 MB VRAM | Pendiente de A/B visual |
| 4 | MSAA de cuerpos 4x → 2x | 0 ms / −25 MB VRAM | Pendiente de A/B visual |
| 5 | Draw calls 530 (601 sprites) | No medido aislado | Futuro (GPU débiles) |
| 6 | Carga de escena 1,5 s y transiciones | No medido aislado | Siguiente frente |
| 7 | Física 1043 formas | 0,6–0,9 ms | Dentro de presupuesto |
| 8 | `assets/moves` importado | −1,59 GB en `.godot` | Aplicado (`.gdignore`) |

## Fases

1. **Arnés y línea base** — hecho (preliminar).
2. **Oclusión** — cachear nodos/hijos, escribir shader solo al cambiar, limitar
   muestras; validar `tests/escenas/oclusion.gd` y A/B visual.
3. **Carga y transiciones** — medir arranque y `change_scene_to_file`; valorar
   `ResourceLoader.load_threaded_request` y precarga de la salida.
4. **Cuerpos 3D** — A/B visual de resolución/MSAA; decidir opción de calidad.
5. **Física y escenas grandes** — solo con perfilado; pipeline de `escenas`.
6. **GPU débiles** — atlas/batching y opciones de calidad desde `paneles`.
7. **Regresión** — invariantes en `tests/rendimiento.gd`, sin tiempos frágiles.

## Reglas

- No cambiar tiempos de combate, colisiones, Y-sort, oclusión visible ni look.
- No editar `.tscn` generados a mano.
- No aplicar sin permiso explícito; medir y proponer primero.
- Registrar cada experimento, incluidos los descartados.
