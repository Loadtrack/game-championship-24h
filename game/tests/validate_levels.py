#!/usr/bin/env python3
"""Independent level-data and BFS regression checks for Avtovokzal 55."""
import json, pathlib, sys, time
ROOT = pathlib.Path(__file__).resolve().parents[1] / 'levels' / 'campaign'

def cells(b):
    return [(b['x'] + (i if b['orientation']=='horizontal' else 0), b['y'] + (i if b['orientation']=='vertical' else 0)) for i in range(b['length'])]

def validate(L):
    e=[]; w=L['board']['width']; h=L['board']['height']; occ={}; ids=set(); cap={}; demand={}
    if not 3 <= L['platform_slots'] <= 7: e.append('platform_slots')
    for b in L['buses']:
        if b['id'] in ids: e.append('duplicate bus id')
        ids.add(b['id']); cap[b['color']]=cap.get(b['color'],0)+b['capacity']
        if b['orientation'] not in ('horizontal','vertical'): e.append('orientation')
        if b['direction'] not in (('left','right') if b['orientation']=='horizontal' else ('up','down')): e.append('direction')
        for c in cells(b):
            if not (0<=c[0]<w and 0<=c[1]<h): e.append('out of bounds')
            if c in occ: e.append('overlap')
            occ[c]=b['id']
    pids=set()
    for p in L['passengers']:
        if p['id'] in pids: e.append('duplicate passenger id')
        pids.add(p['id']); demand[p['color']]=demand.get(p['color'],0)+1
    for color,n in demand.items():
        if cap.get(color,0)<n: e.append('insufficient capacity '+color)
    return e

def canon(s):
    return (s['q'], tuple((b['board'],b['platform'],b['load']) for b in s['b']))

def initial(L):
    return {'q':0,'b':[{'x':x['x'],'y':x['y'],'length':x['length'],'orientation':x['orientation'],'direction':x['direction'],'color':x['color'],'capacity':x['capacity'],'board':True,'platform':False,'load':0} for x in L['buses']]}

def can_exit(s,i,L):
    b=s['b'][i]; blocked=set()
    for j,o in enumerate(s['b']):
        if i==j or not o['board']: continue
        blocked.update(cells(o))
    x,y,n,d=b['x'],b['y'],b['length'],b['direction']; w,h=L['board']['width'],L['board']['height']
    if d=='right': path=[(cx,y) for cx in range(x+n,w)]
    elif d=='left': path=[(cx,y) for cx in range(x-1,-1,-1)]
    elif d=='down': path=[(x,cy) for cy in range(y+n,h)]
    else: path=[(x,cy) for cy in range(y-1,-1,-1)]
    return not any(c in blocked for c in path)

def won(s,L): return s['q']==len(L['passengers']) and not any(b['board'] or b['platform'] for b in s['b'])

def apply(s,i,L):
    import copy
    n=copy.deepcopy(s); b=n['b'][i]
    if not b['board'] or not can_exit(n,i,L): return None
    if sum(x['platform'] for x in n['b'])>=L['platform_slots']: return None
    b['board']=False; b['platform']=True
    while n['q']<len(L['passengers']):
        color=L['passengers'][n['q']]['color']; found=next((x for x in n['b'] if x['platform'] and x['color']==color and x['load']<x['capacity']),None)
        if found is None: break
        found['load']+=1; n['q']+=1
        if found['load']>=found['capacity']: found['platform']=False
    return n

def solve(L, limit=100000):
    s=initial(L); q=[s]; seen={canon(s)}; parent={canon(s):(None,None)}
    for cur in q:
        if won(cur,L):
            path=[]; k=canon(cur)
            while parent[k][0] is not None:
                prev,act=parent[k]; path.append(act); k=prev
            return list(reversed(path)),len(seen)
        for i,b in enumerate(cur['b']):
            if not b['board']: continue
            n=apply(cur,i,L)
            if n is None: continue
            k=canon(n)
            if k in seen: continue
            seen.add(k); parent[k]=(canon(cur),i); q.append(n)
            if len(seen)>=limit: return None,len(seen)
    return None,len(seen)

def main():
    files=sorted(ROOT.glob('*.json'))
    assert len(files)>=10, f'expected >=10 levels, got {len(files)}'
    total=0
    for f in files:
        L=json.loads(f.read_text(encoding='utf-8')); errors=validate(L)
        assert not errors, f'{f.name}: {errors}'
        t=time.perf_counter(); path,visited=solve(L); ms=(time.perf_counter()-t)*1000
        assert path is not None, f'{f.name}: no solution (visited={visited})'
        total+=1
        print(f'{L["id"]}: VALID, solved in {len(path)} moves, {visited} states, {ms:.2f} ms; path={path}')
    print(f'PASS: {total} JSON levels validated and BFS-solvable')
if __name__=='__main__': main()
