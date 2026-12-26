#!/usr/bin/env python3
"""Check the JSON data for mistakes the engine would trip over. Run: python3 tools/validate.py"""
import json, os, sys, glob
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data')
load = lambda f: json.load(open(os.path.join(root, f), encoding='utf8'))
terrain, classes, skills, items, heroes, npcs = (load(f + '.json') for f in ['terrain', 'classes', 'skills', 'items', 'heroes', 'npcs'])
errs = []
def err(where, msg): errs.append(f'{where}: {msg}')
paths = load('paths.json')
for cid, c in classes.items():
    lists = [c.get('skills', [])]
    if cid in paths:
        if sorted(paths[cid]) != ['a', 'aa', 'ab', 'b', 'ba', 'bb']: err(cid, 'needs the paths a, b, aa, ab, ba, bb')
        for p, n in paths[cid].items():
            lists.append(n['skills'])
            if not n.get('name') or not n.get('desc') or not n.get('promo') or not n.get('growth'): err(cid, f'path {p} is incomplete')
    for lst in lists:
        for lv, sk in lst:
            if sk not in skills: err(cid, f'unknown skill {sk}')
# With the unluckiest level-ups, a hero can still pay for every skill the moment it is learned.
for cid, tree in paths.items():
    c = classes[cid]
    if cid not in {h['cls'] for h in heroes.values()}: continue
    for way in ['aa', 'ab', 'ba', 'bb']:
        nodes = [tree[way[0]], tree[way]]
        for lv, sk in c['skills'] + nodes[0]['skills'] + nodes[1]['skills']:
            mp = c['base']['mp']
            for l in range(2, lv + 1):
                rank = sum(l > t['lv'] for t in c['tiers'][1:])   # growth of the rank held before this level
                mp += int(([c] + nodes)[rank]['growth']['mp'])
            mp += sum(n['promo'].get('mp', 0) for n, t in zip(nodes, c['tiers'][1:]) if lv >= t['lv'])
            if sk in skills and skills[sk]['mp'] > mp: err(cid, f"{way}: {sk} costs {skills[sk]['mp']} MP at level {lv}, an unlucky hero has {mp}")
pictures = {}
for item_id, item in items.items():
    icon = os.path.join(root, '..', 'assets', 'items', item_id + '.svg')
    if not os.path.isfile(icon):
        err(item_id, 'missing inventory illustration')
    else:
        with open(icon, 'rb') as f:
            picture = f.read()
        if picture in pictures: err(item_id, 'same illustration as ' + pictures[picture])
        pictures[picture] = item_id
    if item['type'] in ('weapon', 'armor', 'helmet', 'boots') and len(item.get('colors', [])) != 2:
        err(item_id, 'needs primary and trim colors')
    if item['type'] == 'weapon' and not item.get('rank'):
        err(item_id, 'missing weapon rank')
for hid, h in heroes.items():
    if h['cls'] not in classes: err(hid, 'unknown class')
    if h['cls'] not in paths: err(hid, 'class has no promotion tree')
    for k in ['weapon', 'armor', 'helmet', 'boots', 'acc']:
        if h.get(k) and h[k] not in items: err(hid, f'unknown item {h[k]}')
def walkable(t, mv='foot'): return terrain[t]['cost'][mv] < 99
def check_lines(where, lines):
    for ln in lines or []:
        if not (isinstance(ln, list) and len(ln) in (2, 3) and all(isinstance(s, str) for s in ln)): err(where, f'bad line {ln}')
        elif len(ln) == 3 and ln[2] not in heroes and ln[2] not in npcs: err(where, f'unknown portrait {ln[2]}')
nos, joined, themes = [], set(), {}
for path in sorted(glob.glob(os.path.join(root, 'stages', '*.json'))):
    name = os.path.basename(path)
    try: st = json.load(open(path, encoding='utf8'))
    except Exception as e: err(name, f'bad JSON: {e}'); continue
    nos.append(st.get('no'))
    m = st['map']; w = len(m[0]); h = len(m)
    if any(len(r) != w for r in m): err(name, 'map rows differ in width')
    for y, r in enumerate(m):
        for x, ch in enumerate(r):
            if ch not in terrain: err(name, f'unknown terrain {ch} at {x},{y}')
    if st.get('mood') not in ['day', 'dusk', 'night', 'fog', 'snow', 'hall']: err(name, 'bad mood')
    theme = st.get('music')
    if not theme: err(name, 'no music')
    elif not os.path.exists(os.path.join(root, '..', 'assets', 'audio', 'music', theme + '.ogg')): err(name, f'no music file for {theme}')
    elif theme in themes: err(name, f'shares the music {theme} with {themes[theme]}')
    themes.setdefault(theme, name)
    used = set()
    def place(what, x, y, mv='foot'):
        if not (0 <= x < w and 0 <= y < h): err(name, f'{what} off the map at {x},{y}'); return
        if m[y][x] in terrain and not walkable(m[y][x], mv): err(name, f'{what} on impassable {m[y][x]} at {x},{y}')
        if (x, y) in used: err(name, f'{what} overlaps another unit at {x},{y}')
        used.add((x, y))
    for d in st['deploy']: place('deploy', d[0], d[1], 'armor')
    if len(st['deploy']) < st.get('max', 6): err(name, 'fewer deploy tiles than max')
    for hid in st.get('join', []):
        if hid not in heroes: err(name, f'unknown hero {hid}')
        if hid in joined: err(name, f'{hid} joins twice')
        joined.add(hid)
    ids = set()
    def check_unit(e, where):
        if e['cls'] not in classes: err(name, f'{where}: unknown class {e["cls"]}'); return
        place(where, e['x'], e['y'], classes[e['cls']]['move'])
        if e.get('ai', 'charge') not in ['charge', 'hold', 'guard']: err(name, f'{where}: bad ai')
        for k in ['weapon', 'drop']:
            if e.get(k) and e[k] not in items: err(name, f'{where}: unknown item {e[k]}')
        if e.get('npc') and e['npc'] not in npcs: err(name, f'{where}: unknown npc {e["npc"]}')
        if e.get('id'): ids.add(e['id'])
    for i, e in enumerate(st['enemies']): check_unit(e, f'enemy {i}')
    for i, e in enumerate(st.get('allies', [])): check_unit(e, f'ally {i}')
    win = st['win']
    if win['type'] not in ['rout', 'boss', 'reach', 'survive']: err(name, 'bad win type')
    if win['type'] == 'boss' and not any(e.get('boss') for e in st['enemies']): err(name, 'boss win without a boss')
    if win['type'] == 'reach':
        gx, gy = win['at']
        if not walkable(m[gy][gx]): err(name, 'reach tile not walkable')
    if win['type'] == 'survive' and not win.get('turns'): err(name, 'survive needs turns')
    for u in st.get('lose', {}).get('units', []):
        if u not in heroes: err(name, f'lose: unknown hero {u}')
    check_lines(name + ' intro', st.get('intro')); check_lines(name + ' outro', st.get('outro'))
    for ev in st.get('events', []):
        check_lines(name + ' event', ev.get('say'))
        for i, e in enumerate(ev.get('spawn', [])):
            if e['cls'] not in classes: err(name, f'spawn: unknown class {e["cls"]}')
            elif not (0 <= e['x'] < w and 0 <= e['y'] < h) or not walkable(m[e['y']][e['x']], classes[e['cls']]['move']): err(name, f'spawn {i} on bad tile')
            if e.get('id'): ids.add(e['id'])
    for ev in st.get('events', []):
        for k in ['hp', 'dead']:
            if ev.get(k) and ev[k] not in ids and ev[k] not in heroes: err(name, f'event refers to unknown unit {ev[k]}')
    for it in st.get('reward', {}).get('items', []) + st.get('shop', []):
        if it not in items: err(name, f'unknown item {it}')
if sorted(nos) != list(range(1, len(nos) + 1)): err('stages', f'stage numbers are not 1..n: {sorted(nos)}')
if os.path.exists(os.path.join(root, 'story.json')):
    story = load('story.json')
    check_lines('story prologue', story.get('prologue'))
    for k, e in story.get('endings', {}).items(): check_lines('ending ' + k, e.get('lines'))
print('\n'.join(errs) if errs else f'OK: {len(nos)} stages')
sys.exit(1 if errs else 0)
