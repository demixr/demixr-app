import '../constants.dart';

class MixPreset {
  const MixPreset(this.id, this.name, this.levels, {this.defaultLevel = 1});

  final String id;
  final String name;
  final Map<Stem, double> levels;
  final double defaultLevel;

  static const originals = [
    MixPreset('original', 'Original', {}),
    MixPreset('instrumental', 'Instrumental', {Stem.vocals: 0}),
    MixPreset('karaoke', 'Karaoke', {Stem.vocals: 0.2}),
    MixPreset('vocals', 'Vocals Only', {Stem.vocals: 1}, defaultLevel: 0),
    MixPreset('rhythm', 'Bass & Drums', {
      Stem.bass: 1,
      Stem.drums: 1,
    }, defaultLevel: 0),
  ];

  static const steps = [0, 25, 50, 75, 100];

  bool get isSaved => id.startsWith('saved:');

  double levelFor(Stem stem) => levels[stem] ?? defaultLevel;

  bool matches(Map<Stem, double> mix) => mix.entries.every(
    (entry) => (entry.value - levelFor(entry.key)).abs() < 0.000001,
  );

  static MixPreset saved(String name, Map<Stem, double> levels) =>
      MixPreset('saved:${name.toLowerCase()}', name, Map.unmodifiable(levels));

  static MixPreset? fromStorage(Object? data) {
    if (data is! Map) return null;
    final name = data['name'];
    final levels = data['levels'];
    if (name is! String || name.trim().isEmpty || levels is! Map) return null;
    return saved(name, {
      for (final stem in Stem.values)
        if (levels[stem.value] case final num level
            when stem != Stem.mixture && level.isFinite)
          stem: level.toDouble().clamp(0.0, 1.0),
    });
  }

  Map<String, Object> toStorage() => {
    'name': name,
    'levels': {
      for (final entry in levels.entries) entry.key.value: entry.value,
    },
  };
}

/// A snapshot shared by the Android media session and the CarPlay bridge.
class PlaybackMix {
  const PlaybackMix({
    required this.songId,
    required this.levels,
    required this.presets,
    required this.selectedPresetId,
  });

  final String songId;
  final Map<Stem, double> levels;
  final List<MixPreset> presets;
  final String? selectedPresetId;
}
