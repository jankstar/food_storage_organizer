import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/sync_core/hybrid_clock.dart';
import 'package:food_storage_organizer/sync_core/timestamp.dart';

void main() {
  late int now;
  HybridClock clock({Timestamp? last}) =>
      HybridClock(deviceId: 'b', now: () => now, last: last);

  setUp(() => now = 1798216000123);

  test('the text has fixed digits', () {
    expect(clock().next().toString(), '001798216000123:00000:b');
  });

  test('follows the system clock', () {
    final c = clock();
    c.next();
    now += 5;
    expect(c.next(), Timestamp(now, 0, 'b'));
  });

  test('counts within a millisecond and when the clock is set back', () {
    final c = clock();
    final start = now;
    c.next();
    expect(c.next(), Timestamp(start, 1, 'b'));
    now -= 3600000;
    expect(c.next(), Timestamp(start, 2, 'b'));
    now = start + 1;
    expect(c.next(), Timestamp(start + 1, 0, 'b'));
  });

  test('a system time before 1970 does no harm', () {
    now = -5;
    expect(clock().next(), Timestamp(0, 0, 'b'));
  });

  test('never falls behind a received timestamp', () {
    for (final device in ['a', 'c']) {
      final c = clock();
      final received = Timestamp(now + 1000, 7, device);
      c.receive(received);
      final next = c.next();
      expect(next, Timestamp(now + 1000, 8, 'b'));
      expect(next.compareTo(received), greaterThan(0));
    }
    final c = clock()..next();
    c.receive(Timestamp(now - 1, 50, 'a'));
    expect(c.next(), Timestamp(now, 1, 'b'));
  });

  test('continues after the last timestamp of the previous run', () {
    final last = Timestamp(now + 10, 3, 'a');
    expect(clock(last: last).next(), Timestamp(now + 10, 4, 'b'));
  });

  test('borrows a millisecond when the counter is used up', () {
    final c = clock(last: Timestamp(now, Timestamp.maxCounter - 1, 'b'));
    expect(c.next(), Timestamp(now, 99999, 'b'));
    expect(c.next(), Timestamp(now + 1, 0, 'b'));
    expect(c.next(), Timestamp(now + 1, 1, 'b'));
  });

  test('the order of the texts is the order in time', () {
    final sorted = [
      Timestamp(0, 0, 'z'),
      Timestamp(9, 99999, 'z'),
      Timestamp(10, 0, 'a'),
      Timestamp(10, 0, 'b'),
      Timestamp(10, 9, 'a'),
      Timestamp(10, 10, 'a'),
      Timestamp(Timestamp.maxMillis, 0, 'a'),
    ];
    final texts = [for (final t in sorted) '$t'];
    expect(([...texts]..shuffle())..sort(), texts);
    expect(([...sorted]..shuffle())..sort(), sorted);
    expect([for (final t in texts) Timestamp.tryParse(t)], sorted);
  });

  test('malformed texts', () {
    for (final text in [
      '',
      '1:0:a',
      '001798216000123:00000:',
      '001798216000123:0000:a',
      '001798216000123-00000-a',
      ' 001798216000123:00000:a',
      '00179821600012x:00000:a',
    ]) {
      expect(Timestamp.tryParse(text), isNull, reason: text);
    }
    expect(() => Timestamp(-1, 0, 'a'), throwsRangeError);
    expect(() => Timestamp(0, 100000, 'a'), throwsRangeError);
    expect(() => Timestamp(0, 0, ''), throwsArgumentError);
  });
}
