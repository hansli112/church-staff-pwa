#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["xlsxwriter==3.2.9"]
# ///
"""Makes the templates the website's guides offer: landing/downloads/<language>/<guide>.xlsx.

  uv run tools/templates/make.py [out]     # out: landing/downloads by default

Run it after changing a template and commit the files with it; the site's
build only copies them. Only functions Excel and Google Sheets both have, and
no conditional format that reads another sheet (Google Sheets takes none).
Each formula is written with its answer, worked out here, so that previews
that do not calculate (a phone's, LINE's) show it too. People's names are
made up.
"""
import sys
from datetime import date, datetime, time, timedelta
from pathlib import Path

import xlsxwriter
from xlsxwriter.utility import xl_col_to_name as col

WEEKS = 13

TEXT = {
    'zh-Hant': dict(
        date='m/d', month='m"月"', tbd='待定',
        people=dict(isaac='王以撒', grace='陳恩惠', ruth='林路得', joshua='張約書亞', mark='李馬可', lily='黃百合', eileen='吳以琳', sarah='周撒拉', jacob='劉雅各', john='蔡約翰', eli='何以利'),
        roster='服事表', band='敬拜團', counts='次數', lists='名單',
        roster_title='主日崇拜服事表', band_title='敬拜團輪值表', counts_title='每人排了幾次', lists_title='每項服事能排的人',
        roster_help='改第一個日期，後面每列自動加 7 天。點一格選人，選單在「名單」工作表。同一天排了兩項的人會變成橘色。',
        band_help='日期、敬拜主領和司琴跟著「服事表」，在那裡改。其他位置在這裡選人。',
        counts_help='兩張表加在一起算。新同工把名字加在最下面。', counts_missing=' 次服事的人不在下面，請把名字補上',
        lists_help='第 3 列是服事項目，改了名稱，前兩張表的欄位跟著改。名字加在那一欄下面。',
        day='日期', special='特別活動', name='姓名', total='全部',
        duties=['司會', '敬拜主領', '司琴', '音控', '投影', '招待', '鼓', '吉他', '貝斯', '和聲'], specials=['聖餐', '', '', '浸禮'],
        attend='點名表', groups='各組人數', attend_title='喜樂小組點名表', groups_title='各小組出席人數',
        attend_help='有來的選 ✓。改第一個日期，後面每欄自動加 7 天。那週沒聚會，在第 5 列選「沒聚會」，就不算進平均。',
        groups_help='小組長回報後填人數。那週沒聚會就寫「沒聚會」，不算進平均。',
        off='沒聚會', met='有沒有聚會', guests='新朋友（填人數）', week_total='這週人數', average='平均每週', times='來了幾次', rate='出席率', last='最後一次來',
        group='小組', group_names=['喜樂小組', '恩典小組', '以琳小組', '青年小組'], sum='合計', unfilled='還沒填的小組', group_average='平均',
        order='一般主日', order2='聖餐主日', order_title='主日流程表', order_title2='主日流程表（聖餐）',
        order_help='填開始時間和每一段的分鐘，時間會自動算。改順序可以整列剪下再插入。多插入一列，把上一列的時間往下複製。',
        start='開始', planned='預計結束', ends='照表走完', left='和預計差', spare='還有 ', over='超過 ', minutes=' 分鐘',
        cols=['時間', '流程', '分鐘', '負責', '備註'],
        service=[('宣召、開場禱告', 3, '司會 王以撒', '前 5 分鐘請大家入座'), ('敬拜', 25, '敬拜主領 陳恩惠', '4 首，歌詞投影'), ('歡迎新朋友', 3, '司會 王以撒', ''), ('報告', 5, '司會 王以撒', '最多 3 件事'), ('奉獻', 5, '招待 黃百合、吳以琳', '司琴伴奏'), ('讀經', 3, '司會 王以撒', '經文投影'), ('證道', 35, '講員 劉雅各', '無線麥克風'), ('回應詩歌', 5, '敬拜主領 陳恩惠', '1 首'), ('祝福', 2, '牧師', '')],
        communion=[('宣召、開場禱告', 3, '司會 王以撒', ''), ('敬拜', 20, '敬拜主領 陳恩惠', '3 首'), ('報告', 3, '司會 王以撒', ''), ('奉獻', 5, '招待 黃百合、吳以琳', ''), ('讀經', 3, '司會 王以撒', ''), ('證道', 35, '講員 劉雅各', ''), ('聖餐', 15, '牧師、招待', '餅和杯先備好'), ('回應詩歌', 5, '敬拜主領 陳恩惠', ''), ('祝福', 2, '牧師', '')],
        usher='招待檢查表', usher_title='主日招待檢查表', usher_head=['日期', '聚會', '召集人'], usher_cols=['完成', '要做的事', '負責'],
        usher_parts=[
            ('聚會前', ['到齊後分好位置：門口、帶位、收奉獻、數人數', '開燈、開冷氣，看廁所有沒有衛生紙', '排好椅子，後排和靠走道的位子留給晚到的人和帶小孩的家長', '週報、奉獻袋、新朋友資料放到門口', '走道和出入口沒有堆東西', '確認急救箱、AED、滅火器在哪裡', '在門口打招呼，問新朋友要不要帶位']),
            ('聚會中', ['禱告、讀經時請晚到的人在後面稍等，唱詩時再帶進去', '收奉獻，兩個人一起', '在講好的時間數人數，寫在下面', '門口留一個人，看有沒有人需要幫忙']),
            ('散會後', ['在門口送大家，介紹新朋友認識小組長或同年齡的人', '奉獻由兩個人一起交給財務同工', '收週報、排回椅子，撿到的東西放在固定的地方', '把人數告訴負責統計的同工', '關燈、關冷氣、鎖門'])],
        usher_counts=['大堂', '兒童', '其他'], usher_total='合計', usher_count_title='人數',
    ),
    'zh-Hans': dict(
        date='m/d', month='m"月"', tbd='待定',
        people=dict(isaac='王以撒', grace='陈恩惠', ruth='林路得', joshua='张约书亚', mark='李马可', lily='黄百合', eileen='吴以琳', sarah='周撒拉', jacob='刘雅各', john='蔡约翰', eli='何以利'),
        roster='服事表', band='敬拜团', counts='次数', lists='名单',
        roster_title='主日崇拜服事表', band_title='敬拜团轮值表', counts_title='每人排了几次', lists_title='每项服事能排的人',
        roster_help='改第一个日期，后面每行自动加 7 天。点一格选人，选项在「名单」工作表。同一天排了两项的人会变成橙色。',
        band_help='日期、敬拜主领和司琴跟着「服事表」，在那里改。其他位置在这里选人。',
        counts_help='两张表加在一起算。新同工把名字加在最下面。', counts_missing=' 次服事的人不在下面，请把名字补上',
        lists_help='第 3 行是服事项目，改了名称，前两张表的标题跟着改。名字加在那一列下面。',
        day='日期', special='特别活动', name='姓名', total='全部',
        duties=['司会', '敬拜主领', '司琴', '音控', '投影', '招待', '鼓', '吉他', '贝斯', '和声'], specials=['圣餐', '', '', '浸礼'],
        attend='点名表', groups='各组人数', attend_title='喜乐小组点名表', groups_title='各小组出席人数',
        attend_help='有来的选 ✓。改第一个日期，后面每列自动加 7 天。那周没聚会，在第 5 行选「没聚会」，就不算进平均。',
        groups_help='小组长回报后填人数。那周没聚会就写「没聚会」，不算进平均。',
        off='没聚会', met='有没有聚会', guests='新朋友（填人数）', week_total='这周人数', average='平均每周', times='来了几次', rate='出席率', last='最后一次来',
        group='小组', group_names=['喜乐小组', '恩典小组', '以琳小组', '青年小组'], sum='合计', unfilled='还没填的小组', group_average='平均',
        order='一般主日', order2='圣餐主日', order_title='主日流程表', order_title2='主日流程表（圣餐）',
        order_help='填开始时间和每一段的分钟，时间会自动算。改顺序可以整行剪切再插入。多插入一行，把上一行的时间往下复制。',
        start='开始', planned='预计结束', ends='按表走完', left='和预计差', spare='还有 ', over='超过 ', minutes=' 分钟',
        cols=['时间', '流程', '分钟', '负责', '备注'],
        service=[('宣召、开场祷告', 3, '司会 王以撒', '前 5 分钟请大家入座'), ('敬拜', 25, '敬拜主领 陈恩惠', '4 首，歌词投影'), ('欢迎新朋友', 3, '司会 王以撒', ''), ('报告', 5, '司会 王以撒', '最多 3 件事'), ('奉献', 5, '招待 黄百合、吴以琳', '司琴伴奏'), ('读经', 3, '司会 王以撒', '经文投影'), ('证道', 35, '讲员 刘雅各', '无线麦克风'), ('回应诗歌', 5, '敬拜主领 陈恩惠', '1 首'), ('祝福', 2, '牧师', '')],
        communion=[('宣召、开场祷告', 3, '司会 王以撒', ''), ('敬拜', 20, '敬拜主领 陈恩惠', '3 首'), ('报告', 3, '司会 王以撒', ''), ('奉献', 5, '招待 黄百合、吴以琳', ''), ('读经', 3, '司会 王以撒', ''), ('证道', 35, '讲员 刘雅各', ''), ('圣餐', 15, '牧师、招待', '饼和杯先备好'), ('回应诗歌', 5, '敬拜主领 陈恩惠', ''), ('祝福', 2, '牧师', '')],
        usher='招待检查表', usher_title='主日招待检查表', usher_head=['日期', '聚会', '召集人'], usher_cols=['完成', '要做的事', '负责'],
        usher_parts=[
            ('聚会前', ['到齐后分好位置：门口、带位、收奉献、数人数', '开灯、开空调，看洗手间有没有纸巾', '排好椅子，后排和靠走道的座位留给迟到的人和带小孩的家长', '周报、奉献袋、新朋友资料放到门口', '走道和出入口没有堆东西', '确认急救箱、AED、灭火器在哪里', '在门口打招呼，问新朋友要不要带位']),
            ('聚会中', ['祷告、读经时请迟到的人在后面稍等，唱诗时再带进去', '收奉献，两个人一起', '在约好的时间数人数，写在下面', '门口留一个人，看有没有人需要帮忙']),
            ('散会后', ['在门口送大家，介绍新朋友认识小组长或年龄相近的人', '奉献由两个人一起交给财务同工', '收周报、排回椅子，捡到的东西放在固定的地方', '把人数告诉负责统计的同工', '关灯、关空调、锁门'])],
        usher_counts=['大堂', '儿童', '其他'], usher_total='合计', usher_count_title='人数',
    ),
    'en': dict(
        date='mmm d', month='mmm', tbd='TBD',
        people=dict(isaac='Isaac', grace='Grace', ruth='Ruth', joshua='Joshua', mark='Mark', lily='Lily', eileen='Eileen', sarah='Sarah', jacob='Jacob', john='John', eli='Eli'),
        roster='Schedule', band='Worship team', counts='Counts', lists='Volunteers',
        roster_title='Sunday volunteer schedule', band_title='Worship team schedule', counts_title='Times each person serves', lists_title='Who can do each role',
        roster_help='Change the first date and every row after it moves on 7 days. Pick a name in each cell; the names come from the Volunteers sheet. Anyone with two roles on the same day turns orange.',
        band_help='Dates, worship lead and keys come from the Schedule sheet; change them there. Pick names for the other roles here.',
        counts_help='Counts both sheets together. Add new volunteers at the bottom.', counts_missing=' slots are held by people not listed below; add their names',
        lists_help='Row 3 holds the roles. Rename one and the headings on the first two sheets follow. Add names under the role.',
        day='Date', special='Special', name='Name', total='Total',
        duties=['Host', 'Worship lead', 'Keys', 'Sound', 'Slides', 'Welcome team', 'Drums', 'Guitar', 'Bass', 'Vocals'], specials=['Communion', '', '', 'Baptism'],
    ),
}


class Book:
    """A workbook with this language's words and the looks every template shares."""

    def __init__(self, path, title):
        self.book = xlsxwriter.Workbook(path)
        self.book.set_properties({'title': title, 'author': 'marthasit.com', 'created': datetime(2026, 12, 24)})
        self.book.set_calc_mode('auto')
        self.formats = {}

    def f(self, **more):
        key = tuple(sorted(more.items()))
        if key not in self.formats:
            self.formats[key] = self.book.add_format({'font_name': 'Arial', 'font_size': 11, 'valign': 'vcenter', **more})
        return self.formats[key]

    def cell(self, **more):
        return self.f(**{'border': 1, 'border_color': '#C9CDD6', 'align': 'center', **more})

    def head(self, **more):
        return self.cell(**{'bold': True, 'bg_color': '#E3EAF8', 'text_wrap': True, **more})

    def auto(self, **more):
        """A cell that works itself out: grey, not for typing in."""
        return self.cell(**{'bg_color': '#F3F4F6', **more})

    def sheet(self, name, title, help_text, last_col, *, landscape=True):
        s = self.book.add_worksheet(name)
        s.hide_gridlines(2)
        s.set_paper(9)
        if landscape:
            s.set_landscape()
        s.fit_to_pages(1, 1)
        s.set_margins(0.5, 0.5, 0.6, 0.6)
        s.merge_range(0, 0, 0, last_col, title, self.f(bold=True, font_size=16))
        s.set_row(0, 30)
        s.merge_range(1, 0, 1, last_col, help_text, self.f(font_size=10, font_color='#5B6170', text_wrap=True))
        s.set_row(1, 32)
        return s


def ref(sheet, cells):
    return f"'{sheet}'!{cells}"


def dates(book, sheet, first, places, fmt, **cell):
    """[first] typed at the first of [places], each after it 7 days on from the one before."""
    for i, (r, c, before) in enumerate(places):
        day = first + timedelta(days=7 * i)
        if i == 0:
            sheet.write_datetime(r, c, datetime.combine(day, time()), book.cell(num_format=fmt, bold=True, **cell))
        else:
            sheet.write_formula(r, c, f'={before}+7', book.auto(num_format=fmt, bold=True, **cell), serial(day))
    return [first + timedelta(days=7 * i) for i in range(len(places))]


def serial(day):
    return (day - date(1899, 12, 30)).days


def roster(path, t):
    b = Book(path, t['roster_title'])
    p, tbd = t['people'], t['tbd']
    first_row, last_row = 4, 4 + WEEKS - 1  # rows 5 to 17
    list_size = 30  # names from row 5, after "to be decided" in row 4

    who = {  # by role, in t['duties']' order
        0: 'isaac grace jacob', 1: 'grace isaac', 2: 'ruth sarah', 3: 'joshua eli', 4: 'mark jacob sarah',
        5: 'lily eileen ruth john', 6: 'eli joshua', 7: 'john mark', 8: 'jacob', 9: 'sarah lily eileen ruth',
    }
    # Week by week: host, lead, keys, sound, slides, welcome x2 | drums, guitar, bass, vocals x2.
    # In the fourth, Sarah has both keys and slides, to show the orange.
    main = ['isaac grace ruth joshua mark lily eileen', 'grace isaac sarah joshua jacob ruth john',
            'jacob grace ruth eli mark ? -', 'isaac grace sarah joshua sarah lily eileen']
    band = ['eli john jacob sarah -', 'eli mark - lily eileen', 'joshua john - sarah lily', 'eli mark jacob ruth -']
    named = lambda key: {'?': tbd, '-': ''}.get(key) if key in '?-' else p[key]
    main = [[named(k) for k in w.split()] for w in main] + [[''] * 7 for _ in range(WEEKS - 4)]
    band = [[named(k) for k in w.split()] for w in band] + [[''] * 5 for _ in range(WEEKS - 4)]

    s = b.sheet(t['roster'], t['roster_title'], t['roster_help'], 8)
    w = b.sheet(t['band'], t['band_title'], t['band_help'], 7)
    c = b.sheet(t['counts'], t['counts_title'], t['counts_help'], 5, landscape=False)
    l = b.sheet(t['lists'], t['lists_title'], t['lists_help'], 9)

    # The lists.
    for i, duty in enumerate(t['duties']):
        l.write(2, i, duty, b.head())
        names = [tbd] + [p[k] for k in who[i].split()]
        for r in range(list_size + 1):
            l.write(3 + r, i, names[r] if r < len(names) else '', b.cell(**({'font_color': '#5B6170'} if r == 0 else {})))
    l.set_column(0, 9, 13)
    l.freeze_panes(3, 0)

    def heading(sheet, c0, duty, c1=None):
        at, fmt = ref(t['lists'], f'{col(duty)}$3'), b.head()
        formula = f'=IF({at}="","",{at})'
        if c1:
            sheet.merge_range(3, c0, 3, c1, '', fmt)
        sheet.write_formula(3, c0, formula, fmt, t['duties'][duty])

    def pick(sheet, c0, duty):
        letter = col(duty)
        sheet.data_validation(first_row, c0, last_row, c0, {
            'validate': 'list', 'source': f"={ref(t['lists'], f'${letter}$4:${letter}${4 + list_size}')}", 'error_type': 'warning',
        })

    for sheet, last in ((s, 8), (w, 7)):
        sheet.set_row(2, 6)
        sheet.set_row(3, 24)
        for r in range(first_row, last_row + 1):
            sheet.set_row(r, 24)
        sheet.write(3, 0, t['day'], b.head())
        sheet.set_column(0, 0, 10)
        sheet.set_column(1, last, 13)
        sheet.freeze_panes(4, 1)
        sheet.print_area(0, 0, last_row, last)

    days = dates(b, s, date(2027, 1, 3), [(first_row + i, 0, f'A{first_row + i}') for i in range(WEEKS)], t['date'])
    for i in range(5):
        heading(s, 1 + i, i)
        pick(s, 1 + i, i)
    heading(s, 6, 5, 7)
    pick(s, 6, 5)
    pick(s, 7, 5)
    s.write(3, 8, t['special'], b.head())
    heading(w, 1, 1)
    heading(w, 2, 2)
    for i in range(3):
        heading(w, 3 + i, 6 + i)
        pick(w, 3 + i, 6 + i)
    heading(w, 6, 9, 7)
    pick(w, 6, 9)
    pick(w, 7, 9)

    copy = lambda sheet, cell: (lambda at: f'=IF({at}="","",{at})')(ref(sheet, cell))
    for i in range(WEEKS):
        r = first_row + i
        for k, name in enumerate(main[i]):
            s.write(r, 1 + k, name, b.cell())
        s.write(r, 8, t['specials'][i] if i < len(t['specials']) else '', b.cell())
        w.write_formula(r, 0, f"={ref(t['roster'], f'A{r + 1}')}", b.auto(num_format=t['date'], bold=True), serial(days[i]))
        w.write_formula(r, 1, copy(t['roster'], f'C{r + 1}'), b.auto(), main[i][1])
        w.write_formula(r, 2, copy(t['roster'], f'D{r + 1}'), b.auto(), main[i][2])
        for k, name in enumerate(band[i]):
            w.write(r, 3 + k, name, b.cell())
        # The other sheet's names that day, out of sight, so that a person on both turns orange on both.
        for k in range(5):
            s.write_formula(r, 10 + k, copy(t['band'], f'{col(3 + k)}{r + 1}'), None, band[i][k])
        for k, at in enumerate((1, 4, 5, 6, 7)):
            w.write_formula(r, 9 + k, copy(t['roster'], f'{col(at)}{r + 1}'), None, main[i][at - 1])
    s.set_column(9, 14, 13, None, {'hidden': True})
    w.set_column(8, 13, 13, None, {'hidden': True})
    orange = b.book.add_format({'bg_color': '#FFD9A8', 'font_color': '#7A3E00', 'bold': True})
    for sheet, last in ((s, 'O'), (w, 'N')):
        sheet.conditional_format(first_row, 1, last_row, 7, {
            'type': 'formula', 'criteria': f'=AND(B5<>"",B5<>"{tbd}",COUNTIF($B5:${last}5,B5)>1)', 'format': orange,
        })

    # How many times each person serves, by month.
    grids = [(t['roster'], f'$B$5:$H${last_row + 1}', main), (t['band'], f'$D$5:$H${last_row + 1}', band)]
    on = ref(t['roster'], f'$A$5:$A${last_row + 1}')
    c.write(3, 0, t['name'], b.head())
    c.write(3, 1, t['total'], b.head())
    months = [date(2027, 1 + m, 1) for m in range(4)]
    for m, month in enumerate(months):
        source = ref(t['roster'], '$A$5')
        formula = f'=DATE(YEAR({source}),MONTH({source}),1)' if m == 0 else f'=EDATE({col(1 + m)}4,1)'
        c.write_formula(3, 2 + m, formula, b.head(num_format=t['month']), serial(month))
    last_name = 204  # 200 names
    names = list(p.values())
    for r in range(4, last_name):
        name = names[r - 4] if r - 4 < len(names) else ''
        c.write(r, 0, name, b.cell(align='left', indent=1))
        served = [days[i] for i in range(WEEKS) for _, _, grid in grids for cell in grid[i] if name and cell == name]
        total = '+'.join(f'COUNTIF({ref(sheet, cells)},$A{r + 1})' for sheet, cells, _ in grids)
        c.write_formula(r, 1, f'=IF($A{r + 1}="","",{total})', b.auto(bold=True), len(served) if name else '')
        for m, month in enumerate(months):
            at = col(2 + m)
            count = '+'.join(f'SUMPRODUCT(({on}>={at}$4)*({on}<EDATE({at}$4,1))*({ref(sheet, cells)}=$A{r + 1}))' for sheet, cells, _ in grids)
            c.write_formula(r, 2 + m, f'=IF($A{r + 1}="","",{count})', b.auto(num_format='0;-0;""'), sum(d.month == month.month for d in served) if name else '')
    slots = '+'.join(f'SUMPRODUCT(({ref(sheet, cells)}<>"")*({ref(sheet, cells)}<>"{tbd}"))' for sheet, cells, _ in grids)
    missing = f'{slots}-SUM($B$5:$B${last_name})'
    c.merge_range(2, 0, 2, 5, '', b.f(bold=True, font_color='#B3261E'))
    c.write_formula(2, 0, f'=IF({missing}>0,({missing})&"{t["counts_missing"]}","")', b.f(bold=True, font_color='#B3261E'), '')
    c.set_column(0, 0, 20)
    c.set_column(1, 5, 11)
    c.freeze_panes(4, 0)
    # As many pages as it takes, the headings on each: on one, 200 names are too small to read.
    c.print_area(0, 0, last_name - 1, 5)
    c.fit_to_pages(1, 0)
    c.repeat_rows(3)
    b.book.close()


def attendance(path, t):
    b = Book(path, t['attend_title'])
    p = t['people']
    size = 20
    top, bottom = 6, 6 + size - 1  # spreadsheet rows 6 to 25
    guests, total = bottom + 1, bottom + 2
    end = 1 + WEEKS  # the column after the last week
    s = b.sheet(t['attend'], t['attend_title'], t['attend_help'], end + 2)
    g = b.sheet(t['groups'], t['groups_title'], t['groups_help'], end)
    weeks = [col(1 + i) for i in range(WEEKS)]
    first, last = weeks[0], weeks[-1]

    came = {'isaac': '1111', 'grace': '1101', 'ruth': '1011', 'joshua': '0111', 'mark': '1111', 'lily': '1000', 'eileen': '1110', 'jacob': '0101'}
    off_week, held = 2, [0, 1, 3, 4]  # the third week they did not meet
    marks = {k: {held[i] for i, x in enumerate(v) if x == '1'} for k, v in came.items()}
    visitors = {1: 2, 4: 1}
    totals = {i: sum(i in m for m in marks.values()) + visitors.get(i, 0) for i in held}

    days = dates(b, s, date(2027, 1, 8), [(3, 1 + i, f'{col(i)}4') for i in range(WEEKS)], t['date'])
    s.write(3, 0, t['name'], b.head())
    s.write(4, 0, t['met'], b.head(font_size=10, bold=False))
    for i, label in enumerate((t['times'], t['rate'], t['last'])):
        s.merge_range(3, end + i, 4, end + i, label, b.head())
    for i in range(WEEKS):
        s.write(4, 1 + i, t['off'] if i == off_week else '', b.cell(font_size=9))
    s.data_validation(4, 1, 4, WEEKS, {'validate': 'list', 'source': [t['off']]})
    s.data_validation(top - 1, 1, bottom - 1, WEEKS, {'validate': 'list', 'source': ['✓']})
    s.data_validation(guests - 1, 1, guests - 1, WEEKS, {'validate': 'integer', 'criteria': '>=', 'value': 0})
    keys = list(came)
    for r in range(top, bottom + 1):
        k = keys[r - top] if r - top < len(keys) else None
        s.write(r - 1, 0, p[k] if k else '', b.cell(align='left', indent=1))
        for i in range(WEEKS):
            s.write(r - 1, 1 + i, '✓' if k and i in marks[k] else '', b.cell())
        row = f'${first}{r}:${last}{r}'
        met = f'COUNT(${first}${total}:${last}${total})'
        n = len(marks[k]) if k else 0
        s.write_formula(r - 1, end, f'=IF($A{r}="","",COUNTIF({row},"✓"))', b.auto(), n if k else '')
        s.write_formula(r - 1, end + 1, f'=IF(OR($A{r}="",{met}=0),"",{col(end)}{r}/{met})', b.auto(num_format='0%'), n / len(held) if k else '')
        s.write_formula(r - 1, end + 2, f'=IF(COUNTIF({row},"✓")=0,"",SUMPRODUCT(MAX(({row}="✓")*${first}$4:${last}$4)))', b.auto(num_format=t['date']), serial(days[max(marks[k])]) if k else '')
    s.write(guests - 1, 0, t['guests'], b.cell(align='left', indent=1))
    s.write(total - 1, 0, t['week_total'], b.head(align='left', indent=1))
    for i, c in enumerate(weeks):
        s.write(guests - 1, 1 + i, visitors.get(i, ''), b.cell())
        n = f'COUNTIF({c}{top}:{c}{bottom},"✓")+SUM({c}{guests})'
        s.write_formula(total - 1, 1 + i, f'=IF(OR({c}5="{t["off"]}",{n}=0),"",{n})', b.auto(bold=True), totals.get(i, ''))
    s.write(guests - 1, end, '', b.cell())
    s.write(guests - 1, end + 1, '', b.cell())
    s.write(guests - 1, end + 2, '', b.cell())
    s.merge_range(total - 1, end, total - 1, end + 1, t['average'], b.head())
    week_totals = f'{first}{total}:{last}{total}'
    average = sum(totals.values()) / len(held)
    s.write_formula(total - 1, end + 2, f'=IF(COUNT({week_totals})=0,"",AVERAGE({week_totals}))', b.auto(bold=True, num_format='0.0'), average)
    s.set_column(0, 0, 18)
    s.set_column(1, WEEKS, 7.5)
    s.set_column(end, end + 1, 9)
    s.set_column(end + 2, end + 2, 11)
    s.set_row(2, 6)
    s.freeze_panes(5, 1)

    # Every group's numbers, a week a column.
    dates(b, g, date(2027, 1, 8), [(3, 1 + i, f'{col(i)}4') for i in range(WEEKS)], t['date'])
    g.write(3, 0, t['group'], b.head())
    g.write(3, end, t['group_average'], b.head())
    numbers = [[8, 7, t['off'], 7, 6], [12, 11, 12, 13, 12], [6, 8, 7, 7, ''], [15, 14, 16, 15, 17]]
    size, top = 15, 5
    bottom = top + size - 1
    for r in range(top, bottom + 1):
        i = r - top
        g.write(r - 1, 0, t['group_names'][i] if i < 4 else '', b.cell(align='left', indent=1))
        mine = numbers[i] if i < 4 else []
        for k in range(WEEKS):
            g.write(r - 1, 1 + k, mine[k] if k < len(mine) else '', b.cell())
        row = f'{first}{r}:{last}{r}'
        counted = [x for x in mine if isinstance(x, int)]
        g.write_formula(r - 1, end, f'=IF(COUNT({row})=0,"",AVERAGE({row}))', b.auto(num_format='0.0'), sum(counted) / len(counted) if counted else '')
    g.write(bottom, 0, t['sum'], b.head(align='left', indent=1))
    g.write(bottom + 1, 0, t['unfilled'], b.head(align='left', indent=1, bold=False))
    sums = []
    for i, c in enumerate(weeks):
        cells = f'{c}{top}:{c}{bottom}'
        filled = [n[i] for n in numbers if i < len(n) and n[i] != '']
        if filled:
            sums.append(sum(x for x in filled if isinstance(x, int)))
        g.write_formula(bottom, 1 + i, f'=IF(COUNT({cells})=0,"",SUM({cells}))', b.auto(bold=True), sums[i] if filled else '')
        g.write_formula(bottom + 1, 1 + i, f'=IF(COUNT({cells})=0,"",COUNTA($A${top}:$A${bottom})-COUNTA({cells}))', b.auto(), 4 - len(filled) if filled else '')
    row = f'{first}{bottom + 1}:{last}{bottom + 1}'
    g.write_formula(bottom, end, f'=IF(COUNT({row})=0,"",AVERAGE({row}))', b.auto(bold=True, num_format='0.0'), sum(sums) / len(sums))
    g.write(bottom + 1, end, '', b.auto())
    g.set_column(0, 0, 18)
    g.set_column(1, WEEKS, 8)
    g.set_column(end, end, 9)
    g.set_row(2, 6)
    g.freeze_panes(4, 1)
    b.book.close()


def order(path, t):
    b = Book(path, t['order_title'])
    rows = 18
    for name, title, parts in ((t['order'], t['order_title'], t['service']), (t['order2'], t['order_title2'], t['communion'])):
        s = b.sheet(name, title, t['order_help'], 4, landscape=False)
        clock = lambda minutes: minutes / 1440
        start, planned, length = 600, 690, sum(m for _, m, _, _ in parts)
        s.write(2, 0, t['start'], b.head())
        s.write_number(2, 1, clock(start), b.cell(num_format='h:mm', bold=True))
        s.write(3, 0, t['planned'], b.head())
        s.write_number(3, 1, clock(planned), b.cell(num_format='h:mm', bold=True))
        s.merge_range(2, 2, 2, 3, t['ends'], b.head())
        s.merge_range(3, 2, 3, 3, t['left'], b.head())
        top, bottom = 7, 7 + rows - 1
        parts_sum = f'C{top - 1}:C{bottom + 1}'
        s.write_formula(2, 4, f'=IF(B3="","",B3+SUM({parts_sum})/1440)', b.auto(num_format='h:mm', bold=True), clock(start + length))
        # Within a day of the start, for one that goes past midnight.
        d = f'(MOD(ROUND((B4-B3)*1440,0),1440)-ROUND(SUM({parts_sum}),0))'
        unset = 'OR(B3="",B4="")'
        spare = planned - start - length
        words = f"{t['spare']}{spare}{t['minutes']}" if spare >= 0 else f"{t['over']}{-spare}{t['minutes']}"
        s.write_formula(3, 4, f'=IF({unset},"",IF({d}>=0,"{t["spare"]}"&{d}&"{t["minutes"]}","{t["over"]}"&-{d}&"{t["minutes"]}"))', b.auto(bold=True), words)
        s.conditional_format(3, 4, 3, 4, {'type': 'formula', 'criteria': f'=AND(NOT({unset}),{d}<0)', 'format': b.book.add_format({'bg_color': '#FFD9A8', 'font_color': '#7A3E00'})})
        for i, label in enumerate(t['cols']):
            s.write(5, i, label, b.head())
        # A row's time adds up everything above it by position, so rows can be cut and put elsewhere.
        at = start
        for r in range(top, bottom + 1):
            part = parts[r - top] if r - top < len(parts) else ('', '', '', '')
            s.write_formula(r - 1, 0, f'=IF(OR(C{r}="",$B$3=""),"",$B$3+SUM(C$6:INDEX(C:C,ROW()-1))/1440)', b.auto(num_format='h:mm', bold=True), clock(at) if part[1] else '')
            at += part[1] or 0
            for i, value in enumerate(part):
                s.write(r - 1, 1 + i, value, b.cell(**({} if i == 1 else {'align': 'left', 'indent': 1, 'text_wrap': True})))
            s.set_row(r - 1, 26)
        s.data_validation(top - 1, 2, bottom - 1, 2, {'validate': 'decimal', 'criteria': '>=', 'value': 0})
        s.set_column(0, 0, 11)
        s.set_column(1, 1, 22)
        s.set_column(2, 2, 8)
        s.set_column(3, 4, 25)
        s.set_row(4, 8)
        s.freeze_panes(6, 0)
    b.book.close()


def usher(path, t):
    b = Book(path, t['usher_title'])
    s = b.book.add_worksheet(t['usher'])
    s.hide_gridlines(2)
    s.set_paper(9)
    s.fit_to_pages(1, 1)
    s.set_margins(0.6, 0.6, 0.6, 0.6)
    s.merge_range(0, 0, 0, 2, t['usher_title'], b.f(bold=True, font_size=18))
    s.set_row(0, 34)
    s.merge_range(1, 0, 1, 2, '　　　　　　'.join(f'{x}：' for x in t['usher_head']), b.f())
    s.set_row(1, 26)
    r = 2
    for part, items in t['usher_parts']:
        s.write(r, 0, t['usher_cols'][0], b.head(font_size=10))
        s.write(r, 1, part, b.head(align='left', indent=1, font_size=13))
        s.write(r, 2, t['usher_cols'][2], b.head(font_size=10))
        s.set_row(r, 26)
        for item in items:
            r += 1
            s.write(r, 0, '☐', b.cell(font_size=14))
            s.write(r, 1, item, b.cell(align='left', indent=1, text_wrap=True))
            s.write(r, 2, '', b.cell())
            s.set_row(r, 28)
        r += 1
    s.write(r, 0, '', b.head())
    s.write(r, 1, t['usher_count_title'], b.head(align='left', indent=1, font_size=13))
    s.write(r, 2, '', b.head())
    s.set_row(r, 26)
    first = r + 2
    for label in t['usher_counts']:
        r += 1
        s.merge_range(r, 0, r, 1, label, b.cell(align='left', indent=1))
        s.write(r, 2, '', b.cell())
        s.set_row(r, 24)
    r += 1
    s.merge_range(r, 0, r, 1, t['usher_total'], b.head(align='left', indent=1))
    cells = f'C{first}:C{r}'
    s.write_formula(r, 2, f'=IF(COUNT({cells})=0,"",SUM({cells}))', b.auto(bold=True), '')
    s.set_row(r, 24)
    s.set_column(0, 0, 7)
    s.set_column(1, 1, 66)
    s.set_column(2, 2, 16)
    b.book.close()


TEMPLATES = {'church-serving-schedule': roster, 'small-group-attendance': attendance, 'sunday-service-order': order, 'usher-checklist': usher}


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / 'landing' / 'downloads'
    for language, words in TEXT.items():
        (out / language).mkdir(parents=True, exist_ok=True)
        for name, make in TEMPLATES.items():
            if name == 'church-serving-schedule' or language != 'en':
                make(str(out / language / f'{name}.xlsx'), words)


if __name__ == '__main__':
    main()
