# glb_prune.py file.glb "keep=1,2,3" | "drop=4,5" | "identity=0": edit a glb's node tree in place
import json,struct,sys
p=sys.argv[1]; raw=open(p,'rb').read()
L,_=struct.unpack('<II',raw[12:20]); j=json.loads(raw[20:20+L]); rest=raw[20+L:]
for arg in sys.argv[2:]:
    k,v=arg.split('=')
    ids=[int(x) for x in v.split(',')]
    if k=='identity':
        for i in ids:
            for key in ('matrix','rotation','translation','scale'): j['nodes'][i].pop(key,None)
    elif k in ('drop','keep'):
        meshnodes={i for i,n in enumerate(j['nodes']) if 'mesh' in n}
        drop=set(ids) if k=='drop' else meshnodes-set(ids)
        for n in j['nodes']:
            if 'children' in n: n['children']=[c for c in n['children'] if c not in drop]
            if 'children' in n and not n['children']: n.pop('children')
s=json.dumps(j,separators=(',',':')).encode()
s+=b' '*((4-len(s)%4)%4)
out=struct.pack('<III',0x46546C67,2,12+8+len(s)+len(rest))+struct.pack('<II',len(s),0x4E4F534A)+s+rest
open(p,'wb').write(out); print(p,'ok')
