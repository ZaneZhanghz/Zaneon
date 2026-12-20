const _useDevIdentity = bool.fromEnvironment('APP_DEV');
const _useStandardBuild = bool.fromEnvironment('APP_STANDARD');

class AppIdentity {
  static const isDev = _useDevIdentity;
  static const isStandard = _useStandardBuild;

  static const productName = 'Bettbox';
  static const devSuffix = 'Dev';
  static const packageId = 'app.zaneon';

  static const compactName = isDev ? '$productName$devSuffix' : productName;
  static const displayName = isDev ? 'Zaneon Dev' : 'Zaneon';
  static const mainExecutableName = productName;
  static const coreExecutableName = '${compactName}Core';
  static const dataDirName = compactName;
  // Independent from Bettbox so both clients can coexist on Windows.
  static const tunDeviceName = isDev ? 'ZaneonDev' : 'Zaneon';
}

class WindowsHelperIdentity {
  // Independent from Bettbox's BettboxHelperService / Bettbox.Helper.
  static const serviceName = AppIdentity.isDev
      ? 'ZaneonDevHelperService'
      : 'ZaneonHelperService';
  static const pipeName = AppIdentity.isDev
      ? r'\\.\pipe\ZaneonDev.Helper'
      : r'\\.\pipe\Zaneon.Helper';
}
