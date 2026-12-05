enum PlayerDoubleTapAction { playPause, seekBackward, seekForward }

PlayerDoubleTapAction doubleTapActionForPosition({
  required double tapX,
  required double screenWidth,
}) {
  if (screenWidth <= 0) return PlayerDoubleTapAction.playPause;
  if (tapX < screenWidth / 3) return PlayerDoubleTapAction.seekBackward;
  if (tapX > screenWidth * 2 / 3) return PlayerDoubleTapAction.seekForward;
  return PlayerDoubleTapAction.playPause;
}

Duration horizontalSeekTarget({
  required Duration origin,
  required double dragDistance,
  required double screenWidth,
  required int seekIntervalSeconds,
  required Duration duration,
}) {
  if (duration <= Duration.zero) return Duration.zero;
  final boundedOrigin = origin.inMilliseconds
      .clamp(0, duration.inMilliseconds)
      .toInt();
  if (screenWidth <= 0 || seekIntervalSeconds <= 0) {
    return Duration(milliseconds: boundedOrigin);
  }
  final offsetMs = (dragDistance / screenWidth * seekIntervalSeconds * 2 * 1000)
      .round();
  final targetMs = (boundedOrigin + offsetMs)
      .clamp(0, duration.inMilliseconds)
      .toInt();
  return Duration(milliseconds: targetMs);
}
