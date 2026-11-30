import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/event_description.dart';

void main() {
  group('plainDescription', () {
    test('plain text comes back as it is, a < or & in it too', () {
      for (final text in ['1<2，3>2', 'A&B&amp;C', '第一行\n\n第二行  ', 'a <b c', '']) {
        expect(plainDescription(text), text);
      }
    });

    test('a link is the address it opens, not its words', () {
      expect(
        plainDescription('報名：<a href="https://forms.gle/abc">按這裡</a><br>謝謝'),
        '報名：https://forms.gle/abc\n謝謝',
      );
    });

    test("a link's address has its entities read, quoted either way or not at all", () {
      expect(
        plainDescription('<a href="https://x.com/?a=1&amp;b=2" target="_blank">x</a>'),
        'https://x.com/?a=1&b=2',
      );
      expect(plainDescription("<a href='http://x.com'>x</a>"), 'http://x.com');
      expect(plainDescription('<A HREF=https://x.com>x</A>'), 'https://x.com');
    });

    test('a link to anything but a web page keeps its words', () {
      expect(plainDescription('<a href="mailto:a@b.com">寫信給我們</a>'), '寫信給我們');
      expect(plainDescription('<a href="javascript:alert(1)"><b>點</b></a>'), '點');
    });

    test('<br>, and the end of a paragraph, block or list item, start a line', () {
      expect(plainDescription('一<br>二<br/>三<BR />四'), '一\n二\n三\n四');
      expect(plainDescription('<p>一</p><p>二</p>'), '一\n二');
      expect(plainDescription('<div>一</div><div><br></div><div>二</div>'), '一\n\n二');
      expect(plainDescription('<ul><li>詩歌</li><li>禱告</li></ul>'), '詩歌\n禱告');
    });

    test('other tags are left out, entities read', () {
      expect(plainDescription('<b>注意</b>：<i>帶</i><u>聖經</u>'), '注意：帶聖經');
      expect(
        plainDescription('<span>A &amp; B &lt;3&gt; &quot;x&quot; &#39;y&#39; &#x4e2d;&nbsp;!</span>'),
        'A & B <3> "x" \'y\' 中 !',
      );
      expect(plainDescription('<b>&amp;lt;</b>'), '&lt;', reason: 'read once');
      expect(plainDescription('<b>&unknown;</b>'), '&unknown;');
    });

    test("Google's wrapper is left out", () {
      expect(plainDescription('<html-blob>聚會<br>地點：二樓</html-blob>'), '聚會\n地點：二樓');
    });
  });
}
