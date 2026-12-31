/// What 通知's 新功能 lists (#317). At each release, add an item at the top
/// for what people will notice: a new feature, one moved or renamed, a
/// problem many ran into (docs/firebase-setup.md〈新功能〉). Names are the
/// app's own for the page or action.
library;

import 'day.dart';
import 'whats_new.dart';

/// The next change to 隱私權政策: the day its notice goes up and the day it takes
/// effect, the same as PRIVACY_NEXT in scripts/build-site.mjs. Null: no item
/// here. Kept after the change takes effect, as the item stays listed
/// (docs/firebase-setup.md〈新功能〉).
// Nullable with days in too, so that the list still reads it as maybe unset.
// ignore: unnecessary_nullable_for_final_variable_declarations
final ({Day announced, Day effective})? privacyChange = null;

/// Its item's ID, another for the change after this one. Not an `id: '…',`
/// line: scripts/whats-new.mjs counts it only with [privacyChange] filled in.
const privacyId = 'privacy-europe-notify';

final whatsNewItems = whatsNewList(privacy: privacyChange);

/// The list, with [privacy]'s item if there are days for it.
List<WhatsNew> whatsNewList({({Day announced, Day effective})? privacy}) => [
  if (privacy != null)
    WhatsNew(
      id: privacyId,
      date: privacy.announced,
      // Filled in ahead: no hot update or deploy shows it before the notice.
      waits: true,
      effective: privacy.effective,
      page: '/privacy',
      who: WhatsNewFor.everyone,
      text: const WhatsNewText(
        zhHant: ('隱私權政策', '新版{date}生效：排服事的人通知同工時，看得到誰未開啟通知；在歐洲，先經你同意才統計使用狀況'),
        zhHans: ('隐私政策', '新版{date}生效：排服事的人通知同工时，看得到谁未开启通知；在欧洲，经你同意后才统计使用情况'),
        en: (
          'Privacy policy',
          'New version takes effect {date}: when notifying people, those who arrange serving see who has notifications off; in Europe, we measure usage only if you agree',
        ),
        ja: ('プライバシーポリシー', '{date}から新しい内容になります。奉仕を割り当てる人は、通知するときに、通知をオンにしていない人がわかります。ヨーロッパでは、同意した場合だけ使用状況を測定します'),
        ko: ('개인정보 처리방침', '{date}부터 새 방침이 시행돼요. 봉사를 배정하는 사람은 알릴 때 누가 알림을 켜지 않았는지 볼 수 있어요. 유럽에서는 동의한 경우에만 사용 현황을 측정해요'),
        it: (
          'Informativa sulla privacy',
          'Nuova versione in vigore dal giorno {date}: quando avvisa, chi pianifica i turni vede chi non ha attivato le notifiche; in Europa misuriamo l’utilizzo solo se accetti',
        ),
        de: (
          'Datenschutzerklärung',
          'Neue Fassung ab {date}: Wer den Dienstplan erstellt, sieht beim Informieren, wer Benachrichtigungen nicht eingeschaltet hat; in Europa messen wir die Nutzung nur, wenn du zustimmst',
        ),
        es: (
          'Política de privacidad',
          'Nueva versión a partir del {date}: al avisar, quienes organizan la programación ven quién no tiene activadas las notificaciones; en Europa solo medimos el uso si aceptas',
        ),
        pt: (
          'Política de privacidade',
          'Nova versão a partir de {date}: ao avisar, quem organiza a escala vê quem não tem as notificações ativadas; na Europa, só medimos a utilização se aceitar',
        ),
      ),
    ),
  // Also read on the web and in 1.0.15, which have no widget: hence the version.
  WhatsNew(
    id: 'home-widget',
    date: Day(2026, 12, 29),
    who: WhatsNewFor.everyone,
    text: const WhatsNewText(
      zhHant: ('主畫面小工具', '手機 App 更新到 1.0.16 後，可以在主畫面看接下來的服事'),
      zhHans: ('主屏幕小组件', '手机 App 更新到 1.0.16 后，可以在主屏幕看接下来的服事'),
      en: ('Home Screen widget', 'Update the phone app to 1.0.16 to see when you’re serving next on your Home Screen'),
      ja: ('ホーム画面のウィジェット', 'スマホのアプリを1.0.16に更新すると、これからの奉仕をホーム画面で見られます'),
      ko: ('홈 화면 위젯', '휴대폰 앱을 1.0.16으로 업데이트하면 홈 화면에서 다가오는 봉사를 볼 수 있어요'),
      it: ('Widget', 'Con l’app per telefono 1.0.16, i prossimi turni sono nella schermata Home'),
      de: ('Widget', 'Ab Version 1.0.16 der Handy-App stehen deine nächsten Dienste auf dem Home-Bildschirm'),
      es: ('Widget', 'Con la app del móvil 1.0.16, ves tus próximos servicios en la pantalla de inicio'),
      pt: ('Widget', 'Com a app do telemóvel 1.0.16, ver as próximas escalas no ecrã principal'),
    ),
  ),
  WhatsNew(
    id: 'share-roster-range',
    date: Day(2026, 12, 29),
    who: WhatsNewFor.everyone,
    text: const WhatsNewText(
      zhHant: ('分享服事表', '圖片可以選下次、3 個月、6 個月或自訂日期，點一下就能放大'),
      zhHans: ('分享服事表', '图片可以选下次、3 个月、6 个月或自定义日期，点一下就能放大'),
      en: (
        'Share schedule',
        'Images can cover the next date, 3 months, 6 months or custom dates; tap one to enlarge it',
      ),
      ja: ('奉仕表を共有', '画像の範囲を次回、3か月、6か月、カスタムから選べます。タップで拡大できます'),
      ko: ('봉사표 공유', '이미지에 담을 기간을 다음, 3개월, 6개월, 사용자화 중에서 고를 수 있어요. 탭하면 크게 보여요'),
      it: (
        'Condividi turni',
        'Immagini per il prossimo incontro, 3 mesi, 6 mesi o date a scelta; tocca per ingrandire',
      ),
      de: (
        'Dienstplan teilen',
        'Bilder für das nächste Mal, 3 Monate, 6 Monate oder eigene Daten; zum Vergrößern antippen',
      ),
      es: (
        'Compartir programación',
        'Imágenes de la próxima fecha, 3 meses, 6 meses o fechas a elegir; toca una para ampliarla',
      ),
      pt: ('Partilhar escala', 'Imagens da próxima data, 3 meses, 6 meses ou datas à escolha; tocar para ampliar'),
    ),
  ),
  WhatsNew(
    id: 'service-switcher',
    date: Day(2026, 12, 29),
    who: WhatsNewFor.everyone,
    text: const WhatsNewText(
      zhHant: ('服事表', '聚會名稱排不下時，點上方的名稱就能切換'),
      zhHans: ('服事表', '聚会名称排不下时，点上方的名称就能切换'),
      en: ('Schedule', 'When the service names do not fit, tap the name at the top to switch'),
      ja: ('奉仕表', '集会名が並びきらないときは、上の名前をタップして切り替えます'),
      ko: ('봉사표', '예배 이름이 다 안 들어갈 때는 위쪽 이름을 탭해서 바꿀 수 있어요'),
      it: ('Turni', 'Se i nomi dei culti non ci stanno, tocca quello in alto per cambiare'),
      de: (
        'Dienstplan',
        'Passen die Namen der Gottesdienste nicht nebeneinander, oben auf den Namen tippen und wechseln',
      ),
      es: ('Programación', 'Si los nombres de los cultos no caben, toca el de arriba para cambiar'),
      pt: ('Escala', 'Se os nomes dos cultos não couberem, tocar no nome em cima para mudar'),
    ),
  ),
  WhatsNew(
    id: 'offering-other-day',
    date: Day(2026, 12, 29),
    who: WhatsNewFor.offeringAmounts,
    text: const WhatsNewText(
      zhHant: ('奉獻統計', '以前沒填的奉獻，點「填寫其他日期」就能補'),
      zhHans: ('奉献统计', '以前没填的奉献，点“填写其他日期”就能补'),
      en: ('Offerings', 'Tap “Fill in another date” to add past offerings'),
      ja: ('献金の集計', '「他の日を入力」から過去の献金を入力できます'),
      ko: ('헌금 집계', '‘다른 날짜 입력’에서 지난 헌금을 입력할 수 있어요'),
      it: ('Offerte', 'Con “Compila un’altra data” si aggiungono le offerte passate'),
      de: ('Kollekten', 'Mit „Anderes Datum eintragen“ frühere Kollekten nachtragen'),
      es: ('Ofrendas', 'Con «Anotar otra fecha» puedes añadir ofrendas pasadas'),
      pt: ('Ofertas', 'Em «Preencher outra data», adicionar ofertas passadas'),
    ),
  ),
  WhatsNew(
    id: 'attendance-other-day',
    date: Day(2026, 12, 29),
    who: WhatsNewFor.attendanceStats,
    text: const WhatsNewText(
      zhHant: ('人數統計', '以前沒填的人數，點「填寫其他日期」就能補'),
      zhHans: ('人数统计', '以前没填的人数，点“填写其他日期”就能补'),
      en: ('Attendance', 'Tap “Fill in another date” to add past attendance'),
      ja: ('人数の集計', '「他の日を入力」から過去の人数を入力できます'),
      ko: ('인원 집계', '‘다른 날짜 입력’에서 지난 인원을 입력할 수 있어요'),
      it: ('Presenze', 'Con “Compila un’altra data” si aggiungono le presenze passate'),
      de: ('Anwesenheit', 'Mit „Anderes Datum eintragen“ frühere Zahlen nachtragen'),
      es: ('Asistencia', 'Con «Anotar otra fecha» puedes añadir la asistencia de otros días'),
      pt: ('Presenças', 'Em «Preencher outra data», adicionar presenças passadas'),
    ),
  ),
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
