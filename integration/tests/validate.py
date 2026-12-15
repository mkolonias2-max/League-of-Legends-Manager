"""Cross-check every generated file independently of the Unity Editor."""
from collections import Counter
import json
from pathlib import Path
import sys

def verify(data):
    assert set(data)=={"frames","format","teams","winner"}
    assert data["format"]==1 and len(data["teams"])==2 and data['winner'] in (0,1)
    frames=data["frames"]
    assert 2<=len(frames)<=47
    assert frames[-1]["kind"]=="nexus" and frames[-1]["side"]==data["winner"]
    for i,f in enumerate(frames):
        assert f["time"]==i*60 and len(f['players'])==10
        assert len(f["pressure"])==3 and len(f["laneTowers"])==6
        for j,p in enumerate(f["players"]):
            assert p["id"]==frames[0]["players"][j]["id"] and p["role"]==j%5
        for side in (0,1):
            team=f["players"][5*side:5*side+5]
            for field in ("kills","gold"):
                assert sum(p[field] for p in team)==f[field][side]
            assert sum(p['deaths'] for p in team)==f["kills"][1-side]
        if not f["encounter"]:
            assert not f["casts"]
            continue
        assert f["encounter"] in ("fight","dragon","baron") and f["securedBy"] in (0,1)
        objective=f["encounter"]!="fight"
        hp=f["hp"].copy()
        assert len(hp)==11 and f["casts"]
        last=0
        for c in f["casts"]:
            assert 0<=c['src']<10+objective and 0<=c['dst']<10+objective
            assert last<=c["hit"]<f["seconds"] and c["duration"]>0
            last=c["hit"]
            d=c['dst']
            hp[d]-=c["amount"]
            assert 0<=hp[d]<=f["hp"][d] and hp[d]==c['after']
        if objective:
            assert hp[10]==0
            assert f["casts"][-1]['src']//5==f['securedBy']
            key=f["encounter"]+"s"
            owner=f["securedBy"]
            assert f[key][owner]==1+frames[i-1][key][owner]

if __name__=="__main__":
    files=sorted(Path(sys.argv[1]).glob('[0-9][0-9].json'))
    assert len(files)==60
    total=Counter()
    for file in files:
        packet=json.loads(file.read_text())
        verify(packet)
        for f in packet["frames"]:
            total["frames"]+=1
            if f["encounter"]: total[f["encounter"]]+=1
            total["casts"]+=len(f["casts"])
    print("Validated",len(files),"matches",dict(total))
