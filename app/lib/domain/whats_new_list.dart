/// What 通知's 新功能 lists (#317). At each release, add an item at the top
/// for what people will notice: a new feature, one moved or renamed, a
/// problem many ran into (docs/firebase-setup.md〈新功能〉). Names are the
/// app's own for the page or action.
library;

import 'day.dart';
import 'whats_new.dart';

final whatsNewItems = <WhatsNew>[
  WhatsNew(
    id: 'share-roster',
    date: Day(2026, 12, 27),
    who: WhatsNewFor.everyone,
    text: const WhatsNewText(
      zhHant: ('分享服事表', '可以分享圖片、文字或表格'),
      zhHans: ('分享服事表', '可以分享图片、文字或表格'),
      en: ('Share schedule', 'Share it as an image, text or a table'),
      ja: ('奉仕表を共有', '画像、テキスト、表で共有できます'),
      ko: ('봉사표 공유', '이미지, 텍스트, 표로 공유할 수 있어요'),
      it: ('Condividi turni', 'Si possono condividere come immagine, testo o tabella'),
      de: ('Dienstplan teilen', 'Als Bild, Text oder Tabelle'),
      es: ('Compartir programación', 'Compártela como imagen, texto o tabla'),
      pt: ('Partilhar escala', 'Partilhar como imagem, texto ou tabela'),
    ),
  ),
  WhatsNew(
    id: 'offering-per-service',
    date: Day(2026, 12, 27),
    who: WhatsNewFor.offeringSwitch,
    text: const WhatsNewText(
      zhHant: ('奉獻統計', '每個聚會可以分開開關'),
      zhHans: ('奉献统计', '每个聚会可以分开开关'),
      en: ('Offerings', 'Turn it on or off for each service'),
      ja: ('献金の集計', '集会ごとにオンとオフを切り替えられます'),
      ko: ('헌금 집계', '예배마다 따로 켜고 끌 수 있어요'),
      it: ('Offerte', 'Si attivano e disattivano per ogni culto'),
      de: ('Kollekten', 'Für jeden Gottesdienst einzeln ein- und ausschalten'),
      es: ('Ofrendas', 'Actívalas o desactívalas en cada culto'),
      pt: ('Ofertas', 'Ativar ou desativar em cada culto'),
    ),
  ),
  WhatsNew(
    id: 'attendance-charts',
    date: Day(2026, 12, 26),
    who: WhatsNewFor.attendanceStats,
    text: const WhatsNewText(
      zhHant: ('人數統計', '多了圖表，看得到平均每次人數'),
      zhHans: ('人数统计', '新增图表，可以看平均每次人数'),
      en: ('Attendance', 'New charts show the average per meeting'),
      ja: ('人数の集計', 'グラフで1回の平均を見られます'),
      ko: ('인원 집계', '차트에서 회당 평균을 볼 수 있어요'),
      it: ('Presenze', 'Nuovi grafici con la media per incontro'),
      de: ('Anwesenheit', 'Neue Diagramme mit dem Durchschnitt pro Treffen'),
      es: ('Asistencia', 'Nuevos gráficos con la media por reunión'),
      pt: ('Presenças', 'Novos gráficos com a média por reunião'),
    ),
  ),
  WhatsNew(
    id: 'import-files',
    date: Day(2026, 12, 25),
    who: WhatsNewFor.rosterImport,
    text: const WhatsNewText(
      zhHant: ('匯入服事表', '可以匯入 PDF、Word、Excel'),
      zhHans: ('导入服事表', '可以导入 PDF、Word、Excel'),
      en: ('Import schedule', 'Import from PDF, Word and Excel files'),
      ja: ('奉仕表の読み込み', 'PDF、Word、Excelを読み込めます'),
      ko: ('봉사표 가져오기', 'PDF, Word, Excel 파일을 가져올 수 있어요'),
      it: ('Importa turni', 'Si possono importare file PDF, Word ed Excel'),
      de: ('Dienstplan importieren', 'Auch aus PDF, Word und Excel'),
      es: ('Importar programación', 'Importa archivos PDF, Word y Excel'),
      pt: ('Importar escala', 'Importar ficheiros PDF, Word e Excel'),
    ),
  ),
  WhatsNew(
    id: 'unavailable-still-can',
    date: Day(2026, 12, 24),
    who: WhatsNewFor.everyone,
    text: const WhatsNewText(
      zhHant: ('不能服事的日子', '那天還能做的服事，可以勾起來'),
      zhHans: ('不能服事的日子', '那天还能做的服事，可以勾选'),
      en: ("Days I can't serve", 'Tick the roles you can still do that day'),
      ja: ('奉仕できない日', 'その日でもできる奉仕を選べます'),
      ko: ('봉사할 수 없는 날', '그날도 할 수 있는 봉사를 체크할 수 있어요'),
      it: ('Giorni in cui non posso', 'Si può segnare cosa si può ancora fare quel giorno'),
      de: ('Tage, an denen ich nicht kann', 'Hake an, welche Dienste an dem Tag noch gehen'),
      es: ('Días en que no puedo servir', 'Marca las funciones que aún puedes hacer ese día'),
      pt: ('Dias em que não posso servir', 'Assinalar o que ainda é possível fazer nesse dia'),
    ),
  ),
  WhatsNew(
    id: 'phone-calendar',
    date: Day(2026, 12, 21),
    who: WhatsNewFor.everyone,
    text: const WhatsNewText(
      zhHant: ('服事加到手機日曆', '在手機的日曆就看得到自己的服事'),
      zhHans: ('服事加到手机日历', '在手机的日历就能看到自己的服事'),
      en: ('Add my serving to my calendar', "See your serving in your phone's calendar"),
      ja: ('奉仕をカレンダーに追加', 'スマホのカレンダーで自分の奉仕を確認できます'),
      ko: ('봉사를 휴대폰 캘린더에 추가', '휴대폰 캘린더에서 내 봉사를 볼 수 있어요'),
      it: ('Aggiungi i miei turni al calendario', 'I tuoi turni si vedono nel calendario del telefono'),
      de: ('Meine Dienste in den Kalender', 'Deine Dienste im Kalender deines Handys'),
      es: ('Añadir mis servicios al calendario', 'Ve tus servicios en el calendario del teléfono'),
      pt: ('Adicionar o meu serviço ao calendário', 'Ver o próprio serviço no calendário do telemóvel'),
    ),
  ),
];
