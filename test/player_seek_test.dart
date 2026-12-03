import 'package:flutter_test/flutter_test.dart';
import 'package:vision_player/features/player/domain/player_seek.dart';

void main() {
  test('right and left horizontal drags seek forward and backward', () {
    final forward = horizontalSeekTarget(
      origin: const Duration(seconds: 30),
      dragDistance: 200,
      screenWidth: 400,
      seekIntervalSeconds: 10,
      duration: const Duration(minutes: 2),
    );
    final backward = horizontalSeekTarget(
      origin: const Duration(seconds: 30),
      dragDistance: -200,
      screenWidth: 400,
      seekIntervalSeconds: 10,
      duration: const Duration(minutes: 2),
    );

    expect(forward, const Duration(seconds: 40));
    expect(backward, const Duration(seconds: 20));
  });

  test('horizontal seek targets stay within the media duration', () {
    final atStart = horizontalSeekTarget(
      origin: const Duration(seconds: 2),
      dragDistance: -1000,
      screenWidth: 400,
      seekIntervalSeconds: 10,
      duration: const Duration(seconds: 60),
    );
    final atEnd = horizontalSeekTarget(
      origin: const Duration(seconds: 58),
      dragDistance: 1000,
      screenWidth: 400,
      seekIntervalSeconds: 10,
      duration: const Duration(seconds: 60),
    );

    expect(atStart, Duration.zero);
    expect(atEnd, const Duration(seconds: 60));
  });
}
