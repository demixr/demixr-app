import 'package:flutter/material.dart';
import 'package:dartz/dartz.dart';

import '../helpers/song_helper.dart';
import '../models/song.dart';
import '../models/song_download.dart';
import '../models/failure/failure.dart';
import '../models/failure/no_song_selected.dart';
import '../services/device_audio_service.dart';
import '../utils.dart';

/// Provider handling the song selection before the demixing.
///
/// Uses the [SongHelper] to load from the device or youtube.
class SongProvider extends ChangeNotifier {
  final _helper = SongHelper();
  Either<Failure, Song> _song = Left(NoSongSelected());
  Either<Failure, SongDownload> _songDownload = Left(NoSongSelected());
  double _downloadProgress = 0;

  /// The selected song.
  Either<Failure, Song> get song => _song;

  /// The song currently being downloaded.
  Either<Failure, SongDownload> get songDownload => _songDownload;

  /// The download completion ratio (0.0 to 1.0) of the song being downloaded.
  double get downloadProgress => _downloadProgress;

  /// Loads a song from the device, using the [SongHelper].
  Future<void> loadFromDevice() async {
    _song = await _helper.loadFromDevice();

    await _song.fold((failure) async {
      if (failure != NoSongSelected()) {
        errorSnackbar('Could not load the song', failure.message);
      }
    }, (song) => null);

    notifyListeners();
  }

  /// Loads a song picked from the scanned device audio library.
  Future<void> loadFromDeviceTrack(DeviceAudioTrack track) async {
    _song = await _helper.loadFromDeviceTrack(track);

    _song.leftMap(
      (failure) => errorSnackbar('Could not load the song', failure.message),
    );

    notifyListeners();
  }

  /// Downloads a song from youtube with the given [url] using the [SongHelper].
  Future<void> downloadFromYoutube(
    String url, {
    String? title,
    String? author,
    String? thumbnailUrl,
    Duration? duration,
  }) async {
    _song = Left(NoSongSelected());
    _downloadProgress = 0;
    _songDownload = title != null && author != null
        ? await _helper.getSongInfosFromSearchResult(
            title: title,
            author: author,
            url: url,
            thumbnailUrl: thumbnailUrl,
            duration: duration ?? Duration.zero,
          )
        : await _helper.getSongInfosFromYoutube(url);

    await _songDownload.fold(
      (failure) async => errorSnackbar(
        'Could not download the song',
        failure.message,
        seconds: 5,
      ),
      (song) async {
        notifyListeners();
        _song = await _helper.downloadFromYoutube(
          song,
          onProgress: (progress) {
            _downloadProgress = progress;
            notifyListeners();
          },
        );
      },
    );

    _songDownload = Left(NoSongSelected());

    _song.leftMap(
      (failure) => errorSnackbar(
        'Could not download the song',
        failure.message,
        seconds: 5,
      ),
    );

    notifyListeners();
  }

  /// Removes the currently selected song.
  void removeSelectedSong() {
    _song = Left(NoSongSelected());
    notifyListeners();
  }
}
