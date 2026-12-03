#!/usr/bin/env python3
"""Gera a campanha "SC2 da comunidade" (levels/community/*.sclvl).

Fases NOVAS, de desenho próprio, feitas só com as peças e inimigos do SC2 que
vêm na demo oficial gratuita (os arquivos são lidos da cópia do jogador; o
.sclvl só guarda nomes de elementos e posições). Inspiradas nos tipos de mundo
do Santa Claus in Trouble HD: floresta, gelo, cogumelos, vila e engrenagens.

Cada fase tem 60 presentes roxos (A), 30 amarelos (B) e 10 coloridos (C), uma
saída, inimigos do SC2 e é conferida por um verificador de alcance: a partir do
início, simulando pulo (sobe ~1,5 m), pulo duplo, quedas, trampolins (~7 m) e
plataformas móveis, a saída e TODOS os presentes precisam ser alcançáveis.

Uso: python3 tools/make_community_levels.py
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from sc2tiles import TileLayer, TILE  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "levels", "community")

# Limites do verificador (medidas do Papai Noel do original, com folga).
MAX_RISE = 1.6          # pulo + pulo duplo sobem ~3,4 m; o caminho exige no máximo 1,6
MAX_GAP_LEVEL = 3.2     # vão na mesma altura (|Δy| ≤ 0,5)
MAX_GAP_RISE = 1.8      # vão subindo
MAX_GAP_DROP = 4.5      # vão descendo
JUMPER_RISE = 7.0
JUMPER_REACH = 6.0


def v3(x, y, z):
    return {"v3": [float(x), float(y), float(z)]}


class Rect:
    def __init__(self, x0, z0, x1, z1, top, tag=""):
        self.x0, self.z0, self.x1, self.z1, self.top, self.tag = min(x0, x1), min(z0, z1), max(x0, x1), max(z0, z1), top, tag
        self.jumper = False

    def gap(self, o):
        gx = max(0.0, max(self.x0, o.x0) - min(self.x1, o.x1))
        gz = max(0.0, max(self.z0, o.z0) - min(self.z1, o.z1))
        return math.hypot(gx, gz)

    def contains(self, x, z, m=0.05):
        return self.x0 - m <= x <= self.x1 + m and self.z0 - m <= z <= self.z1 + m


class Level:
    def __init__(self, ident, name, desc, time_limit=600.0):
        self.ident, self.name, self.desc, self.time = ident, name, desc, time_limit
        self.objs = []
        self.layers = {}
        self.rects = []
        self.links = []          # (rect_a, rect_b): ligação extra (plataforma móvel)
        self.spawn = (0.0, 1.0, 0.0)
        self.tiers = [0, 0, 0]
        self.exit_rect = None
        self.gifts_pos = []      # (x, y, z)

    # --- objetos --------------------------------------------------------------------------
    def add(self, typ, x, y, z, yaw=0.0, **props):
        self.objs.append({"uid": len(self.objs) + 1, "type": typ, "pos": [round(float(x), 3), round(float(y), 3), round(float(z), 3)],
                          "yaw": float(yaw), "scale": 1.0, "props": props, "group": 0})

    def sc2(self, name, x, y, z, yaw=0.0, **props):
        self.add("sc2:" + name, x, y, z, yaw, **props)

    def rect(self, x0, z0, x1, z1, top, tag=""):
        r = Rect(x0, z0, x1, z1, top, tag)
        self.rects.append(r)
        return r

    # --- chão de ladrilhos (auto-encaixe) ---------------------------------------------------
    def layer(self, y):
        if y not in self.layers:
            self.layers[y] = TileLayer(y)
        return self.layers[y]

    def area(self, fam, cx, cz, w, d, y, tag=""):
        self.layer(y).area(fam, cx, cz, w, d)
        h = TILE / 2
        return self.rect(cx * TILE - h, cz * TILE - h, (cx + w - 1) * TILE + h, (cz + d - 1) * TILE + h, y, tag)

    def path(self, fam, a, b, y, tag=""):
        self.layer(y).line(fam, a, b)
        h = TILE / 2
        (x0, z0), (x1, z1) = a, b
        r1 = self.rect(min(x0, x1) * TILE - h, z0 * TILE - h, max(x0, x1) * TILE + h, z0 * TILE + h, y, tag)
        r2 = self.rect(x1 * TILE - h, min(z0, z1) * TILE - h, x1 * TILE + h, max(z0, z1) * TILE + h, y, tag)
        return r2 if z0 != z1 else r1

    # --- peças avulsas ------------------------------------------------------------------------
    def plat(self, name, x, y, z, size, tag="", yaw=0.0):
        self.sc2(name, x, y, z, yaw)
        h = size * 0.45
        return self.rect(x - h, z - h, x + h, z + h, y, tag)

    def tree_top(self, x, y, z, kind="", tag=""):
        """Tronco com copa-plataforma no alto (topo em y)."""
        trunk = {"": "Tree", "_Small": "Tree_Small", "_Big": "Tree_Big"}[kind]
        self.sc2(trunk, x, y, z)
        self.sc2("Tree_Top" + kind, x, y, z)
        w = {"": 6.4, "_Small": 4.25, "_Big": 8.5}[kind]
        h = w * 0.42
        return self.rect(x - h, z - h, x + h, z + h, y, tag)

    def mushroom(self, letter, x, ground, z, tag=""):
        top, w = {"A": (3.23, 4.8), "B": (4.84, 7.3), "C": (6.46, 9.7), "D": (10.43, 15.6)}[letter]
        self.sc2("Mushroom_Ice " + letter, x, ground, z)
        h = w * 0.32
        self.rect(x - h, z - h, x + h, z + h, ground + top, tag)
        # O chapéu é abaulado: presentes só no miolo (retângulo só para eles).
        k = w * (0.32 if letter in "AB" else 0.17)
        return Rect(x - k, z - k, x + k, z + k, ground + top, tag)

    def jumper(self, x, y, z, big=False):
        self.sc2("JUMPER_Big" if big else "JUMPER_Small", x, y, z)
        r = self.rect(x - 1.0, z - 1.0, x + 1.0, z + 1.0, y, "jumper")
        r.jumper = True
        return r

    def mover(self, x, y, z, dx, dy, dz, speed=3.0):
        self.sc2("Mover", x, y, z, offset=v3(dx, dy, dz), speed=speed)
        a = self.rect(x - 1.5, z - 1.5, x + 1.5, z + 1.5, y, "mover")
        b = self.rect(x + dx - 1.5, z + dz - 1.5, x + dx + 1.5, z + dz + 1.5, y + dy, "mover")
        self.links.append((a, b))
        return a, b

    def exit(self, x, y, z):
        self.sc2("Plattform EXIT", x, y, z)
        self.exit_rect = self.rect(x - 1.5, z - 1.5, x + 1.5, z + 1.5, y, "exit")

    # --- presentes e inimigos -------------------------------------------------------------------
    def gift(self, x, y, z, tier):
        # Não deixa presente em cima do ponto inicial (seria pego na hora).
        if math.hypot(x - self.spawn[0], z - self.spawn[2]) < 1.6 and abs(y - (self.spawn[1] - 1.0)) < 0.5:
            z -= 1.8
        self.sc2("PRESENT " + "ABC"[tier], x, y + 0.35, z)
        self.tiers[tier] += 1
        self.gifts_pos.append((x, y, z))

    def gifts(self, r, n, tier, inset=0.9):
        """[n] presentes espalhados em fileiras dentro de [r]."""
        if n <= 0:
            return
        w, d = r.x1 - r.x0 - 2 * inset, r.z1 - r.z0 - 2 * inset
        cols = max(1, min(n, int(round(math.sqrt(n * max(w, 0.5) / max(d, 0.5))))))
        rows = int(math.ceil(n / cols))
        k = 0
        for i in range(rows):
            for j in range(cols):
                if k >= n:
                    return
                x = r.x0 + inset + (w * (j + 0.5) / cols if cols > 1 or w > 0 else 0)
                z = r.z0 + inset + (d * (i + 0.5) / rows if rows > 1 or d > 0 else 0)
                self.gift(x, r.top, z, tier)
                k += 1

    def top_up(self, tier, rects, target):
        need = target - self.tiers[tier]
        assert need >= 0, (self.name, tier, self.tiers)
        for i, r in enumerate(rects):
            n = need // len(rects) + (1 if i < need % len(rects) else 0)
            self.gifts(r, n, tier, inset=0.6)

    def enemy(self, name, x, y, z, yaw=0.0, **props):
        self.sc2(name, x, y, z, yaw, **props)

    # --- verificação e gravação ---------------------------------------------------------------
    def check(self):
        start = None
        for r in self.rects:
            if r.contains(self.spawn[0], self.spawn[2]) and abs(r.top - (self.spawn[1] - 1.0)) < 1.1:
                start = r
                break
        assert start, "%s: início fora do chão" % self.name
        n = len(self.rects)
        edges = {i: set() for i in range(n)}
        for i, a in enumerate(self.rects):
            for j, b in enumerate(self.rects):
                if i == j:
                    continue
                g, dy = a.gap(b), b.top - a.top
                ok = (abs(dy) <= 0.5 and g <= MAX_GAP_LEVEL) or (0 < dy <= MAX_RISE and g <= MAX_GAP_RISE) \
                    or (dy < 0 and g <= MAX_GAP_DROP)
                if a.jumper and 0 < dy <= JUMPER_RISE and g <= JUMPER_REACH:
                    ok = True
                if ok:
                    edges[i].add(j)
        for a, b in self.links:
            ia, ib = self.rects.index(a), self.rects.index(b)
            edges[ia].add(ib)
            edges[ib].add(ia)
        seen, todo = {self.rects.index(start)}, [self.rects.index(start)]
        while todo:
            i = todo.pop()
            for j in edges[i]:
                if j not in seen:
                    seen.add(j)
                    todo.append(j)
        reach = [self.rects[i] for i in seen]
        if os.environ.get("DEBUG_REACH"):
            for i, r in enumerate(self.rects):
                print("  %s #%d %-7s x %.1f..%.1f z %.1f..%.1f top %.1f" % ("ok" if i in seen else "--", i, r.tag,
                      r.x0, r.x1, r.z0, r.z1, r.top))
        assert self.exit_rect in reach, "%s: saída inalcançável" % self.name
        for (x, y, z) in self.gifts_pos:
            assert any(r.contains(x, z) and abs(r.top - y) < 0.01 for r in reach), \
                "%s: presente inalcançável em %s" % (self.name, (x, y, z))
        return len(reach), n

    def save(self):
        assert self.tiers == [60, 30, 10], (self.name, self.tiers)
        reach, n = self.check()
        for y, layer in self.layers.items():
            for (name, x, ty, z, yaw) in layer.tiles():
                self.objs.insert(0, {"uid": 0, "type": "sc2:" + name, "pos": [x, ty, z], "yaw": float(yaw),
                                     "scale": 1.0, "props": {}, "group": 0})
        for i, o in enumerate(self.objs):
            o["uid"] = i + 1
        d = {"format": "sclvl", "version": 1, "id": self.ident, "name": self.name, "description": self.desc,
             "author": "SC2 da comunidade", "difficulty": 1, "environment": "sc2", "music": True,
             "time_limit": self.time, "require_all_presents": False,
             "spawn": {"pos": list(self.spawn), "yaw": 0.0},
             "next_uid": len(self.objs) + 1, "next_group": 1, "objects": self.objs}
        os.makedirs(OUT, exist_ok=True)
        with open(os.path.join(OUT, self.ident + ".sclvl"), "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, indent="\t")
        print("%-34s %4d objetos  presentes %s  alcance %d/%d" % (self.name, len(self.objs), self.tiers, reach, n))


# =====================================================================================
# Fases. Coordenadas: ladrilho (cx, cz) = 3 m; o jogador começa olhando para -Z.
# =====================================================================================

def bosque():
    L = Level("sc2c-01-bosque", "SC2 da comunidade 1 — Bosque Encantado",
              "Clareiras de grama ligadas por pontes de tronco. Ouriços patrulham o caminho e "
              "as copas das árvores guardam os presentes mais raros.", 600.0)
    L.spawn = (3.0, 1.0, 3.0)
    a = L.area("grass", 0, -1, 3, 3, 0)                        # clareira inicial
    L.gifts(a, 6, 0)
    b1 = L.path("stump", (1, -2), (1, -6), 0)                   # ponte de tronco
    L.gifts(b1, 4, 0)
    c = L.area("grass", -1, -10, 5, 4, 0)                       # clareira 2
    L.gifts(c, 10, 0)
    L.enemy("Hedgehog", 3, 0, -24)
    L.sc2("DECO_Fir_Tree", -6, 0, -24)
    # Desvio à esquerda: árvores com copas (amarelos e coloridos no alto).
    t1 = L.tree_top(-8.5, 1.2, -27)
    t2 = L.tree_top(-14.5, 2.4, -31)
    t3 = L.tree_top(-20.5, 3.6, -27, "_Small")
    L.gifts(t1, 3, 1); L.gifts(t2, 3, 1); L.gifts(t3, 2, 2)
    b2 = L.path("stump", (4, -8), (8, -8), 0)                   # ponte para a direita
    L.gifts(b2, 4, 0)
    d = L.area("grass", 9, -10, 4, 5, 0)                         # clareira 3
    L.gifts(d, 10, 0)
    L.enemy("Hedgehog", 31, 0, -21)
    L.sc2("SAVEPOINT", 33, 0, -27)
    # Subida em tocos para o planalto.
    s1 = L.plat("Stump_up_End", 33, 0.9, -34, 3.0)
    s2 = L.plat("Stump_up_End", 33, 1.8, -37.8, 3.0)
    L.gifts(s1, 1, 0); L.gifts(s2, 1, 0)
    e = L.area("grass", 9, -17, 4, 4, 2.4)                       # planalto (z -52..-40)
    L.gifts(e, 8, 0)
    L.enemy("PolarBear", 31, 2.4, -46)
    L.sc2("Danger_A", 26, 2.4, -42)
    # Trampolim até a copa gigante dos coloridos.
    j = L.jumper(36, 2.4, -50)
    g = L.tree_top(42, 8.6, -50, "_Big")
    L.gifts(g, 5, 2)
    L.gifts(L.rect(28, -52, 30, -50, 2.4), 3, 2)
    b3 = L.path("stump", (11, -18), (11, -22), 2.4)
    L.gifts(b3, 4, 0)
    f = L.area("grass", 9, -26, 5, 4, 2.4)                       # chegada
    L.gifts(f, 6, 1)
    L.enemy("Raven Elevator", 30, 6, -72, offset=v3(-14, 0, 0))
    L.exit(36, 2.4, -76)
    L.top_up(0, [a, c, d, f], 60)
    L.top_up(1, [c, e, f], 30)
    return L


def troncos():
    L = Level("sc2c-02-troncos", "SC2 da comunidade 2 — Trilha dos Troncos",
              "Uma trilha alta entre árvores gigantes: pontes de tronco, copas para pular e "
              "plataformas móveis. Ursos-polares não deixam ninguém passar distraído.", 660.0)
    L.spawn = (0.0, 1.0, 0.0)
    a = L.area("grass", -1, -1, 3, 3, 0)
    L.gifts(a, 6, 0)
    b = L.path("stump", (0, -2), (0, -5), 0)
    L.gifts(b, 3, 0)
    t1 = L.tree_top(0, 1.0, -20.3)
    t2 = L.tree_top(0, 2.2, -28, "_Big")
    L.gifts(t1, 4, 0); L.gifts(t2, 6, 0)
    L.enemy("PolarBear", 0, 2.2, -28)
    t3 = L.tree_top(7, 3.2, -34)
    L.gifts(t3, 4, 0)
    m1, m2 = L.mover(12, 3.2, -34, 12, 0, 0, 2.5)                # travessia de plataforma móvel
    c = L.area("snow", 9, -13, 4, 4, 3.2)                         # x 25.5..37.5, z -40.5..-28.5
    L.gifts(c, 10, 0)
    L.sc2("SAVEPOINT", 31, 3.2, -34)
    L.enemy("PolarBear_Quick", 33, 3.2, -31)
    d = L.path("stump", (11, -14), (11, -19), 3.2)
    L.gifts(d, 5, 0)
    e = L.area("grass", 9, -23, 5, 4, 3.2)                        # z -70.5..-58.5
    L.gifts(e, 8, 1)
    L.enemy("Hedgehog", 30, 3.2, -64)
    # Lado direito: copas em escada com amarelos; trampolim para os coloridos.
    r1 = L.tree_top(44, 4.4, -64, "_Small")
    r2 = L.tree_top(48.5, 5.6, -69, "_Small")
    L.gifts(r1, 3, 1); L.gifts(r2, 3, 1)
    j = L.jumper(28, 3.2, -60)
    top = L.tree_top(22, 9.6, -56)
    L.gifts(top, 6, 2)
    L.gifts(L.rect(37, -61, 38, -60, 3.2), 4, 2)
    f = L.path("snow", (11, -24), (11, -27), 3.2)
    L.gifts(f, 3, 0)
    g = L.area("snow", 9, -31, 5, 4, 3.2)
    L.gifts(g, 8, 1)
    L.exit(33, 3.2, -90)
    L.enemy("Raven Elevator", 20, 8, -88, offset=v3(26, 0, 0))
    L.top_up(0, [a, c, e, g], 60)
    L.top_up(1, [c, g], 30)
    return L


def lago():
    L = Level("sc2c-03-lago", "SC2 da comunidade 3 — Lago de Gelo",
              "Placas de gelo escorregadias sobre a água congelada, estalactites afiadas e "
              "pinguins que perseguem quem chega perto.", 660.0)
    L.spawn = (0.0, 1.0, 0.0)
    a = L.area("snow", -1, -1, 3, 3, 0)
    L.gifts(a, 6, 0)
    p = L.path("snow", (0, -2), (0, -4), 0)
    L.gifts(p, 3, 0)
    # Campo de placas de gelo (grandes e pequenas) em zigue-zague.
    ice = []
    spots = [(0, -18, "LARGE"), (5.5, -22, "SMALL"), (0, -26.5, "LARGE"), (-5.5, -31, "SMALL"), (0, -35.5, "LARGE"),
             (5.5, -40, "LARGE"), (0, -44.5, "SMALL"), (-5.5, -49, "LARGE")]
    for x, z, s in spots:
        r = L.plat("Plattform ICE " + s, x, 0, z, 4.83 if s == "LARGE" else 2.99)
        ice.append(r)
        L.gifts(r, 2 if s == "LARGE" else 1, 0)
    L.enemy("Ice_Prick_A", 6.2, 0, -40.8)
    L.enemy("Ice_Prick_B", 0.8, 0, -35.0)
    b = L.area("snow", -4, -20, 5, 4, 0)                          # margem do meio (z -61.5..-49.5)
    L.gifts(b, 10, 0)
    L.enemy("Penguin", -6, 0, -56)
    L.enemy("Penguin only walk", -3, 0, -58)
    L.sc2("SAVEPOINT", 0, 0, -52)
    # Ilhas de neve com amarelos à direita.
    i1 = L.plat("Snow_Platform_Large", 4.5, 0.6, -55, 4.83)
    i2 = L.plat("Snow_Platform_Large", 9.5, 1.2, -55, 4.83)
    L.gifts(i1, 4, 1); L.gifts(i2, 4, 1)
    L.enemy("JETI", 9.5, 1.2, -55.5)
    c = L.path("snow", (-2, -21), (-2, -26), 0)
    L.gifts(c, 5, 0)
    d = L.area("snow", -4, -30, 5, 4, 0)                          # chegada (z -91.5..-79.5)
    L.gifts(d, 8, 1)
    L.enemy("SNOWMAN", -6, 0, -86)
    L.exit(-6, 0, -90)
    j = L.jumper(0, 0, -86)
    top = L.plat("Plattform SNOW LARGE", 5.2, 6.0, -86, 4.83)
    L.gifts(top, 6, 2)
    L.gifts(L.rect(-9, -83, -8, -82, 0), 4, 2)
    L.top_up(0, [a, b, d], 60)
    L.top_up(1, [b, d], 30)
    return L


def cogumelos():
    L = Level("sc2c-04-cogumelos", "SC2 da comunidade 4 — Cogumelos Gelados",
              "Cogumelos de gelo gigantes servem de escada até o céu. Bonecos de neve saltam "
              "pelas clareiras e o yeti arremessa bolas de neve lá de cima.", 720.0)
    L.spawn = (0.0, 1.0, 0.0)
    a = L.area("snow", -1, -1, 4, 3, 0)
    L.gifts(a, 8, 0)
    m1 = L.mushroom("A", 2, -1.7, -7.3)          # topo ~1,5
    m2 = L.mushroom("A", 2, -0.4, -11.8)         # ~2,8
    m3 = L.mushroom("B", 2, -1.0, -16.8)         # ~3,8
    for r, n in [(m1, 3), (m2, 3), (m3, 5)]:
        L.gifts(r, n, 0)
    b = L.area("snow", -2, -10, 4, 4, 3.8)                           # z -31.5..-19.5
    L.gifts(b, 10, 0)
    L.enemy("SNOWMAN_QUICK", 0, 3.8, -29)
    L.sc2("SAVEPOINT", -3, 3.8, -30)
    m4 = L.mushroom("B", -10, 0.2, -30)           # ~5,0 (lado esquerdo)
    m5 = L.mushroom("C", -16.5, -0.2, -36)        # ~6,3
    L.gifts(m4, 4, 1); L.gifts(m5, 6, 1)
    L.enemy("JETI", -16.5, 6.3, -36.5)
    c = L.path("snow", (0, -11), (0, -20), 3.8)
    L.gifts(c, 5, 0)
    d = L.area("snow", -2, -24, 5, 4, 3.8)                           # z -73.5..-61.5
    L.gifts(d, 10, 0)
    L.enemy("SNOWMAN", 3, 3.8, -66)
    m6 = L.mushroom("B", 11, 0.0, -66)            # ~4,8
    m7 = L.mushroom("C", 18, -0.1, -71)           # ~6,4
    L.gifts(m6, 4, 1); L.gifts(m7, 6, 1)
    j = L.jumper(-3, 3.8, -70)
    big = L.mushroom("D", -12, 0.3, -76)          # ~10,7
    L.gifts(big, 8, 2)
    L.gifts(L.rect(5, -63, 6, -62, 3.8), 2, 2)
    e = L.path("snow", (1, -25), (1, -30), 3.8)
    L.gifts(e, 4, 0)
    f = L.area("snow", -1, -33, 4, 3, 3.8)
    L.gifts(f, 6, 1)
    L.exit(6, 3.8, -96)
    L.top_up(0, [a, b, d, f], 60)
    L.top_up(1, [b, d, f], 30)
    return L


def vila():
    L = Level("sc2c-05-vila", "SC2 da comunidade 5 — Vila Nevada",
              "Ruas calçadas, praças com lampiões e casas cobertas de neve. Ursos-polares "
              "fazem a ronda e plataformas móveis levam aos telhados.", 720.0)
    L.spawn = (0.0, 1.0, 0.0)
    a = L.area("pave", -2, -2, 5, 4, 0)                             # praça inicial
    L.gifts(a, 10, 0)
    L.sc2("DECO_Lantern", -6, 0, -6); L.sc2("DECO_Lantern", 6, 0, -6)
    L.sc2("DECO HAUS A", -14, 0, -3)
    s1 = L.path("pave", (0, -3), (0, -7), 0)
    L.gifts(s1, 4, 0)
    b = L.area("pave", -3, -13, 7, 6, 0)                             # praça grande (z -40.5..-22.5)
    L.gifts(b, 14, 0)
    L.enemy("PolarBear", 0, 0, -30)
    L.enemy("PolarBear_Quick", 6, 0, -36)
    L.sc2("DECO HAUS B", -18, 0, -31)
    L.sc2("DECO HAUS C", 18, 0, -31)
    L.sc2("DECO_Lantern", -7, 0, -24); L.sc2("DECO_Lantern", 10, 0, -24)
    L.sc2("SAVEPOINT", 0, 0, -25)
    # Plataforma móvel até o "telhado" (área alta) com amarelos.
    m1, m2 = L.mover(-12, 0, -36, 0, 4.0, 0, 2.0)
    roof = L.area("snow", -7, -15, 3, 3, 4.0)                        # x -22.5..-13.5, z -46.5..-37.5
    L.gifts(roof, 9, 1)
    L.enemy("Raven Elevator", -18, 8, -42, offset=v3(0, 0, 14))
    s2 = L.path("pave", (0, -14), (0, -18), 0)
    L.gifts(s2, 5, 0)
    c = L.area("pave", -2, -23, 5, 4, 0)                             # praça final (z -70.5..-58.5)
    L.gifts(c, 10, 0)
    L.enemy("PolarBear_Turbo", 3, 0, -64)
    L.exit(3, 0, -69)
    j = L.jumper(-3, 0, -61)
    tower = L.plat("Plattform SNOW LARGE", -9, 6.6, -61, 4.83)
    L.gifts(tower, 7, 2)
    L.sc2("Danger_B", -5, 0, -66)
    side = L.area("snow", 4, -14, 3, 3, 1.0)                         # beco lateral (x 10.5..19.5)
    L.gifts(side, 8, 1)
    L.gifts(L.rect(13, -40, 14, -39, 1.0), 3, 2)
    L.top_up(0, [a, b, c], 60)
    L.top_up(1, [b, c], 30)
    return L


def engrenagens():
    L = Level("sc2c-06-engrenagens", "SC2 da comunidade 6 — Fábrica de Brinquedos",
              "Passarelas de ferro, plataformas móveis e máquinas girando por todo lado: "
              "a oficina onde os brinquedos ganham vida. Cuidado com os martelos!", 780.0)
    L.spawn = (0.0, 1.0, 0.0)
    a = L.area("pave", -1, -1, 3, 3, 0)
    L.gifts(a, 6, 0)
    w1 = L.path("snow", (0, -2), (0, -6), 0)
    L.gifts(w1, 5, 0)
    L.sc2("Cogwheel_Vertical_Left", 16, -4, -12)                     # engrenagens girando (longe do caminho)
    L.sc2("Cogwheel_Vertical_Right", -16, -4, -12)
    b = L.area("pave", -2, -11, 5, 4, 0)                              # z -34.5..-22.5
    L.gifts(b, 10, 0)
    L.enemy("PolarBear_Quick", 0, 0, -29)
    L.sc2("SAVEPOINT", 3, 0, -24)
    m1, m2 = L.mover(0, 0, -38, 0, 0, -10, 2.5)                       # travessia sobre o vazio
    c = L.area("pave", -2, -20, 5, 4, 0)                              # z -61.5..-49.5
    L.gifts(c, 10, 0)
    L.enemy("Hedgehog", 3, 0, -55)
    L.sc2("Danger_A", -5, 0, -51)
    L.sc2("Propeller 3 Vert", -18, 2, -55)                            # hélice girando ao longe
    # Escada de plataformas até a ponte alta.
    p1 = L.plat("Plattform GROUND LARGE", 9, 1.2, -60, 4.83)
    p2 = L.plat("Plattform GROUND LARGE", 14, 2.4, -60, 4.83)
    p3 = L.plat("Plattform GROUND LARGE", 19, 3.6, -60, 4.83)
    L.gifts(p1, 3, 1); L.gifts(p2, 3, 1); L.gifts(p3, 3, 1)
    j = L.jumper(19, 3.6, -64.5)
    high = L.plat("Plattform GROUND LARGE", 19, 9.6, -70, 4.83)
    L.gifts(high, 6, 2)
    d = L.path("snow", (0, -21), (0, -25), 0)
    L.gifts(d, 5, 0)
    m3, m4 = L.mover(0, 0, -80, 0, 0, -10, 2.5)
    e = L.area("pave", -2, -33, 5, 4, 0)                              # z -100.5..-88.5
    L.gifts(e, 10, 0)
    L.enemy("PolarBear_Turbo", -3, 0, -95)
    L.enemy("JETI", 6, 0, -99)
    L.exit(0, 0, -99)
    L.gifts(L.rect(-6, -90, -5, -89, 0), 4, 2)
    L.top_up(0, [a, b, c, e], 60)
    L.top_up(1, [b, c, e], 30)
    return L


if __name__ == "__main__":
    for make in (bosque, troncos, lago, cogumelos, vila, engrenagens):
        make().save()
