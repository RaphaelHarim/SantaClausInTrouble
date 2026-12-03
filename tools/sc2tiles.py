"""Auto-encaixe das peças de chão do SC2 (ladrilhos de 3 × 3 m).

As tabelas de rotação foram levantadas das fases da demo oficial do SC2: para
cada peça e rotação, quais vizinhos (N = -Z, L = +X, S = +Z, O = -X) estão
ocupados. Rotação r (graus) vira yaw = -r no formato .sclvl.

Áreas retangulares usam peças "Full" (meio, borda, canto); caminhos de uma peça
de largura usam reta, curva, T, cruz, ponta e peça isolada.
"""

TILE = 3.0
DIRS = {"N": (0, -1), "E": (1, 0), "S": (0, 1), "W": (-1, 0)}

# Famílias de ÁREA: meio, borda (lado aberto -> r) e canto (canto aberto -> r).
AREA = {
    "snow": {"full": ["Snow_Full_A", "Snow_Full_B"], "edge": "Snow_Full_T",
             "edge_r": {"W": 0, "N": 90, "E": 180, "S": 270},
             "corner": "Snow_Full_Corner_A", "corner_r": {"NW": 0, "NE": 90, "SE": 180, "SW": 270}},
    "grass": {"full": ["Grass_Full"], "edge": "Grass_Full_T",
              "edge_r": {"W": 0, "N": 90, "E": 180, "S": 270},
              "corner": "Grass_Full_Corner_A", "corner_r": {"NW": 0, "NE": 90, "SE": 180, "SW": 270}},
    "pave": {"full": ["Pavement FULL"], "edge": "Pavement T FULL",
             "edge_r": {"E": 0, "S": 90, "W": 180, "N": 270},
             "corner": "Pavement CORNER FULL A", "corner_r": {"NE": 0, "SE": 90, "SW": 180, "NW": 270}},
}

# Famílias de CAMINHO: peças por conjunto de ligações.
PATH = {
    "snow": {"single": ("Snow_single", 0), "cross": ("Snow_Cross", 0),
             "end": ("Snow_End", {"W": 0, "N": 90, "E": 180, "S": 270}),
             "line": (["Snow_Length_A", "Snow_Length_B"], {"NS": 0, "EW": 90}),
             "corner": ("Snow_Corner", {"ES": 0, "SW": 90, "NW": 180, "NE": 270}),
             "t": ("Snow_T", {"NES": 0, "ESW": 90, "NSW": 180, "NEW": 270})},
    # Troncos (pontes da floresta): só retas, pontas e cruz.
    "stump": {"single": ("Stump_single_Board", 0), "cross": ("Stump_Cross", 0),
              "end": ("Stump_End", {"N": 0, "E": 90, "S": 180, "W": 270}),
              "line": (["Stump_B", "Stump_C"], {"NS": 0, "EW": 90}),
              "corner": None, "t": None},
    "pave": {"single": ("Pavement SINGLE A", 0), "cross": ("Pavement CROSS A", 0),
             "end": ("Pavement END A", {"W": 0, "N": 90, "E": 180, "S": 270}),
             "line": (["Pavement length A", "Pavement length B"], {"EW": 0, "NS": 90}),
             "corner": ("Pavement CORNER A", {"SW": 0, "NW": 90, "NE": 180, "ES": 270}),
             "t": None},
}

ORDER = "NESW"


def _key(dirs):
    return "".join(d for d in ORDER if d in dirs)


class TileLayer:
    """Células (cx, cz) numa altura y. Chame area()/path() e depois tiles()."""

    def __init__(self, y=0.0):
        self.y = y
        self.areas = []      # (familia, x0, z0, w, d)
        self.paths = {}      # (cx, cz) -> familia
        self.area_cells = set()

    def area(self, fam, x0, z0, w, d):
        assert w >= 2 and d >= 2, "área precisa de 2 × 2 ou mais"
        self.areas.append((fam, x0, z0, w, d))
        for cx in range(x0, x0 + w):
            for cz in range(z0, z0 + d):
                self.area_cells.add((cx, cz))

    def path(self, fam, cells):
        for c in cells:
            if c not in self.area_cells:
                self.paths[c] = fam

    def line(self, fam, a, b):
        """Caminho reto (ou em L, primeiro em x) de a até b, inclusive."""
        (x0, z0), (x1, z1) = a, b
        cells = []
        sx = 1 if x1 >= x0 else -1
        for x in range(x0, x1 + sx, sx):
            cells.append((x, z0))
        sz = 1 if z1 >= z0 else -1
        for z in range(z0, z1 + sz, sz):
            cells.append((x1, z))
        self.path(fam, cells)

    def occupied(self, c):
        return c in self.area_cells or c in self.paths

    def tiles(self):
        """Lista de (elemento, x, y, z, yaw)."""
        out = []
        for fam, x0, z0, w, d in self.areas:
            t = AREA[fam]
            for cx in range(x0, x0 + w):
                for cz in range(z0, z0 + d):
                    open_x = "W" if cx == x0 else ("E" if cx == x0 + w - 1 else "")
                    open_z = "N" if cz == z0 else ("S" if cz == z0 + d - 1 else "")
                    if open_x and open_z:
                        name, r = t["corner"], t["corner_r"][open_z + open_x]
                    elif open_x or open_z:
                        name, r = t["edge"], t["edge_r"][open_x or open_z]
                    else:
                        fulls = t["full"]
                        name, r = fulls[(cx * 7 + cz * 3) % len(fulls)], 0
                    out.append((name, cx * TILE, self.y, cz * TILE, -r))
        for (cx, cz), fam in self.paths.items():
            t = PATH[fam]
            links = [d for d, (dx, dz) in DIRS.items() if self.occupied((cx + dx, cz + dz))]
            k = _key(links)
            if len(links) == 0:
                name, r = t["single"]
            elif len(links) == 1:
                name, rmap = t["end"]
                r = rmap[k]
            elif len(links) == 2 and k in ("NS", "EW"):
                names, rmap = t["line"]
                name, r = names[(cx + cz) % len(names)], rmap[k]
            elif len(links) == 2:
                if t["corner"] is None:
                    raise ValueError("%s não tem curva (célula %s)" % (fam, (cx, cz)))
                name, rmap = t["corner"]
                r = rmap[k]
            elif len(links) == 3:
                if t["t"] is None:
                    name, r = t["cross"]
                else:
                    name, rmap = t["t"]
                    r = rmap[k]
            else:
                name, r = t["cross"]
            out.append((name, cx * TILE, self.y, cz * TILE, -r))
        return out
