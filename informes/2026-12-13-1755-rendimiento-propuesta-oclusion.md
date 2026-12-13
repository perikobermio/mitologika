# Rendimiento — propuesta: oclusión de `escena.gd`

- Fecha: 2026-12-13 17:55
- Estado: **pendiente de aprobación**. No aplicado.
- Base: `scripts/escena.gd` hash `1a1545b3b4cd8c87e359177695f92807400147bf`
  (incluye la luz de luna añadida a las 17:51).
- Evidencia: `informes/2026-12-13-1745-rendimiento-linea-base.md`

## Problema

La plaza completa mide **5,54 ms/frame (177 FPS)**. Desactivar solo el
`_process` de `escena.gd` baja a **4,28 ms (226 FPS)**: la oclusión cuesta
**1,26 ms/frame**, el mayor coste único medido.

Cada frame, `escena.gd:101-125`:

1. Llama a `get_tree().get_nodes_in_group("ocluye")` (8 nodos).
2. Recorre **438 `Sprite2D`** hijos de esos nodos.
3. Para cada sprite calcula `global_position`, `get_global_transform()`,
   `xf * get_rect()` y la intersección con la caja del abade.
4. Si hay intersección, calcula `affine_inverse()` y hasta 12 `get_pixelv`.
5. Para cada nodo, lee `fuerza` del material y escribe **4 parámetros de
   shader** aunque no hayan cambiado (32 escrituras/frame).

## Cambio propuesto

1. **Cachear el grupo** en `_ready()`: nodos, `ShaderMaterial`, sprites hijos y
   `fuerza` actual. El grupo es estático (edificios de escena).
2. **Cachear por sprite** lo que no cambia: `y`, AABB global (`xf * rect`),
   transformada inversa, `region_rect`, tamaño, `offset`. Se elimina
   `get_global_transform()`/`affine_inverse()` por frame.
3. **Escribir shader solo si cambia**: `fuerza` se cachea por nodo;
   `centro`/`radio` solo se escriben mientras la ventana está abierta
   (`fuerza > 0`). Con la ventana cerrada no se escribe nada.
4. **Precalcular los 12 puntos** de muestreo una vez por frame y compartirlos
   entre sprites; hojas de muestras como constantes (sin arrays por llamada).
5. **Mantener el comportamiento**: mismo margen, misma caja, mismas muestras,
   mismo `alfa > 0.5`, misma velocidad de apertura/cierre.

## Diff

```diff
@@ -51,6 +51,33 @@ const NOCHE_REF := 0.4215
 @onready var _abade: Node2D = $Mundo/Abade
 var _imagenes := {}
 ## Luz de luna creada en runtime (null si `luna_activa` es false).
 var luna: DirectionalLight2D
 
+## Muestras del cuadro del abade que se leen en la textura del occlusor.
+const MUESTRAS_X := [0.15, 0.5, 0.85]
+const MUESTRAS_Y := [0.1, 0.35, 0.6, 0.85]
+
+## Datos estáticos de un Sprite2D del grupo `ocluye` (los edificios no se
+## mueven). Evita recalcular transformada, inversa y tamaño cada frame.
+class SpriteOclusor:
+	var sprite: Sprite2D
+	var y := 0.0
+	var caja := Rect2()
+	var inv := Transform2D()
+	var base := Vector2.ZERO
+	var tam := Vector2.ZERO
+	var offset := Vector2.ZERO
+	var imagen: Image = null
+
+## Un nodo del grupo `ocluye` con su material de ventana y sus sprites.
+class Oclusor:
+	var material: ShaderMaterial
+	var sprites: Array = []
+	var fuerza := 0.0
+	var centro := Vector2.INF
+	var radio := Vector2.ZERO
+
+var _oclusores: Array = []
+
 
 func _ready() -> void:
 	_crear_luna()
@@ -69,6 +96,7 @@ func _ready() -> void:
 		for hijo in nodo.get_children():
 			if hijo is CanvasItem and hijo.material == null:
 				hijo.use_parent_material = true
+	_preparar_oclusion()
 
 
 ## Monta la luz de luna. Se llama una sola vez al entrar en escena y no crea
@@ -99,50 +127,96 @@ func _factor_ambiente() -> float:
 	return 1.0
 
 
 func _process(delta: float) -> void:
-	var f := 1.0
-	var factor = _abade.get("factor_perspectiva")
-	if factor != null:
-		f = clampf(float(factor), 0.1, 3.0)
+	var f := _factor_perspectiva()
 	var caja := Rect2(_abade.global_position + CAJA_ABADE.position * f, CAJA_ABADE.size * f)
 	var margen := margen_oclusion * f
-	for nodo in get_tree().get_nodes_in_group("ocluye"):
-		var detras := false
-		if nodo is Sprite2D:
-			detras = _tapa(nodo, caja, margen)
-		else:
-			for hijo in nodo.get_children():
-				if hijo is Sprite2D and _tapa(hijo, caja, margen):
-					detras = true
-					break
-		var mat := nodo.material as ShaderMaterial
-		if mat == null:
-			continue
-		var v = mat.get_shader_parameter("fuerza")
-		var fuerza: float = v if v != null else 0.0
-		fuerza = move_toward(fuerza, 1.0 if detras else 0.0, VELOCIDAD * delta)
-		mat.set_shader_parameter("fuerza", fuerza)
-		mat.set_shader_parameter("centro", caja.get_center())
-		mat.set_shader_parameter("radio", RADIO * f)
+	var centro := caja.get_center()
+	var radio := RADIO * f
+	var paso := VELOCIDAD * delta
+	var puntos: Array[Vector2] = []
+	for fx in MUESTRAS_X:
+		for fy in MUESTRAS_Y:
+			puntos.append(caja.position + caja.size * Vector2(fx, fy))
+	for o in _oclusores:
+		var detras := false
+		for d in o.sprites:
+			if _tapa(d, caja, margen, puntos):
+				detras = true
+				break
+		if not detras and o.fuerza <= 0.0:
+			continue
+		var nueva := move_toward(o.fuerza, 1.0 if detras else 0.0, paso)
+		o.fuerza = nueva
+		o.material.set_shader_parameter("fuerza", nueva)
+		if nueva > 0.0:
+			if centro != o.centro:
+				o.material.set_shader_parameter("centro", centro)
+				o.centro = centro
+			if radio != o.radio:
+				o.material.set_shader_parameter("radio", radio)
+				o.radio = radio
+
+
+## Lee `factor_perspectiva` una vez por frame.
+func _factor_perspectiva() -> float:
+	var factor: Variant = _abade.get("factor_perspectiva")
+	if factor == null:
+		return 1.0
+	return clampf(float(factor), 0.1, 3.0)
+
+
+## Cachea el grupo y los datos estáticos de sus sprites. Los occlusores son
+## edificios de escena: no se mueven ni se añaden en caliente. Si una escena
+## futura los crea en runtime, debe llamar a este método tras añadirlos.
+func _preparar_oclusion() -> void:
+	_oclusores.clear()
+	for nodo in get_tree().get_nodes_in_group("ocluye"):
+		var mat := nodo.material as ShaderMaterial
+		if mat == null:
+			continue
+		var o := Oclusor.new()
+		o.material = mat
+		var v: Variant = mat.get_shader_parameter("fuerza")
+		o.fuerza = float(v) if v != null else 0.0
+		if nodo is Sprite2D:
+			o.sprites.append(_datos_sprite(nodo))
+		else:
+			for hijo in nodo.get_children():
+				if hijo is Sprite2D:
+					o.sprites.append(_datos_sprite(hijo))
+		_oclusores.append(o)
+
+
+func _datos_sprite(spr: Sprite2D) -> SpriteOclusor:
+	var d := SpriteOclusor.new()
+	d.sprite = spr
+	d.y = spr.global_position.y
+	var xf := spr.get_global_transform()
+	d.caja = xf * spr.get_rect()
+	d.inv = xf.affine_inverse()
+	d.base = spr.region_rect.position if spr.region_enabled else Vector2.ZERO
+	d.tam = spr.get_rect().size
+	d.offset = spr.offset
+	return d
 
 
 ## ¿El sprite se dibuja delante del abade y tiene píxeles opacos encima de él?
 ## El margen exige que el abade esté claramente por detrás de la base.
-func _tapa(spr: Sprite2D, caja: Rect2, margen: float) -> bool:
-	if _abade.global_position.y + margen >= spr.global_position.y:
+func _tapa(d: SpriteOclusor, caja: Rect2, margen: float, puntos: Array[Vector2]) -> bool:
+	if _abade.global_position.y + margen >= d.y:
 		return false
-	var xf := spr.get_global_transform()
-	if not (xf * spr.get_rect()).intersects(caja):
+	if not d.caja.intersects(caja):
 		return false
-	var img := _imagen(spr)
-	var base := spr.region_rect.position if spr.region_enabled else Vector2.ZERO
-	var inv := xf.affine_inverse()
-	for fx in [0.15, 0.5, 0.85]:
-		for fy in [0.1, 0.35, 0.6, 0.85]:
-			var p: Vector2 = inv * (caja.position + caja.size * Vector2(fx, fy)) - spr.offset
-			var r := spr.get_rect().size
-			if p.x < 0 or p.y < 0 or p.x >= r.x or p.y >= r.y:
-				continue
-			if img.get_pixelv(Vector2i(base + p)).a > 0.5:
-				return true
-	return false
+	if d.imagen == null:
+		d.imagen = _imagen(d.sprite)
+	for p in puntos:
+		var local: Vector2 = d.inv * p - d.offset
+		if local.x < 0 or local.y < 0 or local.x >= d.tam.x or local.y >= d.tam.y:
+			continue
+		if d.imagen.get_pixelv(Vector2i(d.base + local)).a > 0.5:
+			return true
+	return false
```

## Invariantes que se conservan

- La ventana se aplica al edificio entero (material en el nodo padre).
- Solo se abre si el abade está `margen_oclusion` por detrás de la base.
- La caja, el radio, las 12 muestras y el umbral `alpha > 0.5` no cambian.
- La apertura/cierre sigue a `VELOCIDAD` por segundo.
- `centro`/`radio` siguen al abade mientras la ventana está abierta (incluido
  el desvanecido).
- `fuerza` siempre llega a 0 exacto: no queda una ventana a medio cerrar.

## Riesgos

| Riesgo | Mitigación |
|---|---|
| Los occlusores son estáticos | Es el contrato actual (edificios en `.tscn`). `_preparar_oclusion()` queda público para reconstruir la caché |
| `fuerza` inicial distinta de 0 | Se lee del material al cachear |
| Otro script escribe `fuerza` | No existe hoy; si aparece, habrá que invalidar `o.fuerza` |
| El archivo cambia en paralelo (Luna 17:51) | Diff sobre el hash indicado; rebasar si cambia |
| Falso positivo/negativo en `_tapa` | Mismo algoritmo y mismas muestras; comparar capturas y `tests/oclusion.gd` |

## Verificación

1. `timeout 120 godot --headless --path . --script tests/oclusion.gd`:
   `delante: fuerza=0`, `dentro_del_margen: fuerza=0`, `detras: fuerza=1`.
2. Arnés, 3 repeticiones:
   - antes: `a-base` (5,54 ms / 177 FPS)
   - después: mismo comando; objetivo < 4,8 ms, ideal ~4,4 ms
3. Captura antes/después caminando por detrás de una casa: la ventana debe
   abrirse y cerrarse igual.
4. Carga del proyecto: `godot --headless --path . --quit-after 2`.
5. Repetir con la plaza en combate (sparring + Warrok) para descartar picos.

## Estimación

El techo medido es 1,26 ms (desactivar todo). La propuesta debería recuperar
**0,6–1,0 ms**; la cifra real se mide tras aplicarla. No se aplica nada hasta
que el usuario lo apruebe.
