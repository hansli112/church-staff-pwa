#!/usr/bin/env python3
"""Builds app/lib/domain/han_fold_data.dart and functions/src/hanFoldData.ts (the
簡繁 table behind searchKey: 「陈」 finds 「陳」 and the other way round).

  python3 tool/gen_han_fold.py <opencc dictionary dir> [out.dart] [out.ts]
  (defaults lib/domain/han_fold_data.dart and ../functions/src/hanFoldData.ts)

<opencc dictionary dir> holds STCharacters.txt, TSCharacters.txt, TWVariants.txt and HKVariants.txt of
https://github.com/BYVoid/OpenCC/tree/master/data/dictionary (Apache-2.0).
Every character a line puts together (simplified, its traditional forms, the
variants: 发 發 髮, 里 裏 裡, 台 臺, 峯 峰) joins one group, groups that share a
character merge (connected components). The group's first character stands
for all of them; the simplified key of STCharacters wins, else the smallest code point.
"""

import sys

src = sys.argv[1]
out_dart = sys.argv[2] if len(sys.argv) > 2 else 'lib/domain/han_fold_data.dart'
out_ts = sys.argv[3] if len(sys.argv) > 3 else '../functions/src/hanFoldData.ts'

parent = {}


def find(x):
    parent.setdefault(x, x)
    while parent[x] != x:
        parent[x] = parent[parent[x]]
        x = parent[x]
    return x


def union(a, b):
    parent[find(a)] = find(b)


simplified = set()
for name in ['STCharacters', 'TSCharacters', 'TWVariants', 'HKVariants']:
    for line in open('%s/%s.txt' % (src, name), encoding='utf-8'):
        if line.startswith('#') or not line.strip():
            continue
        key, values = line.rstrip('\n').split('\t')
        vals = values.split(' ')
        for v in vals:
            assert len(key) == 1 and len(v) == 1, line
            union(key, v)
        if name == 'STCharacters' and vals != [key]:
            simplified.add(key)

groups = {}
for c in list(parent):
    groups.setdefault(find(c), []).append(c)
rows = []
for members in groups.values():
    if len(members) < 2:
        continue
    rep = min(members, key=lambda c: (c not in simplified, ord(c)))
    rows.append(rep + ''.join(sorted(set(members) - {rep})))
rows.sort()
assert all(' ' not in r for r in rows)

header = [
    "GENERATED, do not edit by hand (see app/tool/gen_han_fold.py).",
    "",
    "%d groups of 簡體, 繁體 and variant characters (%d characters) for searchKey, from" % (len(rows), sum(len(r) for r in rows)),
    "OpenCC STCharacters, TSCharacters, TWVariants and HKVariants (https://github.com/BYVoid/OpenCC, ver.1.4.2,",
    "Apache-2.0 license, Copyright BYVoid and OpenCC contributors).",
    "",
    "[hanFoldGroups]: groups separated by a space; a group's first character stands for all of its characters.",
]
chunks = [' '.join(rows[i:i + 20]) for i in range(0, len(rows), 20)]
# Every line but the last ends in a space, so joined lines keep groups apart.
chunks = [c + ' ' for c in chunks[:-1]] + chunks[-1:]
body = '\n'.join("    '%s'" % c for c in chunks)
with open(out_dart, 'w', encoding='utf-8') as f:
    f.write(''.join('// %s\n' % h if h else '//\n' for h in header))
    f.write("\nconst hanFoldGroups =\n" + body + ";\n")
body_ts = ' +\n'.join("  '%s'" % c for c in chunks)
with open(out_ts, 'w', encoding='utf-8') as f:
    f.write(''.join('// %s\n' % h if h else '//\n' for h in header))
    f.write("\nexport const hanFoldGroups =\n" + body_ts + ";\n")
print(len(rows), max(len(r) for r in rows))
