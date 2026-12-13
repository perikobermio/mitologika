# Rendimiento — línea base medida

- Fecha: 2026-12-13 17:45
- Máquina: Intel Core i7-6700 · NVIDIA GeForce RTX 2060 · 32 GB RAM · Windows 10
- Godot: 4.7.2.stable
- Escena: `scenes/plaza.tscn`, ventana 1344×756, vsync desactivado
- Método: `tools/perfil/medir_escena.gd`, 2 s de calentamiento + 8 s de medición
- Árbol: en trabajo (varias sesiones editando); cifras preliminares, repetir en árbol quieto

## Resumen

Con vsync off la plaza corre a **177 FPS de mediana (5,54 ms/frame)** en esta
máquina, muy por encima del objetivo de 60 FPS. El frame no está limitado por
los personajes 3D: quitar los tres cuerpos ahorra **1,06 ms** y **86 MB de
VRAM**, mientras que desactivar la oclusión de `escena.gd` ahorra **1,26 ms**,
el mayor coste único medido. Bajar la resolución 3D a 2,0 o el MSAA a 2x **no
mejora el frame time**, pero ahorra 45 MB y 25 MB de VRAM respectivamente.

La línea base sirve para comparar, no para decidir todavía: el árbol está
cambiando en paralelo y las cifras deben repetirse cuando esté quieto.

## Línea base

| Configuración | Frame mediana | p95 | FPS mediana | Draw calls | Primitivas | VRAM |
|---|---:|---:|---:|---:|---:|---:|
| Plaza completa (3 cuerpos, MSAA 4x) | 5,54 ms | 8,47 ms | 177 | 530 | 56.536 | 186 MB |
| Sin cuerpos 3D | 4,48 ms | 6,22 ms | 217 | 500 | 8.262 | 100 MB |
| Sin oclusión (`escena.gd`) | 4,28 ms | 6,02 ms | 226 | 530 | 56.536 | 186 MB |
| Cuerpos a resolución 2,0 | 5,36 ms | 7,47 ms | 184 | 530 | 42.998 | 141 MB |
| Cuerpos con MSAA 2x | 5,38 ms | 7,67 ms | 176 | 530 | 56.536 | 161 MB |

Notas:

- `proceso_ms` del monitor `TIME_PROCESS` no es comparable con el frame medido
  (da 7–9 ms con frames de 5 ms); para decidir se usa frame time y FPS.
- La física se mantiene en **0,6–0,9 ms**; las 1043 formas no son el cuello
  actual.
- La carga de escena (instanciar + primer frame) está en **1,5–1,8 s**.
- Los tres cuerpos 3D suponen el **85 % de las primitivas** y el **46 % de la
  VRAM**, pero solo el **19 % del frame** en esta GPU.

## Lectura

1. **Oclusión primero.** `scripts/escena.gd:43-67` cuesta 1,26 ms/frame: recorre
   los 8 nodos `ocluye` (438 sprites), escribe parámetros de shader por nodo y
   muestrea píxeles. Es CPU pura y se puede reducir sin tocar el juego.
2. **Los cuerpos 3D no son el problema de FPS** en esta máquina, aunque sí de
   VRAM y primitivas. Resolución 2,0 es un ahorro de VRAM gratis en frame time;
   validar nitidez antes de adoptarla.
3. **Draw calls 530** para 601 sprites: hay margen con atlas/batching, pero el
   frame actual no lo necesita. Guardar para GPU débiles.
4. **Carga 1,5 s** por escena: el siguiente frente es transición y precarga, no
   el render.
5. El árbol actual no reproduce el bucle de logs de la ventana de juego de las
   17:35 (los avisos de `AnimationMixer` salen 7 veces, no por frame). Aquel
   pico fue del entorno roto, no de este código.

## Cambios aplicados

| Archivo | Cambio | Evidencia |
|---|---|---|
| `assets/moves/.gdignore` + `.gitignore` | Excluir de la importación los 3,44 GB de fuentes de `assets/moves` | 1.920 artefactos / 1,59 GB borrados de `.godot/imported`; 0 referencias |
| `tools/perfil/medir_escena.gd` | Arnés de medición con vsync off y ajustes de cuerpos 3D | Genera los JSON de esta tabla |
| `informes/rendimiento/*.json` | Línea base reproducible | 5 configuraciones medidas |

## Pendiente

1. Repetir la línea base con el árbol quieto y sin otras suites.
2. Proponer y aprobar la optimización de la oclusión (objetivo: quitar el
   1,26 ms sin cambiar la ventana).
3. Medir transición plaza → nardiz → santa_eufemia y arranque completo.
4. A/B visual de resolución 2,0 en cuerpos; decidir si es opción de calidad.
5. Atlas/batching solo si se apunta a GPU débiles o baja el objetivo de FPS.
