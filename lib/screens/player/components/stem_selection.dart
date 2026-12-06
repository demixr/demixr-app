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
                      child: Text(
                        'Mix',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (player.stems.isNotEmpty)
                      Flexible(child: _PresetMenu(player: player)),
                  ],
                ),
                if (player.stems.isNotEmpty) ...[
                  const SizedBox(height: 8),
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

class _PresetMenu extends StatelessWidget {
  const _PresetMenu({required this.player});

  final PlayerProvider player;

  @override
  Widget build(BuildContext context) {
    final current = player.currentPreset;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: const BorderSide(color: ColorPalette.outline),
    );

    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Material(
        type: MaterialType.transparency,
        child: PopupMenuButton<MixPreset>(
          tooltip: 'Mix presets',
          position: PopupMenuPosition.under,
          offset: const Offset(0, 6),
          color: ColorPalette.surfaceContainerHigh,
          surfaceTintColor: Colors.transparent,
          elevation: 8,
          menuPadding: const EdgeInsets.symmetric(vertical: 6),
          constraints: const BoxConstraints(minWidth: 192, maxWidth: 248),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: ColorPalette.outline),
          ),
          onSelected: (preset) => player.applyMix(preset.id).ignore(),
          itemBuilder: (context) => [
            for (final preset in MixPreset.originals)
              CheckedPopupMenuItem(
                value: preset,
                checked: preset.id == current?.id,
                height: 44,
                labelTextStyle: WidgetStatePropertyAll(
                  TextStyle(
                    color: preset.id == current?.id
                        ? ColorPalette.primary
                        : ColorPalette.onSurface,
                    fontSize: 14,
                  ),
                ),
                child: Text(preset.name),
              ),
            const PopupMenuDivider(height: 9, color: ColorPalette.outline),
            PopupMenuItem<MixPreset>(
              height: 44,
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => ChangeNotifierProvider.value(
                  value: player,
                  child: const _SavedMixesDialog(),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.bookmarks_outlined,
                    size: 18,
                    color: ColorPalette.onSurfaceVariant,
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Saved mixes',
                    style: TextStyle(
                      color: ColorPalette.onSurfaceVariant,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            decoration: ShapeDecoration(
              color: ColorPalette.surfaceContainerHigh,
              shape: buttonShape,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      current?.name ?? 'Custom',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ColorPalette.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: ColorPalette.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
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
                        try {
                          await player.applyMix(preset.id);
                        } catch (_) {
                          return;
                        }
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
                                player.setStemVolume(stem, value).ignore(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: muted ? 'Unmute ${stem.name}' : 'Mute ${stem.name}',
                  onPressed: () => player.toggleStem(stem).ignore(),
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
