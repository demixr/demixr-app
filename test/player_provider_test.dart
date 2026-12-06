import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:demixr_app/models/failure/failure.dart';
import 'package:demixr_app/models/failure/no_song_selected.dart';
import 'package:demixr_app/models/unmixed_song.dart';
import 'package:demixr_app/providers/library_provider.dart';
import 'package:demixr_app/providers/player_provider.dart';
import 'package:demixr_app/services/stems_player.dart';
import 'package:demixr_app/services/system_media_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'system_media_handler_test.dart' show song;

class _Library extends ChangeNotifier implements LibraryProvider {
  @override
  final songList = [song('retry.wav', 'Retry', 'Artist')];

  UnmixedSong? _selected;

  @override
  Iterable<UnmixedSong> get newestFirst => songList;

  @override
  Either<Failure, UnmixedSong> get currentSong =>
      _selected == null ? Left(NoSongSelected()) : Right(_selected!);

  @override
  bool setCurrentSongIndex(int index) {
    _selected = songList[index];
    notifyListeners();
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StemsPlayer implements StemsPlayer {
  int loads = 0;

  @override
  Stream<Duration> get onAudioPositionChanged => const Stream.empty();

  @override
  Stream<void> get onPlayerCompletion => const Stream.empty();

  @override
  Future<void> unload() async {}

  @override
  Future<void> setUrls(UnmixedSong song) async {
    if (++loads == 1) throw StateError('Source temporarily unavailable');
  }

  @override
  Future<bool> resume() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a failed source load can retry the same dashboard media ID', () async {
    final library = _Library();
    final stems = _StemsPlayer();
    final media = SystemMediaHandler();
    final provider = PlayerProvider(library, media, player: stems);
    addTearDown(library.dispose);
    addTearDown(provider.dispose);

    final reported = <FlutterErrorDetails>[];
    final previousHandler = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previousHandler);

    final id = library.songList.single.mixture;
    expect(await media.playSong(id), isFalse);
    expect(reported.single.exception, isA<StateError>());
    expect(media.mediaItem.value, isNull);

    expect(await media.playSong(id), isTrue);
    expect(stems.loads, 2);
    expect(media.mediaItem.value?.id, id);
  });
}
