const _useDevIdentity = bool.fromEnvironment('APP_DEV');
const _useStandardBuild = bool.fromEnvironment('APP_STANDARD');

/// Single source of truth for the Zaneon product identity.
///
/// Zaneon is a fork of Bettbox (GPL-3.0); the upstream attribution lives in
/// README.md / LICENSE and must be kept. The names below are deliberately
/// independent from Bettbox's so both clients can coexist on one machine:
/// main executable (Zaneon.exe), core executable (ZaneonCore.exe), helper
/// executable/service (ZaneonHelperService.exe / ZaneonHelperService),
/// data directory (%APPDATA%\Zaneon on Windows) and TUN device (Zaneon).
/// Build-side counterparts that must stay in sync: setup.dart
/// (Build.appName), windows/CMakeLists.txt (BINARY_NAME + install rules),
/// windows/runner/Runner.rc, windows/packaging/exe/*, .github/workflows/
/// build.yaml and the helper allowlists in services/helper/src/.
class AppIdentity {
  static const isDev = _useDevIdentity;
  static const isStandard = _useStandardBuild;

  static const productName = 'Zaneon';
  static const devSuffix = 'Dev';
  static const packageId = 'app.zaneon';

  static const compactName = isDev ? '$productName$devSuffix' : productName;
  static const displayName = isDev ? 'Zaneon Dev' : 'Zaneon';
  static const mainExecutableName = productName;
  static const coreExecutableName = '${compactName}Core';
  static const dataDirName = compactName;
  // Independent from Bettbox so both clients can coexist on Windows.
  static const tunDeviceName = isDev ? 'ZaneonDev' : 'Zaneon';

  /// Pre-0.1.3 Zaneon builds (and upstream Bettbox) stored Windows data
  /// under %APPDATA%\com.appshub\<legacyDataDirName>. Used only as a
  /// read/copy migration source in AppPath; never written to or deleted.
  static const legacyDataDirName = isDev ? 'BettboxDev' : 'Bettbox';
}

class WindowsHelperIdentity {
  // Independent from Bettbox's BettboxHelperService / Bettbox.Helper.
  // The helper executable file name is '$serviceName.exe'
  // (ZaneonHelperService.exe / ZaneonDevHelperService.exe).
  static const serviceName = AppIdentity.isDev
      ? 'ZaneonDevHelperService'
      : 'ZaneonHelperService';
  static const pipeName = AppIdentity.isDev
      ? r'\\.\pipe\ZaneonDev.Helper'
      : r'\\.\pipe\Zaneon.Helper';
}
