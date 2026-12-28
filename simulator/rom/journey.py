# Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
# https://github.com/luizbizzio/miketch
"""What the game keeps in its save and some apps need: the party, the day care, the history, the berries and the trip across
Sinnoh -> simulator/art/world.js.

Usage: python simulator/rom/journey.py "<ROM: .nds, or a .zip with it>" [show]   (it only reads the ROM; run extract.py first)
The trip is what the story makes you walk to finish the game, from home to the Hall of Fame: gyms, caves, buildings and the
ways back, by the shortest path on the ground and through the doors of the game itself. One step of the person is one square.
The map of Sinnoh has 30x30 pieces of 32x32 steps, the same that the marking map shows; inside a place, its entrance counts.
The numbers come from pret/pokeplatinum: maps (map_headers), doors and people (zone_event), berry patches (berry_searcher).
"""
import functools, heapq, json, os, struct, sys
from PIL import Image
from extract import OUT, bundle, find_file, load_rom, narc, u16, u32

# species, sex, friend, item. friend: how much each one likes you at the start (None: as the species does; the ones that
# only evolve with 220 have 220). item: whether it holds something
TEAM = [(389, 'm', None, True), (419, 'f', None, False), (493, 'n', None, True), (468, 'm', 220, False), (448, 'm', 220, True), (479, 'n', None, False)]
# the last 12 obtained when everything starts, in the order of the story and as they were caught: Route 201 (three), Valley
# Windworks, Old Chateau, Cynthia's egg, Hearthome, Veilstone, Riley's egg, and the three legendary ones
HISTORY = [387, 399, 396, 418, 479, 175, 133, 137, 447, 480, 487, 493]
# the day care: a couple for each egg, in turns, and what hatches. None of them is in the party, which walks with you
DITTO, LEVEL = 132, 50
CARE = [((400, 'm'), (133, 'f'), 133), ((398, 'm'), (DITTO, 'n'), 396), ((133, 'm'), (400, 'f'), 399), ((137, 'n'), (DITTO, 'n'), 137)]

# PLACE: go in; PLACE:n: get to person n; >PLACE: by Fly or boat; +x: from here on x can be used; *n: n steps in the
# same place (the Distortion World has no doors to follow: an estimate). After the Hall of Fame, back home.
STORY = '''TWINLEAF_TOWN_RIVAL_HOUSE_2F:0 ROUTE_201 TWINLEAF_TOWN_PLAYER_HOUSE_1F:0 LAKE_VERITY_LOW_WATER:4 SANDGEM_TOWN_POKEMON_RESEARCH_LAB:0
TWINLEAF_TOWN_PLAYER_HOUSE_1F:0 SANDGEM_TOWN TRAINERS_SCHOOL:1 POKETCH_CO_1F OREBURGH_GATE_1F OREBURGH_MINE_B2F:0 OREBURGH_CITY_GYM:0
JUBILIFE_CITY RAVAGED_PATH FLOAROMA_TOWN VALLEY_WINDWORKS_OUTSIDE FLOAROMA_MEADOW:0 VALLEY_WINDWORKS_BUILDING:1
ETERNA_FOREST:0 ETERNA_CITY_GYM:1 TEAM_GALACTIC_ETERNA_BUILDING_4F:0 CYCLE_SHOP:0 ROUTE_206_CYCLING_ROAD_NORTH_GATE MT_CORONET_1F_SOUTH
CONTEST_HALL_LOBBY HEARTHOME_CITY_GYM_TRAINER_ROOM_1 HEARTHOME_CITY_GYM_TRAINER_ROOM_2 HEARTHOME_CITY_GYM_LEADER_ROOM:0 SOLACEON_TOWN
VEILSTONE_CITY_GYM:0 VEILSTONE_CITY_GALACTIC_WAREHOUSE:2 VALOR_LAKEFRONT PASTORIA_CITY_GYM:0 VALOR_LAKEFRONT:0 >SOLACEON_TOWN CELESTIC_TOWN_CAVE:1
+surf >JUBILIFE_CITY CANALAVE_CITY_GYM:4 >IRON_ISLAND IRON_ISLAND_B2F_LEFT_ROOM:5 IRON_ISLAND_B3F IRON_ISLAND >CANALAVE_CITY CANALAVE_LIBRARY_3F:2
>VEILSTONE_CITY VALOR_CAVERN:1 >TWINLEAF_TOWN LAKE_VERITY:7 >CELESTIC_TOWN MT_CORONET_1F_NORTH_ROOM_1 ROUTE_217 +climb SNOWPOINT_CITY_GYM:0
LAKE_ACUITY:1 >VEILSTONE_CITY VEILSTONE_CITY_GALACTIC_WAREHOUSE:2 GALACTIC_HQ_B2F GALACTIC_HQ_4F:0 GALACTIC_HQ_CONTROL_ROOM:0
>OREBURGH_CITY MT_CORONET_1F_SOUTH SPEAR_PILLAR:1 *250 >SENDOFF_SPRING:0 SPRING_PATH VISTA_LIGHTHOUSE:2 SUNYSHORE_CITY_GYM_ROOM_3:0
+fall VICTORY_ROAD_1F POKEMON_LEAGUE_AARON_ROOM:0 POKEMON_LEAGUE_CHAMPION_ROOM:0 POKEMON_LEAGUE_HALL_OF_FAME:0'''.split()
MAPS = {'TWINLEAF_TOWN_PLAYER_HOUSE_2F': 415, 'TWINLEAF_TOWN_RIVAL_HOUSE_2F': 413, 'ROUTE_201': 342, 'TWINLEAF_TOWN_PLAYER_HOUSE_1F': 414,
        'LAKE_VERITY_LOW_WATER': 311, 'SANDGEM_TOWN_POKEMON_RESEARCH_LAB': 422, 'SANDGEM_TOWN': 418, 'TRAINERS_SCHOOL': 29, 'POKETCH_CO_1F': 8,
        'OREBURGH_GATE_1F': 258, 'OREBURGH_MINE_B2F': 199, 'OREBURGH_CITY_GYM': 47, 'JUBILIFE_CITY': 3, 'RAVAGED_PATH': 254, 'FLOAROMA_TOWN': 426,
        'VALLEY_WINDWORKS_OUTSIDE': 200, 'FLOAROMA_MEADOW': 256, 'VALLEY_WINDWORKS_BUILDING': 201, 'ETERNA_FOREST': 203, 'ETERNA_CITY_GYM': 67,
        'TEAM_GALACTIC_ETERNA_BUILDING_4F': 75, 'CYCLE_SHOP': 71, 'ROUTE_206_CYCLING_ROAD_NORTH_GATE': 80, 'MT_CORONET_1F_SOUTH': 207,
        'CONTEST_HALL_LOBBY': 117, 'HEARTHOME_CITY_GYM_TRAINER_ROOM_1': 89, 'HEARTHOME_CITY_GYM_TRAINER_ROOM_2': 90, 'HEARTHOME_CITY_GYM_LEADER_ROOM':
        91, 'SOLACEON_TOWN': 433, 'VEILSTONE_CITY_GYM': 133, 'VEILSTONE_CITY_GALACTIC_WAREHOUSE': 143, 'VALOR_LAKEFRONT': 336, 'PASTORIA_CITY_GYM':
        122, 'CELESTIC_TOWN_CAVE': 449, 'CANALAVE_CITY_GYM': 35, 'IRON_ISLAND': 288, 'IRON_ISLAND_B2F_LEFT_ROOM': 293, 'IRON_ISLAND_B3F': 294,
        'CANALAVE_CITY': 33, 'CANALAVE_LIBRARY_3F': 40, 'VEILSTONE_CITY': 132, 'VALOR_CAVERN': 316, 'TWINLEAF_TOWN': 411, 'LAKE_VERITY': 312,
        'CELESTIC_TOWN': 442, 'MT_CORONET_1F_NORTH_ROOM_1': 218, 'ROUTE_217': 385, 'SNOWPOINT_CITY_GYM': 167, 'LAKE_ACUITY': 318, 'GALACTIC_HQ_B2F':
        310, 'GALACTIC_HQ_4F': 308, 'GALACTIC_HQ_CONTROL_ROOM': 494, 'OREBURGH_CITY': 45, 'SPEAR_PILLAR': 220, 'SENDOFF_SPRING': 267, 'SPRING_PATH':
        341, 'VISTA_LIGHTHOUSE': 164, 'SUNYSHORE_CITY_GYM_ROOM_3': 156, 'VICTORY_ROAD_1F': 244, 'POKEMON_LEAGUE_AARON_ROOM': 177,
        'POKEMON_LEAGUE_CHAMPION_ROOM': 185, 'POKEMON_LEAGUE_HALL_OF_FAME': 187}
# doors that are locked until you go around: the elevator of the headquarters and the rooms of the Hearthome gym
LOCKED = [(305, 41, 14), (88, 12, 7), (88, 11, 3), (88, 11, 7), (90, 14, 22)]
# pieces of the map with berry patches
PATCHES = [(5, 20), (6, 20), (6, 19), (7, 17), (5, 18), (8, 16), (9, 19), (9, 21), (9, 22), (13, 22), (16, 22), (17, 21), (17, 20), (17, 19), (15, 16),
           (13, 16), (14, 24), (14, 25), (17, 26), (19, 25), (20, 25), (22, 20), (19, 18), (20, 18), (2, 23), (8, 28), (23, 24), (28, 16), (19, 13),
           (20, 13), (19, 10), (21, 10), (24, 12), (25, 13), (25, 14), (21, 13)]
JUMP = {0x38: (1, 0), 0x39: (-1, 0), 0x3a: (0, -1), 0x3b: (0, 1)}  # ledges: you only jump one way
GRASS, WATER, FALL, CLIMB = (2, 3), (0x10, 0x15), (0x13,), (0x4a, 0x4b)

class Sinnoh:
    """The ground and the doors. A point is (place, x, y); place 0 is the map outside, the others have the number of their map."""
    def __init__(self, rom):
        arm = rom[u32(rom, 0x20):][:u32(rom, 0x2c)]; self.head = lambda h: struct.unpack_from('<BBHHHHHHHHHBBH', arm, 942108 + 24*h)
        self.matrix = narc(find_file(rom, 'fielddata/mapmatrix/map_matrix.narc')); self.land = narc(find_file(rom, 'fielddata/land_data/land_data.narc'))
        self.events = narc(find_file(rom, 'fielddata/eventdata/zone_event.narc')); self.can = set()
        m = self.matrix[0]; self.zone = [u16(m, 5 + m[4] + 2*i) for i in range(900)]
        self.door = {}; known = [h for h in range(3, 593) if self.head(h)[9] < len(self.events)]
        for h in known:
            for x, y, to, k in self.warps(h):
                if to < 593 and k < len(self.warps(to)):
                    a, b = (self.place(h), x, y), (self.place(to),) + self.warps(to)[k][:2]; self.door.setdefault(a, []).append(b)
                    if self.warps(to)[k][2] >= 593: self.door.setdefault(b, []).append(a)  # elevator: goes back to where you were
        for d in LOCKED: del self.door[d]
    def place(self, h): return 0 if self.head(h)[2] == 0 else h
    def at(self, u): return u[0] or self.zone[u[2]//32*30 + u[1]//32]  # the number of the map
    @functools.lru_cache(None)
    def event(self, h):
        b = self.events[self.head(h)[9]]; p, r = 0, []
        for size in (20, 32, 12, 16):
            n = u32(b, p); r.append([b[p + 4 + size*i:][:size] for i in range(n)]); p += 4 + size*n
        return r
    def warps(self, h): return [struct.unpack_from('<4H', w) for w in self.event(h)[2]]
    def person(self, h, n): return next((self.place(h), u16(o, 24), u16(o, 26)) for o in self.event(h)[1] if u16(o, 0) == n)
    @functools.lru_cache(None)
    def ground(self, place):
        m = self.matrix[self.head(place)[2] if place else 0]; w, h = m[0], m[1]; p = 5 + m[4] + 2*w*h*m[2] + w*h*m[3]; g = [0xffff]*(w*h*1024)
        for i in range(w*h):
            l = u16(m, p + 2*i)
            if l != 0xffff:
                for k in range(1024): g[(i//w*32 + k//32)*w*32 + i % w*32 + k % 32] = u16(self.land[l], 16 + 2*k)
        return w*32, h*32, g
    def cost(self, u, tile, way):  # a wall costs a lot, but lets you through; so does what cannot be used yet
        b = tile & 255
        if u in self.door: return 1
        if tile == 0xffff or b in JUMP and JUMP[b] != way or b in CLIMB and 'climb' not in self.can or b in FALL and 'fall' not in self.can: return 2000
        if b in JUMP: return 2
        if b in CLIMB + FALL: return 4
        if tile >> 15: return 400
        return (3 if 'surf' in self.can else 1000) if b in WATER else 2 if b in GRASS + (8, 12) else 1
    def walk(self, src, there):
        far, prev, q = {src: 0}, {}, [(0, src)]
        while True:
            d, u = heapq.heappop(q)
            if d > far[u]: continue
            if there(u): break
            w, h, g = self.ground(u[0]); near = [(v, 1) for v in self.door.get(u, ())]
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                x, y = u[1] + a, u[2] + b
                if 0 <= x < w and 0 <= y < h: near.append(((u[0], x, y), self.cost((u[0], x, y), g[y*w + x], (a, b))))
            for v, c in near:
                if d + c < far.get(v, 1e9): far[v] = d + c; prev[v] = u; heapq.heappush(q, (d + c, v))
        way = [u]
        while way[-1] != src: way.append(prev[way[-1]])
        return way[::-1]
    def landing(self, h):  # by Fly: in front of the healing center, which comes after the city in the list of maps
        w = self.warps(h); inside = [d for d in w if h < d[2] < h + 12 and self.place(d[2])]
        x, y = min(inside or w, key=lambda d: d[2])[:2]
        return self.place(h), x, y + 1

def travel(land, see):
    path, here, cell = [], (MAPS['TWINLEAF_TOWN_PLAYER_HOUSE_2F'],) + land.warps(MAPS['TWINLEAF_TOWN_PLAYER_HOUSE_2F'])[0][:2], (3, 27)
    def step(u):
        nonlocal cell
        if not u[0]: cell = (u[1]//32, u[2]//32)
        if not path or path[-1][0] != cell or path[-1][1] != land.at(u): path.append([cell, land.at(u), 0])
        path[-1][2] += 1
    for name in STORY:
        if name[0] == '+': land.can.add(name[1:]); continue
        if name[0] == '*': path[-1][2] += int(name[1:]); continue
        h, _, who = name.strip('>').partition(':'); h = MAPS[h]; to = land.person(h, int(who)) if who else None
        if name[0] == '>':
            here = (to[0], to[1], to[2] + 1) if to else land.landing(h)
            if here[0]: cell = next((v[1]//32, v[2]//32) for v in (u for u in land.walk(here, lambda u: not u[0])) if not v[0])
            continue
        way = land.walk(here, lambda u: u[0] == to[0] and abs(u[1] - to[1]) + abs(u[2] - to[2]) < 2 if to else land.at(u) == h)
        for u in way[1:]: step(u)
        here = way[-1]
        if see: print(f'{name:40} {len(way) - 1:4} steps', sum(land.cost(u, land.ground(u[0])[2][u[2]*land.ground(u[0])[0] + u[1]], None) in (400, 1000) for u in way[1:]) or '')
    return path

def main():
    rom = load_rom(sys.argv[1]); land = Sinnoh(rom); enc = narc(find_file(rom, 'fielddata/encountdata/pl_enc_data.narc')); areas, path = [], []
    def grass(h):  # what lives in the grass of this map, if it has any
        k, place = land.head(h)[8], land.place(h)
        if k >= len(enc) or not u32(enc[k], 0) or place and not any(t & 255 in GRASS for t in land.ground(place)[2]): return 0
        slots = [u32(enc[k], 8 + 8*i) for i in range(12)]
        if slots not in areas: areas.append(slots)
        return areas.index(slots) + 1
    for (x, y), h, n in travel(land, 'show' in sys.argv):
        area = grass(h)
        if path and path[-1][:2] == [x, y] and path[-1][3] == area: path[-1][2] += n
        elif len(path) > 1 and path[-1][2] < 4 and path[-2][:2] == [x, y] and path[-2][3] == area: path[-2][2] += path.pop()[2] + n  # only touched the border
        else: path.append([x, y, n, area])
    base = narc(find_file(rom, 'poketool/personal/pl_personal.narc'))
    world = dict(team=[dict(id=i, sex=s, eggs=list(base[i][20:22]), friend=base[i][18] if f is None else f, item=int(t)) for i, s, f, t in TEAM],
        history=HISTORY, care=[dict(pair=[a, b], sexes=[s, t], baby=c, cycles=base[c][17]) for (a, s), (b, t), c in CARE],
        growth={i: base[i][19] for i in sorted({i for p in CARE for i, _ in p[:2]})}, level=LEVEL, path=path, areas=areas, berries=[list(p) for p in PATCHES])
    with open(os.path.join(OUT, 'world.js'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('// generated by journey.py\n// care: who is in the day care, what hatches and its egg cycles; growth: how each one gains levels;\n'
                '// path: x, y, steps, area (0: no grass); areas: the 12 Pokémon of the grass; berries: where the patches are\nconst WORLD=' + json.dumps(world, separators=(',', ':')) + ';\n')
    # the page only shows these Pokémon, and the egg: without the others the pictures take much less to arrive
    used = {494} | {p['id'] for p in world['team']} | {i for c in world['care'] for i in (*c['pair'], c['baby'])} | set(HISTORY) | {i for a in areas for i in a}
    for name in ('friends', 'friends2'):
        file = os.path.join(OUT, name + '.png'); old = Image.open(file).convert('RGBA'); new = Image.new('RGBA', old.size)
        for i in used: at = (i % 32*32, i//32*32); new.paste(old.crop((*at, at[0] + 32, at[1] + 32)), at)
        new.save(file)
    bundle(OUT)
    print(sum(l[2] for l in path), 'steps in', len(path), 'pieces;', len(areas), 'patches of grass with', len({i for a in areas for i in a}), 'species;', len(PATCHES), 'places with berries')

if __name__ == '__main__': main()
