class_name EstiloPanel
extends Resource
## Tokens visuales y de movimiento de los paneles del juego.
##
## Mismo patrón que `EstiloBarra`: todo se ajusta en el Inspector y los valores
## por defecto son la paleta vigente de Mitologika. Un panel es piel e
## intención: no guarda lógica de combate ni de escena.

@export_group("Colores")
## Velo que oscurece el juego detrás del panel. Nunca negro puro.
@export var color_velo := Color(0.043, 0.039, 0.035, 0.60)
## Fondo del panel. Casi opaco para que el texto se lea sobre cualquier escena.
@export var color_fondo := Color(0.043, 0.039, 0.035, 0.92)
## Texto principal (hueso).
@export var color_texto := Color("#F0DEC0")
## Texto secundario y opciones sin foco.
@export var color_texto_secundario := Color("#B9A98C")
## Texto de opciones deshabilitadas.
@export var color_deshabilitado := Color("#6B5E50")
## Filo de 1 px del panel y corchetes de esquina.
@export var color_filo := Color("#6B5E50")
## Único acento de la pantalla: hilo y diamante de foco.
@export var color_oro := Color("#A9833F")
## Brillo del diamante de foco.
@export var color_oro_brillo := Color("#E1C27A")
## Rojo sangre reservado a acciones destructivas (salir, borrar).
@export var color_sangre := Color("#C41F28")
@export var color_hierro := Color("#2B2724")
@export var color_hierro_oscuro := Color("#0B0A09")
## Contorno oscuro del texto para leerlo sobre el velo.
@export var color_contorno := Color(0.02, 0.015, 0.012, 0.95)

@export_group("Tipografía")
## Única fuente del proyecto, Cinzel (SIL OFL).
@export var fuente: Font = preload("res://assets/ui/fonts/Cinzel.ttf")
@export_range(20, 30) var tamano_titulo := 26
@export_range(10, 16) var tamano_cuerpo := 15
## Grosor del contorno del texto, en píxeles.
@export_range(0, 3) var contorno := 1
## Engrosado sintético de Cinzel para que el texto lea a tamaño de menú.
@export_range(0.0, 0.6) var engrosar_texto := 0.30

@export_group("Composición")
## Ancho del panel; se recorta si la ventana es más estrecha.
@export var ancho_panel := 600.0
@export_range(16, 40) var padding := 28
## Alto de cada fila del menú.
@export var alto_fila := 34.0
## Hueco vertical entre filas.
@export var separacion_filas := 10.0
## Hueco entre la línea del título y la primera fila.
@export var separacion_titulo := 16.0
## Hueco entre el título y su línea fina.
@export var espacio_separador := 8.0

@export_group("Movimiento")
## Duración de apertura y cierre. Sin rebote: ease-out corto.
@export_range(0.10, 0.22) var duracion_transicion := 0.15
## Desplazamiento vertical de entrada, en píxeles.
@export_range(2.0, 10.0) var desplazamiento := 6.0
