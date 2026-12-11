class_name EstiloBarra
extends Resource
## Apariencia y tiempos de una BarraRecurso.
##
## Se edita en el Inspector. Las barras de vida, magia, stamina, enemigos y
## jefes comparten esta pieza; solo cambia el color y el largo por punto.

@export_group("Colores")
## Relleno del recurso (se pinta por encima del rastro).
@export var color_relleno := Color("#DB292E")
## Tramo que acaba de perderse: se queda visible y baja tras `espera_rastro`.
@export var color_rastro := Color("#E8D9A8")
## Fondo oscuro casi opaco.
@export var color_fondo := Color(0.04, 0.04, 0.06, 0.88)
## Borde fino alrededor de la barra.
@export var color_borde := Color(0.72, 0.66, 0.52, 0.9)
## Borde de aviso cuando el recurso no llega para una acción.
@export var color_aviso := Color(1.0, 0.92, 0.78, 1.0)
## Borde de agotamiento (stamina a 0). No parpadea.
@export var color_agotado := Color("#DB292E")
## Texto de los números actual/máximo.
@export var color_texto := Color("#F0DEC0")
## Contorno oscuro del texto para leerlo sobre pixel art y rellenos claros.
@export var color_contorno_texto := Color(0.03, 0.02, 0.02, 0.98)

@export_group("Marco gótico")
## Marco metálico con bisel, remaches y puntas. Si se desactiva, queda la
## barra plana clásica.
@export var usar_marco_metalico := true
## Orbe/gema en el extremo izquierdo de la barra.
@export var usar_gema := true
## Fondo oscuro detrás del relleno. Desactivarlo deja la barra directamente
## sobre el juego: solo se ve el relleno, el rastro y el filo del marco. Es lo
## que usan las barras del jugador.
@export var mostrar_fondo := true
## Adornos finos de marco plano: filo de 1 px, hilos superior e inferior y
## arquería grabada. Sin gema ni remate en punta. Pensado para las barras del
## jugador, sin fondo.
@export var usar_adornos_finos := false
@export var color_hierro := Color("#2B2724")
## Hilo dorado en el borde superior. En barras apiladas sin hueco se apaga en
## las piezas que comparten borde con la de arriba, para no duplicar la línea.
@export var hilo_superior := true
## Hilo dorado en el borde inferior. También se dibuja en barras finas: es el
## remate que cierra el bloque de PS, magia y stamina.
@export var hilo_inferior := true
@export var color_hierro_oscuro := Color("#0B0A09")
@export var color_hierro_claro := Color("#6B5E50")
@export var color_oro := Color("#A9833F")
@export var color_oro_brillo := Color("#E1C27A")
## Si alpha es 0, la gema toma el color del relleno.
@export var color_gema := Color(0, 0, 0, 0)
## Fuente de los números. Por defecto, Cinzel (SIL OFL).
@export var fuente: Font = preload("res://assets/ui/fonts/Cinzel.ttf")

@export_group("Geometría")
## Alto visible de la barra, en píxeles enteros.
@export_range(2, 40) var grosor := 20
## Grosor del borde exterior, en píxeles.
@export_range(0, 4) var borde := 1
## Largo mínimo y máximo de la barra, en píxeles.
@export var largo_min := 72.0
@export var largo_max := 420.0
## Largo que crece por cada punto de máximo.
@export var px_por_punto := 1.6

@export_group("Rastro de daño")
## Rastro de daño retardado. En barras muy finas se puede desactivar.
@export var usar_rastro := true
## Segundos que el tramo perdido espera antes de empezar a bajar.
@export var espera_rastro := 0.5
## Fracción de la barra completa que baja el rastro por segundo.
@export var velocidad_rastro := 0.6

@export_group("Aviso")
## Duración del aviso de recurso insuficiente.
@export var duracion_aviso := 0.45
## Mitad del ciclo de parpadeo del aviso. Solo se usa durante `duracion_aviso`.
@export var parpadeo_aviso := 0.08

@export_group("Opciones")
## Números actual/máximo. Activos por defecto; se pueden apagar en el
## Inspector o con `BarraRecurso.mostrar_numeros`.
@export var mostrar_numeros := true
## Dibuja los números fuera de la barra, a su derecha. Permite barras muy
## finas sin perder la cifra legible.
@export var numeros_fuera := false
## Píxeles de contorno oscuro del texto. Con fondo se basta con 1; sobre el
## juego conviene 2.
@export_range(0, 4) var contorno_texto := 1
@export_range(6, 24) var tamano_texto := 13
## Engrosado sintético de la fuente para que los números lean a tamaño pequeño.
@export_range(0.0, 1.5) var engrosar_texto := 0.45
## Oculta la barra con una atenuación cuando está llena (stamina).
@export var ocultar_llena := false
## Opacidad cuando el elemento está atenuado fuera de combate.
@export_range(0.0, 1.0) var alfa_atenuado := 0.55
