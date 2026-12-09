class_name ArbolAnimacion
extends RefCounted
## Construye el AnimationTree de un cuerpo 3D (roadmap, fase 2.3) a partir de
## sus animaciones (las de la definición del personaje). No crea animaciones:
## solo organiza las que ya tiene el AnimationPlayer del modelo.
##
## Estructura (BlendTree raíz):
##
##     [entrada por animación] ─┐
##       anim ─▶ seek ─▶ escala ├─▶ accion (Transition) ─▶ output
##     [reposo] ────────────────┘
##
## - `accion`: una entrada por animación del modelo. Cambiar de animación es
##   pedir otra entrada con su tiempo de mezcla (xfade) propio.
## - En cada entrada, `seek` salta a un segundo (inicio, pose de reposo o la
##   posición del ataque por fases) y `escala` controla la velocidad (ritmo de
##   locomoción, retener una pose con 0, ataques llevados a mano con 0).
## - `reposo`: la pose de caminar congelada en `pose_reposo` cuando el modelo
##   no trae idle. Al ser una entrada más, pararse se mezcla sin saltos.

## Nombre de la entrada que sirve la pose de reposo congelada.
const REPOSO := "reposo"


## Crea el AnimationTree junto al AnimationPlayer `ap` (mismo padre, así las
## rutas de las pistas son las mismas) y devuelve [árbol, entradas], donde
## entradas es {nombre de entrada: animación del modelo}.
static func crear(ap: AnimationPlayer, animaciones: Dictionary, pose_reposo: float) -> Array:
	var raiz := AnimationNodeBlendTree.new()
	var trans := AnimationNodeTransition.new()
	trans.allow_transition_to_self = true
	raiz.add_node("accion", trans, Vector2(600, 200))
	raiz.connect_node("output", 0, "accion")
	var entradas := {}
	var nombres: Array[String] = []
	for logico in animaciones:
		var n := str(animaciones[logico])
		if n != "" and ap.has_animation(n) and not n in nombres:
			nombres.append(n)
	# Animaciones del modelo que se usan sin nombre lógico (la estocada).
	for extra in ["estocada"]:
		if ap.has_animation(extra) and not extra in nombres:
			nombres.append(extra)
	var y := 0.0
	for n in nombres:
		_anadir_entrada(raiz, trans, entrada_de(n), n, y)
		entradas[entrada_de(n)] = n
		y += 120.0
	var idle := str(animaciones.get("idle", ""))
	var walk := str(animaciones.get("walk", ""))
	if (idle == "" or not ap.has_animation(idle)) and pose_reposo >= 0.0 \
			and walk != "" and ap.has_animation(walk):
		_anadir_entrada(raiz, trans, REPOSO, walk, y)
		entradas[REPOSO] = walk

	var arbol := AnimationTree.new()
	arbol.name = "ArbolAnimacion"
	arbol.tree_root = raiz
	# Las piezas que la animación activa no mueve vuelven a su pose inicial
	# (el bastón tras el ataque, el cuerpo tras revivir...).
	arbol.deterministic = true
	# Lo avanza el cuerpo en su _process: así el ataque por fases, la pose
	# retenida y el fin de cada animación van en el mismo paso.
	arbol.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.get_parent().add_child(arbol)
	arbol.anim_player = arbol.get_path_to(ap)
	ap.active = false   # manda el árbol; el reproductor solo guarda las animaciones
	arbol.active = true
	return [arbol, entradas]


## Nombre de entrada válido para una animación del modelo.
static func entrada_de(animacion: String) -> String:
	return animacion.validate_node_name().replace(" ", "_")


static func _anadir_entrada(raiz: AnimationNodeBlendTree, trans: AnimationNodeTransition,
		entrada: String, animacion: String, y: float) -> void:
	var sub := AnimationNodeBlendTree.new()
	var anim := AnimationNodeAnimation.new()
	anim.animation = animacion
	sub.add_node("anim", anim, Vector2(0, 0))
	sub.add_node("seek", AnimationNodeTimeSeek.new(), Vector2(200, 0))
	sub.add_node("escala", AnimationNodeTimeScale.new(), Vector2(400, 0))
	sub.connect_node("seek", 0, "anim")
	sub.connect_node("escala", 0, "seek")
	sub.connect_node("output", 0, "escala")
	raiz.add_node(entrada, sub, Vector2(300, y))
	var i := trans.get_input_count()
	trans.add_input(entrada)
	trans.set_input_reset(i, true)
	raiz.connect_node("accion", i, entrada)


## Guarda una escena con el modelo y su árbol para abrirla en el editor y ver
## el grafo (depuración: la fuente de verdad sigue siendo la definición).
static func exportar(arbol: AnimationTree, ap: AnimationPlayer, modelo: PackedScene, ruta: String) -> int:
	var raiz := Node3D.new()
	raiz.name = "Arbol_" + ruta.get_file().get_basename()
	var m := modelo.instantiate()
	raiz.add_child(m)
	m.owner = raiz
	var copia := AnimationTree.new()
	copia.name = "ArbolAnimacion"
	copia.tree_root = arbol.tree_root.duplicate(true)
	copia.deterministic = arbol.deterministic
	# Con sus propias animaciones (incluidas las generadas al cargar el modelo).
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib:
		copia.add_animation_library("", lib.duplicate(true))
	var ap_copia := m.find_children("*", "AnimationPlayer", true, false)
	var padre: Node = ap_copia[0].get_parent() if not ap_copia.is_empty() else m
	padre.add_child(copia)
	copia.owner = raiz
	var escena := PackedScene.new()
	var err := escena.pack(raiz)
	if err == OK:
		err = ResourceSaver.save(escena, ruta)
	raiz.free()
	return err
