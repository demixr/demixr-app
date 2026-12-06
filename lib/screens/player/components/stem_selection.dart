import 'package:demixr_app/constants.dart';
import 'package:demixr_app/models/mix_preset.dart';
import 'package:demixr_app/providers/player_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class StemSelection extends StatelessWidget {
  const StemSelection({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final current = player.currentPreset;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColorPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ColorPalette.outline),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mixer = Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Mix',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (player.stems.isNotEmpty &&
                              (current == null || current.isSaved))
                            Text(
                              current?.name ?? 'Custom',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: ColorPalette.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (player.stems.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: ColorPalette.onSurfaceVariant,
                        ),
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) => ChangeNotifierProvider.value(
                            value: player,
                            child: const _SavedMixesDialog(),
                          ),
                        ),
                        icon: const Icon(Icons.bookmarks_outlined, size: 18),
                        label: const Text('Saved mixes'),
                      ),
                  ],
                ),
                if (player.stems.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final group in [
                    MixPreset.originals.take(3),
                    MixPreset.originals.skip(3),
                  ]) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final preset in group)
                          _PresetButton(
                            preset: preset,
                            selected: current?.id == preset.id,
                            onPressed: () => player.applyMix(preset.id),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  const SizedBox(height: 6),
                  const Divider(color: ColorPalette.outline, height: 1),
                  const SizedBox(height: 6),
                  for (final stem in player.stems)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: StemButton(stem),
                    ),
                ],
              ],
            ),
          );
          return constraints.hasBoundedHeight
              ? SingleChildScrollView(primary: false, child: mixer)
              : mixer;
        },
      ),
    );
  }
}

class _PresetButton extends StatelessWidget {
  const _PresetButton({
    required this.preset,
    required this.selected,
    required this.onPressed,
  });

  final MixPreset preset;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 42),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          foregroundColor: selected
              ? ColorPalette.onPrimary
              : ColorPalette.onSurfaceVariant,
          backgroundColor: selected
              ? ColorPalette.primary
              : ColorPalette.surfaceContainerHigh,
          side: BorderSide(
            color: selected ? ColorPalette.primary : ColorPalette.outline,
          ),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        child: Text(preset.name),
      ),
    );
  }
}

class _SavedMixesDialog extends StatelessWidget {
  const _SavedMixesDialog();

  Future<void> _save(BuildContext context, PlayerProvider player) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _SaveMixDialog(
        savedNames: player.mixPresets
            .map((preset) => preset.name.toLowerCase())
            .toSet(),
      ),
    );
    if (name != null && context.mounted) {
      await player.saveCurrentMix(name);
      if (context.mounted) Navigator.pop(context);
    }
  }

  Future<void> _delete(
    BuildContext context,
    PlayerProvider player,
    MixPreset preset,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${preset.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await player.deleteSavedMix(preset.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final saved = player.mixPresets.where((preset) => preset.isSaved);
    return AlertDialog(
      title: const Text('Saved mixes'),
      scrollable: true,
      content: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 240),
        child: saved.isEmpty
            ? const Text('No saved mixes yet.')
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final preset in saved)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(preset.name),
                      selected: preset.id == player.currentPreset?.id,
                      onTap: () async {
                        await player.applyMix(preset.id);
                        if (context.mounted) Navigator.pop(context);
                      },
                      trailing: IconButton(
                        tooltip: 'Delete ${preset.name}',
                        onPressed: () => _delete(context, player, preset),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: player.stems.isEmpty ? null : () => _save(context, player),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Save current mix'),
        ),
      ],
    );
  }
}

class _SaveMixDialog extends StatefulWidget {
  const _SaveMixDialog({required this.savedNames});

  final Set<String> savedNames;

  @override
  State<_SaveMixDialog> createState() => _SaveMixDialogState();
}

class _SaveMixDialogState extends State<_SaveMixDialog> {
  final _form = GlobalKey<FormState>();
  String _name = '';

  void _save() {
    if (_form.currentState!.validate()) Navigator.pop(context, _name.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Save mix'),
    content: Form(
      key: _form,
      child: TextFormField(
        autofocus: true,
        maxLength: 40,
        decoration: const InputDecoration(labelText: 'Mix name'),
        onChanged: (value) => _name = value,
        onFieldSubmitted: (_) => _save(),
        validator: (value) {
          final name = value?.trim().toLowerCase() ?? '';
          if (name.isEmpty) return 'Enter a name';
          if (widget.savedNames.contains(name)) return 'Choose a unique name';
          return null;
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}

class StemButton extends StatelessWidget {
  const StemButton(this.stem, {super.key});

  final Stem stem;

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final volume = player.stemVolume(stem);
    final muted = player.isStemMute(stem);
    final percentage = '${(volume * 100).round()}%';
    return Material(
      color: ColorPalette.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 48,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: volume,
              child: ColoredBox(
                color: ColorPalette.primary.withValues(alpha: .34),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      IgnorePointer(
                        child: ExcludeSemantics(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 14,
                              end: 4,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    stem.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: muted
                                          ? ColorPalette.onSurfaceVariant
                                          : ColorPalette.onSurface,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  percentage,
                                  style: const TextStyle(
                                    color: ColorPalette.onSurface,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: Colors.transparent,
                          inactiveTrackColor: Colors.transparent,
                          thumbShape: SliderComponentShape.noThumb,
                          overlayColor: ColorPalette.primary.withValues(
                            alpha: .18,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                        ),
                        child: Semantics(
                          label: '${stem.name} volume',
                          child: Slider(
                            value: volume,
                            semanticFormatterCallback: (value) =>
                                '${(value * 100).round()} percent',
                            onChanged: (value) =>
                                player.setStemVolume(stem, value),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: muted ? 'Unmute ${stem.name}' : 'Mute ${stem.name}',
                  onPressed: () => player.toggleStem(stem),
                  color: muted
                      ? ColorPalette.onSurfaceVariant
                      : ColorPalette.tertiary,
                  icon: Icon(
                    muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    size: 20,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
