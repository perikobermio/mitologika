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
e_artzai = E('PackedScene', 'res://scenes/artzai.tscn')
e_warrok = E('PackedScene', 'res://scenes/warrok.tscn')
e_warrok_enemigo = E('PackedScene', 'res://scenes/warrok_enemigo.tscn')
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
N.append('[node name="Artzai" parent="Mundo" instance=ExtResource("%s")]\n'
         'position = Vector2(%d, %d)\ndistancia_voltereta = 110.0\nsparring = true\n'
         'usar_perspectiva = true\n' % ((e_artzai,) + tuple(D['llegada'])))
# Enemigo móvil de la plaza: Warrok es la única ficha de enemigo (ficha e IA en
# definiciones/warrok.tres y definiciones/ia/enemy/strong_slow_lv2.tres). Su escena
# `scenes/warrok_enemigo.tscn` ya trae `sparring = false`, `estatico = false` y
# `atacar = true`, así que la plaza solo decide dónde aparece. Se llama
# `Warrok2` porque la plaza tiene dos Warrok: `Mundo/Warrok` (sparring) y este
# (enemigo móvil). Va en (900, 620),
# en la banda delantera de la explanada: suelo transitable (`walk.png`), lejos
# del héroe y del sparring, y ninguna tira de Manzana6/objetos con base > 620
# cruza su caja visual (140×180 a escala ×3); la primera tira de Manzana6 a esa
# altura empieza en y 638, 18 px por debajo de sus pies.
N.append('[node name="Warrok2" parent="Mundo" instance=ExtResource("%s")]\n'
         'position = Vector2(900, 620)\n' % e_warrok_enemigo)
# Sparring de la plaza: la escena `scenes/warrok.tscn` ya trae la ficha,
# la misma IA que el enemigo móvil, la escala ×3, `sparring = true`,
# `estatico = false` y `atacar = true`.
# La plaza solo decide dónde está: banda delantera de la explanada (480, 630),
# con los pies por delante de la base del quiosco y las farolas cercanas y sin
# tiras de manzana que crucen su caja visual (las de Manzana7 empiezan en
# y 675). Queda a 420 px del enemigo `Warrok2` (900, 620): las hitboxes no se
# pisan.
N.append('[node name="Warrok" parent="Mundo" instance=ExtResource("%s")]\n'
         'position = Vector2(480, 630)\n' % e_warrok)
# casas (por manzanas) y quiosco se difuminan cuando el artzai pasa por detrás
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
