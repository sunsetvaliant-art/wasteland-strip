#!/usr/bin/env python3
"""0.2.130: KHR_materials_pbrSpecularGlossiness -> metal/rough (Godot draws those materials black): the diffuse becomes
the base colour, not metallic, roughness from the glossiness; BLEND becomes MASK (cut-out hair and rags sort right).
usage: glb_specgloss.py file.glb (in place)"""
import json, struct, sys
p = sys.argv[1]; raw = open(p, 'rb').read()
L, _ = struct.unpack('<II', raw[12:20]); j = json.loads(raw[20:20 + L]); rest = raw[20 + L:]
n = 0
for m in j.get('materials', []):
    sg = m.get('extensions', {}).pop('KHR_materials_pbrSpecularGlossiness', None)
    if sg is not None:
        pbr = m.setdefault('pbrMetallicRoughness', {})
        if 'diffuseTexture' in sg: pbr['baseColorTexture'] = sg['diffuseTexture']
        if 'diffuseFactor' in sg: pbr['baseColorFactor'] = sg['diffuseFactor']
        pbr['metallicFactor'] = 0.0
        pbr['roughnessFactor'] = max(0.35, 1.0 - float(sg.get('glossinessFactor', 0.2)))
        n += 1
    if not m.get('extensions'): m.pop('extensions', None)
    if m.get('alphaMode') in ('BLEND', 'MASK'):
        # cut-outs only for hair, lashes and the like; bodies and clothes solid (some exports mark everything BLEND
        # with a diffuse alpha that isn't meant as cut-out: whole heads went missing)
        nm = m.get('name', '').lower()
        if any(k in nm for k in ('hair', 'lash', 'brow', 'glass', 'alpha', 'cutout')):
            m['alphaMode'] = 'MASK'; m['alphaCutoff'] = 0.5
        else:
            m['alphaMode'] = 'OPAQUE'; m.pop('alphaCutoff', None)
ext = [e for e in j.get('extensionsUsed', []) if e != 'KHR_materials_pbrSpecularGlossiness']
if ext: j['extensionsUsed'] = ext
else: j.pop('extensionsUsed', None)
j['extensionsRequired'] = [e for e in j.get('extensionsRequired', []) if e != 'KHR_materials_pbrSpecularGlossiness']
if not j['extensionsRequired']: j.pop('extensionsRequired')
s = json.dumps(j, separators=(',', ':')).encode(); s += b' ' * ((4 - len(s) % 4) % 4)
open(p, 'wb').write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(s) + len(rest)) + struct.pack('<II', len(s), 0x4E4F534A) + s + rest)
print(p, 'converted', n)
