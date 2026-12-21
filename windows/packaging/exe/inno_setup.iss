; Zaneon installer. AppId is Zaneon's own (independent from Bettbox since
; v0.1.2), so this installer neither upgrades nor removes a Bettbox
; installation: a pre-existing Bettbox uninstall entry, its install
; directory and its %APPDATA%\com.appshub\Bettbox data are left untouched
; and must be removed manually via Bettbox's own uninstaller if desired.
; Zaneon <= 0.1.2 used the same AppId, so upgrading those is in-place;
; stale Bettbox.exe/BettboxCore.exe/BettboxHelperService.exe files from
; such an install are removed in CurStepChanged below.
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
CloseApplicationsFilter={{EXECUTABLE_NAME}},{{CORE_EXECUTABLE_NAME}},{{HELPER_EXECUTABLE_NAME}}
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

function InitializeSetup(): Boolean;
begin
  Result := True;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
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
begin
  { Zaneon <= 0.1.2 shipped Bettbox.exe / BettboxCore.exe /
    BettboxHelperService.exe in this same install directory (same AppId).
    Remove those stale copies so they cannot be launched by old shortcuts;
    this only touches {app}, never a separate Bettbox installation. }
  SetArrayLength(StaleFiles, 3);
  StaleFiles[0] := ExpandConstant('{app}\Bettbox.exe');
  StaleFiles[1] := ExpandConstant('{app}\BettboxCore.exe');
  StaleFiles[2] := ExpandConstant('{app}\BettboxHelperService.exe');
  for i := 0 to GetArrayLength(StaleFiles)-1 do
  begin
    if FileExists(StaleFiles[i]) then
      DeleteFile(StaleFiles[i]);
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    RemoveStaleLegacyExecutables;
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