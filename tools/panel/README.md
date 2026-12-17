# Panel de ajustes

Panel web local para editar los `.tres` de personajes, ataques, movimientos,
parry e IA. Está pensado para ajustar el juego sin abrir el Inspector y, si el
juego está corriendo en modo depuración, **aplicar los cambios en caliente**.

## Cómo se muestra

1. Ejecuta el juego en depuración con ventana (F5 desde el editor o
   `godot --path .`). El autoload `PanelVivo` abre el servidor y escribe en la
   consola:

   ```
   Panel de Mitologika: http://127.0.0.1:8787
   Modo en vivo: los cambios se aplican al juego en ejecución.
   ```

2. Abre <http://127.0.0.1:8787> en el navegador.

También puedes editar sin abrir el juego:

```bat
tools\panel\abrir_panel.bat
```

o:

```bash
godot --headless --path . --script tools/panel/servidor.gd
```

En ese modo los `.tres` se guardan, pero no hay juego al que aplicarlos.

## Qué muestra

- Barra lateral: **Personajes** (`artzai`, `warrok`...) y **Fichas de
  IA** (`ia/enemy/strong_slow_lv2`...).
- En la ficha de un enemigo el campo `ia` es un desplegable para elegir
  cualquiera de las fichas ya creadas en `definiciones/ia/` (o dejar el enemigo
  sin IA, en modo legado). Cada ficha de IA es un nivel/conducta completa: no
  guarda un nivel numérico dentro.
- Cada archivo se abre en tarjetas por subrecurso: `Personaje`, `Ataque`,
  `Combo`, `Zona`, `Cuerpo`, `Movimiento`, `Percepción`, `Movimiento IA`,
  `Combate IA`, `Ajustes del enemigo`.
- Campos editables: daño, alcance (`zona.radio`), ángulo, anticipación, activo,
  recuperación, ventana de parry, parry inicio/duración, coste de stamina, tipo
  de ataque, peso/prioridad/cooldown, velocidades, escala, radio de pies,
  percepciones, leash, patrulla, spacing, pesos de ataque...
- Los arrays y diccionarios complejos (por ejemplo `combos = [SubResource...]`
  o `animaciones_3d = {...}`) se muestran como referencia de solo lectura; sus
  subrecursos sí se editan en sus propias tarjetas.
- Una captura del panel está en `tools/panel/captura.png`.

## Cómo guarda

- `POST /api/archivo` escribe el `.tres` directamente en `res://definiciones/`.
- Antes de guardar copia el original en `user://panel_backups/`.
- Después valida con `ResourceLoader.load(..., CACHE_MODE_IGNORE)`. Si Godot no
  puede cargarlo, restaura el original y devuelve error.
- En modo vivo llama a `RecargaEnVivo.aplicar()`: copia las propiedades sobre
  los recursos que ya usan los personajes (sin sustituir su identidad) y
  refresca colisiones, cuerpo 3D, combos, cerebro y estadísticas. No hay que
  reiniciar la escena.
- Mientras el juego está en ejecución, `PanelVivo` también vigila
  `res://definiciones/`: si guardas un `.tres` desde el Inspector de Godot o
  un editor de texto, `RecargaEnVivo.recargar_cambios()` detecta la edición y
  la aplica en vivo (incluido el modo debug F2). Los cambios del Inspector que
  aún no se han guardado (`Ctrl+S` / icono de disquete) no están en el `.tres`
  y el juego no puede verlos.

## Desactivarlo

El panel solo arranca en builds de depuración con ventana. Para apagarlo:

- pon `mitologika/panel_vivo=false` en `project.godot`, o
- ejecuta una build de release (no arranca), o
- ejecuta sin ventana/headless (los tests no lo abren).

Escucha solo en `127.0.0.1`; no se expone a la red.
