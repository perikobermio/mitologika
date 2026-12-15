"""Paso 3: escribe scenes/santa_eufemia.tscn a partir de build/scene.json."""
import json, os
AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.normpath(os.path.join(AQUI, '..', '..'))
D = json.load(open(os.path.join(AQUI, 'build', 'scene.json')))
R = 'res://assets/scenes/santa_eufemia/'
ext = []
def E(t, p):
    ext.append((t, p)); return '%d' % len(ext)
e_script = E('Script', 'res://scripts/escena.gd')
e_fondo = E('Texture2D', R + 'fondo.png')
e_artzai = E('PackedScene', 'res://scenes/artzai.tscn')
e_delante = E('Texture2D', R + 'delante.png')
e_vela = E('Script', 'res://scripts/vela.gd')
e_salida = E('Script', 'res://scripts/salida.gd')
e_spr = {s[0]: E('Texture2D', R + s[1]) for s in D['sprites']}

sub = []
shape_id = {}
for x, y, w, h in D['rects']:
    k = (w, h)
    if k not in shape_id:
        shape_id[k] = 'rect_%dx%d' % k
        sub.append('[sub_resource type="RectangleShape2D" id="%s"]\nsize = Vector2(%d, %d)\n' % (shape_id[k], w, h))
sub.append('''[sub_resource type="Gradient" id="grad_vela"]
offsets = PackedFloat32Array(0, 0.3, 0.65, 1)
colors = PackedColorArray(1, 1, 1, 1, 0.7, 0.7, 0.7, 1, 0.22, 0.22, 0.22, 1, 0, 0, 0, 1)
''')
sub.append('''[sub_resource type="GradientTexture2D" id="tex_vela"]
gradient = SubResource("grad_vela")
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

node('SantaEufemia', 'Node2D', None, ['script = ExtResource("%s")' % e_script])
node('Camara', 'Camera2D', '.', ['position = Vector2(672, 378)'])
node('Fondo', 'Sprite2D', '.', ['texture = ExtResource("%s")' % e_fondo, 'centered = false'])
node('Penumbra', 'CanvasModulate', '.', ['color = Color(0.55, 0.55, 0.65, 1)'])
node('Mundo', 'Node2D', '.', ['y_sort_enabled = true'])
N.append('[node name="Artzai" parent="Mundo" instance=ExtResource("%s")]\nposition = Vector2(300, 640)\nscale = Vector2(1.5, 1.5)\nwalk_speed = 150.0\n' % e_artzai)
for name, fn, x0, y0, w, h, strips in D['sprites']:
    node(name, 'Node2D', 'Mundo', ['y_sort_enabled = true'])
    for cx, base in strips:
        sw = min(6, w - cx)
        node('T%d' % cx, 'Sprite2D', 'Mundo/' + name, [
            'position = Vector2(%d, %d)' % (x0 + cx, base),
            'texture = ExtResource("%s")' % e_spr[name],
            'centered = false',
            'offset = Vector2(0, %d)' % (y0 - base),
            'region_enabled = true',
            'region_rect = Rect2(%d, 0, %d, %d)' % (cx, sw, h)])
px, py = D['parapet']
node('Delante', 'Sprite2D', '.', ['position = Vector2(%d, %d)' % (px, py),
                                  'texture = ExtResource("%s")' % e_delante, 'centered = false'])
node('Muros', 'StaticBody2D', '.')
for i, (x, y, w, h) in enumerate(D['rects']):
    node('M%d' % i, 'CollisionShape2D', 'Muros', ['position = Vector2(%g, %g)' % (x + w / 2, y + h / 2),
                                                  'shape = SubResource("%s")' % shape_id[(w, h)]])
node('Velas', 'Node2D', '.')
for i, (x, y, cnt, n) in enumerate(sorted(D['lights'], key=lambda l: l[1]), 1):
    grande = n >= 3 or cnt > 60
    node('Vela%d' % i, 'PointLight2D', 'Velas', [
        'position = Vector2(%.1f, %.1f)' % (x, y),
        'scale = Vector2(1, 0.8)',
        'color = Color(1, 0.7, 0.4, 1)',
        'energy = %s' % ('1.15' if grande else '0.85'),
        'texture = SubResource("tex_vela")',
        'texture_scale = %s' % ('1.25' if grande else '0.75'),
        'script = ExtResource("%s")' % e_vela])
node('SalidaPlaza', 'Area2D', '.', ['script = ExtResource("%s")' % e_salida,
                                    'escena = "res://scenes/plaza.tscn"',
                                    'llegada = Vector2(359, 394)', 'mirando = 3'])
node('Zona', 'CollisionPolygon2D', 'SalidaPlaza',
     ['polygon = PackedVector2Array(1200, 418, 1252, 438, 1246, 452, 1194, 432)'])
open(os.path.join(PROJ, 'scenes', 'santa_eufemia.tscn'), 'w').write('\n'.join(out) + '\n' + '\n'.join(N))
print(len(N), 'nodos')
