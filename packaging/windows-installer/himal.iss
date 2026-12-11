; HIMAL Video Player — Windows installer (Inno Setup)
; Build: ISCC.exe /DMyAppExeName=<exe> /DMyAppVersion=<x.y.z> packaging\windows-installer\himal.iss
; Source folder is the Flutter release output (generated in CI by `flutter create`).

#define MyAppName "HIMAL Video Player"
#define MyAppPublisher "HIMAL — Nepali for everyone"
#define MyAppURL "https://github.com/khemraj73-coder/himal-video-player"

#ifndef MyAppExeName
  #define MyAppExeName "himal_video_player.exe"
#endif

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

[Setup]
; NOTE: AppId must stay stable across versions so upgrades update in place.
AppId={{9F3C2A71-4B6D-4E2A-9C1F-7D5E8A0B1234}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
DefaultDirName={localappdata}\Programs\HIMAL Video Player
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\..\build\windows\installer
OutputBaseFilename=himal-windows-installer
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#MyAppName}
UninstallDisplayIcon={app}\{#MyAppExeName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Launch HIMAL Video Player"; Flags: nowait postinstall skipifsilent
