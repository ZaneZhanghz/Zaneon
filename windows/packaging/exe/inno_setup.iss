; Zaneon installer. AppId is Zaneon's own (independent from Bettbox since
; v0.1.2), so this installer neither upgrades nor removes a Bettbox
; installation: a pre-existing Bettbox uninstall entry, its install
; directory and its %APPDATA%\com.appshub\Bettbox data are left untouched
; and must be removed manually via Bettbox's own uninstaller if desired.
; v0.1.2 already used this AppId, so upgrading it is in-place and Inno
; takes over its uninstall entry automatically. v0.1.1 and earlier used
; the legacy AppId 728B3532-C74B-4870-9068-BE70FE1LITES; that uninstall
; entry is removed below only when its InstallLocation is this same
; install directory. Stale Bettbox.exe/BettboxCore.exe/
; BettboxHelperService.exe files from such an install are likewise
; removed, legacy processes are killed only when their executable path
; is inside this install directory, and the legacy BettboxHelperService
; is deleted only when its ImagePath points into this directory, never
; when they belong to a separate Bettbox installation elsewhere.
[Setup]
AppId={{APP_ID}}
AppVersion={{APP_VERSION}}
AppName={{DISPLAY_NAME}}
AppPublisher={{PUBLISHER_NAME}}
AppPublisherURL={{PUBLISHER_URL}}
AppSupportURL={{PUBLISHER_URL}}
AppUpdatesURL={{PUBLISHER_URL}}
DefaultDirName={{INSTALL_DIR_NAME}}
DisableProgramGroupPage=yes
OutputDir=.
OutputBaseFilename={{OUTPUT_BASE_FILENAME}}
Compression=lzma
SolidCompression=yes
SetupIconFile={{SETUP_ICON_FILE}}
UninstallDisplayIcon={app}\{{EXECUTABLE_NAME}}
WizardStyle=modern
PrivilegesRequired={{PRIVILEGES_REQUIRED}}
ArchitecturesAllowed={{ARCH}}
ArchitecturesInstallIn64BitMode={{ARCH}}
CloseApplications=yes
CloseApplicationsFilter={{EXECUTABLE_NAME}},{{CORE_EXECUTABLE_NAME}},{{HELPER_EXECUTABLE_NAME}},Bettbox.exe,BettboxCore.exe,BettboxHelperService.exe
SetupLogging=yes

[Code]
var
  ShouldCleanUserData: Boolean;

function IsProcessRunning(ProcessName: String): Boolean;
var
  ResultCode: Integer;
begin
  Exec('cmd.exe', '/c tasklist /fi "imagename eq ' + ProcessName + '" 2>nul | find /i "' + ProcessName + '" >nul', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := (ResultCode = 0);
end;

procedure ForceKillProcesses(IsUninstall: Boolean);
var
  ResultCode: Integer;
  WaitCount: Integer;
begin
  { Try to elegantly exit the main app using --exit parameter }
  if FileExists(ExpandConstant('{app}\{{EXECUTABLE_NAME}}')) and IsProcessRunning('{{EXECUTABLE_NAME}}') then
  begin
    if IsUninstall then
      UninstallProgressForm.StatusLabel.Caption := CustomMessage('ShuttingDownRunningApp')
    else
      WizardForm.StatusLabel.Caption := CustomMessage('ShuttingDownRunningApp');
    Exec(ExpandConstant('{app}\{{EXECUTABLE_NAME}}'), '--exit', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);

    { Wait up to 10 seconds for the main app and core to exit }
    WaitCount := 0;
    while (WaitCount < 20) and (IsProcessRunning('{{EXECUTABLE_NAME}}') or IsProcessRunning('{{CORE_EXECUTABLE_NAME}}')) do
    begin
      Sleep(500);
      WaitCount := WaitCount + 1;
    end;
  end;

  if IsProcessRunning('{{HELPER_EXECUTABLE_NAME}}') then
  begin
    Exec('sc', 'stop {{HELPER_SERVICE_NAME}}', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);

    WaitCount := 0;
    while (WaitCount < 5) and IsProcessRunning('{{HELPER_EXECUTABLE_NAME}}') do
    begin
      Sleep(400);
      WaitCount := WaitCount + 1;
    end;

    if IsProcessRunning('{{HELPER_EXECUTABLE_NAME}}') then
      Exec('taskkill', '/f /im {{HELPER_EXECUTABLE_NAME}}', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  end;

  { Fallback: force-kill if still running }
  if IsProcessRunning('{{EXECUTABLE_NAME}}') then
    Exec('taskkill', '/f /im {{EXECUTABLE_NAME}}', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);

  if IsProcessRunning('{{CORE_EXECUTABLE_NAME}}') then
    Exec('taskkill', '/f /im {{CORE_EXECUTABLE_NAME}}', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);

  WaitCount := 0;
  while (WaitCount < 4) and (IsProcessRunning('{{EXECUTABLE_NAME}}') or IsProcessRunning('{{CORE_EXECUTABLE_NAME}}')) do
  begin
    Sleep(500);
    WaitCount := WaitCount + 1;
  end;
end;

procedure CleanWintunDevices;
var
  ResultCode: Integer;
  PowerShellScript: String;
  TempScriptPath: String;
begin
  PowerShellScript := 
    '$ErrorActionPreference = ''SilentlyContinue'';' + #13#10 +
    'Write-Host "Cleaning old Wintun/Zaneon network adapters...";' + #13#10 +
    '$adapters = Get-NetAdapter | Where-Object {' + #13#10 +
    '$_.Name -like "*Zaneon*"' + #13#10 +
    '};' + #13#10 +
    'if ($adapters) {' + #13#10 +
    '  foreach ($adapter in $adapters) {' + #13#10 +
    '    Write-Host "Removing adapter: $($adapter.Name) - $($adapter.InterfaceDescription)";' + #13#10 +
    '    try {' + #13#10 +
    '      $adapter | Disable-NetAdapter -Confirm:$false -ErrorAction Stop;' + #13#10 +
    '      Start-Sleep -Milliseconds 500;' + #13#10 +
    '      $adapter | Remove-NetAdapter -Confirm:$false -ErrorAction Stop;' + #13#10 +
    '      Write-Host "Successfully removed: $($adapter.Name)";' + #13#10 +
    '    } catch {' + #13#10 +
    '      Write-Host "Failed to remove $($adapter.Name): $_";' + #13#10 +
    '    }' + #13#10 +
    '  }' + #13#10 +
    '} else {' + #13#10 +
    '  Write-Host "No old adapters found.";' + #13#10 +
    '}' + #13#10 +
    'Write-Host "Cleanup completed.";';
  
  TempScriptPath := ExpandConstant('{tmp}\clean_wintun.ps1');
  SaveStringToFile(TempScriptPath, PowerShellScript, False);

  Exec('powershell.exe', 
    '-NoProfile -ExecutionPolicy Bypass -File "' + TempScriptPath + '"', 
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  
  DeleteFile(TempScriptPath);
end;

function ShouldRelaunch: Boolean;
begin
  Result := WizardSilent and (ExpandConstant('{param:relaunch|0}') = '1');
end;

function GenerateAuthKey: String;
var
  i: Integer;
  HexChars: String;
begin
  HexChars := '0123456789abcdef';
  Result := '';
  for i := 1 to 64 do
  begin
    Result := Result + Copy(HexChars, Random(16) + 1, 1);
  end;
end;

procedure RegisterHelperService;
var
  ResultCode: Integer;
  HelperPath: String;
  ServiceName: String;
  PipeName: String;
  AuthKey: String;
  ExistingEnv: String;
  EnvData: String;
  P: Integer;
begin
  ServiceName := '{{HELPER_SERVICE_NAME}}';
  PipeName := '{{HELPER_PIPE_NAME}}';
  if (PipeName = '') or (Pos('{' + '{', PipeName) > 0) then
  begin
    if Pos('Dev', ServiceName) > 0 then
      PipeName := '\\.\pipe\ZaneonDev.Helper'
    else
      PipeName := '\\.\pipe\Zaneon.Helper';
  end;
  HelperPath := ExpandConstant('{app}\{{HELPER_EXECUTABLE_NAME}}');
  
  Exec('sc', 'stop ' + ServiceName, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('sc', 'config ' + ServiceName + ' binPath= "' + HelperPath + '" start= auto', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  if ResultCode <> 0 then
  begin
    Exec('sc', 'create ' + ServiceName + ' binPath= "' + HelperPath + '" start= auto', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  end;

  AuthKey := '';
  if RegQueryMultiStringValue(HKEY_LOCAL_MACHINE, 'SYSTEM\CurrentControlSet\Services\' + ServiceName, 'Environment', ExistingEnv) then
  begin
    P := Pos('HELPER_AUTH_KEY=', ExistingEnv);
    if P > 0 then
    begin
      AuthKey := Copy(ExistingEnv, P + Length('HELPER_AUTH_KEY='), 64);
    end;
  end;

  if Length(AuthKey) <> 64 then
  begin
    AuthKey := GenerateAuthKey;
  end;

  EnvData := 'HELPER_AUTH_KEY=' + AuthKey + #0 +
             'HELPER_SERVICE_NAME=' + ServiceName + #0 +
             'HELPER_PIPE_NAME=' + PipeName;

  RegWriteMultiStringValue(HKEY_LOCAL_MACHINE, 'SYSTEM\CurrentControlSet\Services\' + ServiceName, 'Environment', EnvData);

  Exec('sc', 'start ' + ServiceName, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

procedure UnregisterHelperService;
var
  ResultCode: Integer;
  ServiceName: String;
begin
  ServiceName := '{{HELPER_SERVICE_NAME}}';
  
  Exec('sc', 'stop ' + ServiceName, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('sc', 'delete ' + ServiceName, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

function CoreFirewallRuleArgs: String;
begin
  Result := 'name="{{DISPLAY_NAME}} Core" program="' + ExpandConstant('{app}\{{CORE_EXECUTABLE_NAME}}') + '"';
end;

procedure UnregisterCoreFirewallRule;
var
  ResultCode: Integer;
begin
  Exec('netsh', 'advfirewall firewall delete rule ' + CoreFirewallRuleArgs, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

procedure UnregisterTaskScheduler;
var
  ResultCode: Integer;
  TaskNames: TArrayOfString;
  i: Integer;
begin
  TaskNames := ['{{TASK_NAME}}'];
  
  for i := 0 to GetArrayLength(TaskNames)-1 do
  begin
    Exec('schtasks', '/Delete /TN ' + TaskNames[i] + ' /F', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  end;
end;

procedure CleanRegistry;
var
  RegistryKeys: TArrayOfString;
  i: Integer;
begin
  { Zaneon only. The legacy Bettbox keys (Software\com.appshub.bettbox,
    Software\com.appshub\Bettbox, Software\Bettbox) belong to upstream
    Bettbox / pre-0.1.3 data and must never be deleted by this installer. }
  SetArrayLength(RegistryKeys, 2);
  RegistryKeys[0] := 'Software\app.zaneon';
  RegistryKeys[1] := 'Software\Zaneon';
  
  for i := 0 to GetArrayLength(RegistryKeys)-1 do
  begin
    RegDeleteKeyIncludingSubkeys(HKCU, RegistryKeys[i]);
  end;
end;

procedure CleanUserData;
var
  UserDataPaths: TArrayOfString;
  i: Integer;
  AppDataPath: String;
begin
  AppDataPath := ExpandConstant('{userappdata}');
  
  { Zaneon only (%APPDATA%\Zaneon, see AppPath in lib/common/path.dart).
    The legacy %APPDATA%\com.appshub\Bettbox directory is the migration
    source for pre-0.1.3 data and may still belong to a coexisting
    Bettbox install; never delete it here. }
  SetArrayLength(UserDataPaths, 1);
  UserDataPaths[0] := AppDataPath + '\Zaneon';
  
  for i := 0 to GetArrayLength(UserDataPaths)-1 do
  begin
    if DirExists(UserDataPaths[i]) then
    begin
      DelTree(UserDataPaths[i], True, True, True);
    end;
  end;
  
end;

function LegacyExecutablePresent: Boolean;
begin
  Result := FileExists(ExpandConstant('{app}\Bettbox.exe')) or
    FileExists(ExpandConstant('{app}\BettboxCore.exe')) or
    FileExists(ExpandConstant('{app}\BettboxHelperService.exe'));
end;

function NormalizeDirPath(Path: String): String;
begin
  Result := Lowercase(Trim(Path));
  while (Length(Result) > 3) and (Result[Length(Result)] = '\') do
    Delete(Result, Length(Result), 1);
end;

function ImagePathInAppDir(ImagePath: String): Boolean;
var
  CleanPath: String;
begin
  // ImagePath is an absolute path, possibly quoted and possibly followed
  // by arguments. It counts as ours only when it starts with this
  // install directory (a substring match anywhere could be fooled by a
  // longer path that merely contains the install directory).
  CleanPath := Trim(ImagePath);
  if (Length(CleanPath) > 0) and (CleanPath[1] = '"') then
    Delete(CleanPath, 1, 1);
  Result := Pos(NormalizeDirPath(ExpandConstant('{app}')) + '\',
    Lowercase(CleanPath)) = 1;
end;

procedure DeleteLegacyHelperService;
var
  ResultCode: Integer;
  ImagePath: String;
begin
  // Zaneon <= 0.1.2 registered its helper as BettboxHelperService. Delete
  // that service only when its ImagePath points into this install
  // directory; a BettboxHelperService belonging to a separate Bettbox
  // installation elsewhere must keep running untouched.
  if not RegQueryStringValue(HKEY_LOCAL_MACHINE,
      'SYSTEM\CurrentControlSet\Services\BettboxHelperService',
      'ImagePath', ImagePath) then
    Exit;
  if not ImagePathInAppDir(ImagePath) then
  begin
    Log('Keeping BettboxHelperService: ImagePath is outside the install ' +
      'directory: ' + ImagePath);
    Exit;
  end;
  Exec('sc', 'stop BettboxHelperService', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('sc', 'delete BettboxHelperService', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  // Re-confirm: a service that was still running is only marked for
  // deletion and its registry key survives until it exits or reboots.
  if RegQueryStringValue(HKEY_LOCAL_MACHINE,
      'SYSTEM\CurrentControlSet\Services\BettboxHelperService',
      'ImagePath', ImagePath) and ImagePathInAppDir(ImagePath) then
    Log('WARNING: BettboxHelperService still registered after delete ' +
      'attempt (ImagePath: ' + ImagePath + '); it may be pending ' +
      'deletion until the process exits or the machine reboots.');
end;

procedure StopLegacyProcesses;
var
  ResultCode: Integer;
  AppDir: String;
  Script: String;
  TempScriptPath: String;
begin
  // Kill by executable path, not by image name: taskkill /im would also
  // kill a coexisting Bettbox installed in another directory. No
  // graceful --exit either, since the legacy control channel is shared
  // with Bettbox. Runs unconditionally (not gated on the legacy exe
  // files still being present) so a legacy process whose file was
  // already deleted is still stopped before files are copied/removed.
  AppDir := ExpandConstant('{app}');
  StringChangeEx(AppDir, '''', '''''', True);
  Script :=
    '$ErrorActionPreference = ''SilentlyContinue'';' + #13#10 +
    '$appDir = ''' + AppDir + ''';' + #13#10 +
    'foreach ($name in @(''Bettbox'', ''BettboxCore'', ''BettboxHelperService'')) {' + #13#10 +
    '  Get-Process -Name $name -ErrorAction SilentlyContinue |' + #13#10 +
    '    Where-Object { $_.Path -and $_.Path.StartsWith($appDir + ''\'', [System.StringComparison]::OrdinalIgnoreCase) } |' + #13#10 +
    '    Stop-Process -Force -ErrorAction SilentlyContinue' + #13#10 +
    '}';
  TempScriptPath := ExpandConstant('{tmp}\stop_legacy_zaneon.ps1');
  SaveStringToFile(TempScriptPath, Script, False);
  Exec('powershell.exe',
    '-NoProfile -ExecutionPolicy Bypass -File "' + TempScriptPath + '"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  DeleteFile(TempScriptPath);
end;

function InitializeSetup(): Boolean;
begin
  Result := True;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  DeleteLegacyHelperService;
  StopLegacyProcesses;
  ForceKillProcesses(False);
  Result := '';
end;

function InitializeUninstall(): Boolean;
var
  Response: Integer;
begin
  Response := MsgBox(CustomMessage('RemoveUserDataPrompt'), mbConfirmation, MB_YESNOCANCEL);
  
  if Response = IDCANCEL then
  begin
    Result := False;
  end
  else
  begin
    ShouldCleanUserData := (Response = IDYES);
    Result := True;
  end;
end;

procedure RemoveStaleLegacyExecutables;
var
  StaleFiles: TArrayOfString;
  i: Integer;
  Attempt: Integer;
begin
  // Zaneon <= 0.1.2 shipped Bettbox.exe / BettboxCore.exe /
  // BettboxHelperService.exe in this same install directory. Remove
  // those stale copies so they cannot be launched by old shortcuts;
  // this only touches the install directory, never a separate Bettbox
  // installation. Deletion is retried and re-confirmed: if a legacy
  // process survived the kill in PrepareToInstall, DeleteFile fails
  // silently while the image is locked, so a file that is still there
  // after the retries is logged instead of passing unnoticed.
  SetArrayLength(StaleFiles, 3);
  StaleFiles[0] := ExpandConstant('{app}\Bettbox.exe');
  StaleFiles[1] := ExpandConstant('{app}\BettboxCore.exe');
  StaleFiles[2] := ExpandConstant('{app}\BettboxHelperService.exe');
  for i := 0 to GetArrayLength(StaleFiles)-1 do
  begin
    Attempt := 0;
    while FileExists(StaleFiles[i]) and (Attempt < 5) do
    begin
      DeleteFile(StaleFiles[i]);
      if FileExists(StaleFiles[i]) then
        Sleep(400);
      Attempt := Attempt + 1;
    end;
    if FileExists(StaleFiles[i]) then
      Log('WARNING: stale legacy file still present after delete ' +
        'retries: ' + StaleFiles[i]);
  end;
end;

procedure CleanLegacyUninstallEntriesIn(RootKey: Integer; SubKey: String);
var
  KeyNames: TArrayOfString;
  i: Integer;
  FullKey: String;
  InstallLocation: String;
begin
  // Zaneon <= 0.1.1 used the legacy AppId
  // 728B3532-C74B-4870-9068-BE70FE1LITES, so its uninstall entry
  // survives next to the current one (v0.1.2 and later share the
  // current AppId and are taken over by Inno automatically). Remove
  // exactly that entry, and only when its InstallLocation is this same
  // install directory (trailing backslash and case ignored); an entry
  // pointing elsewhere, or with no InstallLocation to verify, is kept.
  // No other uninstall entries are scanned or touched.
  SetArrayLength(KeyNames, 2);
  KeyNames[0] := '{728B3532-C74B-4870-9068-BE70FE1LITES}_is1';
  KeyNames[1] := '728B3532-C74B-4870-9068-BE70FE1LITES_is1';
  for i := 0 to GetArrayLength(KeyNames) - 1 do
  begin
    FullKey := SubKey + '\' + KeyNames[i];
    if not RegQueryStringValue(RootKey, FullKey,
        'InstallLocation', InstallLocation) then
      Continue;
    if NormalizeDirPath(InstallLocation) <>
        NormalizeDirPath(ExpandConstant('{app}')) then
    begin
      Log('Keeping legacy uninstall entry ' + FullKey +
        ': InstallLocation "' + InstallLocation +
        '" is not the install directory.');
      Continue;
    end;
    Log('Removing legacy uninstall entry ' + FullKey +
      ' (InstallLocation matches the install directory).');
    RegDeleteKeyIncludingSubkeys(RootKey, FullKey);
  end;
end;

procedure CleanLegacyUninstallEntries;
begin
  CleanLegacyUninstallEntriesIn(HKEY_LOCAL_MACHINE,
    'Software\Microsoft\Windows\CurrentVersion\Uninstall');
  CleanLegacyUninstallEntriesIn(HKEY_LOCAL_MACHINE,
    'Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall');
  CleanLegacyUninstallEntriesIn(HKEY_CURRENT_USER,
    'Software\Microsoft\Windows\CurrentVersion\Uninstall');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    // Re-confirm the legacy cleanup after files are copied:
    // PrepareToInstall already killed legacy processes and deleted the
    // legacy service before copying, but a process that survived (or
    // was relaunched) would silently block deletion of the stale
    // executables, so stop/delete once more and verify the resulting
    // file and service state (warnings go to the setup log).
    StopLegacyProcesses;
    DeleteLegacyHelperService;
    RemoveStaleLegacyExecutables;
    if LegacyExecutablePresent then
      Log('WARNING: legacy Bettbox executables are still present in ' +
        'the install directory after ssPostInstall cleanup.');
    CleanLegacyUninstallEntries;
    RegisterHelperService;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
  begin
    ForceKillProcesses(True);
    CleanWintunDevices;
  end;
  
  if CurUninstallStep = usPostUninstall then
  begin
    UnregisterHelperService;
    UnregisterCoreFirewallRule;
    
    UnregisterTaskScheduler;
    
    if ShouldCleanUserData then
    begin
      CleanUserData;
      CleanRegistry;
    end;
  end;
end;

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
{% if LOCALES %}
{% for locale in LOCALES %}
{% if locale.lang == 'zh' %}
Name: "chineseSimplified"; MessagesFile: {% if locale.file %}{{ locale.file }}{% else %}"compiler:Languages\\ChineseSimplified.isl"{% endif %}
{% endif %}
{% endfor %}
{% endif %}

[CustomMessages]
english.ShuttingDownRunningApp=Shutting down running {{DISPLAY_NAME}}...
english.RemoveUserDataPrompt=Do you want to remove all user data?%n%nThis will remove:%n• Configuration files%n• Profiles and subscriptions%n• Settings and preferences%n• Registry entries%n%nThis action cannot be undone.
{% if LOCALES %}
{% for locale in LOCALES %}
{% if locale.lang == 'zh' %}
chineseSimplified.ShuttingDownRunningApp=正在关闭运行中的 {{DISPLAY_NAME}}...
chineseSimplified.RemoveUserDataPrompt=是否要删除所有用户数据？%n%n这将删除：%n• 配置文件%n• 代理配置与订阅%n• 设置和偏好%n• 注册表记录%n%n此操作无法撤销。
{% endif %}
{% endfor %}
{% endif %}

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: {% if CREATE_DESKTOP_ICON != true %}unchecked{% else %}checkedonce{% endif %}
[Files]
Source: "{{SOURCE_DIR}}\\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; NOTE: Don't use "Flags: ignoreversion" on any shared system files

[Icons]
Name: "{autoprograms}\\{{DISPLAY_NAME}}"; Filename: "{app}\\{{EXECUTABLE_NAME}}"
Name: "{autodesktop}\\{{DISPLAY_NAME}}"; Filename: "{app}\\{{EXECUTABLE_NAME}}"; Tasks: desktopicon
[Run]
Filename: "{app}\\{{EXECUTABLE_NAME}}"; Description: "{cm:LaunchProgram,{{DISPLAY_NAME}}}"; Flags: {% if PRIVILEGES_REQUIRED == 'admin' %}runascurrentuser{% endif %} nowait postinstall skipifsilent
Filename: "{app}\\{{EXECUTABLE_NAME}}"; Flags: {% if PRIVILEGES_REQUIRED == 'admin' %}runascurrentuser{% endif %} nowait; Check: ShouldRelaunch