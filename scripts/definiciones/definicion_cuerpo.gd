class_name DefinicionCuerpo
extends Resource
## Cuerpo de un personaje: modelo 3D o sprites 2D, animaciones y encuadre del
## SubViewport. Permite reutilizar el mismo sistema para cualquier personaje.

@export_group("Modelo 3D")
## Modelo del personaje (.glb). Vacío: usa los sprites de `ruta_sprites`.
@export var modelo_3d: PackedScene
## Nombre lógico -> animación del modelo ("" si no la tiene).
@export var animaciones_3d := {
	"idle": "", "walk": "Caminar", "run": "Correr", "attack": "Ataque_Espada",
	"attack2": "Ataque_Mandoble_Subida", "attack3": "Ataque_Mandoble_Bajada",
	"cast": "Lanzar_Magia", "hurt": "Recibir_Dano", "die": "Morir",
	"block": "Bloquear", "roll": "Esquivar_Rodando", "item": "Activar_Item",
}
@export var pose_reposo := -1.0
@export var px_por_metro := 25.5
@export var resolucion := 3.0
@export var encuadre := 7.0
@export var elevacion := 30.0
@export var giro := 900.0
## Tiempo de mezcla (s) al entrar en cada animación (nombre lógico; "*" para
## el resto). Solo hace falta poner los que cambian respecto a los de serie
## (idle 0.2, walk/run 0.15, ataques 0.05, resto 0.08).
@export var mezclas_animacion := {}

@export_group("Efectos")
## Estela del ataque: AUTO usa la malla `Estela` del modelo si existe y, si no,
## la estela de viento procedural en personajes con fases de ataque. MODELO
## fuerza la malla del GLB, VIENTO fuerza la procedural y NINGUNA la desactiva.
## Así cada personaje, arma o bestia elige su efecto desde su ficha.
enum Estela { AUTO, MODELO, VIENTO, NINGUNA }
@export var estela := Estela.AUTO

@export_group("Combate")
## Fases de ataque por datos: anticipación, activo y recuperación con el
## contacto real del arma (`golpe_ataque`), en vez del ataque por temporizador
## del enemigo legado. Lo activan el héroe y el sparring desde su ficha.
@export var usar_fases_ataque := false
## Tramo de barrido del arma por clip lógico [inicio, fin] (fracción del clip).
## Se fusiona en `Personaje.fases_golpe` con las marcas derivadas de los
## `DefinicionAtaque.clip` de todos los ataques del personaje; las entradas de
## aquí quedan para clips sin ataque (p. ej. `attack3_simple`) y las de los
## ataques las fija su `DefinicionClip`. Lo escrito explícitamente en escena
## pisa solo sus claves.
@export var fases_golpe := {}
## Momento de contacto por clip lógico (fracción del clip). Misma fusión que
## `fases_golpe`: los ataques aportan el contacto de su `DefinicionClip` y aquí
## quedan los clips sin ataque.
@export var impactos_golpe := {}

@export_group("Sprites 2D")
## Plantilla de ruta: se formatea con (animación, animación, dirección).
@export var ruta_sprites := "res://assets/characters/ARTZAI/%s/ARTZAI_%s_%s"
