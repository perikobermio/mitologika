class_name DepuracionIA
## Utilidades de depuración de la IA. En 8.1 produce un resumen de texto con el
## modo, la consciencia, el objetivo, la última posición conocida, si ve y el
## último estímulo. El overlay de depuración y la telemetría llegan en la fase 8.8.

## Resumen legible del estado del cerebro. No modifica la simulación.
static func resumen(cerebro: CerebroIA) -> String:
	if cerebro == null:
		return "IA: sin cerebro"
	return cerebro.resumen()
