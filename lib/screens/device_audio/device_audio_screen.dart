import 'package:demixr_app/components/buttons.dart';
import 'package:demixr_app/constants.dart';
import 'package:demixr_app/providers/song_provider.dart';
import 'package:demixr_app/services/device_audio_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DeviceAudioScreen extends StatefulWidget {
  const DeviceAudioScreen({super.key});

  @override
  State<DeviceAudioScreen> createState() => _DeviceAudioScreenState();
}

class _DeviceAudioScreenState extends State<DeviceAudioScreen> {
  final _service = DeviceAudioService();
  final _searchController = TextEditingController();

  bool _loading = true;
  bool _permissionDenied = false;
  bool _loadingTrack = false;
  String? _errorMessage;
  List<DeviceAudioTrack> _tracks = const [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() {
      _loading = true;
      _permissionDenied = false;
      _errorMessage = null;
    });

    final result = await _service.scanAudioFiles();
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() {
          _loading = false;
          _permissionDenied = failure is AudioPermissionDeniedFailure;
          _errorMessage = failure.message;
        });
      },
      (tracks) {
        setState(() {
          _loading = false;
          _tracks = tracks;
        });
      },
    );
  }

  Future<void> _selectTrack(DeviceAudioTrack track) async {
    if (_loadingTrack) return;
    setState(() => _loadingTrack = true);

    final songProvider = Get.arguments as SongProvider?;
    if (songProvider != null) {
      await songProvider.loadFromDeviceTrack(track);
    }

    if (!mounted) return;
    setState(() => _loadingTrack = false);
    Get.back();
  }

  List<DeviceAudioTrack> get _filteredTracks {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _tracks;
    return _tracks.where((track) {
      return track.title.toLowerCase().contains(q) ||
          track.artist.toLowerCase().contains(q) ||
          track.album.toLowerCase().contains(q);
    }).toList();
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: ColorPalette.surface,
        foregroundColor: ColorPalette.onSurface,
        elevation: 0,
        title: const Text('Device music'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _scan,
            icon: const Icon(Icons.refresh),
            tooltip: 'Rescan device',
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  style: const TextStyle(color: ColorPalette.onSurface),
                  decoration: InputDecoration(
                    hintText: 'Search songs, artists, or albums',
                    hintStyle: const TextStyle(
                      color: ColorPalette.onSurfaceVariant,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: ColorPalette.onSurfaceVariant,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.clear,
                              color: ColorPalette.onSurfaceVariant,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: ColorPalette.surfaceContainer,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: ColorPalette.outline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: ColorPalette.outline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: ColorPalette.primary),
                    ),
                  ),
                ),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
          if (_loadingTrack)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: ColorPalette.primary),
                    SizedBox(height: 16),
                    Text(
                      'Preparing audio...',
                      style: TextStyle(color: ColorPalette.onSurface),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: ColorPalette.primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _permissionDenied ? Icons.lock_outline : Icons.error_outline,
                size: 48,
                color: ColorPalette.onSurfaceVariant,
              ),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ColorPalette.onSurfaceVariant,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 20),
              Button(
                _permissionDenied ? 'Grant permission' : 'Try again',
                onPressed: _scan,
              ),
            ],
          ),
        ),
      );
    }

    final tracks = _filteredTracks;
    if (tracks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _tracks.isEmpty
                ? 'No supported audio files found on your device.'
                : 'No songs match "$_query".',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ColorPalette.onSurfaceVariant,
              fontSize: 16,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: tracks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final track = tracks[index];
        return Material(
          color: ColorPalette.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _selectTrack(track),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: ColorPalette.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.music_note,
                      color: ColorPalette.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ColorPalette.onSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ColorPalette.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatDuration(track.duration),
                        style: const TextStyle(
                          color: ColorPalette.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: ColorPalette.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          track.formatLabel,
                          style: const TextStyle(
                            color: ColorPalette.onSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
