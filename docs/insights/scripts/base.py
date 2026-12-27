"""讀 RAW_DIR 的原始資料，算出共用的集合。日期都是 UTC+8 的 YYYY-MM-DD，統計到 END 那天結束。"""
import collections, datetime as dt, json, os

RAW = os.environ['RAW_DIR']
END = os.environ['END']
TZ = dt.timezone(dt.timedelta(hours=8))
HOUR, DAY = 3600e3, 86400e3
dd = collections.defaultdict


def shift(day, n):
    return (dt.date.fromisoformat(day) + dt.timedelta(n)).isoformat()


def day(ms):
    return dt.datetime.fromtimestamp(ms / 1000, TZ).strftime('%Y-%m-%d')


def monday(d):
    return shift(d, -dt.date.fromisoformat(d).weekday())


def start_ms(d):
    return dt.datetime.fromisoformat(d + 'T00:00:00+08:00').timestamp() * 1000


CUT = start_ms(shift(END, 1))  # 不含


def ga(name):
    for r in json.load(open(f'{RAW}/{name}.json')).get('rows', []):
        yield [v['value'] for v in r['dimensionValues']], int(r['metricValues'][0]['value'])


def iso(x):
    return f'{x[:4]}-{x[4:6]}-{x[6:]}'


F = json.load(open(f'{RAW}/firestore.json'))
U = {u['id']: u for u in F['users']}
own = {u for u in U if U[u]['own']}
C = {c['id']: c for c in F['churches'] if c['status'] == 'active' and not c['skip'] and c['by'] not in own and c['at'] < CUT}
excluded = sum(c['skip'] or c['by'] in own for c in F['churches'])

M, P, R = dd(dict), dd(dict), dd(list)
for m in F['members']:
    if m['c'] in C and m['at'] < CUT:
        M[m['c']][m['u']] = m
for p in F['pending']:
    if p['c'] in C and p['at'] < CUT:
        P[p['c']][p['id']] = p
for r in F['rosters']:  # 聚會的服事表；活動的沒有 type，取消的不算
    if r['c'] in C and r['type'] and not r['cancel'] and r['ct'] < CUT:
        R[r['c']].append(r)
multi = {c for c in C if len(M[c]) >= 2}
solo = set(C) - multi
born = {c: day(C[c]['at']) for c in C}

G = dd(lambda: dd(dict))  # 教會 → 事件 → 日 → 次數
for (c, e, d), n in ga('ga_events'):
    if c in C:
        G[c][e][iso(d)] = n

BY_PERSON = {'app', 'plan', 'import', 'swap'}
edit_days = dd(set)  # 教會 → 有人改服事表的日子
for c in C:
    edit_days[c] = set(G[c]['roster_edit']) | set(G[c]['roster_import']) | {day(r['up']) for r in R[c] if r['up'] and r['up'] < CUT and r['via'] in BY_PERSON}


def edited(c, a, b):
    return any(a <= d <= b for d in edit_days[c])


def second(c):
    """第二位成員加入的時間；沒有是 None。"""
    j = sorted(m['at'] for m in M[c].values())
    return j[1] if len(j) > 1 else None


def placed_days(c, before=CUT):
    return {r['day'] for r in R[c] if r['any'] and r['ct'] < before}


def by_month(c, before=CUT):
    return collections.Counter(d[:7] for d in placed_days(c, before))


def month_done(c, before=CUT):
    """同一個月有 4 天以上排了人。"""
    return max(by_month(c, before).values(), default=0) >= 4


def within(c, days):
    return min(CUT, C[c]['at'] + days * DAY)


def activated(c, days=14):
    s, b = second(c), within(c, days)
    return bool(s and s < b and month_done(c, b))


# 接下來排到的人：教會 → 有帳號的 uid、沒有帳號也沒有家人代收的姓名
acct, noacct = dd(set), dd(set)
for c in multi:
    for r in R[c]:
        if r['day'] > END and not r['no']:
            for n, i in r['p']:
                if i in M[c]:
                    acct[c].add(i)
                elif i in P[c]:
                    if not set(P[c][i]['heard']) & set(M[c]):
                        noacct[c].add(P[c][i]['n'])
                elif n not in {m['n'] for m in M[c].values()}:
                    noacct[c].add(n)

N = [n for n in F['notifications'] if n['c'] in C and n['at'] and n['at'] < CUT and n['u'] in M[n['c']]]


def seen(n):
    """上限：他看過的最新一則不早於這一則。"""
    return (U.get(n['u'], {}).get('seenAt', {}).get(n['c']) or 0) >= n['at']


def plain(m):
    """沒有身分的一般同工：不是管理員、行政、牧者，也不負責任何東西。"""
    return not m['admin'] and not m['groups'] and not m['lead']


def scheduler(m):
    """能改服事表的：管理員、行政、牧者、聚會或服事項目負責人。"""
    return m['admin'] or bool(set(m['groups']) & {'roster-editors', 'pastors'}) or m['sched'] > 0


ACT = dd(dict)  # 週一 → uid → 紀錄；12/14 那週才開始每人都記
for a in F['activity']:
    if a['w'] >= '2026-12-14':
        ACT[a['w']][a['u']] = a
