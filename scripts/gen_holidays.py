#!/usr/bin/env python3
"""Writes app/lib/domain/holiday_data.dart: the holidays 行事曆 shows (#197).

Run it once a year, after Taiwan's 辦公日曆 for the next year is out
(人事行政總處 publishes it around June), and ship the result as any change:

    python3 -m venv /tmp/holidays-venv
    /tmp/holidays-venv/bin/pip install holidays
    /tmp/holidays-venv/bin/python scripts/gen_holidays.py            # this year and the next two
    /tmp/holidays-venv/bin/python scripts/gen_holidays.py 2027 2029  # or the years given

Then `cd app && flutter test test/domain/holidays_test.dart`, whose known
days (2027's 國慶日補假, 贖罪日, Thanksgiving) still hold for the years kept,
and move them on when the years move past them.

Where it comes from (and what the app says it comes from, l10n
holidaySources):
- Taiwan: 中華民國政府行政機關辦公日曆表, by 行政院人事行政總處
  (https://data.gov.tw/dataset/14718), as ruyut/TaiwanCalendar has it in JSON
  (https://github.com/ruyut/TaiwanCalendar, CC BY 4.0). Its days are the
  ones kept, 補假 and all; a year it does not have yet is left out. The other
  languages' names are the Python holidays package's for the same day.
- Every other country: the Python holidays package (MIT,
  https://github.com/vacanza/holidays), public holidays only, the whole
  country (no states).
- The feasts of Leviticus 23: Hebcal (https://www.hebcal.com, CC BY 4.0),
  as Israel keeps them (i=on).

Only this script reads them: the app never fetches holidays.
"""

from __future__ import annotations

import datetime as dt
import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

import holidays

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'app' / 'lib' / 'domain' / 'holiday_data.dart'

# HolidayCountry in app/lib/domain/holidays.dart, in its order.
COUNTRIES = ['TW', 'HK', 'MO', 'CN', 'SG', 'MY', 'US', 'CA', 'JP', 'KR', 'DE', 'GB', 'AU']

# AppLanguage tags (app/lib/core/languages.dart) and the holidays package's
# languages each takes, the first a country has. English is the country's
# own English first (en_GB, en_SG…), then American.
LANGUAGES = {
    'zh-Hant': ['zh_TW', 'zh_HK', 'zh_MO'],
    'zh-Hans': ['zh_CN'],
    'en': [],
    'ja': ['ja'],
    'ko': ['ko'],
    'it': ['it'],
    'de': ['de'],
    'es': ['es'],
    'pt-PT': ['pt_PT', 'pt_MO', 'pt_BR'],
}

TAIWAN_CALENDAR = 'https://raw.githubusercontent.com/ruyut/TaiwanCalendar/master/data/{year}.json'
HEBCAL = (
    'https://www.hebcal.com/hebcal?v=1&cfg=json&maj=on&min=off&mod=off&nx=off&year={year}'
    '&month=x&ss=off&mf=off&c=off&i=on&lg=s'
)


def fetch_json(url: str):
    req = urllib.request.Request(url, headers={'User-Agent': 'holiday-data-generator'})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


def lib_language(country: str, app_language: str) -> str | None:
    cls = holidays.country_holidays(country).__class__
    supported = cls.supported_languages
    if app_language == 'en':
        own = cls.default_language if cls.default_language.startswith('en') else None
        for lang in [own, f'en_{country}', 'en_US']:
            if lang and lang in supported:
                return lang
        return None
    return next((lang for lang in LANGUAGES[app_language] if lang in supported), None)


def zh_observed(name: str) -> str:
    """國慶日（補假） → 國慶日補假: as 人事總處 writes it."""
    return re.sub(r'（(補假|补假)）', r'\1', name)


def country_names(country: str, years: list[int]) -> dict[dt.date, list[dict[str, str]]]:
    """Each day's holidays in [country], each by its names per AppLanguage
    tag, English first. Several on a day are matched across languages by
    the names each has on a day of its own (the package sorts them by name
    in each language)."""
    by_lang = {}
    for app_language in LANGUAGES:
        lang = lib_language(country, app_language)
        if lang is not None:
            by_lang[app_language] = holidays.country_holidays(country, years=years, language=lang)
    en = by_lang['en']
    # English name → each language's, from days with one holiday.
    words: dict[str, dict[str, str]] = {}
    for day in en:
        names = en.get_list(day)
        if len(names) != 1:
            continue
        for app_language, h in by_lang.items():
            other = h.get_list(day)
            if len(other) == 1:
                words.setdefault(names[0], {})[app_language] = other[0]
    days = {}
    for day in sorted(en):
        entries = []
        for name in en.get_list(day):
            names = dict(words.get(name, {'en': name}))
            names['en'] = name
            entries.append(names)
        days[day] = entries
    return days


def observed_names(country: str, years: list[int]) -> dict[dt.date, set[str]]:
    """The English names of each day's holidays kept on that day, not moved to it."""
    lang = lib_language(country, 'en')
    h = holidays.country_holidays(country, years=years, language=lang, observed=False)
    return {day: set(h.get_list(day)) for day in h}


def national(country: str, years: list[int]) -> list[tuple[dt.date, str, bool, dict[str, str]]]:
    """(day, key to join days by, observed, names) for [country]."""
    names = country_names(country, years)
    kept = observed_names(country, years)
    out = []
    for day, entries in names.items():
        for n in entries:
            observed = n['en'] not in kept.get(day, set())
            n = {k: zh_observed(v) if k.startswith('zh') else v for k, v in n.items()}
            out.append((day, n['en'], observed, n))
    return out


# Taiwan's days off the package has under another day's name in the other
# languages (it calls 小年夜 除夕, as the day after): their names, by hand.
TAIWAN_NAMES = {
    '小年夜': {'zh-Hans': '小年夜', 'en': "Day before Chinese New Year's Eve", 'ko': '춘절 전전날'},
}


def taiwan(years: list[int]) -> list[tuple[dt.date, str, bool, dict[str, str]]]:
    """Taiwan's from 人事總處's calendar; the names in other languages from
    the package, for the same day."""
    lib = country_names('TW', years + [years[-1] + 1])
    official = {}
    for year in years:
        try:
            data = fetch_json(TAIWAN_CALENDAR.format(year=year))
        except Exception as e:  # noqa: BLE001: a year not out yet
            print(f'Taiwan {year}: not out yet ({e}), left out', file=sys.stderr)
            continue
        for d in data:
            if d['isHoliday'] and d['description']:
                official[dt.datetime.strptime(d['date'], '%Y%m%d').date()] = d['description']
    # The package's Chinese name of a day off → 人事總處's.
    official_name = {}
    for day, description in official.items():
        for n in lib.get(day, []):
            if description != '補假' and 'zh-Hant' in n:
                official_name[n['zh-Hant']] = description
    out = []
    for day, description in sorted(official.items()):
        entries = lib.get(day, [])
        if len(entries) != 1:
            sys.exit(f'Taiwan {day} {description}: the package has {entries}; match them by hand')
        n = dict(entries[0])
        observed = description == '補假'
        if observed:
            base = re.sub(r'（補假）$', '', n.get('zh-Hant', ''))
            n['zh-Hant'] = official_name.get(base, base) + '補假'
        else:
            n['zh-Hant'] = description
            n.update(TAIWAN_NAMES.get(description, {}))
        n = {k: zh_observed(v) if k.startswith('zh') else v for k, v in n.items()}
        out.append((day, n['zh-Hant'], observed, n))
    # Two days in a row, two names in Chinese, one in another language: the
    # package's for the other day (as 小年夜's was); add it to TAIWAN_NAMES.
    for (a_day, a_name, _, a_names), (b_day, b_name, _, b_names) in zip(out, out[1:]):
        same = [k for k in a_names if k != 'zh-Hant' and a_names[k] == b_names.get(k)]
        if b_day == a_day + dt.timedelta(days=1) and a_name != b_name and same:
            sys.exit(f'Taiwan {a_day} {a_name} and {b_day} {b_name}: one name in {same}; add to TAIWAN_NAMES')
    return out


def spans(days):
    """Days in a row with the same holiday as one (春節 over three days)."""
    out = []
    for day, key, observed, names in sorted(days, key=lambda x: (x[1], x[0])):
        last = out[-1] if out else None
        if last and last['key'] == key and last['names'] == names and last['last'] + dt.timedelta(days=1) == day:
            last['last'] = day
        else:
            out.append({'key': key, 'first': day, 'last': day, 'observed': observed, 'names': names})
    return sorted(out, key=lambda s: (s['first'], s['last']))


def feasts(years: list[int]):
    """The seven feasts of Leviticus 23, by the day (daytime) each is kept
    on in Israel; each begins at sunset the evening before."""
    out = []
    for year in years:
        items = fetch_json(HEBCAL.format(year=year))['items']
        on = {}
        for i in items:
            title = re.sub(r'^Rosh Hashana \d+$', 'Rosh Hashana', i['title'])
            on.setdefault(title, dt.date.fromisoformat(i['date'][:10]))
        day = dt.timedelta(days=1)
        pesach = on['Pesach I']
        sukkot = on['Sukkot I']
        out += [
            ('passover', on['Erev Pesach'], on['Erev Pesach']),
            ('unleavenedBread', pesach, pesach + 6 * day),
            # Not on Hebcal's list: 尼散月 16 日, the day after Passover's
            # first (Lev 23:11 "the morrow after the sabbath" read as 15 Nisan).
            ('firstFruits', pesach + day, pesach + day),
            ('pentecost', on['Shavuot'], on['Shavuot']),
            ('trumpets', on['Rosh Hashana'], on['Rosh Hashana']),
            ('atonement', on['Yom Kippur'], on['Yom Kippur']),
            ('tabernacles', sukkot, sukkot + 6 * day),
        ]
        assert on['Pesach VII'] == pesach + 6 * day and on['Sukkot VII (Hoshana Raba)'] == sukkot + 6 * day
    return sorted(out, key=lambda f: f[1])


def dart_string(s: str) -> str:
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$') + "'"


def main():
    args = [int(a) for a in sys.argv[1:]]
    first = args[0] if args else dt.date.today().year
    last = args[1] if len(args) > 1 else first + 2
    years = list(range(first, last + 1))

    lines = [
        '// GENERATED, do not edit by hand: scripts/gen_holidays.py, once a year.',
        '//',
        f'// {first}–{last}. Taiwan: 行政院人事行政總處 中華民國政府行政機關辦公日曆表',
        '// (https://data.gov.tw/dataset/14718), from ruyut/TaiwanCalendar (CC BY 4.0). Other',
        '// countries: the Python holidays package (MIT, https://github.com/vacanza/holidays),',
        f'// version {holidays.__version__}. Feasts: Hebcal (https://www.hebcal.com, CC BY 4.0), as Israel keeps them.',
        '',
        '/// Each country\'s holidays (HolidayCountry.code): first and last day,',
        '/// whether it is a day off moved from another (補假), and its names by',
        '/// AppLanguage tag. A name missing is English\'s (HolidayNames).',
        'const nationalHolidayData = <String, List<(String, String, bool, Map<String, String>)>>{',
    ]
    for country in COUNTRIES:
        days = taiwan(years) if country == 'TW' else national(country, years)
        days = [d for d in days if d[0].year in years]
        lines.append(f"  '{country}': [")
        for s in spans(days):
            en = s['names'].get('en')
            names = ', '.join(
                f"'{k}': {dart_string(v)}"
                for k, v in s['names'].items()
                if k == 'en' or v != en
            )
            lines.append(
                f"    ('{s['first'].isoformat()}', '{s['last'].isoformat()}', "
                f"{'true' if s['observed'] else 'false'}, {{{names}}}),"
            )
        lines.append('  ],')
    lines += [
        '};',
        '',
        '/// The feasts of Leviticus 23 (Feast.name), on the days (daytime) Israel',
        '/// keeps them: first and last day; each begins at sunset the day before.',
        'const feastData = <(String, String, String)>[',
    ]
    for name, a, b in feasts(years):
        lines.append(f"  ('{name}', '{a.isoformat()}', '{b.isoformat()}'),")
    lines += ['];', '']
    OUT.write_text('\n'.join(lines), encoding='utf-8')
    # As scripts/check.sh app wants it (dart format --set-exit-if-changed).
    subprocess.run(['dart', 'format', str(OUT)], check=True)
    print(f'wrote {OUT.relative_to(ROOT)} for {first}–{last}')


if __name__ == '__main__':
    main()
