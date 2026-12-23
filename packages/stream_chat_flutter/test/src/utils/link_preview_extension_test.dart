import 'package:flutter_test/flutter_test.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

String _mapped(String link) => Uri.parse(link).youtubeLiveAsWatch.toString();

void main() {
  group('a YouTube live link for the preview request', () {
    test('becomes the watch form', () {
      expect(
        _mapped('https://www.youtube.com/live/abc_123-X'),
        'https://www.youtube.com/watch?v=abc_123-X',
      );
    });

    test('loses its share parameter', () {
      expect(
        _mapped('https://www.youtube.com/live/abc_123-X?si=token'),
        'https://www.youtube.com/watch?v=abc_123-X',
      );
    });

    test('is mapped without www, on the mobile host and with a capital host',
        () {
      const watch = 'watch?v=abc';
      expect(_mapped('https://youtube.com/live/abc'), endsWith(watch));
      expect(_mapped('https://m.youtube.com/live/abc'), endsWith(watch));
      expect(_mapped('Https://WWW.YouTube.com/live/abc'), endsWith(watch));
    });

    test('a watch link, a short link and a channel page stay as they are', () {
      for (final link in [
        'https://www.youtube.com/watch?v=abc',
        'https://youtu.be/abc?si=token',
        'https://www.youtube.com/live',
        'https://www.youtube.com/@someone/live',
        'https://www.youtube.com/shorts/abc',
      ]) {
        expect(_mapped(link), link);
      }
    });

    test('another site with the same path stays as it is', () {
      const link = 'https://example.com/live/abc';
      expect(_mapped(link), link);
    });
  });

  group('a message about to be sent', () {
    test('carries a link card when one is attached', () {
      final message = Message(
        text: 'https://example.com',
        attachments: [
          Attachment(
            type: AttachmentType.urlPreview,
            ogScrapeUrl: 'https://example.com',
          ),
        ],
      );

      expect(message.carriesLinkPreview, isTrue);
    });

    test('carries none when the card had not loaded', () {
      expect(Message(text: 'https://example.com').carriesLinkPreview, isFalse);
    });

    test('carries none with only a photo attached', () {
      final message = Message(
        attachments: [Attachment(type: AttachmentType.image)],
      );

      expect(message.carriesLinkPreview, isFalse);
    });
  });
}
