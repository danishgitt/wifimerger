; Inno Setup script. Built by scripts/build.ps1 (needs dist/ filled first):
;   ISCC /DVersion=0.1.0 installer\wifimerger.iss
#ifndef Version
  #define Version "0.0.0"
#endif

[Setup]
AppId={{4D7B9E2A-1C83-4A65-B9E4-7F2C8A1D3E56}
AppName=WiFiMerger
AppVersion={#Version}
AppVerName=WiFiMerger {#Version}
AppPublisher=WiFiMerger Contributors
#ifdef RepoUrl
AppPublisherURL={#RepoUrl}
AppSupportURL={#RepoUrl}/issues
AppUpdatesURL={#RepoUrl}/releases
#endif
VersionInfoVersion={#Version}
DefaultDirName={autopf}\WiFiMerger
DefaultGroupName=WiFiMerger
DisableProgramGroupPage=yes
; The TUN adapter and routes need admin, and so does writing to Program Files.
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
LicenseFile=LICENSE
InfoBeforeFile=installer\privacy.txt
SourceDir=..
OutputDir=dist
OutputBaseFilename=wifimerger-setup-{#Version}
UninstallDisplayIcon={app}\wifimerger.ico
CloseApplications=no
; Uninstall removes %LOCALAPPDATA%\wifimerger (status/log files) of the user who installed.
UsedUserAreasWarning=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "ispnames"; Description: "Show ISP names (asks ipwho.is who provides each connection)"; GroupDescription: "Privacy:"
Name: "autostart"; Description: "Start WiFiMerger when I sign in (no UAC prompt)"; GroupDescription: "Startup:"; Flags: unchecked
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Shortcuts:"; Flags: unchecked

[Files]
Source: "dist\wifimerger.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "dist\wifimerger-tray.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "dist\wintun.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "dist\wintun-LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "dist\wifimerger.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "THIRD-PARTY-NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "README.md"; DestDir: "{app}"; Flags: ignoreversion isreadme

[Icons]
Name: "{autoprograms}\WiFiMerger"; Filename: "{app}\wifimerger-tray.exe"; IconFilename: "{app}\wifimerger.ico"; Comment: "Use all your network adapters at once"
Name: "{autodesktop}\WiFiMerger"; Filename: "{app}\wifimerger-tray.exe"; IconFilename: "{app}\wifimerger.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\wifimerger.exe"; Parameters: "isp-names off"; Flags: runhidden runasoriginaluser; Check: TurnIspNamesOff
Filename: "{app}\wifimerger.exe"; Parameters: "isp-names off"; Flags: runhidden; Check: TurnIspNamesOff
Filename: "{app}\wifimerger.exe"; Parameters: "isp-names on"; Flags: runhidden runasoriginaluser; Check: TurnIspNamesOn
Filename: "{app}\wifimerger.exe"; Parameters: "isp-names on"; Flags: runhidden; Check: TurnIspNamesOn
Filename: "{app}\wifimerger.exe"; Parameters: "autostart on"; Flags: runhidden; Tasks: autostart; StatusMsg: "Enabling start at sign-in..."
Filename: "{app}\wifimerger-tray.exe"; Description: "Start WiFiMerger now"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{app}\wifimerger.exe"; Parameters: "autostart off"; Flags: runhidden; RunOnceId: "AutostartOff"

[UninstallDelete]
Type: filesandordirs; Name: "{localappdata}\wifimerger"

[Code]
var PreviousIspNames: String;

procedure InitializeWizard;
begin
  PreviousIspNames := GetPreviousData('IspNames', 'on');
end;

procedure RegisterPreviousData(PreviousDataKey: Integer);
begin
  if WizardIsTaskSelected('ispnames') then
    SetPreviousData(PreviousDataKey, 'IspNames', 'on')
  else
    SetPreviousData(PreviousDataKey, 'IspNames', 'off');
end;

function TurnIspNamesOff: Boolean;
begin
  Result := (not WizardIsTaskSelected('ispnames')) and (PreviousIspNames <> 'off');
end;

function TurnIspNamesOn: Boolean;
begin
  Result := WizardIsTaskSelected('ispnames') and (PreviousIspNames = 'off');
end;

procedure StopWiFiMerger;
var
  rc: Integer;
begin
  if FileExists(ExpandConstant('{app}\wifimerger.exe')) then
    Exec(ExpandConstant('{app}\wifimerger.exe'), 'quit', '', SW_HIDE, ewWaitUntilTerminated, rc);
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM wifimerger-tray.exe', '', SW_HIDE, ewWaitUntilTerminated, rc);
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM wifimerger.exe', '', SW_HIDE, ewWaitUntilTerminated, rc);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  StopWiFiMerger;
  Result := '';
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    StopWiFiMerger;
end;
