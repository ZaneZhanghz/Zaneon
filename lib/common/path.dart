import 'dart:async';
import 'dart:io';

import 'package:bett_box/common/common.dart';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

class AppPath {
  static AppPath? _instance;
  Completer<Directory> dataDir = Completer();
  Completer<Directory?> downloadDir = Completer();
  Completer<Directory> tempDir = Completer();
  late String appDirPath;
  late final bool isPortable;

  String? _resolvedDataDirPath;

  AppPath._internal() {
    appDirPath = join(dirname(Platform.resolvedExecutable));
    final portableDir = Directory(join(appDirPath, 'portable'));
    isPortable = system.isWindows && portableDir.existsSync();
    if (isPortable) {
      _resolvedDataDirPath = portableDir.path;
      dataDir.complete(portableDir);
      var portableTempDir = Directory(join(portableDir.path, 'temp'));
      try {
        portableTempDir.createSync(recursive: true);
      } catch (_) {
        portableTempDir = Directory.systemTemp;
      }
      tempDir.complete(portableTempDir);
    } else {
      // On Windows, derive the data directory from %APPDATA% directly and
      // never call getApplicationSupportDirectory(): path_provider_windows
      // creates %APPDATA%\<CompanyName>\<ProductName> (%APPDATA%\Zaneon\
      // Zaneon from Runner.rc) as a side effect, which pre-creates the
      // migration target %APPDATA%\Zaneon and makes a staging-directory
      // rename onto it fail (Windows rename cannot overwrite an existing
      // directory). The data directory is always %APPDATA%\Zaneon
      // (ZaneonDev for dev builds), independent from Bettbox's
      // %APPDATA%\com.appshub\Bettbox. Only if %APPDATA% is missing do we
      // fall back to deriving it from path_provider's directory.
      final appDataPath = system.isWindows
          ? Platform.environment['APPDATA']
          : null;
      if (appDataPath != null && appDataPath.isNotEmpty) {
        Directory dir;
        try {
          dir = _resolveWindowsDataDir(appDataPath);
        } catch (e) {
          // Migration must never take startup down with it.
          commonPrint.warn(
            'Windows data directory resolution failed ($e); continuing '
            'with the new directory.',
            module: 'System',
          );
          dir = _ensureDir(
            Directory(join(appDataPath, AppIdentity.dataDirName)),
          );
        }
        _resolvedDataDirPath = dir.path;
        dataDir.complete(dir);
      } else {
        getApplicationSupportDirectory().then((value) {
          if (system.isWindows) {
            final dir = _resolveWindowsDataDir(value.parent.parent.path);
            _resolvedDataDirPath = dir.path;
            dataDir.complete(dir);
          } else if (system.isMacOS) {
            final dir = _resolveMacDataDir(value);
            _resolvedDataDirPath = dir.path;
            dataDir.complete(dir);
          } else {
            _resolvedDataDirPath = value.path;
            dataDir.complete(value);
          }
        });
      }
      getTemporaryDirectory().then((value) {
        tempDir.complete(value);
      });
    }
    getDownloadsDirectory().then(
      (value) => downloadDir.complete(value),
      onError: (_) => downloadDir.complete(),
    );
  }

  factory AppPath() {
    _instance ??= AppPath._internal();
    return _instance!;
  }

  /// Written into the new data directory when a legacy migration
  /// completes, so the migration never runs again even if the user later
  /// deletes config.json / shared_preferences.json.
  static const _migrationMarkerName = '.migrated';

  /// Files that carry user state; either one marks a directory as
  /// already holding data (legacy data may consist of
  /// shared_preferences.json alone, with no config.json written yet).
  static const _migrationStateFiles = [
    'config.json',
    'shared_preferences.json',
  ];

  /// Resolves the Windows data directory, migrating pre-0.1.3 data.
  ///
  /// New location: %APPDATA%\Zaneon (ZaneonDev for dev builds).
  /// Legacy location: %APPDATA%\com.appshub\Bettbox (BettboxDev for dev),
  /// shared by upstream Bettbox and Zaneon <= 0.1.2.
  ///
  /// Migration runs only while the new directory holds no data at all:
  /// no .migrated marker, no config.json, no shared_preferences.json and
  /// no other content (an empty %APPDATA%\Zaneon\Zaneon subdirectory left
  /// by an earlier path_provider call does not count and is removed).
  /// Once the new directory has any content it is never re-migrated, so
  /// data written by the new version can never be overwritten by a
  /// repeated copy of the legacy directory.
  ///
  /// The legacy contents are *copied* into a staging directory next to
  /// the target (lock/control files skipped), verified there, marked
  /// with .migrated, and only then moved into place, so a failed copy
  /// never leaves a half-migrated data directory behind. The legacy
  /// directory is never modified or deleted, so Bettbox keeps working
  /// untouched. If the copy fails, this run continues with the new
  /// directory (starting empty) and the staging directory is removed;
  /// it never falls back to writing into the legacy directory.
  static Directory _resolveWindowsDataDir(String appDataPath) {
    final newDir = Directory(join(appDataPath, AppIdentity.dataDirName));
    _removeEmptyNestedArtifact(newDir);
    if (_hasExistingData(newDir)) return newDir;

    final legacyCandidates = [
      Directory(
        join(appDataPath, 'com.appshub', AppIdentity.legacyDataDirName),
      ),
      // Older path_provider layouts flattened the company segment.
      if (!AppIdentity.isDev)
        Directory(join(appDataPath, 'com.appshub.bettbox')),
    ];
    for (final legacyDir in legacyCandidates) {
      final hasLegacyData = _migrationStateFiles.any(
        (name) => File(join(legacyDir.path, name)).existsSync(),
      );
      if (!hasLegacyData) continue;
      final stagingDir = Directory(
        join(appDataPath, '.${AppIdentity.dataDirName}.migrating.$pid'),
      );
      try {
        if (stagingDir.existsSync()) {
          stagingDir.deleteSync(recursive: true);
        }
        _copyDirSync(legacyDir, stagingDir);
        // Verify the files that carry user state actually landed; if the
        // legacy dir had them but the copy does not, treat as failure.
        for (final name in _migrationStateFiles) {
          if (File(join(legacyDir.path, name)).existsSync() &&
              !File(join(stagingDir.path, name)).existsSync()) {
            throw FileSystemException('Migration incomplete', name);
          }
        }
        File(join(stagingDir.path, _migrationMarkerName)).writeAsStringSync(
          'Migrated from ${legacyDir.path}\n',
        );
        _installMigratedDir(stagingDir, newDir);
        return newDir;
      } catch (e) {
        commonPrint.warn(
          'Windows data migration from ${legacyDir.path} failed ($e); '
          'continuing with the new directory ${newDir.path} and leaving '
          'the legacy directory untouched.',
          module: 'System',
        );
        try {
          if (stagingDir.existsSync()) {
            stagingDir.deleteSync(recursive: true);
          }
        } catch (_) {}
        return _ensureDir(newDir);
      }
    }
    return _ensureDir(newDir);
  }

  /// macOS: bundle id changed com.appshub.bettbox -> app.zaneon in
  /// 0.1.3, so path_provider now resolves a fresh directory. Copy the
  /// legacy sibling directory over (staging, legacy untouched) only
  /// while the new directory holds no data.
  static Directory _resolveMacDataDir(Directory newDir) {
    try {
      if (_hasExistingData(newDir)) return newDir;
      final legacyDir = Directory(
        join(newDir.parent.path, 'com.appshub.bettbox'),
      );
      final hasLegacyData = _migrationStateFiles.any(
        (name) => File(join(legacyDir.path, name)).existsSync(),
      );
      if (!hasLegacyData) return _ensureDir(newDir);
      final stagingDir = Directory(
        join(newDir.parent.path, '.app.zaneon.migrating.$pid'),
      );
      if (stagingDir.existsSync()) stagingDir.deleteSync(recursive: true);
      _copyDirSync(legacyDir, stagingDir);
      File(join(stagingDir.path, _migrationMarkerName)).writeAsStringSync(
        'Migrated from ${legacyDir.path}\n',
      );
      _installMigratedDir(stagingDir, newDir);
      return newDir;
    } catch (e) {
      commonPrint.warn(
        'macOS data migration failed ($e); continuing with ${newDir.path}.',
        module: 'System',
      );
      return _ensureDir(newDir);
    }
  }

  /// Whether [dir] already holds data that must never be re-migrated
  /// over: a completed-migration marker, either state file, or any other
  /// content at all.
  static bool _hasExistingData(Directory dir) {
    if (File(join(dir.path, _migrationMarkerName)).existsSync()) return true;
    for (final name in _migrationStateFiles) {
      if (File(join(dir.path, name)).existsSync()) return true;
    }
    if (!dir.existsSync()) return false;
    try {
      return dir.listSync(followLinks: false).isNotEmpty;
    } catch (_) {
      // Unreadable directory: assume it holds data rather than risk
      // migrating over it.
      return true;
    }
  }

  /// Removes an empty nested subdirectory (%APPDATA%\Zaneon\Zaneon) left
  /// behind when an earlier build called getApplicationSupportDirectory()
  /// before resolving the data directory. Only an empty directory with
  /// exactly that name is removed; anything with content is left alone
  /// (and then counts as existing data).
  static void _removeEmptyNestedArtifact(Directory dataDir) {
    for (final name in {
      'Zaneon',
      if (AppIdentity.dataDirName != 'Zaneon') AppIdentity.dataDirName,
    }) {
      final nested = Directory(join(dataDir.path, name));
      try {
        if (nested.existsSync() && nested.listSync().isEmpty) {
          nested.deleteSync();
        }
      } catch (_) {}
    }
  }

  static Directory _ensureDir(Directory dir) {
    try {
      if (!dir.existsSync()) dir.createSync(recursive: true);
    } catch (_) {}
    return dir;
  }

  /// Moves a fully copied, verified staging directory into place.
  ///
  /// The target is absent or empty at this point (migration only runs
  /// while it holds no data), but it may still exist as an empty
  /// directory, and Windows rename cannot overwrite an existing
  /// directory, so an empty target is deleted first and the staging
  /// directory renamed onto its path. If the target gained content in
  /// the meantime, entries are moved over one by one instead, with the
  /// state files and the .migrated marker last.
  static void _installMigratedDir(Directory stagingDir, Directory targetDir) {
    _removeEmptyNestedArtifact(targetDir);
    if (targetDir.existsSync() &&
        targetDir.listSync(followLinks: false).isEmpty) {
      targetDir.deleteSync();
    }
    if (!targetDir.existsSync()) {
      stagingDir.renameSync(targetDir.path);
      return;
    }
    int rank(FileSystemEntity entity) {
      return switch (basename(entity.path)) {
        'shared_preferences.json' => 1,
        'config.json' => 2,
        '.migrated' => 3,
        _ => 0,
      };
    }

    final entries = stagingDir.listSync(followLinks: false)
      ..sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : a.path.compareTo(b.path);
      });
    for (final entity in entries) {
      _moveEntrySync(entity, join(targetDir.path, basename(entity.path)));
    }
    stagingDir.deleteSync(recursive: true);
  }

  static void _moveEntrySync(FileSystemEntity source, String destPath) {
    if (source is Directory) {
      if (!Directory(destPath).existsSync()) {
        source.renameSync(destPath);
        return;
      }
      for (final entity in source.listSync(followLinks: false)) {
        _moveEntrySync(entity, join(destPath, basename(entity.path)));
      }
      source.deleteSync(recursive: true);
      return;
    }
    final dest = File(destPath);
    if (dest.existsSync()) dest.deleteSync();
    source.renameSync(destPath);
  }

  static void _copyDirSync(Directory source, Directory target) {
    target.createSync(recursive: true);
    for (final entity in source.listSync(followLinks: false)) {
      final name = basename(entity.path);
      // Runtime coordination files must not be carried over: a stale lock
      // or control socket/port would mislead single-instance detection.
      if (name.endsWith('.lock') ||
          name.endsWith('.control.sock') ||
          name.endsWith('.control.port')) {
        continue;
      }
      final destPath = join(target.path, name);
      if (entity is Directory) {
        _copyDirSync(entity, Directory(destPath));
      } else if (entity is File) {
        entity.copySync(destPath);
      }
      // Links are skipped: data dirs should not contain any, and copying
      // through a link could pull in files outside the legacy directory.
    }
  }

  String get executableExtension {
    return system.isWindows ? '.exe' : '';
  }

  String get executableDirPath {
    final currentExecutablePath = Platform.resolvedExecutable;
    return dirname(currentExecutablePath);
  }

  bool get isAppImage =>
      Platform.isLinux &&
      (Platform.environment.containsKey('APPIMAGE') ||
          executableDirPath.contains('/.mount_'));

  String get _linuxUserDataDirPath {
    if (_resolvedDataDirPath != null) return _resolvedDataDirPath!;
    final xdgData = Platform.environment['XDG_DATA_HOME'];
    final baseDir = (xdgData != null && xdgData.isNotEmpty)
        ? xdgData
        : join(Platform.environment['HOME'] ?? '', '.local', 'share');
    return join(
      baseDir,
      AppIdentity.isDev
          ? '${AppIdentity.packageId}.dev'
          : AppIdentity.packageId,
    );
  }

  String get bundledCorePath {
    final devWorkspacePath = _devWorkspacePath;
    if (devWorkspacePath != null) {
      final corePath = join(
        devWorkspacePath,
        'libclash',
        'windows',
        '${AppIdentity.coreExecutableName}$executableExtension',
      );
      if (File(corePath).existsSync()) {
        return corePath;
      }
    }

    return join(
      executableDirPath,
      '${AppIdentity.coreExecutableName}$executableExtension',
    );
  }

  String get corePath {
    if (isAppImage) {
      return join(
        _linuxUserDataDirPath,
        'core',
        '${AppIdentity.coreExecutableName}$executableExtension',
      );
    }
    return bundledCorePath;
  }

  Future<void> ensureAppImageCoreSynced() async {
    if (!isAppImage) return;

    final bundled = File(bundledCorePath);
    if (!bundled.existsSync()) return;

    final external = File(corePath);
    final stampFile = File(join(external.parent.path, '.core_stamp'));

    final bundledStat = bundled.statSync();
    final currentStamp =
        '${bundledStat.size}_${bundledStat.modified.millisecondsSinceEpoch}';

    if (external.existsSync() && stampFile.existsSync()) {
      try {
        final recordedStamp = stampFile.readAsStringSync().trim();
        if (recordedStamp == currentStamp) {
          return;
        }
      } catch (_) {}
    }

    try {
      if (!external.parent.existsSync()) {
        external.parent.createSync(recursive: true);
      }
      final tempFile = File('${external.path}.tmp');
      if (tempFile.existsSync()) {
        tempFile.deleteSync();
      }
      bundled.copySync(tempFile.path);
      tempFile.renameSync(external.path);
      Process.runSync('chmod', ['0755', external.path]);
      stampFile.writeAsStringSync(currentStamp);
    } catch (e) {
      commonPrint.warn('Sync AppImage core failed: $e', module: 'System');
    }
  }

  String get helperPath {
    final devWorkspacePath = _devWorkspacePath;
    if (devWorkspacePath != null) {
      final helperPath = join(
        devWorkspacePath,
        'libclash',
        'windows',
        '$appHelperService$executableExtension',
      );
      if (File(helperPath).existsSync()) {
        return helperPath;
      }
    }

    return join(executableDirPath, '$appHelperService$executableExtension');
  }

  String? get _devWorkspacePath {
    if (!system.isWindows || !AppIdentity.isDev) return null;
    var directory = Directory(executableDirPath);
    for (var depth = 0; depth < 8; depth++) {
      final pubspecPath = join(directory.path, 'pubspec.yaml');
      if (File(pubspecPath).existsSync()) return directory.path;

      final parent = directory.parent;
      if (parent.path == directory.path) break;
      directory = parent;
    }

    return null;
  }

  Future<String?> get downloadDirPath async {
    final directory = await downloadDir.future;
    return directory?.path;
  }

  Future<String> get homeDirPath async {
    final directory = await dataDir.future;
    return directory.path;
  }

  Future<String> get lockFilePath async {
    final directory = await dataDir.future;
    return join(directory.path, '${AppIdentity.dataDirName}.lock');
  }

  Future<String> get controlSocketPath async {
    final directory = await dataDir.future;
    return join(directory.path, '${AppIdentity.dataDirName}.control.sock');
  }

  Future<String> get controlPortFilePath async {
    final directory = await dataDir.future;
    return join(directory.path, '${AppIdentity.dataDirName}.control.port');
  }

  Future<String> get sharedPreferencesPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'shared_preferences.json');
  }

  Future<String> get appConfigPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'config.json');
  }

  Future<String> get speedTestPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'speed_test.json');
  }

  Future<String> get toolHistoryPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'toolbox_history.json');
  }

  Future<String> get iconSetsPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'icon_sets.json');
  }

  Future<String> get helperAuthKeyPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'helper_auth.key');
  }

  Future<String> get profilesPath async {
    final directory = await dataDir.future;
    return join(directory.path, profilesDirectoryName);
  }

  Future<String> getProfilePath(String id) async {
    final directory = await profilesPath;
    return join(directory, '$id.yaml');
  }

  Future<String> getScriptPath(String id) async {
    final directory = await dataDir.future;
    return join(directory.path, 'scripts', '${basename(id)}.js');
  }

  Future<String> getProvidersDirPath(String id) async {
    final directory = await profilesPath;
    return join(directory, 'providers', id);
  }

  Future<String> getProvidersFilePath(
    String id,
    String type,
    String url,
  ) async {
    final directory = await profilesPath;
    return join(directory, 'providers', id, type, url.toMd5());
  }

  Future<String> get tempPath async {
    final directory = await tempDir.future;
    return directory.path;
  }

  Future<String> get relayPath async {
    final directory = Directory(join(await homeDirPath, 'relay'));
    await directory.create(recursive: true);
    return directory.path;
  }

  Future<String> get wallpaperPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'wallpaper');
  }

  Future<String> get uiPath async {
    final directory = await dataDir.future;
    return join(directory.path, 'ui');
  }
}

final appPath = AppPath();
