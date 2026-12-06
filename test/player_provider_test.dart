import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:demixr_app/constants.dart';
import 'package:demixr_app/models/failure/failure.dart';
import 'package:demixr_app/models/failure/no_song_selected.dart';
import 'package:demixr_app/models/unmixed_song.dart';
import 'package:demixr_app/providers/library_provider.dart';
import 'package:demixr_app/providers/player_provider.dart' show PlayerProvider;
import 'package:demixr_app/services/stems_player.dart';
import 'package:demixr_app/services/system_media_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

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
  double getStemVolume(Stem stem) => stem == Stem.vocals ? 0 : 1;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AudioPlayer implements AudioPlayer {
  _AudioPlayer({this.writeGain});

  final Future<void> Function(double)? writeGain;
  double gain = 1;

  @override
  set positionUpdater(PositionUpdater? updater) {}

  @override
  Stream<Duration> get onPositionChanged => const Stream.empty();

  @override
  Stream<PlayerState> get onPlayerStateChanged => const Stream.empty();

  @override
  Future<void> setAudioContext(AudioContext context) async {}

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {}

  @override
  Future<void> setSource(Source source) async {}

  @override
  Future<void> release() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setVolume(double volume) async {
    await writeGain?.call(volume);
    gain = volume;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory storage;
  setUp(() async {
    storage = await Directory.systemTemp.createTemp('demixr-player-test-');
    Hive.init(storage.path);
    await Hive.openBox<dynamic>(BoxesNames.preferences);
  });
  tearDown(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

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

  test(
    'dashboard presets wait for native gains and restore on failure',
    () async {
      final started = Completer<void>();
      final pendingWrite = Completer<void>();
      var failNextWrite = true;
      final audio = {
        for (final stem in Stem.values)
          stem: _AudioPlayer(
            writeGain: stem == Stem.vocals
                ? (gain) async {
                    if (gain == 0.2 && failNextWrite) {
                      failNextWrite = false;
                      started.complete();
                      await pendingWrite.future;
                    }
                  }
                : null,
          ),
      };
      final library = _Library();
      final media = SystemMediaHandler();
      final provider = PlayerProvider(
        library,
        media,
        player: StemsPlayer(createPlayer: (stem) => audio[stem]!),
      );
      addTearDown(library.dispose);
      addTearDown(provider.dispose);

      final reported = <FlutterErrorDetails>[];
      final previousHandler = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = previousHandler);

      library.setCurrentSongIndex(0);
      await provider.seek(Duration.zero);
      final songId = library.songList.single.mixture;
      await media.applyMix(songId, 'original');
      expect(audio[Stem.mixture]!.gain, 1);

      final applying = media.applyMix(songId, 'karaoke');
      final failed = expectLater(applying, throwsStateError);
      await started.future;
      expect(media.mix.value?.selectedPresetId, 'original');
      pendingWrite.completeError(StateError('Native volume write rejected'));
      await failed;
      expect(reported.single.exception, isA<StateError>());
      expect(media.mix.value?.selectedPresetId, 'original');
      expect(audio[Stem.mixture]!.gain, 1);
      expect(audio[Stem.drums]!.gain, 0);

      await media.applyMix(songId, 'karaoke');
      expect(media.mix.value?.selectedPresetId, 'karaoke');
      expect(audio[Stem.mixture]!.gain, 0);
      expect(audio[Stem.vocals]!.gain, 0.2);
      expect(audio[Stem.drums]!.gain, 1);
    },
  );
}
