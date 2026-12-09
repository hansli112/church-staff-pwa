import 'models.dart';

/// A sourced link shows today's content when it has it; otherwise (not
/// fetched yet, failed, old) the link as the admin set it. Never old content.
({String title, String body, String url})? shownChurchLink(
  ChurchLink link,
  LinkContent? content,
  DateTime now,
  ChurchTimeZone timeZone,
) {
  if (link.source == null) return (title: link.title, body: link.body, url: link.url);
  final fetched = content?.fetchedAt;
  final url = content?.link;
  final today = timeZone.today(now).key;
  final fresh =
      content != null &&
      content.source == link.source &&
      content.error == null &&
      content.date == today &&
      content.title.isNotEmpty &&
      url != null &&
      ChurchLink.validUrl(url) &&
      // The server's clock: a phone a little slow must not hide it.
      fetched != null &&
      timeZone.today(fetched).key == today;
  // Nothing fresh to show (not fetched yet, or it failed): the link as set.
  if (!fresh) return (title: link.title, body: link.body, url: link.url);
  return (title: content.title, body: content.body, url: url);
}

/// `HH:MM` of [minute] after midnight.
String fetchTimeLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
