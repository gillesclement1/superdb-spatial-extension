#!/usr/bin/env python3
"""Pose les espaces insécables du français (avant : et ;, dans « », milliers, unités) hors du code et des cibles de liens.

  python3 outils/espaces.py src/PAGE.md…
"""
import re
import sys

NB='\u00a0'
def fix(seg):
    seg=re.sub(r' ([:;])(?=\s|$)', NB+r'\1', seg)
    seg=seg.replace('« ','«'+NB).replace(' »',NB+'»')
    seg=re.sub(r'(\d) (\d{3})\b', r'\1'+NB+r'\2', seg)
    seg=re.sub(r'(\d) (m|cm|km|ms|degré|degrés)\b', r'\1'+NB+r'\2', seg)
    return seg
for p in sys.argv[1:]:
    out=[];fence=False
    for line in open(p).read().split('\n'):
        if line.lstrip().startswith('```'):
            fence=not fence; out.append(line); continue
        if fence: out.append(line); continue
        parts=re.split(r'(`[^`]*`|\]\([^)]*\))', line)
        out.append(''.join(x if i%2 else fix(x) for i,x in enumerate(parts)))
    open(p,'w').write('\n'.join(out))
