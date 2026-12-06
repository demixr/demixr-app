import 'package:dartz/dartz.dart' show Either, Right;
import 'package:demixr_app/constants.dart';
import 'package:demixr_app/models/failure/failure.dart';
import 'package:demixr_app/models/mix_preset.dart';
import 'package:demixr_app/models/unmixed_song.dart';
import 'package:demixr_app/providers/library_provider.dart';
import 'package:demixr_app/providers/player_provider.dart';
import 'package:demixr_app/screens/player/components/controller.dart';
import 'package:demixr_app/screens/player/player_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

final _song = UnmixedSong(
  title: 'Night Drive',
  artists: ['The Lights'],
  duration: const Duration(minutes: 2),
  mixture: 'mix.wav',
  vocals: 'vocals.wav',
  drums: 'drums.wav',
  bass: 'bass.wav',
  other: 'other.wav',
  guitar: 'guitar.wav',
  piano: 'piano.wav',
  modelName: 'htdemucs_6s',
);

class _Library extends ChangeNotifier implements LibraryProvider {
  @override
  Either<Failure, UnmixedSong> get currentSong => Right(_song);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Player extends ChangeNotifier implements PlayerProvider {
  @override
  final stems = _song.stems;
  @override
  final songDuration = _song.duration;
  @override
  final positionStream = const Stream<Duration>.empty();
  @override
  Duration position = Duration.zero;
  @override
  final isPlaying = false;
  @override
  final mixPresets = MixPreset.originals;
  @override
  MixPreset? get currentPreset =>
      mixPresets.where((preset) => preset.matches(_volumes)).firstOrNull;

  @override
  double stemVolume(Stem stem) => _volumes[stem]!;

  late final _volumes = {
    for (final stem in stems) stem: MixPreset.originals.first.levelFor(stem),
  };

  @override
  Future<void> setStemVolume(Stem stem, double volume) async {
    _volumes[stem] = volume;
    notifyListeners();
  }

  @override
  bool isStemMute(Stem stem) => stemVolume(stem) == 0;

  @override
  Future<void> applyMix(String id, {String? songId}) async {
    final preset = mixPresets.firstWhere((preset) => preset.id == id);
    _volumes.updateAll((stem, _) => preset.levelFor(stem));
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final size in [const Size(360, 640), const Size(1200, 440)]) {
    testWidgets('six-stem player stays usable at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final player = _Player();
      final library = _Library();
      addTearDown(player.dispose);
      addTearDown(library.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LibraryProvider>.value(value: library),
            ChangeNotifierProvider<PlayerProvider>.value(value: player),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final presets = find.byTooltip('Mix presets');
      await tester.ensureVisible(presets);
      await tester.tap(presets);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<MixPreset>, 'Karaoke'),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: presets, matching: find.text('Karaoke')),
        findsOneWidget,
      );
      expect(player.stemVolume(Stem.vocals), 0.2);
      expect(find.text('20%'), findsOneWidget);
      expect(find.byType(SongController).hitTestable(), findsOneWidget);

      final vocals = find.bySemanticsLabel(
        'Vocals volume',
        skipOffstage: false,
      );
      await tester.ensureVisible(vocals);
      await tester.pumpAndSettle();
      await tester.tap(vocals);
      await tester.pumpAndSettle();
      expect(player.stemVolume(Stem.vocals), closeTo(0.5, 0.01));
      expect(
        find.descendant(of: presets, matching: find.text('Custom')),
        findsOneWidget,
      );

      await tester.ensureVisible(presets);
      await tester.pumpAndSettle();
      await tester.tap(presets);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CheckedPopupMenuItem<MixPreset>>(
              find.widgetWithText(CheckedPopupMenuItem<MixPreset>, 'Karaoke'),
            )
            .checked,
        isFalse,
      );
      await tester.tap(find.text('Saved mixes'));
      await tester.pumpAndSettle();
      expect(find.text('No saved mixes yet.'), findsOneWidget);
      expect(find.text('Save current mix'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }
}
