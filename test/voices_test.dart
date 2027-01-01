import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/voices_phone.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a sound takes a free voice, and at most so many of the same are heard at once', () {
    final s = Seats(4);
    expect([for (var i = 0; i < 2; i++) s.take('bow', i * 50, 300, 2)], [0, 1]);
    // a third one: the oldest of them ends, nobody else
    expect(s.take('hit', 110, 300, 3), 2);
    expect(s.take('bow', 120, 300, 2), 0);
    expect(s.take('bow', 130, 300, 2), 1);
    // all four busy: who began first ends
    expect(s.take('coin', 140, 300, 5), 3);
    expect(s.take('star', 150, 300, 1), 2);
    // all over
    expect(s.take('bow', 2000, 300, 2), 0);
  });

  test('one message for each sound, sent at once', () async {
    final sent = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(sounds, (c) async {
      sent.add(c);
      return null;
    });
    final bow = await Voices.load('sfx/bow_release1.wav', 3), hit = await Voices.load('sfx/hit.wav', 3);
    sent.clear();
    final done = [bow.play(0.75), hit.play(1), bow.play(0.75)];
    await Future.wait(done);
    // the second bow in the same moment would only be louder
    expect([for (final c in sent) (c.method, (c.arguments as List)[0], (c.arguments as List)[2])],
        [('play', 'assets/sfx/bow_release1.wav', 0.75), ('play', 'assets/sfx/hit.wav', 1.0)]);
    expect((sent[0].arguments as List)[1], isNot((sent[1].arguments as List)[1]));
  });

  test('every sound is as the phone expects it: 32,000 a second, one channel, 16 bit, 44 bytes before it', () {
    for (final f in Directory('assets/sfx').listSync().whereType<File>().where((f) => f.path.endsWith('.wav'))) {
      final b = ByteData.sublistView(f.readAsBytesSync());
      expect([b.getUint16(22, Endian.little), b.getUint32(24, Endian.little), b.getUint16(34, Endian.little)], [1, 32000, 16], reason: f.path);
      expect(b.getUint32(40, Endian.little), b.lengthInBytes - 44, reason: f.path);
      expect(Voices.lengthOf(b), inInclusiveRange(80, 3000), reason: f.path);
    }
  });
}
