"""算 10 個指標，在 metrics.csv 寫一列；同一個日期重跑就蓋掉那列。"""
import csv, sys
from base import *

FEW = 5  # 分子或剩下的少於 5，就不寫


def cell(num, den):
    if den < FEW * 2 or num < FEW or den - num < FEW:
        return ['<5', '', '']
    return [num, den, round(100 * num / den, 1)]


def metrics():
    out = {}
    # 各取 8 週份的新教會：現在每週只新增二十幾間，只取 4 週會少到不能寫
    new = [c for c in C if shift(END, -69) <= born[c] <= shift(END, -14)]
    out['first_schedule'] = sum(bool(placed_days(c, within(c, 14))) for c in new), len(new)
    out['activated'] = sum(activated(c) for c in new), len(new)
    old = [c for c in C if shift(END, -85) <= born[c] <= shift(END, -30)]
    out['kept_day15_30'] = sum(edited(c, shift(born[c], 15), shift(born[c], 30)) for c in old), len(old)

    this, last = END[:7], shift(END[:7] + '-01', -1)[:7]
    base = [c for c in C if by_month(c)[last] >= 2]
    out['next_month'] = sum(by_month(c)[this] >= 2 for c in base), len(base)
    out['multi_editing_28d'] = sum(edited(c, shift(END, -27), END) for c in multi), len(multi)

    a, n = sum(map(len, acct.values())), sum(map(len, noacct.values()))
    out['placed_joined'] = a, a + n
    out['placed_push'] = sum(U.get(u, {}).get('tok', 0) > 0 for s in acct.values() for u in s), a + n

    # 通知只留 30 天，太早的日期補算不出來
    if F['at'] - start_ms(shift(END, -29)) > 31 * DAY:
        out['notice_seen'] = None
    else:
        got = dd(bool)
        for x in N:
            if x['k'] == 'rosterChange' and shift(END, -29) <= day(x['at']) <= shift(END, -7):
                got[x['u'], x['c']] |= seen(x)
        out['notice_seen'] = sum(got.values()), len(got)

    week = monday(shift(END, -6))  # 最近一個完整的週一到週日
    people = {(m['u'], c) for c in multi for m in M[c].values() if m['at'] < start_ms(week)}
    out['member_opened_week'] = (sum(bool(ACT[week].get(u, {}).get('opened')) for u, _ in people), len(people)) if ACT[week] else None

    ask = [s for s in F['swaps'] if s['c'] in multi and s['kind'] == 'cover' and s['cr'] < CUT and shift(END, -29) <= day(s['cr'])
           and s['day'] >= shift(day(s['cr']), 4) and not (s['st'] == 'withdrawn' and s['ut'] - s['cr'] < 10 * 60e3)]
    out['cover_taken'] = sum(s['st'] == 'taken' for s in ask), len(ask)
    return out


if __name__ == '__main__':
    m = metrics()
    head = ['date', 'churches', 'multi'] + [f'{k}_{x}' for k in m for x in ('n', 'of', 'pct')]
    row = [END, len(C), len(multi)] + [x for v in m.values() for x in (cell(*v) if v else ['', '', ''])]
    path = sys.argv[1]
    rows = {}
    if os.path.exists(path):
        old = list(csv.reader(open(path)))
        if old and old[0] != head:
            sys.exit('metrics.csv 的欄位和現在的指標不同，先處理舊檔')
        rows = {r[0]: r for r in old[1:]}
    rows[END] = [str(x) for x in row]
    with open(path + '.tmp', 'w', newline='') as f:
        csv.writer(f, lineterminator='\n').writerows([head] + [rows[d] for d in sorted(rows)])
    os.replace(path + '.tmp', path)
    for k, v in m.items():
        print(k, *(cell(*v) if v else ['算不出來']))
