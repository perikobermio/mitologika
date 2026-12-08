# Mitologika — Combate Soulslike isométrico

Documento vivo de la nueva arquitectura. La hoja de ruta original está en
`roadmap_combate_soulslike_isometrico.pdf`.

## Estado actual

Implementadas las **fases 1 a 4** del roadmap:

1. **Movimiento y cámara**
   - `CharacterBody3D` con movimiento relativo a la cámara isométrica.
   - Aceleración, frenado, gravedad y colisiones 3D.
   - Orientación automática hacia la dirección de desplazamiento.
   - Cámara ortogonal isométrica fija para la plaza, con modo de seguimiento opcional y sacudida al impactar.

2. **Animaciones y estados**
   - `AnimationTree` con `AnimationNodeStateMachine` y transiciones.
   - Locomoción `idle / walk / run`.
   - Acciones `attack1 / attack2 / attack3 / recuperación / hit / muerte`.
   - El héroe usa el modelo y repertorio del aventurero (espada): caminar, correr,
     atacar, recibir daño, morir y también bloqueo, esquiva, magia e ítem.
   - `MaquinaEstados3D` separa locomoción y acción; las acciones tienen
     compromiso temporal y no se cancelan libremente.
   - Reacción al daño y cancelación del ataque propio al recibir un golpe.

3. **Primer ataque**
   - Ataque simple con datos en `DatosAtaque` (inspector).
   - `Hitbox` y `Hurtbox` con `Area3D` y `CollisionShape3D`.
   - Ventanas de inicio, impacto y recuperación.
   - Daño, retroceso, aturdimiento y reacción del enemigo.
   - La hitbox se activa solo durante la ventana activa y no repite impactos.
   - Tres estelas procedurales distintas (horizontal, ascendente y descendente)
     que se revelan con la ventana activa y se apagan con un lingering corto.

4. **Combos**
   - Ataque doble y triple mediante `siguiente` en `DatosAtaque`.
   - Buffer de pulsación dentro de la ventana de combo.
   - Ventanas de encadenamiento y recuperación obligatoria del último golpe.
   - Coste de stamina (15 / 20 / 25) y regeneración tras un descanso.
   - Daños y recuperaciones distintos por golpe.

## Escenario

La plaza es el escenario jugable: se recupera la escena 2D por capas de
`assets/scenes/plaza` (fondo, manzanas, objetos, farolas y noche) y se muestra
como fondo fijo. Los personajes 3D se renderizan en un `SubViewport` transparente
colocado encima, con una cámara isométrica fija que encaja con la perspectiva de
la plaza. La colisión y la geometría de gameplay siguen siendo 3D e invisibles:
suelo, límites y el quiosco central bloquean el paso.

## Estelas

`ControladorEstela3D` genera tres abanicos procedurales con el shader
`shaders/combate/estela.gdshader`:

- `attack1`: arco horizontal/amplio.
- `attack2`: arco ascendente invertido.
- `attack3`: arco descendente por el otro lado.

Se orientan a la cámara isométrica, se reflejan según la dirección del héroe y
se revelan con el progreso de la ventana activa.

## Controles

- WASD / flechas / stick izquierdo: mover.
- Shift / R2: correr.
- Espacio / botón X (cruz): atacar. Pulsar de nuevo durante la ventana de combo
  encadena el siguiente golpe.
- La cámara es isométrica y estable; el movimiento es relativo a ella.

## Arquitectura de carpetas

```
escenas/combate/
  arena_plaza.tscn              Plaza 2D + SubViewport 3D + HUD
  personajes/
    combatiente_3d.tscn         Base CharacterBody3D con componentes
  visual/
    plaza_visual.tscn           Capas 2D de la plaza

scripts/combate/
  personajes/
    combatiente_3d.gd           Cablea componentes y vida/muerte
    jugador_3d.gd               Entrada del jugador
    enemigo_3d.gd               Enemigo de pruebas (fase 1-4)
  controladores/
    movimiento/
      controlador_movimiento.gd
    estados/
      maquina_estados.gd
    combate/
      controlador_combate.gd
    animacion/
      controlador_animacion.gd
      controlador_estela.gd
    estadisticas/
      estadisticas.gd
    camara/
      camara_isometrica.gd
    defensa/
      LEEME.md                  Fase 5: bloqueo y parry
    objetivo/
      LEEME.md                  Fase 7: target lock
  datos/
    datos_ataque.gd             Resource AttackData
  ui/
    hud_combate.gd

recursos/combate/ataques/
  ataque_1.tres                 Ataque simple
  ataque_2.tres                 Segundo golpe
  ataque_3.tres                 Remate

shaders/combate/
  estela.gdshader               Estelas de los tres golpes

tests/combate/
  combate3d_plaza.gd
  combate3d_smoke.gd
  combate3d_movimiento.gd
  combate3d_animacion.gd
  combate3d_ataque.gd
  combate3d_interrupcion.gd
  combate3d_muerte.gd
```

La estructura sigue la separación del roadmap: personajes, movimiento, estados,
combate, animación, estadísticas, cámara y UI. Las carpetas `defensa/` y
`objetivo/` quedan preparadas para las fases 5 y 7 sin afectar al sistema actual.

## Cómo probar

- Escena principal: `escenas/combate/arena_plaza.tscn`.
- Enemigo de pruebas: se queda quieto, mira al jugador y reacciona a los golpes.
- Para probar los combos, acércate al enemigo y pulsa ataque varias veces
  dentro de las ventanas; la barra de stamina baja y el enemigo recibe daño.
- El enemigo y el jugador reaparecen tras la animación de muerte.

Tests headless:

```
godot --headless --path . --script res://tests/combate/combate3d_plaza.gd
godot --headless --path . --script res://tests/combate/combate3d_smoke.gd
godot --headless --path . --script res://tests/combate/combate3d_movimiento.gd
godot --headless --path . --script res://tests/combate/combate3d_animacion.gd
godot --headless --path . --script res://tests/combate/combate3d_ataque.gd
godot --headless --path . --script res://tests/combate/combate3d_interrupcion.gd
godot --headless --path . --script res://tests/combate/combate3d_muerte.gd
```

## Siguientes fases del roadmap

- **Fase 5**: bloqueo direccional, parry con ventana y coste de stamina.
- **Fase 6**: esquiva con i-frames y coste de stamina.
- **Fase 7**: target lock 3D, selección, indicador y cámara.
- **Fase 8**: IA enemiga completa, ataques, ventanas de parry y jefe.

## Recursos reutilizados

- `assets/characters/aventurero/Aventurero_Espada.glb` como héroe (tintado azul)
  y enemigo. Se usan todas sus animaciones: caminar, correr, atacar, recibir
  daño, morir, bloquear, esquivar, magia e ítem.
- `assets/characters/pastor_animado/pastor_animado.glb` queda como recurso
  alternativo; el sistema conserva la generación procedural de mandobles para
  modelos con bastón.
- Capas 2D de la plaza en `assets/scenes/plaza`.
- Avatar del HUD: `assets/ui/avatar_abade.png`.
