#!/usr/bin/env python3
"""Gera as fases de exemplo do editor (levels/examples/*.sclvl).

Desenho próprio, inspirado nos TIPOS de mundo do Santa Claus in Trouble HD
(floresta de tocos, lago congelado, telhados da vila, fortaleza), sem copiar
nenhuma fase. Cada fase tem 60 presentes roxos, 30 amarelos e 10 coloridos
(regra do HD: todos de um tipo = vida extra) e inimigos do SC1.

Medidas do Papai Noel (executável original): pulo sobe ~2,2 m, pulo duplo
~3,4 m, alcance ~6 m; trampolim ~7,8 m. As fases usam degraus de no máximo
0,8 m e vãos de no máximo 2 m no caminho principal.

Uso: python3 tools/make_example_levels.py
"""
import json
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "levels", "examples")

# MaterialLibrary.Surface
COBBLE, STONE, BRICK, ROOF, WOOD, PLASTER, SNOW, ICE, IRON, PAINTED, EVERGREEN = range(11)


def v3(x, y, z):
    return {"v3": [float(x), float(y), float(z)]}


class Level:
    def __init__(self, ident, name, desc, time_limit=480.0):
        self.ident, self.name, self.desc, self.time = ident, name, desc, time_limit
        self.objs = []
        self.spawn = (0.0, 1.0, 0.0)
        self.tiers = [0, 0, 0]

    def add(self, typ, pos, yaw=0.0, scale=1.0, **props):
        self.objs.append({"uid": len(self.objs) + 1, "type": typ, "pos": [float(c) for c in pos],
                          "yaw": float(yaw), "scale": float(scale), "props": props, "group": 0})

    # Geometria (pos = centro do TOPO).
    def block(self, x, y, z, sx, sy, sz, surface=STONE, snow=False, ice=False, kind="block"):
        self.add("custom:" + kind, (x, y, z), size=v3(sx, sy, sz), surface=surface, snow_cap=snow, ice=ice)

    def pillar(self, x, top, z, w=3.0, surface=WOOD, snow=True, depth=8.0):
        self.block(x, top, z, w, top + depth, w, surface, snow, kind="pillar")

    def bridge(self, x, y, z, sx, sz, surface=WOOD):
        self.block(x, y, z, sx, 0.3, sz, surface, kind="bridge")

    def present(self, x, y, z, tier):
        self.add("custom:present", (x, y, z), tier=tier)
        self.tiers[tier] += 1

    def line(self, a, b, n, tier):
        for i in range(n):
            t = (i + 0.5) / n
            self.present(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, tier)

    def top_up(self, tier, segments, target):
        """Completa o tipo até [target] distribuindo pelos trechos dados (sempre chão firme)."""
        need = target - self.tiers[tier]
        assert need >= 0, (self.name, tier, self.tiers)
        for i, (a, b) in enumerate(segments):
            n = need // len(segments) + (1 if i < need % len(segments) else 0)
            if n:
                self.line(a, b, n, tier)

    def enemy(self, name, x, y, z, yaw=0.0, **props):
        self.add("sc1:" + name, (x, y, z), yaw, **props)

    def deco(self, typ, x, y, z, yaw=0.0, **props):
        self.add(typ, (x, y, z), yaw, **props)

    def save(self):
        assert self.tiers == [60, 30, 10], (self.name, self.tiers)
        objs = []
        for o in self.objs:
            objs.append(o)
        d = {"format": "sclvl", "version": 1, "id": self.ident, "name": self.name, "description": self.desc,
             "author": "Exemplo do projeto", "difficulty": 1, "environment": "auto", "music": True,
             "time_limit": self.time, "require_all_presents": False,
             "spawn": {"pos": list(self.spawn), "yaw": 0.0},
             "next_uid": len(objs) + 1, "next_group": 1, "objects": objs}
        os.makedirs(OUT, exist_ok=True)
        with open(os.path.join(OUT, self.ident + ".sclvl"), "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, indent="\t")
        print("%-32s %4d objetos  presentes %s" % (self.name, len(objs), self.tiers))


def bosque():
    L = Level("exemplo-1-bosque", "Exemplo 1 — Bosque dos Tocos",
              "Floresta de tocos e pontes de madeira. Trolls patrulham as clareiras e um boneco "
              "de neve pula pelo planalto. O trampolim leva aos presentes coloridos no alto.")
    L.spawn = (0.0, 1.0, 4.2)
    L.block(0, 0, 0, 10, 1, 10, SNOW, kind="floor")                       # início
    L.line((-3, 0, 2), (-3, 0, -4), 4, 0); L.line((3, 0, 2), (3, 0, -4), 4, 0)
    L.bridge(0, 0, -10, 2.5, 10)                                         # z -5..-15
    L.line((0, 0.3, -6), (0, 0.3, -14), 6, 0)
    for i, top in enumerate([0.6, 1.2, 1.8]):                             # tocos subindo
        L.pillar(0, top, -17 - 4 * i)
        L.present(0, top, -17 - 4 * i, 0)
    L.block(0, 1.8, -33, 10, 1, 8, SNOW, kind="floor")                    # clareira 1 (z -29..-37)
    L.line((-4, 1.8, -30), (4, 1.8, -30), 6, 0); L.line((-4, 1.8, -36), (4, 1.8, -36), 6, 0)
    L.enemy("TROLL", 0, 1.8, -33, 90)
    L.deco("custom:tree", -6.5, 1.8, -30, height=5.0); L.deco("custom:tree", -6.5, 1.8, -36, height=4.0)
    L.bridge(10, 1.8, -33, 10, 2.5)                                      # x 5..15
    L.line((6, 2.1, -33), (14, 2.1, -33), 5, 0)
    L.block(19, 1.8, -33, 8, 1, 8, SNOW, kind="floor")                    # clareira 2 (x 15..23)
    L.line((16, 1.8, -30), (22, 1.8, -30), 4, 1); L.line((16, 1.8, -36), (22, 1.8, -36), 4, 1)
    for i, top in enumerate([2.6, 3.4, 4.2]):                             # tocos
        L.pillar(19, top, -39 - 4 * i)
        L.present(19, top, -39 - 4 * i, 0)
    L.block(19, 4.2, -54, 10, 1, 10, SNOW, kind="floor")                  # planalto (z -49..-59)
    L.line((15, 4.2, -50), (23, 4.2, -50), 5, 0); L.line((15, 4.2, -58), (23, 4.2, -58), 5, 0)
    L.enemy("SCHNEEMANN", 19, 4.2, -54)
    L.deco("custom:tree", 24.5, 4.2, -54, height=6.0)
    # Desvio à esquerda: presentes amarelos e dois coloridos atrás das árvores.
    L.bridge(10, 4.2, -54, 8, 2.0)                                       # x 6..14
    L.line((7, 4.5, -54), (13, 4.5, -54), 4, 1)
    L.block(2, 4.2, -54, 6, 1, 6, SNOW, kind="floor")                     # x -1..5
    L.line((0, 4.2, -52), (4, 4.2, -52), 4, 1); L.line((0, 4.2, -56), (4, 4.2, -56), 4, 1)
    L.deco("custom:tree", 0, 4.2, -54, height=4.0)
    L.present(-0.6, 4.2, -56.6, 2); L.present(-0.6, 4.2, -51.4, 2)
    L.bridge(19, 4.2, -63, 2.5, 8)                                       # z -59..-67
    L.line((19, 4.5, -60), (19, 4.5, -66), 4, 0)
    L.block(19, 4.2, -72, 10, 1, 10, SNOW, kind="floor")                  # chegada (z -67..-77)
    L.line((15, 4.2, -69), (15, 4.2, -75), 4, 1); L.line((23, 4.2, -73), (23, 4.2, -76), 2, 1)
    L.enemy("TROLL", 19, 4.2, -72, 0)
    L.add("custom:jumper", (22, 4.2, -69))
    L.pillar(27.5, 9.5, -69, 4.0, STONE)                                  # torre dos coloridos
    for dx, dz in [(-1.2, -1.2), (1.2, -1.2), (-1.2, 1.2), (1.2, 1.2), (0, 0), (0, -1.5)]:
        L.present(27.5 + dx, 9.5, -69 + dz, 2)
    L.pillar(12, 5.6, -75, 3.0)                                           # toco alto (pulo duplo)
    L.present(12, 5.6, -75, 2); L.present(12.8, 5.6, -75.8, 2)
    L.line((12, 5.6, -74), (12, 5.6, -76), 2, 1)
    L.add("custom:exit", (19, 4.2, -75.5))
    L.add("custom:checkpoint", (19, 4.2, -52))
    L.top_up(0, [((-2, 0, -2), (2, 0, -2)), ((17, 1.8, -32), (21, 1.8, -32)), ((16, 4.2, -54), (22, 4.2, -54))], 60)
    L.top_up(1, [((16, 4.2, -70), (16, 4.2, -74))], 30)
    return L


def lago():
    L = Level("exemplo-2-lago", "Exemplo 2 — Lago Congelado",
              "Placas de gelo escorregadias com buracos no meio. Bonecos de neve saltam entre "
              "as placas e corvos cruzam o céu. Cuidado para não deslizar para o vazio!", 540.0)
    L.spawn = (0.0, 1.0, 5.0)
    L.block(0, 0, 2, 8, 1, 8, SNOW, kind="floor")
    L.line((-2.5, 0, 1), (2.5, 0, 1), 4, 0)
    # Grade de placas de gelo 6×6 com buracos (vãos de 1,5 m entre placas).
    holes = {(1, 1), (2, 3), (0, 3), (3, 1), (1, 4)}
    cells = []
    for gx in range(4):
        for gz in range(5):
            if (gx, gz) in holes:
                continue
            x = -11.25 + gx * 7.5
            z = -6 - gz * 7.5
            cells.append((x, z))
            L.block(x, 0, z, 6, 0.6, 6, ICE, ice=True, kind="ice")
    # Caminho firme da borda até o centro: ponte de pedra.
    L.bridge(0, 0, -2.5, 2.5, 1.5, STONE)
    order = sorted(cells, key=lambda c: (c[1], c[0]))
    purple_left = 60 - 8
    per = purple_left // len(order)
    extra = purple_left - per * len(order)
    for i, (x, z) in enumerate(order):
        n = per + (1 if i < extra else 0)
        L.line((x - 2, 0, z - 2), (x + 2, 0, z + 2), n, 0)
    L.enemy("SCHNEEMANN", order[3][0], 0, order[3][1])
    L.enemy("SCHNEEMANN", order[-4][0], 0, order[-4][1])
    L.enemy("RABE ELEVATOR", -14, 3.5, -20, offset=v3(28, 0, 0))
    L.enemy("RABE ELEVATOR", 14, 4.0, -32, offset=v3(-28, 0, 0))
    # Ilhas laterais de neve com presentes amarelos (pulos curtos para fora do lago).
    for sx in (-1, 1):
        L.block(sx * 19.5, 0.8, -14, 5, 1, 5, SNOW, snow=True)
        L.line((sx * 19.5, 0.8, -12.5), (sx * 19.5, 0.8, -15.5), 5, 1)
        L.block(sx * 19.5, 1.6, -26, 5, 1, 5, SNOW, snow=True)
        L.line((sx * 19.5, 1.6, -24.5), (sx * 19.5, 1.6, -27.5), 5, 1)
        L.bridge(sx * 19.5, 1.2, -20, 2.0, 7, WOOD)
        L.line((sx * 19.5, 1.5, -18), (sx * 19.5, 1.5, -22), 3, 1)
        L.present(sx * 21.2, 1.6, -27.6, 2)
    # Margem norte: chegada e o "iglu" de pedra com os coloridos.
    L.block(0, 0.6, -43.5, 30, 1, 6, SNOW, snow=True, kind="floor")       # z -40.5..-46.5
    L.line((-5, 0.6, -42), (5, 0.6, -42), 4, 0)
    L.line((-6, 0.6, -45), (6, 0.6, -45), 4, 1)
    L.add("custom:exit", (0, 0.6, -45))
    L.add("custom:jumper", (-9, 0.6, -45))
    L.pillar(-9, 8.0, -50.5, 4.0, STONE)
    for dx, dz in [(-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0), (0, 1.4)]:
        L.present(-9 + dx, 8.0, -50.5 + dz, 2)
    L.add("custom:checkpoint", (-11.25, 0, -21))
    L.top_up(0, [((-3, 0, 0), (3, 0, 0))], 60)
    L.top_up(1, [((8, 0.6, -42), (12, 0.6, -42))], 30)
    L.top_up(2, [((13, 0.6, -45), (14, 0.6, -45))], 10)
    return L


def telhados():
    L = Level("exemplo-3-telhados", "Exemplo 3 — Telhados da Vila",
              "Uma vila de noite: pule pelos telhados planos, chaminés e postes acesos. Trolls "
              "guardam as praças, corvos voam entre as casas e uma plataforma móvel leva à torre.")
    L.spawn = (0.0, 1.0, 3.4)
    L.block(0, 0, 0, 8, 1, 8, COBBLE, kind="floor")                       # praça inicial
    L.line((-3, 0, 0.5), (3, 0, 0.5), 4, 0)
    L.deco("custom:lamp", -3.5, 0, -3.5); L.deco("custom:lamp", 3.5, 0, -3.5)
    # Telhados planos (blocos de telha) em escada, com chaminés (pilares) de decoração/alvo.
    roofs = [(0, 0.8, -8), (0, 1.6, -14), (5.5, 2.4, -19), (11, 3.2, -19), (16.5, 3.2, -24)]
    for x, y, z in roofs:
        L.block(x, y, z, 4.5, y + 8, 4.5, ROOF, snow=True, kind="pillar")
        L.line((x - 1.4, y, z), (x + 1.4, y, z), 4, 0)
    L.pillar(11, 5.2, -21.2, 1.2, BRICK)                                  # chaminé
    L.present(11, 5.2, -21.2, 2)
    # Praça alta com troll.
    L.block(16.5, 3.2, -33, 12, 1, 12, COBBLE, kind="floor")              # x 10.5..22.5, z -27..-39
    L.line((12, 3.2, -28.5), (21, 3.2, -28.5), 6, 0); L.line((12, 3.2, -37.5), (21, 3.2, -37.5), 6, 0)
    L.line((12, 3.2, -31), (12, 3.2, -35), 3, 1); L.line((21, 3.2, -31), (21, 3.2, -35), 3, 1)
    L.enemy("TROLL", 16.5, 3.2, -33, 0)
    L.enemy("TROLL BIG", 18, 3.2, -36, 90)
    L.deco("custom:lamp", 11, 3.2, -38.5); L.deco("custom:lamp", 22, 3.2, -38.5)
    L.deco("custom:house", 26.5, 3.2, -33, size=v3(6, 8, 7))
    L.enemy("RABE ELEVATOR", 6, 7, -33, offset=v3(0, 0, -16))
    # Ponte de telhados até a torre, com plataforma móvel.
    L.bridge(16.5, 3.2, -43.5, 2.5, 9, WOOD)                             # z -39..-48
    L.line((16.5, 3.5, -40), (16.5, 3.5, -47), 5, 0)
    L.block(16.5, 3.2, -51, 6, 1, 6, COBBLE, kind="floor")
    L.line((14.5, 3.2, -49.5), (18.5, 3.2, -49.5), 3, 1)
    L.add("custom:mover", (16.5, 3.2, -56), size=v3(3, 0.5, 3), offset=v3(0, 3.2, -7), speed=2.5, mode=0)
    L.block(16.5, 6.4, -69, 8, 1, 8, BRICK, snow=True, kind="pillar")      # topo da torre (z -65..-73)
    L.line((13.5, 6.4, -66), (19.5, 6.4, -66), 5, 0); L.line((13.5, 6.4, -72), (19.5, 6.4, -72), 5, 0)
    L.line((13.5, 6.4, -68), (13.5, 6.4, -70), 2, 0)
    L.add("custom:exit", (17.5, 6.4, -70))
    L.add("custom:checkpoint", (16.5, 3.2, -52.5))
    # Becos laterais com amarelos e coloridos.
    L.block(4, 3.2, -33, 6, 1, 6, COBBLE, kind="floor")                   # x 1..7
    L.bridge(8.75, 3.2, -33, 3.5, 2.0, WOOD)
    L.line((2, 3.2, -31.5), (6, 3.2, -31.5), 4, 1); L.line((2, 3.2, -34.5), (6, 3.2, -34.5), 4, 1)
    L.add("custom:jumper", (4, 3.2, -33))
    L.pillar(4, 10, -38.5, 3.0, BRICK)
    for dx, dz in [(-0.8, -0.8), (0.8, -0.8), (-0.8, 0.8), (0.8, 0.8)]:
        L.present(4 + dx, 10, -38.5 + dz, 2)
    L.block(-5, 0.8, -8, 4.5, 8.8, 4.5, ROOF, snow=True, kind="pillar")
    L.line((-6, 0.8, -8), (-4, 0.8, -8), 3, 1)
    L.present(-5, 0.8, -9.5, 2)
    L.block(-5, 1.6, -14, 4.5, 9.6, 4.5, ROOF, snow=True, kind="pillar")
    L.line((-6, 1.6, -14), (-4, 1.6, -14), 3, 1)
    L.present(-5, 1.6, -15.5, 2)
    L.line((-4.5, 1.6, -12), (-5.5, 1.6, -12), 2, 0)
    L.present(14.5, 3.2, -52.5, 1); L.present(18.5, 3.2, -52.5, 1)
    L.present(16.5, 3.2, -52.5, 1)
    L.present(19.5, 6.4, -68, 2)
    L.top_up(0, [((-2, 0, -2), (2, 0, -2)), ((13, 3.2, -33), (15, 3.2, -33))], 60)
    L.top_up(1, [((14, 6.4, -69), (14, 6.4, -71))], 30)
    L.top_up(2, [((13.5, 6.4, -73), (14.5, 6.4, -73))], 10)
    return L


def fortaleza():
    L = Level("exemplo-4-fortaleza", "Exemplo 4 — Fortaleza de Pedra",
              "Muralhas, torres e fogueiras: suba pela fortaleza usando os elevadores e os "
              "blocos de borracha. Trolls e bonecos de neve defendem os pátios.", 600.0)
    L.spawn = (0.0, 1.0, 4.0)
    L.block(0, 0, 0, 10, 1, 12, COBBLE, kind="floor")                      # pátio de entrada
    L.line((-4, 0, 4), (-4, 0, -4), 5, 0); L.line((4, 0, 4), (4, 0, -4), 5, 0)
    L.deco("custom:wall", -5.3, 0, 0, 90, size=v3(12, 3, 0.6), surface=STONE, snow_cap=True)
    L.deco("custom:wall", 5.3, 0, 0, 90, size=v3(12, 3, 0.6), surface=STONE, snow_cap=True)
    # Corredor com fogueiras.
    L.block(0, 0, -12, 4, 1, 12, STONE, kind="floor")                      # z -6..-18
    L.add("custom:fire", (-1, 0.05, -10), size=v3(2, 0.5, 2))
    L.add("custom:fire", (1, 0.05, -15), size=v3(2, 0.5, 2))
    L.line((1, 0, -7), (1, 0, -12), 3, 0); L.line((-1, 0, -13), (-1, 0, -17), 3, 0)
    # Escada de blocos de muralha.
    steps = [(0, 0.8, -21), (0, 1.6, -25), (4, 2.4, -25), (8, 3.2, -25)]
    for x, y, z in steps:
        L.block(x, y, z, 3.5, y + 6, 3.5, BRICK, snow=True, kind="pillar")
        L.present(x, y, z, 0); L.present(x + 0.8, y, z + 0.8, 0)
    L.block(16, 3.2, -25, 10, 1, 10, COBBLE, kind="floor")                 # pátio alto (x 11..21, z -20..-30)
    L.line((12, 3.2, -21), (20, 3.2, -21), 5, 0); L.line((12, 3.2, -29), (20, 3.2, -29), 5, 0)
    L.line((12, 3.2, -23), (12, 3.2, -27), 3, 1); L.line((20, 3.2, -23), (20, 3.2, -27), 3, 1)
    L.enemy("TROLL", 16, 3.2, -25, 90)
    L.enemy("SCHNEEMANN", 18, 3.2, -27)
    # Elevador até as ameias.
    L.add("custom:mover", (16, 3.2, -32.5), size=v3(3, 0.5, 3), offset=v3(0, 4.0, 0), speed=1.8, mode=1)
    L.block(16, 7.2, -38, 8, 1, 8, STONE, snow=True, kind="pillar")         # ameia (z -34..-42)
    L.line((13, 7.2, -35), (19, 7.2, -35), 4, 0); L.line((13, 7.2, -41), (19, 7.2, -41), 4, 0)
    L.add("custom:checkpoint", (16, 7.2, -38))
    # Passarela da muralha até a torre final.
    L.bridge(16, 7.2, -46, 2.5, 8, STONE)                                 # z -42..-50
    L.line((16, 7.5, -43), (16, 7.5, -49), 4, 0)
    L.add("custom:fire", (16, 7.25, -46), size=v3(1.5, 0.5, 1.5))
    L.block(16, 7.2, -54, 8, 1, 8, COBBLE, kind="floor")                   # z -50..-58
    L.line((13, 7.2, -51), (19, 7.2, -51), 4, 1); L.line((13, 7.2, -57), (19, 7.2, -57), 4, 1)
    L.enemy("TROLL BIG", 16, 7.2, -54, 0)
    L.add("custom:exit", (16, 7.2, -57))
    # Torre lateral com coloridos: trampolim no canto do pátio final.
    L.add("custom:jumper", (18.8, 7.2, -51.2))
    L.pillar(24.5, 11.0, -51.2, 3.0, BRICK)
    for dx, dz in [(-0.8, -0.8), (0.8, -0.8), (-0.8, 0.8), (0.8, 0.8)]:
        L.present(24.5 + dx, 11.0, -51.2 + dz, 2)
    # Bloco de borracha ao lado do corredor: quem cair nele volta para cima.
    L.add("custom:rubber", (4.0, -1.2, -12), size=v3(3, 1, 6))
    L.add("custom:jumper", (-2.5, 0, -3))
    L.pillar(-8.5, 7.0, -3, 3.0, STONE)
    for dx, dz in [(-0.8, 0), (0.8, 0), (0, -0.8), (0, 0.8)]:
        L.present(-8.5 + dx, 7.0, -3 + dz, 2)
    L.line((-7.8, 7.0, -2.2), (-9.2, 7.0, -2.2), 2, 1)
    L.block(16, 3.2, -16, 4, 1, 4, BRICK)
    L.line((15, 3.2, -16), (17, 3.2, -16), 4, 1)
    L.bridge(16, 3.2, -19, 2, 2, WOOD)
    L.present(16, 3.2, -17, 2); L.present(15, 3.2, -15, 2)
    L.line((14, 7.2, -38), (18, 7.2, -38), 2, 0)
    L.top_up(0, [((-2, 0, 2), (2, 0, 2)), ((13, 7.2, -37), (19, 7.2, -37))], 60)
    L.top_up(1, [((13, 3.2, -26), (19, 3.2, -26))], 30)
    L.top_up(2, [((19, 7.2, -55), (19, 7.2, -53))], 10)
    return L


if __name__ == "__main__":
    for make in (bosque, lago, telhados, fortaleza):
        make().save()
