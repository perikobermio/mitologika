"""Rellena huecos del suelo (solares bajo las casas) con enlosado.

Bajo las casas el suelo de las capas está vacío (oscuro); al difuminarse una
casa se vería esa mancha. Se repite un parche limpio de acera en mosaico; si
su tamaño es múltiplo del periodo de las losas, las juntas casan con las de
alrededor.
"""
import numpy as np


def rellena(img, hueco, centro, tam):
    """img HxWx3; hueco: píxeles a rellenar; centro (x, y) y tam (w, h) del parche."""
    cx, cy = centro
    w, h = tam
    x0, y0 = cx - w // 2, cy - h // 2
    ys, xs = np.nonzero(hueco)
    out = img.copy()
    out[ys, xs] = img[y0 + (ys - y0) % h, x0 + (xs - x0) % w]
    return out
