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

@export_group("Sprites 2D")
## Plantilla de ruta: se formatea con (animación, animación, dirección).
@export var ruta_sprites := "res://assets/characters/ABADEA/%s/ABADEA_%s_%s"
