#!/usr/bin/env python3
"""Builds app/lib/domain/zhuyin_data.dart (the 注音 table behind compareNames).

  python3 tool/gen_zhuyin.py <unihan dir> <chewing word.csv> [out.dart]   (default lib/domain/zhuyin_data.dart)

<unihan dir>: the unzipped https://www.unicode.org/Public/UCD/latest/ucd/Unihan.zip
<chewing word.csv>: dict/chewing/word.csv of https://codeberg.org/chewing/libchewing-data
Readings come from Unihan kMandarin; where Chewing has the same syllable with
another tone, Chewing's (Taiwan) tone is taken; OVERRIDE below wins over both.
"""

import re
import sys
import unicodedata

INIT = {'b': 'ㄅ', 'p': 'ㄆ', 'm': 'ㄇ', 'f': 'ㄈ', 'd': 'ㄉ', 't': 'ㄊ', 'n': 'ㄋ', 'l': 'ㄌ', 'g': 'ㄍ', 'k': 'ㄎ', 'h': 'ㄏ',
        'j': 'ㄐ', 'q': 'ㄑ', 'x': 'ㄒ', 'zh': 'ㄓ', 'ch': 'ㄔ', 'sh': 'ㄕ', 'r': 'ㄖ', 'z': 'ㄗ', 'c': 'ㄘ', 's': 'ㄙ'}
FIN = {'a': 'ㄚ', 'o': 'ㄛ', 'e': 'ㄜ', 'ê': 'ㄝ', 'ai': 'ㄞ', 'ei': 'ㄟ', 'ao': 'ㄠ', 'ou': 'ㄡ', 'an': 'ㄢ', 'en': 'ㄣ',
       'ang': 'ㄤ', 'eng': 'ㄥ', 'er': 'ㄦ',
       'i': 'ㄧ', 'ia': 'ㄧㄚ', 'io': 'ㄧㄛ', 'ie': 'ㄧㄝ', 'iao': 'ㄧㄠ', 'iu': 'ㄧㄡ', 'ian': 'ㄧㄢ', 'in': 'ㄧㄣ',
       'iang': 'ㄧㄤ', 'ing': 'ㄧㄥ', 'iong': 'ㄩㄥ',
       'u': 'ㄨ', 'ua': 'ㄨㄚ', 'uo': 'ㄨㄛ', 'uai': 'ㄨㄞ', 'ui': 'ㄨㄟ', 'uan': 'ㄨㄢ', 'un': 'ㄨㄣ', 'uang': 'ㄨㄤ',
       'ong': 'ㄨㄥ', 'uei': 'ㄨㄟ', 'uen': 'ㄨㄣ', 'ueng': 'ㄨㄥ', 'iou': 'ㄧㄡ', 'ü': 'ㄩ', 'üe': 'ㄩㄝ', 'üan': 'ㄩㄢ', 'ün': 'ㄩㄣ'}
TONE = {'̄': 1, '́': 2, '̌': 3, '̀': 4}
SPECIAL = {'m': 'ㄇ', 'n': 'ㄋ', 'ng': 'ㄫ', 'hm': 'ㄏㄇ', 'hng': 'ㄏㄫ'}


def parse(py):
    d = unicodedata.normalize('NFD', py.strip().lower())
    tone = 5
    out = ''
    for ch in d:
        if ch in TONE:
            tone = TONE[ch]
        else:
            out += ch
    if not any(c in d for c in TONE):
        tone = 5
    s = unicodedata.normalize('NFC', out)
    if s in SPECIAL:
        return (SPECIAL[s], tone)
    if s == 'ê':
        return ('ㄝ', tone)
    m = re.match(r'^(zh|ch|sh|[bpmfdtnlgkhjqxrzcs])?(.*)$', s)
    ini, fin = m.group(1), m.group(2)
    if ini is None:
        if fin.startswith('yu'):
            fin = 'ü' + fin[2:]
        elif fin == 'yi':
            fin = 'i'
        elif fin.startswith('yi'):
            fin = fin[1:]
        elif fin == 'ye':
            fin = 'ie'
        elif fin == 'yo':
            fin = 'io'
        elif fin.startswith('y'):
            fin = 'i' + fin[1:]
        elif fin == 'wu':
            fin = 'u'
        elif fin.startswith('w'):
            fin = 'u' + fin[1:]
        sy = FIN.get(fin)
        return (sy, tone) if sy else None
    if ini in ('j', 'q', 'x') and fin.startswith('u'):
        fin = 'ü' + fin[1:]
    if fin == 'i' and ini in ('zh', 'ch', 'sh', 'r', 'z', 'c', 's'):
        return (INIT[ini], tone)
    if fin == 'ue':
        fin = 'üe'
    sy = FIN.get(fin)
    if sy is None:
        return None
    return (INIT[ini] + sy, tone)


def bopomofo(sym, tone):
    return sym + {1: '', 2: 'ˊ', 3: 'ˇ', 4: 'ˋ', 5: '˙'}[tone]


UNIHAN, CHEWING = sys.argv[1], sys.argv[2]
OUT = sys.argv[3] if len(sys.argv) > 3 else "lib/domain/zhuyin_data.dart"

TONES = {'': 1, 'ˊ': 2, 'ˇ': 3, 'ˋ': 4, '˙': 5}

# Characters Big5 holds (常用字 + 次常用字): everything a Taiwan name is likely to use.
big = set()
for l in open(UNIHAN + '/Unihan_OtherMappings.txt'):
    if '\tkBigFive\t' in l:
        cp, _, v = l.rstrip('\n').split('\t')
        code = int(v.split()[0].rstrip("'"), 16)
        if 0xA440 <= code <= 0xF9D5:
            big.add(chr(int(cp[2:], 16)))

uh = {}
for l in open(UNIHAN + '/Unihan_Readings.txt'):
    if '\tkMandarin\t' in l:
        cp, _, v = l.rstrip('\n').split('\t')
        uh[chr(int(cp[2:], 16))] = v.split()[0]

chewing = {}
for l in open(CHEWING):
    if l.startswith('#'):
        continue
    p = l.rstrip('\n').split(',')
    if len(p) >= 3:
        chewing.setdefault(p[0], []).append(p[2])


def split(b):
    m = re.match(r'^(.*?)([ˊˇˋ˙]?)$', b)
    return m.group(1), TONES[m.group(2)]


# Surnames and a few names read differently from the character's first dictionary reading.
# 曾 ㄗㄥ, 單 ㄕㄢˋ, ... : the reading a surname takes (the most common one).
OVERRIDE = {
    '曾': 'ㄗㄥ', '單': 'ㄕㄢˋ', '仇': 'ㄑㄧㄡˊ', '區': 'ㄡ', '查': 'ㄓㄚ', '繆': 'ㄇㄧㄠˋ', '解': 'ㄒㄧㄝˋ',
    '朴': 'ㄆㄧㄠˊ', '覃': 'ㄑㄧㄣˊ', '翟': 'ㄓㄞˊ', '都': 'ㄉㄨ', '樂': 'ㄩㄝˋ', '卜': 'ㄅㄨˇ', '干': 'ㄍㄢ',
    '蓋': 'ㄍㄜˇ', '句': 'ㄍㄡ', '洗': 'ㄒㄧㄢˇ', '秘': 'ㄅㄧˋ', '宓': 'ㄇㄧˋ', '牟': 'ㄇㄡˊ',
    '種': 'ㄔㄨㄥˊ', '褚': 'ㄔㄨˇ', '員': 'ㄩㄣˊ', '那': 'ㄋㄚˋ', '過': 'ㄍㄨㄛ',
    # symbols differ from Chewing (MOE) and the character is plausible in a name
    '么': 'ㄧㄠ', '蕃': 'ㄈㄢˊ', '縝': 'ㄓㄣˇ', '琢': 'ㄓㄨㄛˊ', '崤': 'ㄧㄠˊ', '淆': 'ㄧㄠˊ', '朮': 'ㄓㄨˊ',
    '蹊': 'ㄒㄧ', '嗯': 'ㄣ',
}
OVERRIDE = {k: v for k, v in OVERRIDE.items() if v}

table = {}
tonefix = 0
for c in sorted(big):
    if c not in uh:
        continue
    sym, tone = parse(uh[c])
    if c in OVERRIDE:
        sym, tone = split(OVERRIDE[c])
    elif c in chewing:
        same = [split(x) for x in chewing[c] if split(x)[0] == sym]
        if same and (sym, tone) not in same:
            # Taiwan (MOE) tone differs from the mainland one in Unihan.
            tone = same[0][1]
            tonefix += 1
    table[c] = (sym, tone)

# Bopomofo order: ㄅ..ㄙ, ㄚ..ㄦ, ㄧㄨㄩ (Unicode order), a shorter sequence first.
syllables = sorted({s for s, _ in table.values()})
rank = {s: i for i, s in enumerate(syllables)}
chars = sorted(table)
assert all(ord(c) < 0x10000 for c in chars)
keys = [chr(0x3400 + rank[table[c][0]] * 5 + table[c][1] - 1) for c in chars]
assert max(map(ord, keys)) < 0xD800

lines = []
step = 60
for i in range(0, len(chars), step):
    lines.append(''.join(chars[i:i + step]))
klines = [''.join(keys[i:i + step]) for i in range(0, len(keys), step)]

with open(OUT, 'w') as f:
    f.write("// GENERATED, do not edit by hand (see the sources below).\n")
    f.write("//\n// 注音 of %d characters (Big5 常用字 and 次常用字), for [compareNames]. Source: Unicode\n" % len(chars))
    f.write("// Unihan kMandarin (https://www.unicode.org/Public/UCD/latest/ucd/Unihan.zip, Unicode license),\n")
    f.write("// converted to Bopomofo; where Chewing's word.csv\n")
    f.write("// (https://codeberg.org/chewing/libchewing-data, LGPL-2.1-or-later, Ministry of Education\n")
    f.write("// dictionary) has the same syllable with the Taiwan tone, that tone; surnames and a few\n")
    f.write("// names overridden by hand (the OVERRIDE table in app/tool/gen_zhuyin.py).\n")
    f.write("//\n// [zhuyinChars] and [zhuyinKeys] run in step: key = 0x3400 + syllableRank * 5 + tone - 1,\n")
    f.write("// syllables ranked in Bopomofo order (ㄅㄆㄇㄈ...ㄦ, ㄧㄨㄩ), tone 1..5 = 一二三四聲, 輕聲.\n\n")
    f.write("const zhuyinChars =\n")
    f.write('\n'.join("    '%s'" % l for l in lines) + ";\n\n")
    f.write("const zhuyinKeys =\n")
    f.write('\n'.join("    '%s'" % l for l in klines) + ";\n")
print(len(chars), len(syllables), tonefix)
