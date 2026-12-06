import 'package:audioplayers/audioplayers.dart';
import 'package:audio_session/audio_session.dart' as system_audio;
import 'package:demixr_app/models/unmixed_song.dart';

import '../constants.dart';

class StemGainRecoveryFailure implements Exception {
  const StemGainRecoveryFailure(this.writeError, this.restoreError);

  final Object writeError;
  final Object restoreError;

  @override
  String toString() =>
      'Could not apply stem levels ($writeError) or restore them ($restoreError)';
}

class StemsPlayer {
  StemsPlayer({AudioPlayer Function(Stem)? createPlayer})
    : _createPlayer = createPlayer ?? ((_) => AudioPlayer());

  final AudioPlayer Function(Stem) _createPlayer;

  /// Players, created lazily per stem and reused across songs so the
  /// position/completion streams stay stable. [setUrls] picks which ones are
  /// active for the current song.
  final _players = <Stem, AudioPlayer>{};

  /// The stems present in the current song (excludes the mixture).
  List<Stem> _activeStems = const [];
  final _volumes = <Stem, double>{};
  final _lastAudibleVolumes = <Stem, double>{};

  /// All stems play simultaneously, so the players must NOT request exclusive
  /// audio focus on Android (the default) — otherwise each one steals focus
  /// from the others and they all get paused. iOS has one shared audio session
  /// per app, so its normal playback category still lets our players mix while
  /// allowing Demixr to own the system Now Playing controls.
  static final AudioContext _audioContext = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.music,
      usageType: AndroidUsageType.media,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
  );

  /// Returns the [AudioPlayer] for [stem], creating and configuring it on
  /// first use. Lazy creation keeps the player robust to the set of stems a
  /// song actually has (4 or 6) without pre-allocating every possible player.
  AudioPlayer _player(Stem stem) => _players.putIfAbsent(stem, () {
    final player = _createPlayer(stem)
      ..setAudioContext(_audioContext)
      ..setReleaseMode(ReleaseMode.stop);
    // Only the reference stem supplies position, even with the UI hidden.
    player.positionUpdater = stem == Stem.vocals
        ? TimerPositionUpdater(
            getPosition: player.getCurrentPosition,
            interval: const Duration(milliseconds: 100),
          )
        : null;
    return player;
  });

  AudioPlayer get _referencePlayer => _player(Stem.vocals);

  Stream<Duration> get onAudioPositionChanged =>
      _referencePlayer.onPositionChanged;

  Stream<void> get onPlayerCompletion => _referencePlayer.onPlayerStateChanged
      .where((state) => state == PlayerState.completed);

  /// The players in use for the current song, including the original mix.
  Iterable<AudioPlayer> get _activePlayers =>
      [Stem.mixture, ..._activeStems].map(_player);

  Future<void> setUrls(UnmixedSong song) async {
    final stems = song.stems;
    final levels = {
      for (final stem in stems)
        stem: _volumes[stem] ?? (stem == Stem.vocals ? 0.0 : 1.0),
    };
    await Future.wait([
      _player(Stem.mixture).setSource(DeviceFileSource(song.mixture)),
      for (final stem in stems)
        _player(stem).setSource(DeviceFileSource(song.getStem(stem))),
    ]);
    await _writeGains(_gainsFor(stems, levels));
    _activeStems = stems;
    _rememberLevels(levels);
  }

  Future<void> pause() =>
      Future.wait(_activePlayers.map((player) => player.pause()));

  Future<bool> resume() async {
    final session = await system_audio.AudioSession.instance;
    if (!await session.setActive(true)) return false;
    await Future.wait(_activePlayers.map((player) => player.resume()));
    return true;
  }

  Future<void> unload() async {
    _activeStems = const [];
    await Future.wait(_players.values.map((player) => player.release()));
  }

  Future<void> seek(Duration position) =>
      Future.wait(_activePlayers.map((player) => player.seek(position)));

  double getStemVolume(Stem stem) => _volumes[stem] ?? 0;

  double toggledVolume(Stem stem) =>
      getStemVolume(stem) == 0 ? (_lastAudibleVolumes[stem] ?? 1) : 0;

  Future<void> setStemVolumes(Map<Stem, double> levels) async {
    final normalized = levels.map(
      (stem, volume) => MapEntry(stem, volume.clamp(0.0, 1.0)),
    );
    final previous = _gainsFor(_activeStems, _volumes);
    final target = _gainsFor(_activeStems, {..._volumes, ...normalized});
    final changed = Map.of(target)
      ..removeWhere((stem, gain) => previous[stem] == gain);

    try {
      await _writeGains(changed);
    } catch (writeError) {
      try {
        await _writeGains(previous);
      } catch (restoreError) {
        throw StemGainRecoveryFailure(writeError, restoreError);
      }
      rethrow;
    }
    _rememberLevels(normalized);
  }

  Map<Stem, double> _gainsFor(List<Stem> stems, Map<Stem, double> levels) {
    final useOriginal = stems.every((stem) => levels[stem] == 1);
    return {
      Stem.mixture: useOriginal ? 1 : 0,
      for (final stem in stems) stem: useOriginal ? 0 : levels[stem]!,
    };
  }

  Future<void> _writeGains(Map<Stem, double> gains) async {
    // Silence the old signal path before enabling the new one.
    final entries = gains.entries;
    await Future.wait([
      for (final entry in entries)
        if (entry.value == 0) _player(entry.key).setVolume(0),
    ]);
    await Future.wait([
      for (final entry in entries)
        if (entry.value != 0) _player(entry.key).setVolume(entry.value),
    ]);
  }

  void _rememberLevels(Map<Stem, double> levels) {
    _volumes.addAll(levels);
    for (final entry in levels.entries) {
      if (entry.value > 0) _lastAudibleVolumes[entry.key] = entry.value;
    }
  }
}
