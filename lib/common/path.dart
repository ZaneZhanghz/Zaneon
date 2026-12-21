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
      getApplicationSupportDirectory().then((value) {
        if (system.isWindows) {
          // path_provider returns %APPDATA%\<CompanyName>\<ProductName>
          // (from Runner.rc); derive %APPDATA% from it instead of trusting
          // those strings, so the data directory is always
          // %APPDATA%\Zaneon (ZaneonDev for dev builds), independent from
          // Bettbox's %APPDATA%\com.appshub\Bettbox.
          final appDataPath = value.parent.parent.path;
          final dir = _resolveWindowsDataDir(appDataPath);
          _resolvedDataDirPath = dir.path;
          dataDir.complete(dir);
        } else {
          _resolvedDataDirPath = value.path;
          dataDir.complete(value);
        }
      });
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

  /// Resolves the Windows data directory, migrating pre-0.1.3 data.
  ///
  /// New location: %APPDATA%\Zaneon (ZaneonDev for dev builds).
  /// Legacy location: %APPDATA%\com.appshub\Bettbox (BettboxDev for dev),
  /// shared by upstream Bettbox and Zaneon <= 0.1.2.
  ///
  /// If the new directory is missing/empty and the legacy one has data,
  /// the legacy contents are *copied* over (lock/control files skipped).
  /// The legacy directory is never modified or deleted, so Bettbox keeps
  /// working untouched. If the copy fails, the legacy directory is used
  /// as-is for this run (continue reading existing data) rather than
  /// starting empty.
  static Directory _resolveWindowsDataDir(String appDataPath) {
    final newDir = Directory(join(appDataPath, AppIdentity.dataDirName));
    if (!_isEmptyDir(newDir)) return newDir;

    final legacyCandidates = [
      Directory(
        join(appDataPath, 'com.appshub', AppIdentity.legacyDataDirName),
      ),
      // Older path_provider layouts flattened the company segment.
      if (!AppIdentity.isDev)
        Directory(join(appDataPath, 'com.appshub.bettbox')),
    ];
    for (final legacyDir in legacyCandidates) {
      if (_isEmptyDir(legacyDir)) continue;
      try {
        _copyDirSync(legacyDir, newDir);
        // Verify the files that carry user state actually landed; if the
        // legacy dir had them but the copy does not, treat as failure.
        for (final name in ['config.json', 'shared_preferences.json']) {
          if (File(join(legacyDir.path, name)).existsSync() &&
              !File(join(newDir.path, name)).existsSync()) {
            throw FileSystemException('Migration incomplete', name);
          }
        }
        return newDir;
      } catch (e) {
        commonPrint.warn(
          'Windows data migration from ${legacyDir.path} failed ($e); '
          'continuing with the legacy directory for this run.',
          module: 'System',
        );
        return legacyDir;
      }
    }
    return newDir;
  }

  static bool _isEmptyDir(Directory dir) {
    if (!dir.existsSync()) return true;
    try {
      return dir.listSync().every((entity) {
        final name = basename(entity.path);
        return name == '.keep' ||
            name.endsWith('.lock') ||
            name.endsWith('.control.sock') ||
            name.endsWith('.control.port');
      });
    } catch (_) {
      return false;
    }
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
