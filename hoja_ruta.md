# Mitologika — Combate Soulslike isométrico

Documento vivo de la nueva arquitectura. La hoja de ruta original está en
`roadmap_combate_soulslike_isometrico.pdf`.

## Estado actual

Implementadas las **fases 1 a 4** del roadmap:

1. **Movimiento y cámara**
   - `CharacterBody3D` con movimiento relativo a la cámara isométrica.
   - Aceleración, frenado, gravedad y colisiones 3D.
   - Orientación automática hacia la dirección de desplazamiento.
   - Cámara ortogonal fija con seguimiento suavizado y sacudida al impactar.

2. **Animaciones y estados**
   - `AnimationTree` con `AnimationNodeStateMachine` y transiciones.
   - Locomoción `idle / walk / run`.
   - Acciones `attack1 / attack2 / attack3 / recuperación / hit / muerte`.
   - `MaquinaEstados3D` separa locomoción y acción; las acciones tienen
     compromiso temporal y no se cancelan libremente.
   - Reacción al daño y cancelación del ataque propio al recibir un golpe.

3. **Primer ataque**
   - Ataque simple con datos en `DatosAtaque` (inspector).
   - `Hitbox` y `Hurtbox` con `Area3D` y `CollisionShape3D`.
   - Ventanas de inicio, impacto y recuperación.
   - Daño, retroceso, aturdimiento y reacción del enemigo.
   - La hitbox se activa solo durante la ventana activa y no repite impactos.

4. **Combos**
   - Ataque doble y triple mediante `siguiente` en `DatosAtaque`.
   - Buffer de pulsación dentro de la ventana de combo.
   - Ventanas de encadenamiento y recuperación obligatoria del último golpe.
   - Coste de stamina (15 / 20 / 25) y regeneración tras un descanso.
   - Daños y recuperaciones distintos por golpe.

## Controles

- WASD / flechas / stick izquierdo: mover.
- Shift / R2: correr.
- Espacio / botón X (cruz): atacar. Pulsar de nuevo durante la ventana de combo
  encadena el siguiente golpe.
- La cámara es isométrica y estable; el movimiento es relativo a ella.

## Arquitectura de carpetas

```
escenas/combate/
  arena_combate.tscn      Escenario de pruebas 3D con cámara y HUD
  combatiente_3d.tscn     Base CharacterBody3D con todos los componentes

scripts/combate/
  combatiente_3d.gd       Cablea componentes y gestiona vida/muerte
  jugador_3d.gd           Entrada del jugador
  enemigo_3d.gd           Enemigo de pruebas (fase 1-4)
  controlador_movimiento.gd
  maquina_estados.gd
  controlador_combate.gd
  controlador_animacion.gd
  estadisticas.gd
  datos_ataque.gd
  camara_isometrica.gd
  hud_combate.gd

recursos/ataques/
  ataque_1.tres           Ataque simple
  ataque_2.tres           Segundo golpe
  ataque_3.tres           Remate

shaders/combate/
  suelo_arena.gdshader    Suelo de pruebas con rejilla

tests/
  combate3d_smoke.gd
  combate3d_movimiento.gd
  combate3d_animacion.gd
  combate3d_ataque.gd
  combate3d_interrupcion.gd
  combate3d_muerte.gd
```

## Cómo probar

- Escena principal: `escenas/combate/arena_combate.tscn`.
- Enemigo de pruebas: se queda quieto, mira al jugador y reacciona a los golpes.
- Para probar los combos, acércate al enemigo y pulsa ataque varias veces
  dentro de las ventanas; la barra de stamina baja y el enemigo recibe daño.
- El enemigo y el jugador reaparecen tras la animación de muerte.

Tests headless:

```
godot --headless --path . --script res://tests/combate3d_smoke.gd
godot --headless --path . --script res://tests/combate3d_movimiento.gd
godot --headless --path . --script res://tests/combate3d_animacion.gd
godot --headless --path . --script res://tests/combate3d_ataque.gd
godot --headless --path . --script res://tests/combate3d_interrupcion.gd
godot --headless --path . --script res://tests/combate3d_muerte.gd
```

## Siguientes fases del roadmap

- **Fase 5**: bloqueo direccional, parry con ventana y coste de stamina.
- **Fase 6**: esquiva con i-frames y coste de stamina.
- **Fase 7**: target lock 3D, selección, indicador y cámara.
- **Fase 8**: IA enemiga completa, ataques, ventanas de parry y jefe.

## Recursos reutilizados

- `assets/characters/pastor_animado/pastor_animado.glb` como jugador.
- `assets/characters/aventurero/Aventurero_Espada.glb` como enemigo.
- Animaciones del GLB y generación procedural de los mandobles 2 y 3.
- Avatar del HUD: `assets/ui/avatar_abade.png`.
