import 'package:vision_player/features/library/domain/media_item.dart';

class TrimRouteArguments {
  const TrimRouteArguments({required this.media, this.asGif = false});

  final MediaItem media;
  final bool asGif;
}
