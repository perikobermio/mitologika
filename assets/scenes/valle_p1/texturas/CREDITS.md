# Texturas del valle P1

Texturas difusas genéricas descargadas de [Poly Haven](https://polyhaven.com/)
(licencia **CC0**, dominio público), reducidas a 512×512 y ajustadas en color
y contraste a la paleta original de cada material del valle. Los mapas normales
OpenGL (`nor_gl`) son los originales de Poly Haven a 1k (1024×1024); comparten
la fuente indicada en esta tabla. Se redujeron a 512×512 con normalización de
vectores para contener memoria y conservar el relieve sutil y el aspecto
low-poly.

| Archivo | Material del valle | Textura original | Enlace |
| --- | --- | --- | --- |
| `prado_musgo.jpg` | Prado musgo | Grass Ground | https://polyhaven.com/a/grass_ground |
| `prado_seco.jpg` | Prado seco | Leafy Grass | https://polyhaven.com/a/leafy_grass |
| `prado_musgo.jpg` | Prado bosque (reutilizada) | Grass Ground | https://polyhaven.com/a/grass_ground |
| `prado_seco.jpg` | Follaje bosque (reutilizada) | Leafy Grass | https://polyhaven.com/a/leafy_grass |
| `camino_tierra.jpg` | Camino de tierra apisonada | Dirt Floor | https://polyhaven.com/a/dirt_floor |
| `tierra_ocre.jpg` | Tierra ocre | Dirt Floor | https://polyhaven.com/a/dirt_floor |
| `era_empedrada.jpg` | Era empedrada | Cobblestone Floor 08 | https://polyhaven.com/a/cobblestone_floor_08 |
| `piedra_caliza.jpg` | Piedra caliza gris | Rock Ground 02 | https://polyhaven.com/a/rock_ground_02 |
| `piedra_oscura.jpg` | Piedra oscura | Rock Ground 02 | https://polyhaven.com/a/rock_ground_02 |
| `ladera_pizarra.jpg` | Ladera pizarra | Rock Ground 02 | https://polyhaven.com/a/rock_ground_02 |
| `roca_musgo.jpg` | Roca gris musgo | Mossy Rock | https://polyhaven.com/a/mossy_rock |
| `roca_clara.jpg` | Roca clara | Rock Face | https://polyhaven.com/a/rock_face |
| `teja_rojiza.jpg` | Teja rojiza envejecida | Clay Roof Tiles 02 | https://polyhaven.com/a/clay_roof_tiles_02 |
| `madera_castana.jpg` | Madera castaña | Wood Planks | https://polyhaven.com/a/wood_planks |
| `madera_gastada.jpg` | Madera gastada | Rough Wood | https://polyhaven.com/a/rough_wood |
| `tronco.jpg` | Tronco | Pine Bark | https://polyhaven.com/a/pine_bark |
| `puerta_oscura.jpg` | Puerta oscura | Dark Wooden Planks | https://polyhaven.com/a/dark_wooden_planks |

## Mapas normales

Los siguientes mapas `normal_<asset>.png` son mapas OpenGL (`nor_gl`) de 1k de
las mismas fuentes, reducidos a 512×512; se reutilizan cuando más de un material
procede de un mismo asset. Se conserva rugosidad uniforme alta en lugar de
aplicar mapas de roughness, para mantener el acabado mate y no introducir
brillos localizados.

| Archivo | Textura original | Enlace |
| --- | --- | --- |
| `normal_grass_ground.png` | Grass Ground | https://polyhaven.com/a/grass_ground |
| `normal_leafy_grass.png` | Leafy Grass | https://polyhaven.com/a/leafy_grass |
| `normal_dirt_floor.png` | Dirt Floor | https://polyhaven.com/a/dirt_floor |
| `normal_cobblestone_floor_08.png` | Cobblestone Floor 08 | https://polyhaven.com/a/cobblestone_floor_08 |
| `normal_rock_ground_02.png` | Rock Ground 02 | https://polyhaven.com/a/rock_ground_02 |
| `normal_mossy_rock.png` | Mossy Rock | https://polyhaven.com/a/mossy_rock |
| `normal_rock_face.png` | Rock Face | https://polyhaven.com/a/rock_face |
| `normal_clay_roof_tiles_02.png` | Clay Roof Tiles 02 | https://polyhaven.com/a/clay_roof_tiles_02 |
| `normal_wood_planks.png` | Wood Planks | https://polyhaven.com/a/wood_planks |
| `normal_rough_wood.png` | Rough Wood | https://polyhaven.com/a/rough_wood |
| `normal_pine_bark.png` | Pine Bark | https://polyhaven.com/a/pine_bark |
| `normal_dark_wooden_planks.png` | Dark Wooden Planks | https://polyhaven.com/a/dark_wooden_planks |

Las texturas se aplican en `scripts/valle3d/texturas_valle.gd` con proyección
triplanar en espacio de mundo; los mapas normales tienen intensidad moderada y
la rugosidad permanece en 0.88. La ampliación del Bosque Este reutiliza estas
texturas CC0: suelo musgoso y follaje reciben mapas difusos y normales mediante
proyección espacial. `Follaje bosque` añade balanceo suave con el shader de
vértices `scripts/valle3d/bosque_viento.gdshader`.
