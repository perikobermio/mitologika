"""Paso 3 (plaza): escribe scenes/plaza.tscn a partir de build/scene.json."""
import json, os
AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.normpath(os.path.join(AQUI, '..', '..'))
D = json.load(open(os.path.join(AQUI, 'build', 'scene.json')))
R = 'res://assets/scenes/plaza/'
ext = []


def E(t, p):
    ext.append((t, p))
    return '%d' % len(ext)


e_script = E('Script', 'res://scripts/plaza.gd')
e_fondo = E('Texture2D', R + 'fondo.png')
e_abade = E('PackedScene', 'res://scenes/abade.tscn')
e_warrok = E('PackedScene', 'res://scenes/warrok.tscn')
e_enemigo = E('Script', 'res://scripts/enemigo.gd')
e_farola = E('Script', 'res://scripts/luz_farola.gd')
e_salida = E('Script', 'res://scripts/salida.gd')
todos = D['manzanas'] + D['sprites']
e_spr = {s[0]: E('Texture2D', R + s[1]) for s in todos}

sub = []
shape_id = {}
for x, y, w, h in D['rects']:
    k = (w, h)
    if k not in shape_id:
        shape_id[k] = 'rect_%dx%d' % k
        sub.append('[sub_resource type="RectangleShape2D" id="%s"]\nsize = Vector2(%d, %d)\n' % (shape_id[k], w, h))
sub.append('''[sub_resource type="Gradient" id="grad_luz"]
offsets = PackedFloat32Array(0, 0.25, 0.6, 1)
colors = PackedColorArray(1, 1, 1, 1, 0.75, 0.75, 0.75, 1, 0.25, 0.25, 0.25, 1, 0, 0, 0, 1)
''')
sub.append('''[sub_resource type="GradientTexture2D" id="tex_luz"]
gradient = SubResource("grad_luz")
width = 256
height = 256
fill = 1
fill_from = Vector2(0.5, 0.5)
fill_to = Vector2(0.5, 0)
''')

out = ['[gd_scene format=3]\n']
for i, (t, p) in enumerate(ext, 1):
    out.append('[ext_resource type="%s" path="%s" id="%d"]' % (t, p, i))
out.append('')
out += sub
N = []


def node(name, typ, parent=None, props=(), extra=''):
    head = '[node name="%s" type="%s"' % (name, typ) if typ else '[node name="%s"' % name
    if parent is not None:
        head += ' parent="%s"' % parent
    head += extra + ']'
    N.append('\n'.join([head] + list(props)) + '\n')


luces = {n: (x, y) for n, x, y in D['luces']}
node('Plaza', 'Node2D', None, ['script = ExtResource("%s")' % e_script])
node('Noche', 'CanvasModulate', '.', ['color = Color(0.38, 0.42, 0.56, 1)'])
node('Fondo', 'Sprite2D', '.', ['texture = ExtResource("%s")' % e_fondo, 'centered = false'])
node('Mundo', 'Node2D', '.', ['y_sort_enabled = true'])
# El héroe de la plaza entrena: revivir en sparring y una voltereta algo más
# larga. Son overrides de la escena, así que el generador debe reproducirlos.
N.append('[node name="Abade" parent="Mundo" instance=ExtResource("%s")]\n'
         'position = Vector2(%d, %d)\ndistancia_voltereta = 110.0\nsparring = true\n'
         'usar_perspectiva = true\n' % ((e_abade,) + tuple(D['llegada'])))
# Enemigo de la plaza: es el sparring de prácticas y su contrato vive aquí.
# Debe mantenerse sincronizado con scenes/plaza.tscn; si un valor cambia en la
# escena, se cambia también en el generador para que regenerarla no rompa el
# sparring (ficha sparring.tres, `atacar` activo para que la IA golpee cuando
# percibe, `estatico` para no desplazarse y el cuerpo a 2×).
N.append('[node name="Enemigo" parent="Mundo" instance=ExtResource("%s")]\n'
         'position = Vector2(900, 620)\nscript = ExtResource("%s")\n'
         'ps_max = 100.0\ndanio = 12.0\ndistancia_ataque = 110.0\n'
         'distancia_persecucion = 300.0\ncooldown_ataque = 2.6\n'
         'atacar = true\nestatico = true\nintervalo_estatico = 3.0\n'
         'pausa_min = 0.8\npausa_max = 2.8\nprobabilidad_parar = 0.25\n'
         'walk_speed = 70.0\nvelocidad_anim_ataque = 2.0\n'
         'multiplicador_velocidad_ataque = 1.0\nsparring = true\n'
         'escala_heroe = 2.0\nusar_perspectiva = true\n' % (e_abade, e_enemigo))
# Segundo sparring: Warrok es una escena propia (ficha, IA, escala y ataques en
# scenes/warrok.tscn); la plaza solo decide dónde está. Va en la banda delantera
# de la explanada (480, 630): sus pies tienen y mayor que la base del quiosco y
# de las farolas cercanas, y ninguna tira de manzana/objeto con base > 630
# cruza su caja visual (140×180 a escala ×3), así que se dibuja delante y a la
# vista desde la llegada del abade (359, 401), a 259 px. Conserva 115 px libres
# al muro más cercano (pies de 33 px) y 420 px con el sparring anterior
# (900, 620): las hitboxes no se pisan.
N.append('[node name="Warrok" parent="Mundo" instance=ExtResource("%s")]\n'
         'position = Vector2(480, 630)\n' % e_warrok)
# casas (por manzanas) y quiosco se difuminan cuando el abade pasa por detrás
for name, fn, x0, y0, w, h, strips in todos:
    ocluye = name == 'Quiosco' or name.startswith('Manzana')
    node(name, 'Node2D', 'Mundo', ['y_sort_enabled = true'], ' groups=["ocluye"]' if ocluye else '')
    for cx, ry, rh, base in strips:
        sw = min(6, w - cx)
        node('T%d_%d' % (cx, ry), 'Sprite2D', 'Mundo/' + name, [
            'position = Vector2(%d, %d)' % (x0 + cx, base),
            'texture = ExtResource("%s")' % e_spr[name],
            'centered = false',
            'offset = Vector2(0, %d)' % (y0 + ry - base),
            'region_enabled = true',
            'region_rect = Rect2(%d, %d, %d, %d)' % (cx, ry, sw, rh)])
    if name in luces:
        x, y = luces[name]
        node('Luz', 'PointLight2D', 'Mundo/' + name, [
            'position = Vector2(%.1f, %.1f)' % (x, y),
            'scale = Vector2(1, 0.7)',
            'color = Color(1, 0.76, 0.45, 1)',
            'energy = 1.1',
            'texture = SubResource("tex_luz")',
            'texture_scale = 1.17',
            'script = ExtResource("%s")' % e_farola])
node('Muros', 'StaticBody2D', '.')
for i, (x, y, w, h) in enumerate(D['rects']):
    node('M%d' % i, 'CollisionShape2D', 'Muros', ['position = Vector2(%g, %g)' % (x + w / 2, y + h / 2),
                                                  'shape = SubResource("%s")' % shape_id[(w, h)]])
node('EntradaIglesia', 'Area2D', '.', ['script = ExtResource("%s")' % e_salida,
                                       'escena = "res://scenes/santa_eufemia.tscn"',
                                       'llegada = Vector2(1225, 462)', 'mirando = 5'])
node('Zona', 'CollisionPolygon2D', 'EntradaIglesia',
     ['polygon = PackedVector2Array(%s)' % ', '.join('%d, %d' % tuple(p) for p in D['salida'])])
# a Nardiz por la calle del noreste (arriba a la derecha): aparece en la entrada de arriba de su calle
node('SalidaNardiz', 'Area2D', '.', ['script = ExtResource("%s")' % e_salida,
                                    'escena = "res://scenes/nardiz.tscn"',
                                    'llegada = Vector2(540, 328)', 'mirando = 3'])
node('Zona', 'CollisionPolygon2D', 'SalidaNardiz',
     ['polygon = PackedVector2Array(%s)' % ', '.join('%d, %d' % tuple(p) for p in D['salida_ne'])])
open(os.path.join(PROJ, 'scenes', 'plaza.tscn'), 'w').write('\n'.join(out) + '\n' + '\n'.join(N))
print(len(N), 'nodos')
