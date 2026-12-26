#!/usr/bin/env python3
"""Simplify Overpass 'out geom' responses into the bundled vector base map.
Usage: build_geo.py coast.json roads.json   (queries are documented in docs/API.md)
Output units: x 0..1000 west to east, y 0..746 north to south, equirectangular at 50.6 N."""
import json, math, sys
from pathlib import Path
W,E,N,S=-5.78,-2.95,51.27,49.93
K=math.cos(math.radians(50.6)); U=1000/((E-W)*K)
pr=lambda p:((p["lon"]-W)*K*U,(N-p["lat"])*U)
def simplify(p,eps):
    if len(p)<3: return p
    keep={0,len(p)-1}; st=[(0,len(p)-1)]
    while st:
        a,b=st.pop(); (x1,y1),(x2,y2)=p[a],p[b]; dx,dy=x2-x1,y2-y1; L=math.hypot(dx,dy); m,mi=0,None
        for i in range(a+1,b):
            d=abs(dy*(p[i][0]-x1)-dx*(p[i][1]-y1))/L if L>1e-9 else math.hypot(p[i][0]-x1,p[i][1]-y1)
            if d>m: m,mi=d,i
        if m>eps: keep.add(mi); st+=[(a,mi),(mi,b)]
    return [p[i] for i in sorted(keep)]
def chain(ways):
    segs=[list(w) for w in ways]; start={s[0]:i for i,s in enumerate(segs)}; ends={s[-1] for s in segs}; used=set(); out=[]
    order=[i for i,s in enumerate(segs) if s[0] not in ends]+list(range(len(segs)))
    for i in order:
        if i in used: continue
        used.add(i); c=segs[i][:]
        while c[-1]!=c[0] and c[-1] in start and start[c[-1]] not in used:
            j=start[c[-1]]; used.add(j); c+=segs[j][1:]
        out.append(c)
    return out
d=lambda p,z:"M"+"L".join(f"{x:.1f} {y:.1f}" for x,y in p)+("Z" if z else "")
load=lambda f:[[pr(q) for q in e["geometry"] if q] for e in json.load(open(f))["elements"] if e.get("geometry")]
land=[]
chains=chain(load(sys.argv[1]))
opens=[c for c in chains if c[0]!=c[-1]]
print("open chains",[(len(c),tuple(map(round,c[0])),tuple(map(round,c[-1]))) for c in opens])
for c in chains:
    if c[0]==c[-1]:
        area=abs(sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(c,c[1:])))/2
        if area>1.2 and max(q[1] for q in c)<760: land.append(simplify(c[:len(c)//2],.45)+simplify(c[len(c)//2:],.45))
# The peninsula: one open coastline that leaves the frame on the east side at both ends (land on the left).
main=max(opens,key=len); s=simplify(main,.45)
a,b=s[0],s[-1]
s+= [(1100,b[1]),(1100,a[1])]
land.insert(0,s)
roads=[simplify(c,.6) for c in chain(load(sys.argv[2]))]
roads=[r for r in roads if sum(math.dist(p,q) for p,q in zip(r,r[1:]))>2]
out={"attribution":"© OpenStreetMap contributors, ODbL 1.0","width":1000,"height":746,"west":W,"north":N,"kx":K*U,"ky":U,
     "land":"".join(d(p,True) for p in land),"roads":"".join(d(r,False) for r in roads)}
f=Path(__file__).resolve().parents[1]/"Resources/geo/peninsula.json"; f.write_text(json.dumps(out,ensure_ascii=False))
print(len(land),"land",len(roads),"roads",f.stat().st_size,"bytes")
