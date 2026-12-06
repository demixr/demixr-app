import 'package:demixr_app/constants.dart';
import 'package:demixr_app/providers/player_provider.dart';
import 'package:demixr_app/models/mix_preset.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class StemSelection extends StatelessWidget {
  const StemSelection({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, player, child) {
        final stems = player.stems;
        return LayoutBuilder(
          builder: (context, constraints) {
            final stemList = ListView.separated(
              padding: EdgeInsets.zero,
              primary: false,
              shrinkWrap: true,
              physics: constraints.hasBoundedHeight
                  ? const ClampingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              itemCount: stems.length,
              itemBuilder: (_, index) => StemButton(stems[index]),
              separatorBuilder: (_, _) => const SizedBox(height: 8),
            );
            return DecoratedBox(
              decoration: BoxDecoration(
                color: ColorPalette.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: ColorPalette.outline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'STEMS',
                          style: TextStyle(
                            color: ColorPalette.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const Spacer(),
                        if (stems.isNotEmpty)
                          Flexible(child: _MixMenu(player: player)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (constraints.hasBoundedHeight)
                      Flexible(child: stemList)
                    else
                      stemList,
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

enum _MixMenuAction { save, delete }

class _MixMenu extends StatelessWidget {
  const _MixMenu({required this.player});

  final PlayerProvider player;

  @override
  Widget build(BuildContext context) {
    final current = player.currentPreset;
    return PopupMenuButton<Object>(
      tooltip: 'Mix presets',
      initialValue: current,
      onSelected: (value) async {
        if (value is MixPreset) {
          await player.applyMix(value.id);
        } else if (value == _MixMenuAction.save) {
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
          }
        } else if (current != null) {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text('Delete ${current.name}?'),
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
            await player.deleteSavedMix(current.id);
          }
        }
      },
      itemBuilder: (_) => [
        for (final preset in player.mixPresets)
          CheckedPopupMenuItem<Object>(
            value: preset,
            checked: preset.id == current?.id,
            child: Text(preset.name, overflow: TextOverflow.ellipsis),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<Object>(
          value: _MixMenuAction.save,
          child: Text('Save mix…'),
        ),
        if (current?.isSaved == true)
          const PopupMenuItem<Object>(
            value: _MixMenuAction.delete,
            child: Text('Delete saved mix…'),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 4, 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                current?.name ?? 'Custom',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 20),
          ],
        ),
      ),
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
  final Stem stem;

  const StemButton(this.stem, {super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, player, child) {
        final isMuted = player.isStemMute(stem);
        final volume = player.stemVolume(stem);

        return LayoutBuilder(
          builder: (context, constraints) {
            void updateVolume(double x) => player.setStemVolume(
              stem,
              (x / constraints.maxWidth).clamp(0.0, 1.0),
            );

            return Semantics(
              label: '${stem.name} volume',
              value: isMuted ? 'Muted' : '${(volume * 100).round()} percent',
              slider: true,
              increasedValue: '${((volume + .1).clamp(0, 1) * 100).round()}%',
              decreasedValue: '${((volume - .1).clamp(0, 1) * 100).round()}%',
              onIncrease: () =>
                  player.setStemVolume(stem, (volume + .1).clamp(0, 1)),
              onDecrease: () =>
                  player.setStemVolume(stem, (volume - .1).clamp(0, 1)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 52,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: ColorPalette.surfaceContainerHigh),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: volume,
                        child: ColoredBox(
                          color: ColorPalette.primary.withValues(alpha: .34),
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) =>
                            updateVolume(details.localPosition.dx),
                        onHorizontalDragUpdate: (details) =>
                            updateVolume(details.localPosition.dx),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 58, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  stem.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isMuted
                                        ? ColorPalette.onSurfaceVariant
                                        : ColorPalette.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                '${(volume * 100).round()}%',
                                style: const TextStyle(
                                  color: ColorPalette.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Semantics(
                          button: true,
                          label: isMuted
                              ? 'Unmute ${stem.name}'
                              : 'Mute ${stem.name}',
                          child: Tooltip(
                            message: isMuted ? 'Unmute stem' : 'Mute stem',
                            child: InkWell(
                              onTap: () => player.toggleStem(stem),
                              child: SizedBox(
                                width: 52,
                                height: 52,
                                child: Icon(
                                  isMuted
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  size: 20,
                                  color: isMuted
                                      ? ColorPalette.onSurfaceVariant
                                      : ColorPalette.tertiary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
