import 'package:demixr_app/services/device_audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.demixr.demixr_app/device_audio');
  final messenger = binding.defaultBinaryMessenger;

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('returns scanned tracks on Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'scanAudioFiles');
      return [
        {
          'id': 42,
          'title': 'Midnight Groove',
          'artist': 'The Stems',
          'album': 'Demo LP',
          'durationMs': 185000,
          'path': '/storage/emulated/0/Music/midnight.flac',
          'displayName': 'midnight.flac',
          'uri': 'content://media/external/audio/media/42',
        },
      ];
    });

    final result = await DeviceAudioService().scanAudioFiles();

    result.fold(
      (failure) => fail('Expected tracks, got $failure'),
      (tracks) {
        expect(tracks, hasLength(1));
        expect(tracks.first.title, 'Midnight Groove');
        expect(tracks.first.artist, 'The Stems');
        expect(tracks.first.formatLabel, 'FLAC');
        expect(tracks.first.duration, const Duration(seconds: 185));
      },
    );
  });

  test('returns AudioPermissionDeniedFailure when permission is denied', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(
        code: 'PERMISSION_DENIED',
        message: 'Audio permission is required.',
      );
    });

    final result = await DeviceAudioService().scanAudioFiles();

    result.fold(
      (failure) => expect(failure, isA<AudioPermissionDeniedFailure>()),
      (_) => fail('Expected AudioPermissionDeniedFailure'),
    );
  });

  test('rejects scanning on non-Android platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    final result = await DeviceAudioService().scanAudioFiles();

    expect(result.isLeft(), isTrue);
  });
}
