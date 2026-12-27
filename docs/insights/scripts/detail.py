"""印出分析用的細表（只有彙總數字）。少於 5 的分組印 <5。
公開之前還要自己檢查：兩個數字相減會不會推回少於 5 的分組。"""
import statistics as st
from base import *

FEW = 5
Q = collections.Counter


def f(n, d=None):
    if d is None:
        return str(n) if n >= FEW else '<5'
    if d < FEW:
        return '<5'
    if n < FEW:
        return f'<5/{d}'
    if d - n < FEW:
        return f'幾乎全部/{d}'
    return f'{n}/{d} ({100 * n / d:.0f}%)'


def few(q):
    return {k: f(v) for k, v in q.items()}


def share(S, g):
    return f(sum(bool(g(c)) for c in S), len(S))


def med(x):
    x = list(x)
    return round(st.median(x), 1) if x else None


def head(t):
    print(f'\n## {t}')


still = lambda c: edited(c, shift(born[c], 15), shift(born[c], 30))
recent = lambda c: edited(c, shift(END, -13), END)

head('漏斗：按建立週（都只看建立後 14 天內做到）')
last_new = shift(END, -14)
weeks = dd(set)
for c in C:
    w = monday(born[c])
    weeks['2026-11-22 以前' if w <= '2026-11-16' else w].add(c)
for w in sorted(weeks):
    S = weeks[w]
    full = [c for c in S if born[c] <= last_new]
    old = [c for c in S if born[c] <= shift(END, -30)]
    print(w, '建立', f(len(S)), '| 滿14天', f(len(full)), '第二人', share(full, lambda c: second(c) and second(c) < within(c, 14)), '排過人', share(full, lambda c: placed_days(c, within(c, 14))),
          '兩人且排好一月', share(full, activated), '| 滿30天', f(len(old)), '第15–30天還改', share(old, still))

head('漏斗：每一步都要先做到前面的（建立滿 30 天）')
S = {c for c in C if born[c] <= shift(END, -30)}
steps = [('有第二人', lambda c: second(c)), ('排過人', lambda c: placed_days(c)), ('排好一個月', month_done)]
T = set(S)
print('建立', len(T))
for n, g in steps:
    K = {c for c in T if g(c)}
    print(n, f(len(K), len(T)), '占全部', f(len(K), len(S)))
    T = K
months = lambda c: sum(v >= 2 for v in by_month(c).values())
K = {c for c in T if months(c) >= 2}
print('第二個月也排 2 天以上', f(len(K), len(T)), '占全部', f(len(K), len(S)))
print('排好一個月的，近 14 天還在改', share(T, recent))
since = start_ms(shift(END, -29))
got, saw = dd(set), dd(set)
for n in N:
    if n['at'] >= since and plain(M[n['c']][n['u']]) and n['k'] in ('rosterChange', 'reminder'):
        got[n['c']].add(n['u'])
        if seen(n):
            saw[n['c']].add(n['u'])
for nm, X in [('排好一個月', T), ('且第二個月也排', K)]:
    A = {c for c in X if got[c]}
    print(nm, '→ 近30天有一般同工收到服事通知', f(len(A), len(X)), '→ 有一般同工看過', f(sum(bool(saw[c]) for c in A), len(A)), '→ 收到的人一半以上看過', f(sum(2 * len(saw[c]) >= len(got[c]) for c in A), len(A)))
print('掉在哪：沒第二人的', '排過人', share([c for c in S if not second(c)], placed_days), '｜有第二人沒排人', f(sum(1 for c in S if second(c) and not placed_days(c))), '｜排過人但沒排好一月', f(sum(1 for c in S if second(c) and placed_days(c) and not month_done(c))))

head('三種使用者：多人教會的成員')
kind = lambda m: '管理員' if m['admin'] else '不是管理員、能改服事表' if scheduler(m) else '有其他身分' if not plain(m) else '一般同工'
ppl = [(m['u'], c, kind(m)) for c in multi for m in M[c].values()]
print('人數（教會×人）', few(Q(k for *_, k in ppl)))
print('每間管理員人數', sorted(few(Q(min(5, sum(m['admin'] for m in M[c].values())) for c in multi)).items()), '（5＝5 以上）')
print('有「不是管理員、能改服事表」的教會', share(multi, lambda c: any(kind(m) == '不是管理員、能改服事表' for m in M[c].values())))
done = [w for w in sorted(ACT) if shift(w, 6) <= END]
allw = [w for w in sorted(ACT) if w <= END]
W = done[-1]
print('最近完整週', W, '有紀錄的週', done)
eds = dd(set)
for w in allw:
    for u, a in ACT[w].items():
        for c in a['acts'].get('edit', []):
            if c in multi and u in M[c]:
                eds[c].add(u)
print('這段期間改過服事表的多人教會', len(eds), '改的人', sum(map(len, eds.values())), few(Q(kind(M[c][u]) for c in eds for u in eds[c])))
print('只有管理員在改', share(eds, lambda c: all(M[c][u]['admin'] for u in eds[c])), '只有一人在改', share(eds, lambda c: len(eds[c]) == 1), '建立者本人在改', share(eds, lambda c: C[c]['by'] in eds[c]))
print('改的人裡，建立者', f(sum(C[c]['by'] == u for c in eds for u in eds[c]), sum(map(len, eds.values()))))
adm = [(u, c) for u, c, k in ppl if k == '管理員']
print('管理員裡這段期間改過服事表', f(sum(u in eds.get(c, ()) for u, c in adm), len(adm)), '｜有人在改的教會的管理員', f(sum(u in eds[c] for u, c in adm if c in eds), sum(c in eds for u, c in adm)))
# 最近完整週：打開幾天、做了什麼
wk = lambda u: ACT[W].get(u, {})
serve = dd(set)
for c in multi:
    for r in R[c]:
        if W <= r['day'] <= shift(W, 6) and not r['no']:
            serve[c] |= {i for _, i in r['p'] if i in M[c]}
for k in ['管理員', '不是管理員、能改服事表', '有其他身分', '一般同工']:
    X = [(u, c) for u, c, q in ppl if q == k and M[c][u]['at'] < start_ms(W)]
    op = [len(wk(u)['opened']) for u, c in X if wk(u).get('opened')]
    print(k, '那週打開過', f(len(op), len(X)), '打開的人開幾天（中位）', med(op), '3天以上', f(sum(x >= 3 for x in op), len(op)),
          {a: f(sum(c in wk(u).get('acts', {}).get(a, []) for u, c in X)) for a in ('edit', 'unavailable', 'swap', 'report', 'joinGroup')})
X = [(u, c) for u, c, q in ppl if q == '一般同工' and M[c][u]['at'] < start_ms(W)]
sv = [(u, c) for u, c in X if u in serve[c]]
print('一般同工那週有服事 → 打開', f(sum(bool(wk(u).get('opened')) for u, _ in sv), len(sv)), '｜沒服事 → 打開', f(sum(bool(wk(u).get('opened')) for u, c in X if u not in serve[c]), len(X) - len(sv)))

role = lambda u, c: '建立者' if C[c]['by'] == u else '一般同工' if plain(M[c][u]) else '其他有身分的人'
for k in ['建立者', '其他有身分的人', '一般同工']:
    X = [(u, c) for c in multi for u in M[c] if role(u, c) == k]
    B = [(u, c) for u, c in X if M[c][u]['at'] < start_ms(W)]
    print(k, len(X), '排過服事', f(sum(any(i == u for r in R[c] for _, i in r['p']) for u, c in X), len(X)), '｜這段期間改過服事表', f(sum(u in eds.get(c, ()) for u, c in X), len(X)), '｜在改的教會裡', f(sum(u in eds[c] for u, c in X if c in eds), sum(c in eds for _, c in X)), '｜那週打開過', f(sum(bool(wk(u).get('opened')) for u, _ in B), len(B)))

head('同工的旅程：一般同工，加入滿 14 天，多人教會')
X = [(m['u'], c, m) for c in multi for m in M[c].values() if plain(m) and day(m['at']) <= last_new]
print('人', len(X), '教會', len({c for _, c, _ in X}))
pl = dd(set)
for c in multi:
    for r in R[c]:
        pl[c] |= {i for _, i in r['p'] if i in M[c]}
unav = {(x['c'], x['id']) for x in F['unavailable'] if x['up'] and x['ct'] < CUT}
lastseen = lambda u: U.get(u, {}).get('seen') or ''
print('加入隔天之後還開過', f(sum(lastseen(u) > day(m['at']) for u, _, m in X), len(X)), '加入 7 天後還開過', f(sum(lastseen(u) >= shift(day(m['at']), 7) for u, _, m in X), len(X)), '近 14 天開過', f(sum(lastseen(u) >= shift(END, -13) for u, *_ in X), len(X)))
print('有推播裝置', f(sum(U.get(u, {}).get('tok', 0) > 0 for u, *_ in X), len(X)), '排過服事', f(sum(u in pl[c] for u, c, _ in X), len(X)))
Y = [(u, c) for u, c, _ in X if u in pl[c]]
Z = [(u, c) for u, c, _ in X if u not in pl[c]]
for nm, L in [('排過服事的', Y), ('沒排過的', Z)]:
    print(nm, len(L), '有推播', f(sum(U.get(u, {}).get('tok', 0) > 0 for u, _ in L), len(L)), '近14天開過', f(sum(lastseen(u) >= shift(END, -13) for u, _ in L), len(L)), '填過不行的日子', f(sum((c, u) in unav for u, c in L), len(L)))
g30 = [(u, c) for u, c in Y if u in got[c]]
print('排過服事的裡，近30天收到服事通知', f(len(g30), len(Y)), '看過', f(sum(u in saw[c] for u, c in g30), len(g30)))
sw = {(s['c'], s['from']) for s in F['swaps'] if s['cr'] < CUT}
print('排過服事的裡，按過我不行', f(sum((c, u) in sw for u, c in Y), len(Y)))
for lo, hi, nm in [(2, 4, '2–4 人'), (5, 9, '5–9 人'), (10, 999, '10 人以上')]:
    L = [(u, c) for u, c, _ in X if lo <= len(M[c]) <= hi]
    print(nm, '近14天開過', f(sum(lastseen(u) >= shift(END, -13) for u, _ in L), len(L)))

head('管理員的旅程：建立滿 14 天的教會')
S14 = {c for c in C if born[c] <= last_new}
inv = {i['c'] for i in F['invites'] if i['at'] < CUT}
sg = {x['c'] for x in F['smallGroups'] if x['ct'] < CUT}
sett = {k: set(v) for k, v in F['settings'].items()}
shared = {c for c in C if G[c]['share']}
for nm, S in [('全部', S14), ('多人', S14 & multi)]:
    print(nm, len(S), '發過邀請', share(S, lambda c: c in inv or c in shared), '有第二人', share(S, second), '五人以上', share(S, lambda c: len(M[c]) >= 5), '十人以上', share(S, lambda c: len(M[c]) >= 10),
          '兩位以上管理員', share(S, lambda c: sum(m['admin'] for m in M[c].values()) >= 2), '給過別人身分（含管理員）', share(S, lambda c: any(not plain(m) for u, m in M[c].items() if u != C[c]['by'])),
          '名單有未加入的', share(S, lambda c: P[c]), '接了行事曆', share(S, lambda c: c in sett['calendar']), '設事工', share(S, lambda c: c in sett['ministries']), '開小組', share(S, lambda c: c in sg))
A = [M[c][C[c]['by']] for c in S14 & multi if C[c]['by'] in M[c]]
print('多人教會建立者近14天開過', f(sum(lastseen(m['u']) >= shift(END, -13) for m in A), len(A)))
later = [c for c in S14 & multi if len(M[c]) >= 2]
print('成員多半何時加入：前 7 天就到現在人數一半以上', share(later, lambda c: 2 * sum(m['at'] < within(c, 7) for m in M[c].values()) >= len(M[c])), '近 14 天還有新成員', share(later, lambda c: any(day(m['at']) >= shift(END, -13) for m in M[c].values())))

head('負責排服事的旅程：排過人的多人教會')
S = {c for c in multi if placed_days(c)}
print(len(S), '同月排 4 天', share(S, month_done), '改服事表的日子 ≥4 天', share(S, lambda c: len(edit_days[c]) >= 4), '按過通知', share(S, lambda c: G[c]['roster_notify']), '問過同工哪天不行', share(S, lambda c: any(x['c'] == c and x['asked'] for x in F['unavailable'])),
      '有人標過不行', share(S, lambda c: any(a == c for a, _ in unav)), '有人找人代', share(S, lambda c: any(a == c for a, _ in sw)))
ld = [st.median([(start_ms(r['day']) - r['ct']) / DAY for r in R[c] if r['any']]) for c in S]
print('服事日前幾天建好那天的表（每間中位數的中位）', med(ld))
nx = shift(END[:7] + '-28', 7)[:7]
print('這個月排 2 天以上', f(sum(by_month(c)[END[:7]] >= 2 for c in S)), '其中下個月也已排 2 天以上', share([c for c in S if by_month(c)[END[:7]] >= 2], lambda c: by_month(c)[nx] >= 2))

head('功能：用過、只試一次、持續（建立滿 28 天的教會）')
S28 = {c for c in C if born[c] <= shift(END, -27)}
def ev(*names):
    return lambda c: set().union(*(G[c][n] for n in names))
def docs(k):
    x = dd(set)
    for r in F[k]:
        if r['ct'] < CUT and r['c'] in C:
            x[r['c']].add(day(r['ct']))
    return lambda c: x[c]
scr = dd(lambda: dd(set))
for (c, s, d), n in ga('ga_screens'):
    if c in C:
        scr[s][c].add(iso(d))
def view(*names):
    return lambda c: set().union(*(scr[n][c] for n in names))
def both(a, b):
    return lambda c: a(c) | b(c)
feat = {
    '安排服事（改服事表）': lambda c: edit_days[c],
    '匯入服事表': ev('roster_import'), '匯入頁（只看）': view('/rosters/import/:type'),
    '通知同工（排完按通知）': ev('roster_notify'), '分享服事表圖片': docs('shares'),
    '不能服事的日子': both(ev('unavailable_set', 'unavailable_set_for', 'unavailable_send'), docs('unavailable')),
    '問同工哪天不行': ev('unavailable_ask', 'unavailable_remind'),
    '找人代、交換': both(ev('swap_ask'), lambda c: {day(s['cr']) for s in F['swaps'] if s['c'] == c and s['cr'] < CUT}),
    '行事曆（看）': view('/calendar'), '新增活動': ev('event_create'), '活動的服事表（看）': view('/rosters/event/:id'),
    '人數統計（回報）': both(ev('attendance_report'), docs('attendance')), '人數統計（看）': view('/me/attendance'),
    '奉獻統計（看任一頁）': view('/me/offering', '/me/offering/settings', '/me/offering/stats'),
    '小組（看小組頁）': view('/me/groups/small/:id'), '小組（建立）': docs('smallGroups'),
    '備註': docs('notes'), '家人': docs('households'), '加到手機日曆': docs('feeds'),
    '通知列表（看）': view('/home/notifications'), '邀請（分享連結）': ev('share'), 'Webhook 頁（看）': view('/me/webhook'), '匯出': ev('church_export'),
}
for nm, g in feat.items():
    now = [(c, g(c)) for c in C]
    a = sum(bool(x) for c, x in now if c in multi)
    b = sum(bool(x) for c, x in now if c in solo)
    L = [g(c) for c in S28 & multi if g(c)]
    one = sum(len(x) == 1 for x in L)
    wks = sum(len({monday(d) for d in x}) >= 3 for x in L)
    rec = sum(max(x) >= shift(END, -13) for x in L)
    print(f'{nm}｜多人 {f(a, len(multi))}｜一人 {f(b, len(solo))}｜滿28天多人用過 {len(L) if len(L) >= FEW else "<5"}：只一天 {f(one, len(L))}、3 週以上 {f(wks, len(L))}、近14天 {f(rec, len(L))}')
print('接了行事曆', '多人', share(multi, lambda c: c in sett['calendar']), '一人', share(solo, lambda c: c in sett['calendar']), '｜開著人數統計', '多人', share(multi, lambda c: C[c]['attend']), '｜webhook 設了', f(len(sett['webhook'] & set(C))), '｜奉獻填過', f(len({x['c'] for x in F['offerings'] if x['c'] in C})), '｜事工', '多人', share(multi, lambda c: c in sett['ministries']))

head('留下和離開：多人教會，建立滿 30 天，14 天內排過人')
S = {c for c in multi if born[c] <= shift(END, -30) and placed_days(c, within(c, 14))}
keep = {c for c in S if recent(c)}
print('對象', len(S), '近 14 天還有人改服事表（留下）', f(len(keep), len(S)))
lang = lambda c: (U.get(C[c]['by'], {}).get('lang') or '?')
region = lambda c: {'Asia/Taipei': '台灣', 'Asia/Kuala_Lumpur': '馬來西亞'}.get(C[c]['tz'], '其他')
plats = dd(Q)
for (c, p, dc), n in ga('ga_platform'):
    if c in C:
        plats[c]['電腦網頁' if p == 'web' and dc == 'desktop' else '手機網頁' if p == 'web' else p] += n
main = lambda c: plats[c].most_common(1)[0][0] if plats[c] else '?'
E14 = lambda g: (lambda c: any(d <= shift(born[c], 13) for d in g(c)))
j14 = lambda c: sum(m['at'] < within(c, 14) for m in M[c].values())
attrs = {
    '14 天內人數': lambda c: '2 人以下' if j14(c) <= 2 else '3–4' if j14(c) <= 4 else '5–9' if j14(c) <= 9 else '10 以上',
    '14 天內排的天數': lambda c: (lambda n: '1' if n == 1 else '2–3' if n <= 3 else '4–7' if n < 8 else '8 以上')(len(placed_days(c, within(c, 14)))),
    '地區（時區）': region, '建立者語言': lang, '主要在哪改服事表': main,
    '14 天內匯入過': E14(ev('roster_import')), '14 天內有人標不行': E14(feat['不能服事的日子']), '14 天內按過通知': E14(ev('roster_notify')),
    '14 天內發過邀請': E14(ev('share')), '14 天內回報過人數': E14(feat['人數統計（回報）']), '接了行事曆（現在）': lambda c: c in sett['calendar'], '設了事工（現在）': lambda c: c in sett['ministries'],
    '兩位以上管理員（現在）': lambda c: sum(m['admin'] for m in M[c].values()) >= 2,
}
for nm, g in attrs.items():
    q = dd(list)
    for c in S:
        q[g(c)].append(c in keep)
    print(nm, {str(k): f(sum(v), len(v)) for k, v in sorted(q.items(), key=lambda x: str(x[0]))})
big = lambda c: j14(c) >= 10
for nm in ['14 天內匯入過', '14 天內按過通知', '14 天內回報過人數', '接了行事曆（現在）', '兩位以上管理員（現在）', '地區（時區）']:
    for b in (False, True):
        q = dd(list)
        for c in S:
            if big(c) == b:
                q[attrs[nm](c)].append(c in keep)
        print('  只看 14 天內', '10 人以上' if b else '不到 10 人', nm, {str(k): f(sum(v), len(v)) for k, v in sorted(q.items(), key=lambda x: str(x[0]))})
for b in (False, True):
    print('  只看 14 天內', '10 人以上' if b else '不到 10 人', '排好一個月', {k: share([c for c in S if big(c) == b and month_done(c, within(c, 14)) == k], lambda c: c in keep) for k in (False, True)})
left = S - keep
opened14 = lambda c: any(lastseen(u) >= shift(END, -13) for u in M[c])
print('沒再改的', len(left), '最後一次改在建立後 7 天內', share(left, lambda c: max(edit_days[c], default=born[c]) < shift(born[c], 7)), '近 14 天還有人打開 App', share(left, opened14), '接下來還有排人', share(left, lambda c: any(r['any'] and r['day'] > END for r in R[c])))
print('一人教會', len(solo), '排過人', share(solo, placed_days), '近 14 天還在改', share(solo, recent))
print('全部教會，按地區', {k: f'{f(v)} 多人' + f(sum(region(c) == k and c in multi for c in C), v) for k, v in Q(map(region, C)).items()})
print('全部教會，按建立者語言', {k: f(sum(lang(c) == k and c in multi for c in C), v) for k, v in Q(map(lang, C)).items() if v >= FEW})
print('滿30天、第15–30天還改，按地區', {k: share([c for c in C if born[c] <= shift(END, -30) and region(c) == k], still) for k in ('台灣', '馬來西亞', '其他')})
p = Q()
for c in S:
    t = sum(plats[c].values())
    for k, v in plats[c].items():
        p[k] += v / t
print('改服事表的裝置（每間同重）', {k: f'{100 * v / sum(p.values()):.0f}%' for k, v in p.most_common()})

head('通知：7–30 天前送的，之後看過（上限）')
q = dd(lambda: dd(list))
for n in N:
    if shift(END, -29) <= day(n['at']) <= shift(END, -7):
        q[n['k']][n['u'], n['c']].append(seen(n))
for k, v in sorted(q.items(), key=lambda x: -len(x[1])):
    print(k, '則', f(sum(map(len, v.values()))), '人看過至少一則', f(sum(map(any, v.values())), len(v)))
for k, g in [('一般同工', plain), ('有身分的', lambda m: not plain(m))]:
    v = dd(bool)
    for n in N:
        if n['k'] == 'rosterChange' and shift(END, -29) <= day(n['at']) <= shift(END, -7) and g(M[n['c']][n['u']]):
            v[n['u'], n['c']] |= seen(n)
    print('服事異動，', k, f(sum(v.values()), len(v)))
gp = Q()
for (e, p, d), n in ga('ga_push'):
    if e.startswith('notification_') and iso(d) >= shift(END, -29):
        gp[e, p] += n
print(few(gp))

head('建立滿 14 天、仍只有一人的教會')
X = S14 & solo
invited = lambda c: c in inv or c in shared
print(len(X), '沒開過邀請頁也沒發', share(X, lambda c: not invited(c) and not scr['/me/invites'][c]), '開過沒發', share(X, lambda c: not invited(c) and scr['/me/invites'][c]), '發了沒人進來', share(X, invited),
      '｜沒排人也沒發邀請', share(X, lambda c: not placed_days(c) and not invited(c)), '近 14 天開過', share(X, opened14))
mine = dd(set)
for c in C:
    for u in M[c]:
        mine[u].add(c)
print('建立者也在另一間多人教會', share(X, lambda c: any((mine[u] - {c}) & multi for u in M[c])), '｜發過邀請的教會有第二人', share([c for c in S14 if invited(c)], second))

head('接下來排到的人（多人教會）')
hit = set(acct) | set(noacct)
hit = {c for c in hit if acct[c] or noacct[c]}
a, n = sum(map(len, acct.values())), sum(map(len, noacct.values()))
tok = sum(U.get(u, {}).get('tok', 0) > 0 for s in acct.values() for u in s)
print('教會', len(hit), '人', a + n, '沒帳號也沒家人', f(n, a + n), '有帳號沒推播', f(a - tok, a + n), '收得到推播', f(tok, a + n), '｜有未加入的教會', share(hit, lambda c: noacct[c]), '一半以上未加入', share(hit, lambda c: len(noacct[c]) >= len(acct[c])))
print('只算同工名單上的', sum(len(noacct[c] & {p['n'] for p in P[c].values()}) for c in noacct))
for lo, hi, nm in [(2, 9, '2–9 人'), (10, 999, '10 人以上')]:
    L = [c for c in hit if lo <= len(M[c]) <= hi]
    x, y = sum(len(acct[c]) for c in L), sum(len(noacct[c]) for c in L)
    print(nm, '教會', len(L), '有帳號', f(x, x + y))

head('找人代：近 30 天、離服事 4 天以上、扣掉 10 分鐘內收回的')
K = [s for s in F['swaps'] if s['c'] in multi and s['kind'] == 'cover' and s['cr'] < CUT and day(s['cr']) >= shift(END, -29) and s['day'] >= shift(day(s['cr']), 4)]
quick = lambda s: s['st'] == 'withdrawn' and s['ut'] - s['cr'] < 600e3
print('扣之前', len(K), '10 分鐘內收回', f(sum(map(quick, K)), len(K)))
K = [s for s in K if not quick(s)]
print(len(K), '教會', len({s['c'] for s in K}), {k: f(v) for k, v in Q(s['st'] for s in K).items()})
