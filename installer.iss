; Instalador de recorder_moment (Inno Setup 6).
;
; Uso (con el programa ya compilado en build\):
;   "%LOCALAPPDATA%\Programs\Inno Setup 6\ISCC.exe" installer.iss
; Deja dist\recorder_moment_setup.exe.
;
; Se instala solo para el usuario (no pide administrador) en
; %LOCALAPPDATA%\Programs\recorder_moment, con acceso en el menu Inicio y
; desinstalador. Los clips y los ajustes (%APPDATA%) no se tocan al desinstalar.

#define AppName "recorder_moment"
#define AppVersion "1.3.1"

[Setup]
AppId={{6F2C4B1E-8A3D-4E7F-9B21-5D0C7A9E3F14}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=NULL693-alt
AppPublisherURL=https://github.com/NULL693-alt/recorder_moment
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=dist
OutputBaseFilename=recorder_moment_setup
SetupIconFile=resources\app.ico
UninstallDisplayIcon={app}\recorder.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; Si el programa esta abierto, el instalador pide cerrarlo (mismo mutex que main.cpp).
AppMutex=Local\recorder_moment_instance
CloseApplications=yes

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "Crear un acceso directo en el escritorio"; Flags: unchecked

[Files]
Source: "build\recorder.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\avcodec-*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\avformat-*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\avutil-*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\swresample-*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\swscale-*.dll"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\recorder.exe"
Name: "{group}\Desinstalar {#AppName}"; Filename: "{uninstallexe}"
Name: "{userdesktop}\{#AppName}"; Filename: "{app}\recorder.exe"; Tasks: desktopicon

[Registry]
; "Iniciar con Windows" lo anota el propio programa; al desinstalar se borra.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "recorder_moment"; Flags: uninsdeletevalue dontcreatekey

[Run]
Filename: "{app}\recorder.exe"; Description: "Abrir {#AppName}"; Flags: nowait postinstall skipifsilent
