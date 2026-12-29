"""Segmento di rotaia da 0,53 m con profilo a doppio T (suola, anima, fungo con smusso), asse lungo Y di Blender (Z di Godot), centrato; usato dai binari delle gallerie (level1.gd _rails, MultiMesh con materiale ruggine).
blender --background --python tools/blender/rail_seg.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
L = 0.53
box((0, 0, -0.047), (0.07, L, 0.018), "steel", 0.003)       # suola
box((0, 0, -0.004), (0.02, L, 0.066), "steel", 0.002)       # anima
box((0, 0, 0.034), (0.045, L, 0.042), "steel", 0.006)       # fungo
box((0, 0, 0.0545), (0.034, L, 0.003), "steel", 0.0)        # piano di rotolamento
export("rail_seg")
