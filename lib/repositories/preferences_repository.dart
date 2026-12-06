import 'dart:io';

import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:path/path.dart' as p;

import '../constants.dart';
import '../models/mix_preset.dart';
import '../utils.dart';

/// Repository for the application preferences / settings.
///
/// Stores theses preferences in a dynamic Hive box, and the models
/// on the file system.
class PreferencesRepository {
  final _box = Hive.box<dynamic>(BoxesNames.preferences);
  final _modelsDirectoryName = 'models';

  /// The directory path where the models are stored.
  Future<String> get modelsPath async {
    final path = await getAppModelsStorage();
    var directory = Directory(p.join(path, _modelsDirectoryName));
    directory = await directory.createIfNotPresent();
    return directory.path;
  }

  /// Gets the name of the selected model.
  String? getModel() {
    return _box.get(Preferences.model);
  }

  /// Sets the selected model to the given [modelName].
  void setModel(String modelName) {
    _box.put(Preferences.model, modelName);
  }

  /// Gets the saved path of the given [modelName].
  String? getModelPath(String modelName) {
    return _box.get(modelName);
  }

  /// Saves the [path] of the given [modelName].
  void setModelPath(String path, String modelName) {
    _box.put(modelName, path);
  }

  List<MixPreset> get savedMixes {
    final stored = _box.get('savedMixes');
    return stored is List
        ? stored.map(MixPreset.fromStorage).whereType<MixPreset>().toList()
        : [];
  }

  Future<void> saveMixes(List<MixPreset> presets) => _box.put(
    'savedMixes',
    presets.map((preset) => preset.toStorage()).toList(),
  );
}
