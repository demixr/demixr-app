import 'dart:io';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:rxdart/rxdart.dart';

import '../constants.dart';
import '../models/mix_preset.dart';
import '../models/unmixed_song.dart';

class SystemMediaHandler extends BaseAudioHandler {
  static const libraryId = 'library';
  static const _folderPrefix = '$libraryId/';
  static const _maxBrowseChildren = 40;
  static const _libraryFolder = MediaItem(
    id: libraryId,
    title: 'Library',
    playable: false,
  );

  final _libraryChanged = BehaviorSubject<Map<String, dynamic>>.seeded(
    const {},
  );
  List<MediaItem> _library = const [];
  final _browseFolders =
      <String, ({MediaItem item, List<MediaItem> children})>{};

  List<MediaItem> get library => _library;
  Stream<void> get libraryChanges => _libraryChanged.stream;

  final _mix = BehaviorSubject<PlaybackMix?>.seeded(null);
  ValueStream<PlaybackMix?> get mix => _mix.stream;
  Stem? _androidStem;
  List<MediaControl> _mixControls = const [];

  static const _applyMixAction = 'demixr.applyMix';
  static const _selectStemAction = 'demixr.selectStem';
  static const _setLevelAction = 'demixr.setMixLevel';

  Future<void> Function(String id, {String? songId})? _applyMix;
  Future<void> Function(String songId, Stem stem, int percent)? _setMixLevel;

  late final Future<void> Function() _play;
  late final Future<void> Function() _pause;
  late final Future<void> Function() _stop;
  late final Future<void> Function(Duration position) _seek;
  late final Future<void> Function() _next;
  late final Future<void> Function() _previous;
  late final Future<bool> Function(String id) _playSong;

  void attach({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function(Duration position) seek,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<bool> Function(String id) playSong,
    Future<void> Function(String id, {String? songId})? applyMix,
    Future<void> Function(String songId, Stem stem, int percent)? setMixLevel,
  }) {
    _play = play;
    _pause = pause;
    _stop = stop;
    _seek = seek;
    _next = next;
    _previous = previous;
    _playSong = playSong;
    _applyMix = applyMix;
    _setMixLevel = setMixLevel;
  }

  MediaItem _mediaItemFor(UnmixedSong song) {
    final coverPath = song.coverPath;
    return MediaItem(
      id: song.mixture,
      title: song.title,
      artist: song.artists.join(', '),
      album: 'Demixr · ${song.modelName}',
      duration: song.duration,
      artUri: coverPath != null && File(coverPath).existsSync()
          ? Uri.file(coverPath)
          : null,
    );
  }

  void publishLibrary(Iterable<UnmixedSong> songs) {
    _library = List.unmodifiable(songs.map(_mediaItemFor));
    _browseFolders.clear();
    _buildBrowseFolder(_libraryFolder, 0, _library.length);
    _libraryChanged.add(const {});
  }

  void _buildBrowseFolder(MediaItem folder, int start, int end) {
    final count = end - start;
    if (count <= _maxBrowseChildren) {
      _browseFolders[folder.id] = (
        item: folder,
        children: List.unmodifiable(_library.getRange(start, end)),
      );
      return;
    }

    // Car hosts limit the rows on each screen and do not fetch later pages.
    var groupSize = _maxBrowseChildren;
    while (count > groupSize * _maxBrowseChildren) {
      groupSize *= _maxBrowseChildren;
    }
    final children = <MediaItem>[];
    for (var first = start; first < end; first += groupSize) {
      final last = min(first + groupSize, end);
      final child = MediaItem(
        id: '$_folderPrefix$first/$groupSize',
        title: 'Songs ${first + 1}–$last',
        playable: false,
      );
      children.add(child);
      _buildBrowseFolder(child, first, last);
    }
    _browseFolders[folder.id] = (
      item: folder,
      children: List.unmodifiable(children),
    );
  }

  void publishSong(UnmixedSong? song) {
    mediaItem.add(song == null ? null : _mediaItemFor(song));
  }

  Future<void> prepareToPlay({
    required Duration position,
    required Duration bufferedPosition,
  }) async {
    if (!Platform.isAndroid || playbackState.value.playing) return;

    // audio_service promotes the media service when it receives playing=true.
    // Android 15+ needs that before a headless player can obtain audio focus.
    publishState(
      ready: true,
      playing: true,
      position: position,
      bufferedPosition: bufferedPosition,
      buffering: true,
    );
    await Future<void>.delayed(Duration.zero);
  }

  void publishState({
    required bool ready,
    required bool playing,
    required Duration position,
    required Duration bufferedPosition,
    bool buffering = false,
  }) {
    playbackState.add(
      playbackState.value.copyWith(
        controls: ready
            ? [
                MediaControl.skipToPrevious,
                playing ? MediaControl.pause : MediaControl.play,
                MediaControl.skipToNext,
                if (Platform.isAndroid) ..._mixControls,
              ]
            : const [],
        systemActions: {
          MediaAction.playFromMediaId,
          MediaAction.playFromSearch,
          if (ready) MediaAction.seek,
        },
        androidCompactActionIndices: ready ? const [0, 1, 2] : const [],
        processingState: buffering
            ? AudioProcessingState.buffering
            : ready
            ? AudioProcessingState.ready
            : AudioProcessingState.idle,
        playing: playing,
        updatePosition: position,
        bufferedPosition: bufferedPosition,
        speed: 1,
      ),
    );
  }

  void publishMix(PlaybackMix? updated) {
    if (mix.value?.songId != updated?.songId) _androidStem = null;
    if (Platform.isAndroid) _mixControls = _buildMixControls(updated);
    _mix.add(updated);
  }

  List<MediaControl> _buildMixControls(PlaybackMix? current) {
    if (current == null || current.levels.isEmpty) return const [];

    final stems = current.levels.keys.toList();
    final stemIndex = stems.indexOf(_androidStem ?? stems.first);
    final stem = stems[stemIndex < 0 ? 0 : stemIndex];
    final nextStem = stems[(stemIndex + 1) % stems.length];
    final level = (current.levels[stem]! * 100).round();
    final nextLevel = MixPreset.steps.firstWhere(
      (step) => step > level,
      orElse: () => MixPreset.steps.first,
    );
    final index = current.presets.indexWhere(
      (preset) => preset.id == current.selectedPresetId,
    );
    // Karaoke already has a dedicated button.
    final next = current.presets
        .skip(index + 1)
        .followedBy(current.presets)
        .firstWhere((preset) => preset.id != 'karaoke');
    final karaoke = current.presets.firstWhere(
      (preset) => preset.id == 'karaoke',
    );
    return [
      _presetControl(
        current.songId,
        karaoke,
        karaoke.name,
        '$_applyMixAction.shortcut',
        'drawable/ic_mix_karaoke',
      ),
      _presetControl(
        current.songId,
        next,
        'Apply ${next.name}',
        '$_applyMixAction.next',
        'drawable/ic_mix_stems',
      ),
      MediaControl.custom(
        androidIcon: 'drawable/ic_mix_select_stem',
        label: 'Select ${nextStem.name} stem',
        name: _selectStemAction,
        extras: {'song': current.songId, 'stem': nextStem.value},
      ),
      MediaControl.custom(
        androidIcon: 'drawable/ic_mix_level',
        label: '${stem.name} $level% → $nextLevel%',
        name: _setLevelAction,
        extras: {
          'song': current.songId,
          'stem': stem.value,
          'level': nextLevel,
        },
      ),
    ];
  }

  MediaControl _presetControl(
    String songId,
    MixPreset preset,
    String label,
    String action,
    String icon,
  ) => MediaControl.custom(
    androidIcon: icon,
    label: label,
    name: action,
    extras: {'song': songId, 'preset': preset.id},
  );

  Future<void> applyMix(String songId, String presetId) async {
    if (mix.value?.songId == songId) {
      await _applyMix?.call(presetId, songId: songId);
    }
  }

  Future<void> setMixLevel(String songId, String stemId, int percent) async {
    final current = mix.value;
    if (current == null || current.songId != songId) return;
    final stem = current.levels.keys
        .where((stem) => stem.value == stemId)
        .firstOrNull;
    if (stem != null && MixPreset.steps.contains(percent)) {
      await _setMixLevel?.call(songId, stem, percent);
    }
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    final songId = extras?['song'];
    if (songId is! String || songId != mix.value?.songId) return null;
    switch (name) {
      case '$_applyMixAction.shortcut' || '$_applyMixAction.next':
        if (extras?['preset'] case final String preset) {
          await applyMix(songId, preset);
        }
      case _selectStemAction:
        _androidStem = mix.value!.levels.keys
            .where((stem) => stem.value == extras?['stem'])
            .firstOrNull;
        if (Platform.isAndroid) _mixControls = _buildMixControls(mix.value);
        final current = playbackState.value;
        publishState(
          ready: current.processingState != AudioProcessingState.idle,
          buffering: current.processingState == AudioProcessingState.buffering,
          playing: current.playing,
          position: current.position,
          bufferedPosition: current.bufferedPosition,
        );
      case _setLevelAction:
        if ((extras?['stem'], extras?['level']) case (
          final String stem,
          final int level,
        )) {
          await setMixLevel(songId, stem, level);
        }
    }
    return null;
  }

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async => switch (parentMediaId) {
    AudioService.browsableRootId => const [_libraryFolder],
    _ => _browseFolders[parentMediaId]?.children ?? const [],
  };

  @override
  ValueStream<Map<String, dynamic>> subscribeToChildren(String parentMediaId) =>
      parentMediaId == libraryId || parentMediaId.startsWith(_folderPrefix)
      ? _libraryChanged
      : super.subscribeToChildren(parentMediaId);

  @override
  Future<MediaItem?> getMediaItem(String mediaId) async =>
      (mediaId == libraryId ? _libraryFolder : _browseFolders[mediaId]?.item) ??
      _library.where((item) => item.id == mediaId).firstOrNull;

  @override
  Future<List<MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final terms = query.trim().toLowerCase().split(RegExp(r'\s+'));
    return _library.where((item) {
      final text = '${item.title} ${item.artist ?? ''}'.toLowerCase();
      return terms.every(text.contains);
    }).toList();
  }

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    if (query.trim().isEmpty) {
      await play();
      return;
    }
    final match = (await search(query, extras)).firstOrNull;
    if (match != null) await playFromMediaId(match.id);
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    await playSong(mediaId);
  }

  Future<bool> playSong(String mediaId) => _playSong(mediaId);

  @override
  Future<void> play() async {
    if (mediaItem.value == null) {
      final first = _library.firstOrNull;
      if (first != null) await playSong(first.id);
    } else {
      await _play();
    }
  }

  @override
  Future<void> pause() => _pause();

  @override
  Future<void> stop() => _stop();

  @override
  Future<void> seek(Duration position) => _seek(position);

  @override
  Future<void> skipToNext() => _next();

  @override
  Future<void> skipToPrevious() => _previous();
}
