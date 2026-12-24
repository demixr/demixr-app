import 'package:dartz/dartz.dart';
import 'package:demixr_app/models/failure/failure.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Metadata for an audio file discovered on the user's device.
class DeviceAudioTrack {
  const DeviceAudioTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.path,
    required this.displayName,
    required this.uri,
  });

  factory DeviceAudioTrack.fromMap(Map<Object?, Object?> map) {
    final durationMs = (map['durationMs'] as num?)?.toInt() ?? 0;
    return DeviceAudioTrack(
      id: (map['id'] as num?)?.toInt() ?? 0,
      title: (map['title'] as String?) ?? 'Unknown title',
      artist: (map['artist'] as String?) ?? 'Unknown artist',
      album: (map['album'] as String?) ?? '',
      duration: Duration(milliseconds: durationMs),
      path: (map['path'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? '',
      uri: (map['uri'] as String?) ?? '',
    );
  }

  final int id;
  final String title;
  final String artist;
  final String album;
  final Duration duration;
  final String path;
  final String displayName;
  final String uri;

  /// Uppercase audio file extension (e.g. `MP3`, `FLAC`) for UI display.
  String get formatLabel {
    final source = displayName.isNotEmpty ? displayName : path;
    final ext = p.extension(source).replaceFirst('.', '').toUpperCase();
    return ext.isEmpty ? 'AUDIO' : ext;
  }
}

/// Failure returned when the user denies the device audio permission.
class AudioPermissionDeniedFailure extends Failure {
  AudioPermissionDeniedFailure()
    : super(
        message: 'Audio permission is required to scan songs on your device.',
      );
}

/// Queries and resolves audio files stored on an Android device via MediaStore.
class DeviceAudioService {
  static const _channel = MethodChannel('com.demixr.demixr_app/device_audio');

  bool get isSupported => defaultTargetPlatform == TargetPlatform.android;

  Future<Either<Failure, List<DeviceAudioTrack>>> scanAudioFiles() async {
    if (!isSupported) {
      return Left(
        Failure(message: 'Device library scanning is only supported on Android.'),
      );
    }

    try {
      final rawTracks = await _channel.invokeMethod<List<Object?>>(
        'scanAudioFiles',
      );
      if (rawTracks == null) return const Right([]);

      final tracks = rawTracks
          .whereType<Map<Object?, Object?>>()
          .map(DeviceAudioTrack.fromMap)
          .toList();
      return Right(tracks);
    } on PlatformException catch (e) {
      if (e.code == 'PERMISSION_DENIED') {
        return Left(AudioPermissionDeniedFailure());
      }
      return Left(
        Failure(message: e.message ?? 'Could not scan device audio files.'),
      );
    }
  }

  Future<Either<Failure, String>> resolveAudioPath(
    DeviceAudioTrack track,
  ) async {
    if (!isSupported) {
      return Left(
        Failure(message: 'Device library scanning is only supported on Android.'),
      );
    }

    try {
      final resolved = await _channel.invokeMethod<String>(
        'resolveAudioPath',
        {
          'path': track.path,
          'uri': track.uri,
          'displayName': track.displayName,
        },
      );
      if (resolved == null || resolved.isEmpty) {
        return Left(Failure(message: 'Could not read the selected audio file.'));
      }
      return Right(resolved);
    } on PlatformException catch (e) {
      return Left(
        Failure(message: e.message ?? 'Could not read the selected audio file.'),
      );
    }
  }
}
