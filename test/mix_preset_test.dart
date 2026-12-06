import 'package:demixr_app/constants.dart';
import 'package:demixr_app/models/mix_preset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('built-in mixes define levels for both four and six stem songs', () {
    final presets = {for (final p in MixPreset.originals) p.id: p};

    expect(presets['original']!.levelFor(Stem.vocals), 1);
    expect(presets['instrumental']!.levelFor(Stem.vocals), 0);
    expect(presets['karaoke']!.levelFor(Stem.vocals), 0.2);
    expect(presets['karaoke']!.levelFor(Stem.piano), 1);
    expect(presets['vocals']!.levelFor(Stem.guitar), 0);
    expect(presets['rhythm']!.levelFor(Stem.bass), 1);
    expect(presets['rhythm']!.levelFor(Stem.drums), 1);
    expect(presets['rhythm']!.levelFor(Stem.piano), 0);
  });

  test('a saved mix round-trips exact levels and defaults extra stems', () {
    final preset = MixPreset.saved('Practice', {
      Stem.vocals: 0.17,
      Stem.bass: 0,
    });
    final restored = MixPreset.fromStorage(preset.toStorage())!;

    expect(restored.id, 'saved:practice');
    expect(restored.levelFor(Stem.vocals), 0.17);
    expect(restored.levelFor(Stem.bass), 0);
    expect(restored.levelFor(Stem.guitar), 1);
    expect(restored.matches({Stem.vocals: 0.17, Stem.bass: 0}), isTrue);
    expect(restored.matches({Stem.vocals: 0.16, Stem.bass: 0}), isFalse);
    expect(MixPreset.fromStorage({'name': 42}), isNull);
  });
}
