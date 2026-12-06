import 'dart:async';

import 'package:flutter/services.dart';

import '../constants.dart';
import '../models/mix_preset.dart';
import 'system_media_handler.dart';

/// Lets the CarPlay scene browse and play through the same media handler as
/// Android Auto. The system Now Playing template uses audio_service directly.
class CarPlayBridge {
  // The native handler is present only while a CarPlay scene is connected.
  static const _channel = OptionalMethodChannel('com.demixr.demixrApp/carplay');
  final SystemMediaHandler _mediaHandler;

  CarPlayBridge(this._mediaHandler);

  void start() {
    _channel.setMethodCallHandler(_handleCall);
    _mediaHandler.libraryChanges.listen((_) {
      unawaited(_channel.invokeMethod<void>('libraryChanged'));
    });
    _mediaHandler.mix.listen((_) {
      unawaited(_channel.invokeMethod<void>('mixChanged'));
    });
  }

  Future<Object?> _handleCall(MethodCall call) async {
    switch (call.method) {
      case 'getLibrary':
        return [
          for (final item in _mediaHandler.library)
            {'id': item.id, 'title': item.title, 'artist': item.artist},
        ];
      case 'playSong':
        return _mediaHandler.playSong(call.arguments as String);
      case 'getMix':
        final mix = _mediaHandler.mix.value;
        if (mix == null) return null;
        return {
          'song': mix.songId,
          'selectedPreset': mix.selectedPresetId,
          'presets': [
            for (final preset in mix.presets)
              {'id': preset.id, 'name': preset.name},
          ],
          'stems': [
            for (final entry in mix.levels.entries)
              {
                'id': entry.key.value,
                'name': entry.key.name,
                'percent': (entry.value * 100).round(),
              },
          ],
          'steps': MixPreset.steps,
        };
      case 'applyMix':
        if (call.arguments case {
          'song': final String song,
          'preset': final String preset,
        }) {
          await _mediaHandler.applyMix(song, preset);
        }
        return null;
      case 'setMixLevel':
        if (call.arguments case {
          'song': final String song,
          'stem': final String stem,
          'percent': final int percent,
        }) {
          await _mediaHandler.setMixLevel(song, stem, percent);
        }
        return null;
      default:
        throw MissingPluginException();
    }
  }
}
