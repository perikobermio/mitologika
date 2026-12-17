"""Paso 3 (arena): escribe scenes/arena.tscn a partir de build/scene.json."""
import json
import os

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.normpath(os.path.join(AQUI, '..', '..'))
with open(os.path.join(AQUI, 'build', 'scene.json'), encoding='utf-8') as f:
    D = json.load(f)

ext = []


def E(t, p):
    ext.append((t, p))
    return '%d' % len(ext)


e_script = E('Script', 'res://scripts/arena.gd')
e_fondo = E('Texture2D', D['fondo'])
e_columna = E('Texture2D', D['columna_textura'])
e_artzai = E('PackedScene', 'res://scenes/artzai.tscn')
e_warrok = E('PackedScene', 'res://scenes/warrok.tscn')

sub = []
forma_id = {}


def forma(largo, grosor):
    clave = (round(float(largo), 4), round(float(grosor), 4))
    if clave not in forma_id:
        fid = 'rect_%s_%s' % (str(clave[0]).replace('.', '_'), str(clave[1]).replace('.', '_'))
        forma_id[clave] = fid
        sub.append('[sub_resource type="RectangleShape2D" id="%s"]\n'
                   'size = Vector2(%g, %g)\n' % (fid, clave[0], clave[1]))
    return forma_id[clave]


for p in D['paredes']:
    forma(p['largo'], p['grosor'])
col_w, col_h = D['columna_huella']
shape_col = forma(col_w, col_h)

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


node('Arena', 'Node2D', None, ['script = ExtResource("%s")' % e_script])
node('Fondo', 'Sprite2D', '.', [
    'texture = ExtResource("%s")' % e_fondo,
    'centered = false',
])
node('Mundo', 'Node2D', '.', ['y_sort_enabled = true'])

ax, ay = D['artzai']
N.append('[node name="Artzai" parent="Mundo" instance=ExtResource("%s")]\n'
         'position = Vector2(%g, %g)\nusar_perspectiva = true\n'
         % (e_artzai, ax, ay))
wx, wy = D['warrok']
N.append('[node name="Warrok" parent="Mundo" instance=ExtResource("%s")]\n'
         'position = Vector2(%g, %g)\nsparring = true\n'
         % (e_warrok, wx, wy))

tex_w, tex_h = D['columna_textura_tamano']
ancla_x, ancla_y = D['columna_ancla']
for col in D['columnas']:
    node(col['name'], 'Node2D', 'Mundo', [
        'position = Vector2(%g, %g)' % (col['x'], col['y']),
        'y_sort_enabled = true',
    ], ' groups=["ocluye"]')
    node('Sprite', 'Sprite2D', 'Mundo/' + col['name'], [
        'texture = ExtResource("%s")' % e_columna,
        'centered = false',
        'offset = Vector2(%g, %g)' % (-ancla_x, -ancla_y),
    ])

node('Muros', 'StaticBody2D', '.', [
    'collision_layer = 1',
    'collision_mask = 0',
])
for i, p in enumerate(D['paredes']):
    node('P%d' % i, 'CollisionShape2D', 'Muros', [
        'position = Vector2(%.3f, %.3f)' % (p['x'], p['y']),
        'rotation = %.6f' % p['rot'],
        'shape = SubResource("%s")' % forma(p['largo'], p['grosor']),
    ])
for i, col in enumerate(D['columnas']):
    node('C%d' % i, 'CollisionShape2D', 'Muros', [
        'position = Vector2(%g, %g)' % (col['x'], col['y']),
        'shape = SubResource("%s")' % shape_col,
    ])

with open(os.path.join(PROJ, 'scenes', 'arena.tscn'), 'w', encoding='utf-8') as f:
    f.write('\n'.join(out) + '\n' + '\n'.join(N))
print(len(N), 'nodos')
