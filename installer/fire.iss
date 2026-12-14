; Fire — Inno Setup installer script.
;
; This script is NOT meant to be compiled directly. Build it through
; scripts\build-installer.ps1, which parses product.json (the single source of product
; metadata) and writes product.generated.iss with the matching #define directives. That keeps
; the product name / version / publisher in exactly one place: bump product.json, re-run the
; script, and the value flows into the application (via build.rs) and this installer alike.
;
; product.generated.iss is produced by the build script (and git-ignored). If you are seeing a
; "could not open include file" error, you compiled this directly instead of via the script.
#include "product.generated.iss"

; Guards: confirm the generated include actually defined what we need (it always should).
#ifndef MyAppName
  #error product.generated.iss did not define MyAppName — re-run scripts\build-installer.ps1
#endif
#ifndef MyAppVersion
  #error product.generated.iss did not define MyAppVersion — re-run scripts\build-installer.ps1
#endif
#ifndef MyExeSource
  #error product.generated.iss did not define MyExeSource — re-run scripts\build-installer.ps1
#endif
#ifndef MyIconSource
  #error product.generated.iss did not define MyIconSource — re-run scripts\build-installer.ps1
#endif
#ifndef MyShellExtSource
  #error product.generated.iss did not define MyShellExtSource — re-run scripts\build-installer.ps1
#endif
#ifndef MyCliSource
  #error product.generated.iss did not define MyCliSource — re-run scripts\build-installer.ps1
#endif
#ifndef MyUpdaterSource
  #error product.generated.iss did not define MyUpdaterSource — re-run scripts\build-installer.ps1
#endif
#ifndef MyOutputBase
  #error product.generated.iss did not define MyOutputBase — re-run scripts\build-installer.ps1
#endif
#ifndef MyOutputDir
  #define MyOutputDir "dist"
#endif

; "Fire.Image" was the original single shared ProgID. It is now legacy: kept only so the
; installer can delete it on upgrade (the Registry section below removes it). Each format now
; gets its OWN ProgID ("Fire.png", "Fire.tga", …) whose friendly type name — the class key's
; default value, which the shell reads for Explorer's "Type" column — names the format ("PNG
; image", "Truevision TGA image", …) instead of one undifferentiated "Fire Image". Versionless
; on purpose: there is only ever one installed Fire.
#define FireProgId "Fire.Image"

[Setup]
; A stable AppId keeps upgrades/uninstall pointing at the same entry across versions. Never
; change it once shipped.
AppId={{8E9B2C4D-3F1A-4B6E-9C2D-7A5F1E0B8D34}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
AppCopyright={#MyAppCopyright}
VersionInfoVersion={#MyAppVersion}
VersionInfoProductName={#MyAppName}
VersionInfoProductVersion={#MyAppVersion}
VersionInfoCompany={#MyAppPublisher}
VersionInfoCopyright={#MyAppCopyright}

; Per-user install (no admin prompt) to match Fire's HKCU file-association model. {autopf}
; resolves to the per-user Programs folder under lowest privileges.
PrivilegesRequired=lowest
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
UninstallDisplayName={#MyAppName} {#MyAppVersion}
UninstallDisplayIcon={app}\{#MyAppExe}
SetupIconFile={#MyIconSource}
; Tell the shell to refresh icons/associations when our [Registry] entries change.
ChangesAssociations=yes
; And to reload the environment once [Code] has changed the user's Path (the "addtopath" task), so
; a terminal opened after Setup finds fire-cli without signing out. The uninstaller does the same.
ChangesEnvironment=yes
; An install over an earlier one starts from what that one picked (associations, fire-cli on the
; Path), as 3D Review's and Launcher's do; a first install from the defaults in [Tasks]. Fire updates
; itself by running this Setup silently (app-update), where nobody sees the ticks: starting from
; the defaults there would quietly bring back every association and Path entry the artist had
; turned off. The thumbnails are kept the same way ([Run], ThumbnailArgs).
UsePreviousTasks=yes
WizardStyle=modern

; Fire's own MIT license, shown on the wizard's license page. Paths here are relative to this
; .iss file, so ".." is the repo root.
LicenseFile=..\LICENSE
Compression=lzma2
SolidCompression=yes
OutputDir={#MyOutputDir}
; product.json's update.asset without ".exe": the one name every release carries, which installed
; copies update themselves from (fire-update).
OutputBaseFilename={#MyOutputBase}

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "{#MyExeSource}"; DestDir: "{app}"; DestName: "{#MyAppExe}"; Flags: ignoreversion
; The Explorer thumbnail provider. Installed whatever the thumbnails page says, so Settings ▸
; Thumbnails can switch formats on later without a reinstall. Explorer runs it inside a COM
; surrogate (dllhost.exe), which can hold it open across an upgrade: Setup's Restart Manager
; support (CloseApplications, on by default, *.dll in its filter) finds that surrogate and offers to
; close it. `restartreplace` would not help — it needs admin rights, and this install has none.
; (An update by fire-update meets none of this: it renames every installed file to .old first.)
Source: "{#MyShellExtSource}"; DestDir: "{app}"; Flags: ignoreversion
; fire-cli.exe, Asset Check's image checker: a console program beside fire.exe, as review3d-cli.exe
; sits beside 3d-review.exe. The "addtopath" task puts this folder on the user's PATH so it can be
; typed in a terminal. Asset Check does not rely on that: its setup records where fire-cli is
; (.git/asset-check/tools.env), so the hook never depends on a PATH it doesn't control.
Source: "{#MyCliSource}"; DestDir: "{app}"; Flags: ignoreversion
; fire-update.exe, the updater (app-update): fire.exe starts it when it opens a window, and it
; installs Fire's newer GitHub releases in the background by running this Setup silently.
Source: "{#MyUpdaterSource}"; DestDir: "{app}"; Flags: ignoreversion

; --- license notices -----------------------------------------------------------------------
; fire.exe is statically linked, so the binary installed above contains code from ~160 other
; projects. Their licenses (MIT/BSD attribution, and LGPL-3.0 for libheif/libde265) require the
; notices to travel with the binary, so a user who only ever runs Setup.exe still receives them.
; Not optional and not behind a task: dropping these makes the installed copy non-compliant.
; Paths are relative to this .iss file, so ".." is the repo root; the two notice documents
; live under docs/, the license texts under licenses/.
Source: "..\LICENSE";                    DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "..\docs\THIRD-PARTY-NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\docs\CREDITS.md";             DestDir: "{app}"; Flags: ignoreversion
Source: "..\licenses\*.txt";              DestDir: "{app}\licenses"; Flags: ignoreversion

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExe}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExe}"; Tasks: desktopicon

[Tasks]
; --- file associations: the headline option, one entry per format plus an "All" master ---
; The parent "assoc" is the "All supported image formats" toggle: checking it checks every
; child (Inno propagates a parent check to children), and individual formats can be toggled.
; All ticked by default, on every install: UsePreviousTasks=no, so an upgrade offers every
; format again rather than what was picked last time.
Name: "assoc";          Description: "All supported image formats"; GroupDescription: "Set {#MyAppName} as the default image viewer for:"
Name: "assoc\png";      Description: "PNG image (.png)"
Name: "assoc\jpeg";     Description: "JPEG image (.jpg, .jpeg, .jpe, .jfif)"
Name: "assoc\gif";      Description: "GIF image (.gif)"
Name: "assoc\bmp";      Description: "Bitmap image (.bmp, .dib)"
Name: "assoc\tiff";     Description: "TIFF image (.tif, .tiff, .tx)"
Name: "assoc\webp";     Description: "WebP image (.webp)"
Name: "assoc\ico";      Description: "Icon and cursor (.ico, .cur)"
Name: "assoc\tga";      Description: "Truevision TGA (.tga)"
Name: "assoc\qoi";      Description: "QOI image (.qoi)"
Name: "assoc\netpbm";   Description: "Netpbm (.ppm, .pgm, .pbm, .pnm, .pam)"
Name: "assoc\farbfeld"; Description: "Farbfeld (.ff)"
Name: "assoc\jxl";      Description: "JPEG XL (.jxl)"
Name: "assoc\hdr";      Description: "Radiance HDR (.hdr, .pic, .rgbe, .xyze)"
Name: "assoc\exr";      Description: "OpenEXR (.exr)"
Name: "assoc\dds";      Description: "DirectDraw Surface (.dds)"
Name: "assoc\ktx";      Description: "Khronos texture (.ktx, .ktx2)"
Name: "assoc\psd";      Description: "Photoshop document (.psd, .psb)"
Name: "assoc\heif";     Description: "HEIF / HEIC image (.heic, .heif)"
Name: "assoc\avif";     Description: "AVIF image (.avif)"
Name: "assoc\raw";      Description: "Camera raw — embedded preview (.cr2, .cr3, .nef, .arw, .dng, .raf, .orf, .rw2, …)"
; (Explorer thumbnails are not tasks: they get a wizard page of their own, built in [Code], so they
; are not lost at the bottom of this list.)
; --- shortcuts ---
Name: "desktopicon";    Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
; --- command line ---
; Checked by default: fire-cli is a console program, and a terminal is where it gets run. The
; work is in [Code] (UpdateUserPath): the install folder goes on the user's Path (HKCU, no admin),
; which puts fire.exe there too. Unticking it on a reinstall takes the folder back off; uninstall
; always does.
Name: "addtopath";      Description: "Add fire-cli to PATH"; GroupDescription: "Command line:"

[Registry]
; --- remove the legacy single shared ProgID from older installs -------------------------
; Every format now has its own ProgID (below); "Fire.Image" is obsolete. deletekey is a
; no-op on fresh installs (key absent) and, on upgrade, clears the old "Fire Image" type.
Root: HKCU; Subkey: "Software\Classes\{#FireProgId}"; ValueType: none; Flags: deletekey

; --- Default Programs capabilities (so Fire appears in Settings > Default apps) ---
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities"; ValueType: string; ValueName: "ApplicationName"; ValueData: "{#MyAppName}"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "{#MyAppName} — fast image viewer"
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities"; ValueType: string; ValueName: "ApplicationIcon"; ValueData: "{app}\{#MyAppExe},0"
Root: HKCU; Subkey: "Software\RegisteredApplications"; ValueType: string; ValueName: "{#MyAppName}"; ValueData: "Software\{#MyAppName}\Capabilities"; Flags: uninsdeletevalue

; --- per-format ProgIDs + associations ---------------------------------------------------
; For each selected format we register one ProgID class carrying:
;   - its friendly type name (the class key's default value) — this is what Explorer shows
;     in the "Type" column, so each format reads as e.g. "PNG image" / "Truevision TGA image";
;   - DefaultIcon (the Fire icon) and shell\open\command.
; And for every extension of that format:
;   - OpenWithProgids — adds Fire to the file's "Open with" list (additive, always safe).
;   - the .ext default ProgID — makes Fire the default where Windows has no protected
;     UserChoice yet (it never overrides an explicit user choice, by design).
;   - Capabilities\FileAssociations — lists the type under Fire in Default apps.

; PNG image — Fire.png
Root: HKCU; Subkey: "Software\Classes\Fire.png"; ValueType: string; ValueName: ""; ValueData: "PNG image"; Flags: uninsdeletekey; Tasks: assoc\png
Root: HKCU; Subkey: "Software\Classes\Fire.png\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\png
Root: HKCU; Subkey: "Software\Classes\Fire.png\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\png
Root: HKCU; Subkey: "Software\Classes\Fire.png\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\png
Root: HKCU; Subkey: "Software\Classes\.png\OpenWithProgids"; ValueType: none; ValueName: "Fire.png"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\png
Root: HKCU; Subkey: "Software\Classes\.png"; ValueType: string; ValueName: ""; ValueData: "Fire.png"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\png
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".png"; ValueData: "Fire.png"; Flags: uninsdeletevalue; Tasks: assoc\png

; JPEG image — Fire.jpeg
Root: HKCU; Subkey: "Software\Classes\Fire.jpeg"; ValueType: string; ValueName: ""; ValueData: "JPEG image"; Flags: uninsdeletekey; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\Fire.jpeg\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\Fire.jpeg\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\Fire.jpeg\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\.jpg\OpenWithProgids"; ValueType: none; ValueName: "Fire.jpeg"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\.jpg"; ValueType: string; ValueName: ""; ValueData: "Fire.jpeg"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\.jpeg\OpenWithProgids"; ValueType: none; ValueName: "Fire.jpeg"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\.jpeg"; ValueType: string; ValueName: ""; ValueData: "Fire.jpeg"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\.jpe\OpenWithProgids"; ValueType: none; ValueName: "Fire.jpeg"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\.jpe"; ValueType: string; ValueName: ""; ValueData: "Fire.jpeg"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\.jfif\OpenWithProgids"; ValueType: none; ValueName: "Fire.jpeg"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\Classes\.jfif"; ValueType: string; ValueName: ""; ValueData: "Fire.jpeg"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".jpg"; ValueData: "Fire.jpeg"; Flags: uninsdeletevalue; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".jpeg"; ValueData: "Fire.jpeg"; Flags: uninsdeletevalue; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".jpe"; ValueData: "Fire.jpeg"; Flags: uninsdeletevalue; Tasks: assoc\jpeg
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".jfif"; ValueData: "Fire.jpeg"; Flags: uninsdeletevalue; Tasks: assoc\jpeg

; GIF image — Fire.gif
Root: HKCU; Subkey: "Software\Classes\Fire.gif"; ValueType: string; ValueName: ""; ValueData: "GIF image"; Flags: uninsdeletekey; Tasks: assoc\gif
Root: HKCU; Subkey: "Software\Classes\Fire.gif\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\gif
Root: HKCU; Subkey: "Software\Classes\Fire.gif\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\gif
Root: HKCU; Subkey: "Software\Classes\Fire.gif\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\gif
Root: HKCU; Subkey: "Software\Classes\.gif\OpenWithProgids"; ValueType: none; ValueName: "Fire.gif"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\gif
Root: HKCU; Subkey: "Software\Classes\.gif"; ValueType: string; ValueName: ""; ValueData: "Fire.gif"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\gif
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".gif"; ValueData: "Fire.gif"; Flags: uninsdeletevalue; Tasks: assoc\gif

; Bitmap image — Fire.bmp
Root: HKCU; Subkey: "Software\Classes\Fire.bmp"; ValueType: string; ValueName: ""; ValueData: "Bitmap image"; Flags: uninsdeletekey; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\Classes\Fire.bmp\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\Classes\Fire.bmp\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\Classes\Fire.bmp\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\Classes\.bmp\OpenWithProgids"; ValueType: none; ValueName: "Fire.bmp"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\Classes\.bmp"; ValueType: string; ValueName: ""; ValueData: "Fire.bmp"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\Classes\.dib\OpenWithProgids"; ValueType: none; ValueName: "Fire.bmp"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\Classes\.dib"; ValueType: string; ValueName: ""; ValueData: "Fire.bmp"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".bmp"; ValueData: "Fire.bmp"; Flags: uninsdeletevalue; Tasks: assoc\bmp
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".dib"; ValueData: "Fire.bmp"; Flags: uninsdeletevalue; Tasks: assoc\bmp

; TIFF image — Fire.tiff
Root: HKCU; Subkey: "Software\Classes\Fire.tiff"; ValueType: string; ValueName: ""; ValueData: "TIFF image"; Flags: uninsdeletekey; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\Fire.tiff\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\Fire.tiff\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\Fire.tiff\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\.tif\OpenWithProgids"; ValueType: none; ValueName: "Fire.tiff"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\.tif"; ValueType: string; ValueName: ""; ValueData: "Fire.tiff"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\.tiff\OpenWithProgids"; ValueType: none; ValueName: "Fire.tiff"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\.tiff"; ValueType: string; ValueName: ""; ValueData: "Fire.tiff"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\.tx\OpenWithProgids"; ValueType: none; ValueName: "Fire.tiff"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\Classes\.tx"; ValueType: string; ValueName: ""; ValueData: "Fire.tiff"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".tif"; ValueData: "Fire.tiff"; Flags: uninsdeletevalue; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".tiff"; ValueData: "Fire.tiff"; Flags: uninsdeletevalue; Tasks: assoc\tiff
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".tx"; ValueData: "Fire.tiff"; Flags: uninsdeletevalue; Tasks: assoc\tiff

; WebP image — Fire.webp
Root: HKCU; Subkey: "Software\Classes\Fire.webp"; ValueType: string; ValueName: ""; ValueData: "WebP image"; Flags: uninsdeletekey; Tasks: assoc\webp
Root: HKCU; Subkey: "Software\Classes\Fire.webp\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\webp
Root: HKCU; Subkey: "Software\Classes\Fire.webp\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\webp
Root: HKCU; Subkey: "Software\Classes\Fire.webp\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\webp
Root: HKCU; Subkey: "Software\Classes\.webp\OpenWithProgids"; ValueType: none; ValueName: "Fire.webp"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\webp
Root: HKCU; Subkey: "Software\Classes\.webp"; ValueType: string; ValueName: ""; ValueData: "Fire.webp"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\webp
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".webp"; ValueData: "Fire.webp"; Flags: uninsdeletevalue; Tasks: assoc\webp

; Icon — Fire.ico
Root: HKCU; Subkey: "Software\Classes\Fire.ico"; ValueType: string; ValueName: ""; ValueData: "Icon"; Flags: uninsdeletekey; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\Classes\Fire.ico\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\Classes\Fire.ico\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\Classes\Fire.ico\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\Classes\.ico\OpenWithProgids"; ValueType: none; ValueName: "Fire.ico"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\Classes\.ico"; ValueType: string; ValueName: ""; ValueData: "Fire.ico"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\Classes\.cur\OpenWithProgids"; ValueType: none; ValueName: "Fire.ico"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\Classes\.cur"; ValueType: string; ValueName: ""; ValueData: "Fire.ico"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".ico"; ValueData: "Fire.ico"; Flags: uninsdeletevalue; Tasks: assoc\ico
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".cur"; ValueData: "Fire.ico"; Flags: uninsdeletevalue; Tasks: assoc\ico

; Truevision TGA image — Fire.tga
Root: HKCU; Subkey: "Software\Classes\Fire.tga"; ValueType: string; ValueName: ""; ValueData: "Truevision TGA image"; Flags: uninsdeletekey; Tasks: assoc\tga
Root: HKCU; Subkey: "Software\Classes\Fire.tga\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\tga
Root: HKCU; Subkey: "Software\Classes\Fire.tga\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\tga
Root: HKCU; Subkey: "Software\Classes\Fire.tga\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\tga
Root: HKCU; Subkey: "Software\Classes\.tga\OpenWithProgids"; ValueType: none; ValueName: "Fire.tga"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\tga
Root: HKCU; Subkey: "Software\Classes\.tga"; ValueType: string; ValueName: ""; ValueData: "Fire.tga"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\tga
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".tga"; ValueData: "Fire.tga"; Flags: uninsdeletevalue; Tasks: assoc\tga

; QOI image — Fire.qoi
Root: HKCU; Subkey: "Software\Classes\Fire.qoi"; ValueType: string; ValueName: ""; ValueData: "QOI image"; Flags: uninsdeletekey; Tasks: assoc\qoi
Root: HKCU; Subkey: "Software\Classes\Fire.qoi\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\qoi
Root: HKCU; Subkey: "Software\Classes\Fire.qoi\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\qoi
Root: HKCU; Subkey: "Software\Classes\Fire.qoi\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\qoi
Root: HKCU; Subkey: "Software\Classes\.qoi\OpenWithProgids"; ValueType: none; ValueName: "Fire.qoi"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\qoi
Root: HKCU; Subkey: "Software\Classes\.qoi"; ValueType: string; ValueName: ""; ValueData: "Fire.qoi"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\qoi
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".qoi"; ValueData: "Fire.qoi"; Flags: uninsdeletevalue; Tasks: assoc\qoi

; Netpbm image — Fire.netpbm
Root: HKCU; Subkey: "Software\Classes\Fire.netpbm"; ValueType: string; ValueName: ""; ValueData: "Netpbm image"; Flags: uninsdeletekey; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\Fire.netpbm\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\Fire.netpbm\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\Fire.netpbm\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.ppm\OpenWithProgids"; ValueType: none; ValueName: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.ppm"; ValueType: string; ValueName: ""; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.pgm\OpenWithProgids"; ValueType: none; ValueName: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.pgm"; ValueType: string; ValueName: ""; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.pbm\OpenWithProgids"; ValueType: none; ValueName: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.pbm"; ValueType: string; ValueName: ""; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.pnm\OpenWithProgids"; ValueType: none; ValueName: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.pnm"; ValueType: string; ValueName: ""; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.pam\OpenWithProgids"; ValueType: none; ValueName: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\Classes\.pam"; ValueType: string; ValueName: ""; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".ppm"; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".pgm"; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".pbm"; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".pnm"; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue; Tasks: assoc\netpbm
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".pam"; ValueData: "Fire.netpbm"; Flags: uninsdeletevalue; Tasks: assoc\netpbm

; Farbfeld image — Fire.farbfeld
Root: HKCU; Subkey: "Software\Classes\Fire.farbfeld"; ValueType: string; ValueName: ""; ValueData: "Farbfeld image"; Flags: uninsdeletekey; Tasks: assoc\farbfeld
Root: HKCU; Subkey: "Software\Classes\Fire.farbfeld\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\farbfeld
Root: HKCU; Subkey: "Software\Classes\Fire.farbfeld\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\farbfeld
Root: HKCU; Subkey: "Software\Classes\Fire.farbfeld\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\farbfeld
Root: HKCU; Subkey: "Software\Classes\.ff\OpenWithProgids"; ValueType: none; ValueName: "Fire.farbfeld"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\farbfeld
Root: HKCU; Subkey: "Software\Classes\.ff"; ValueType: string; ValueName: ""; ValueData: "Fire.farbfeld"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\farbfeld
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".ff"; ValueData: "Fire.farbfeld"; Flags: uninsdeletevalue; Tasks: assoc\farbfeld

; JPEG XL image — Fire.jxl
Root: HKCU; Subkey: "Software\Classes\Fire.jxl"; ValueType: string; ValueName: ""; ValueData: "JPEG XL image"; Flags: uninsdeletekey; Tasks: assoc\jxl
Root: HKCU; Subkey: "Software\Classes\Fire.jxl\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\jxl
Root: HKCU; Subkey: "Software\Classes\Fire.jxl\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\jxl
Root: HKCU; Subkey: "Software\Classes\Fire.jxl\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\jxl
Root: HKCU; Subkey: "Software\Classes\.jxl\OpenWithProgids"; ValueType: none; ValueName: "Fire.jxl"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jxl
Root: HKCU; Subkey: "Software\Classes\.jxl"; ValueType: string; ValueName: ""; ValueData: "Fire.jxl"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\jxl
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".jxl"; ValueData: "Fire.jxl"; Flags: uninsdeletevalue; Tasks: assoc\jxl

; Radiance HDR image — Fire.hdr
Root: HKCU; Subkey: "Software\Classes\Fire.hdr"; ValueType: string; ValueName: ""; ValueData: "Radiance HDR image"; Flags: uninsdeletekey; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\Fire.hdr\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\Fire.hdr\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\Fire.hdr\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\.hdr\OpenWithProgids"; ValueType: none; ValueName: "Fire.hdr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\.hdr"; ValueType: string; ValueName: ""; ValueData: "Fire.hdr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\.pic\OpenWithProgids"; ValueType: none; ValueName: "Fire.hdr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\.pic"; ValueType: string; ValueName: ""; ValueData: "Fire.hdr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\.rgbe\OpenWithProgids"; ValueType: none; ValueName: "Fire.hdr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\.rgbe"; ValueType: string; ValueName: ""; ValueData: "Fire.hdr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\.xyze\OpenWithProgids"; ValueType: none; ValueName: "Fire.hdr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\Classes\.xyze"; ValueType: string; ValueName: ""; ValueData: "Fire.hdr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".hdr"; ValueData: "Fire.hdr"; Flags: uninsdeletevalue; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".pic"; ValueData: "Fire.hdr"; Flags: uninsdeletevalue; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".rgbe"; ValueData: "Fire.hdr"; Flags: uninsdeletevalue; Tasks: assoc\hdr
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".xyze"; ValueData: "Fire.hdr"; Flags: uninsdeletevalue; Tasks: assoc\hdr

; OpenEXR image — Fire.exr
Root: HKCU; Subkey: "Software\Classes\Fire.exr"; ValueType: string; ValueName: ""; ValueData: "OpenEXR image"; Flags: uninsdeletekey; Tasks: assoc\exr
Root: HKCU; Subkey: "Software\Classes\Fire.exr\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\exr
Root: HKCU; Subkey: "Software\Classes\Fire.exr\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\exr
Root: HKCU; Subkey: "Software\Classes\Fire.exr\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\exr
Root: HKCU; Subkey: "Software\Classes\.exr\OpenWithProgids"; ValueType: none; ValueName: "Fire.exr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\exr
Root: HKCU; Subkey: "Software\Classes\.exr"; ValueType: string; ValueName: ""; ValueData: "Fire.exr"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\exr
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".exr"; ValueData: "Fire.exr"; Flags: uninsdeletevalue; Tasks: assoc\exr

; DirectDraw Surface — Fire.dds
Root: HKCU; Subkey: "Software\Classes\Fire.dds"; ValueType: string; ValueName: ""; ValueData: "DirectDraw Surface"; Flags: uninsdeletekey; Tasks: assoc\dds
Root: HKCU; Subkey: "Software\Classes\Fire.dds\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\dds
Root: HKCU; Subkey: "Software\Classes\Fire.dds\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\dds
Root: HKCU; Subkey: "Software\Classes\Fire.dds\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\dds
Root: HKCU; Subkey: "Software\Classes\.dds\OpenWithProgids"; ValueType: none; ValueName: "Fire.dds"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\dds
Root: HKCU; Subkey: "Software\Classes\.dds"; ValueType: string; ValueName: ""; ValueData: "Fire.dds"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\dds
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".dds"; ValueData: "Fire.dds"; Flags: uninsdeletevalue; Tasks: assoc\dds

; Khronos texture — Fire.ktx
Root: HKCU; Subkey: "Software\Classes\Fire.ktx"; ValueType: string; ValueName: ""; ValueData: "Khronos texture"; Flags: uninsdeletekey; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\Classes\Fire.ktx\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\Classes\Fire.ktx\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\Classes\Fire.ktx\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\Classes\.ktx\OpenWithProgids"; ValueType: none; ValueName: "Fire.ktx"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\Classes\.ktx"; ValueType: string; ValueName: ""; ValueData: "Fire.ktx"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\Classes\.ktx2\OpenWithProgids"; ValueType: none; ValueName: "Fire.ktx"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\Classes\.ktx2"; ValueType: string; ValueName: ""; ValueData: "Fire.ktx"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".ktx"; ValueData: "Fire.ktx"; Flags: uninsdeletevalue; Tasks: assoc\ktx
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".ktx2"; ValueData: "Fire.ktx"; Flags: uninsdeletevalue; Tasks: assoc\ktx

; Photoshop image — Fire.psd
Root: HKCU; Subkey: "Software\Classes\Fire.psd"; ValueType: string; ValueName: ""; ValueData: "Photoshop image"; Flags: uninsdeletekey; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\Classes\Fire.psd\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\Classes\Fire.psd\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\Classes\Fire.psd\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\Classes\.psd\OpenWithProgids"; ValueType: none; ValueName: "Fire.psd"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\Classes\.psd"; ValueType: string; ValueName: ""; ValueData: "Fire.psd"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\Classes\.psb\OpenWithProgids"; ValueType: none; ValueName: "Fire.psd"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\Classes\.psb"; ValueType: string; ValueName: ""; ValueData: "Fire.psd"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".psd"; ValueData: "Fire.psd"; Flags: uninsdeletevalue; Tasks: assoc\psd
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".psb"; ValueData: "Fire.psd"; Flags: uninsdeletevalue; Tasks: assoc\psd

; HEIF image — Fire.heif
Root: HKCU; Subkey: "Software\Classes\Fire.heif"; ValueType: string; ValueName: ""; ValueData: "HEIF image"; Flags: uninsdeletekey; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\Classes\Fire.heif\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\Classes\Fire.heif\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\Classes\Fire.heif\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\Classes\.heic\OpenWithProgids"; ValueType: none; ValueName: "Fire.heif"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\Classes\.heic"; ValueType: string; ValueName: ""; ValueData: "Fire.heif"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\Classes\.heif\OpenWithProgids"; ValueType: none; ValueName: "Fire.heif"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\Classes\.heif"; ValueType: string; ValueName: ""; ValueData: "Fire.heif"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".heic"; ValueData: "Fire.heif"; Flags: uninsdeletevalue; Tasks: assoc\heif
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".heif"; ValueData: "Fire.heif"; Flags: uninsdeletevalue; Tasks: assoc\heif

; AVIF image — Fire.avif
Root: HKCU; Subkey: "Software\Classes\Fire.avif"; ValueType: string; ValueName: ""; ValueData: "AVIF image"; Flags: uninsdeletekey; Tasks: assoc\avif
Root: HKCU; Subkey: "Software\Classes\Fire.avif\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\avif
Root: HKCU; Subkey: "Software\Classes\Fire.avif\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\avif
Root: HKCU; Subkey: "Software\Classes\Fire.avif\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\avif
Root: HKCU; Subkey: "Software\Classes\.avif\OpenWithProgids"; ValueType: none; ValueName: "Fire.avif"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\avif
Root: HKCU; Subkey: "Software\Classes\.avif"; ValueType: string; ValueName: ""; ValueData: "Fire.avif"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\avif
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".avif"; ValueData: "Fire.avif"; Flags: uninsdeletevalue; Tasks: assoc\avif

; Camera raw image — Fire.raw
Root: HKCU; Subkey: "Software\Classes\Fire.raw"; ValueType: string; ValueName: ""; ValueData: "Camera raw image"; Flags: uninsdeletekey; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\Fire.raw\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExe},0"; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\Fire.raw\shell\open"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#MyAppName}"; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\Fire.raw\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExe}"" ""%1"""; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.cr2\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.cr2"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.cr3\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.cr3"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.crw\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.crw"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.nef\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.nef"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.nrw\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.nrw"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.arw\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.arw"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.srf\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.srf"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.sr2\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.sr2"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.raf\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.raf"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.orf\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.orf"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.rw2\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.rw2"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.pef\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.pef"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.srw\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.srw"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.dng\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.dng"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.x3f\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.x3f"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.3fr\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.3fr"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.fff\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.fff"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.iiq\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.iiq"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.erf\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.erf"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.mrw\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.mrw"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.dcr\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.dcr"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.kdc\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.kdc"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.mef\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.mef"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.mos\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.mos"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.rwl\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.rwl"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.gpr\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.gpr"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.raw\OpenWithProgids"; ValueType: none; ValueName: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\Classes\.raw"; ValueType: string; ValueName: ""; ValueData: "Fire.raw"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".cr2"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".cr3"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".crw"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".nef"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".nrw"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".arw"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".srf"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".sr2"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".raf"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".orf"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".rw2"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".pef"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".srw"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".dng"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".x3f"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".3fr"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".fff"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".iiq"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".erf"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".mrw"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".dcr"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".kdc"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".mef"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".mos"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".rwl"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".gpr"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw
Root: HKCU; Subkey: "Software\{#MyAppName}\Capabilities\FileAssociations"; ValueType: string; ValueName: ".raw"; ValueData: "Fire.raw"; Flags: uninsdeletevalue; Tasks: assoc\raw

[Run]
; Make Fire the thumbnail provider for exactly the ticked formats, and let go of the rest (putting
; back whatever it had replaced) — or, installing silently over an earlier Fire (an update), for
; exactly the formats it provides now (ThumbnailArgs). The registry work is fire.exe's own — the
; same code Settings ▸ Thumbnails runs — rather than a second copy in [Registry] here.
Filename: "{app}\{#MyAppExe}"; Parameters: "{code:ThumbnailArgs}"; StatusMsg: "Registering Explorer thumbnails..."; Flags: runhidden waituntilterminated
Filename: "{app}\{#MyAppExe}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; Every format off, the provider class removed, the displaced providers restored. Runs before the
; files are deleted, so fire.exe is still there to do it.
Filename: "{app}\{#MyAppExe}"; Parameters: "--remove-thumbnails"; Flags: runhidden waituntilterminated; RunOnceId: "RemoveThumbnails"

[UninstallDelete]
; What fire.exe and fire-update write beside fire.exe, which Setup didn't install: this computer's
; settings (system.toml), the updater's log, state, journal and lock, and the previous version's
; files an update renamed to .old (or copied to .bak) that were still in use when it finished.
Type: files; Name: "{app}\system.toml"
Type: files; Name: "{app}\update.log"
Type: files; Name: "{app}\update-state.txt"
Type: files; Name: "{app}\update-journal.txt"
Type: files; Name: "{app}\update.lock"
Type: files; Name: "{app}\*.old"
Type: files; Name: "{app}\*.bak"
Type: files; Name: "{app}\licenses\*.old"

[Code]
type
  // One checkbox on the Explorer Thumbnails page.
  TThumbFormat = record
    Id: String;              // fire_thumbs' group id, the token --set-thumbnails takes
    Caption: String;
    WindowsHasNone: Boolean; // Windows draws no thumbnail of its own: the left column
    List: TNewCheckListBox;  // the column it is in...
    Row: Integer;            // ...and its row there
  end;

var
  ThumbFormats: array of TThumbFormat;

procedure AddThumbFormat(WindowsHasNone: Boolean; Id, Caption: String);
var
  N: Integer;
begin
  N := GetArrayLength(ThumbFormats);
  SetArrayLength(ThumbFormats, N + 1);
  ThumbFormats[N].WindowsHasNone := WindowsHasNone;
  ThumbFormats[N].Id := Id;
  ThumbFormats[N].Caption := Caption;
end;

// Every thumbnail format: whether Windows draws none of its own, the id, and the checkbox.
// fire_thumbs::formats::GROUPS, in its order — a test there holds the two to each other, captions
// included (each starts with that table's label).
procedure ListThumbFormats;
begin
  AddThumbFormat(True,  'tga',      'Truevision TGA (.tga)');
  AddThumbFormat(True,  'dds',      'DirectDraw Surface (.dds)');
  AddThumbFormat(True,  'ktx',      'Khronos texture (.ktx, .ktx2)');
  AddThumbFormat(True,  'psd',      'Photoshop (.psd, .psb)');
  AddThumbFormat(True,  'exr',      'OpenEXR (.exr)');
  AddThumbFormat(True,  'hdr',      'Radiance HDR (.hdr, .pic, …)');
  AddThumbFormat(True,  'qoi',      'QOI (.qoi)');
  AddThumbFormat(True,  'netpbm',   'Netpbm (.ppm, .pgm, …)');
  AddThumbFormat(True,  'farbfeld', 'Farbfeld (.ff)');
  AddThumbFormat(False, 'png',      'PNG (.png)');
  AddThumbFormat(False, 'jpeg',     'JPEG (.jpg, .jpeg, …)');
  AddThumbFormat(False, 'gif',      'GIF (.gif)');
  AddThumbFormat(False, 'bmp',      'Bitmap (.bmp, .dib)');
  AddThumbFormat(False, 'tiff',     'TIFF (.tif, .tiff, .tx)');
  AddThumbFormat(False, 'webp',     'WebP (.webp)');
  AddThumbFormat(False, 'ico',      'Icon and cursor (.ico, .cur)');
  AddThumbFormat(False, 'jxl',      'JPEG XL (.jxl)');
  AddThumbFormat(False, 'heif',     'HEIF / HEIC (.heic, .heif)');
  AddThumbFormat(False, 'avif',     'AVIF (.avif)');
  AddThumbFormat(False, 'raw',      'Camera raw (.cr2, .nef, …)');
end;

// One column of the page, laid out like the tasks list: a checkbox for the whole group, with one
// per format added under it.
function AddThumbColumn(Page: TWizardPage; Left, Top, Width: Integer; Caption: String): TNewCheckListBox;
begin
  Result := TNewCheckListBox.Create(Page);
  Result.Left := Left;
  Result.Top := Top;
  Result.Width := Width;
  Result.Height := Page.SurfaceHeight - Top;
  Result.BorderStyle := bsNone;
  Result.ParentColor := True;
  Result.MinItemHeight := WizardForm.TasksList.MinItemHeight;
  Result.Parent := Page.Surface;
  Result.AddCheckBox(Caption, '', 0, False, True, False, True, nil);
end;

// The Explorer Thumbnails page, right after the tasks: two columns, as in Settings ▸ Thumbnails.
// Every format starts ticked, on a fresh install and an upgrade alike: the page offers the
// defaults, not what is on now.
procedure InitializeWizard;
var
  Page: TWizardPage;
  Intro: TNewStaticText;
  NewColumn, WinColumn: TNewCheckListBox;
  Top, Gap, Half, I: Integer;
begin
  Page := CreateCustomPage(wpSelectTasks, 'Explorer Thumbnails',
    'Which image formats should {#MyAppName} draw thumbnails for in File Explorer?');

  Intro := TNewStaticText.Create(Page);
  Intro.AutoSize := False;
  Intro.WordWrap := True;
  Intro.Width := Page.SurfaceWidth;
  Intro.Anchors := [akLeft, akTop, akRight];
  Intro.Caption := 'Select the formats {#MyAppName} should draw File Explorer''s thumbnails for, ' +
    'then click Next. This is separate from which app opens them, and can be changed later in ' +
    '{#MyAppName}''s Settings.';
  Intro.Parent := Page.Surface;
  Intro.AdjustHeight;

  Top := Intro.Top + Intro.Height + ScaleY(12);
  Gap := ScaleX(16);
  Half := (Page.SurfaceWidth - Gap) div 2;
  NewColumn := AddThumbColumn(Page, 0, Top, Half, 'No thumbnails from Windows');
  NewColumn.Anchors := [akLeft, akTop, akBottom];
  WinColumn := AddThumbColumn(Page, Half + Gap, Top, Page.SurfaceWidth - Half - Gap,
    'Already thumbnailed by Windows');
  WinColumn.Anchors := [akLeft, akTop, akRight, akBottom];

  ListThumbFormats;
  for I := 0 to GetArrayLength(ThumbFormats) - 1 do
  begin
    if ThumbFormats[I].WindowsHasNone then
      ThumbFormats[I].List := NewColumn
    else
      ThumbFormats[I].List := WinColumn;
    ThumbFormats[I].Row := ThumbFormats[I].List.AddCheckBox(ThumbFormats[I].Caption, '', 1,
      False, True, False, True, nil);
  end;
  // Ticked once every row exists, so each column's own checkbox follows its formats.
  for I := 0 to GetArrayLength(ThumbFormats) - 1 do
    ThumbFormats[I].List.Checked[ThumbFormats[I].Row] := True;
end;

// The ticked formats, as fire.exe --set-thumbnails takes them: 'tga,dds,psd'.
function ThumbnailFormats(Param: String): String;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to GetArrayLength(ThumbFormats) - 1 do
    if ThumbFormats[I].List.Checked[ThumbFormats[I].Row] then
    begin
      if Result <> '' then
        Result := Result + ',';
      Result := Result + ThumbFormats[I].Id;
    end;
end;

// fire.exe's thumbnail command. Installed silently over an earlier Fire — how Fire updates itself
// (app-update) — nobody saw the Explorer Thumbnails page, whose boxes are all ticked: keep the
// formats Fire provides now instead, which may be what the artist chose in Settings ▸ Thumbnails.
// Otherwise exactly the ticked formats.
function ThumbnailArgs(Param: String): String;
begin
  if WizardSilent and (WizardForm.PrevAppDir <> '') then
    Result := '--keep-thumbnails'
  else
    Result := '--set-thumbnails "' + ThumbnailFormats('') + '"';
end;

procedure AddMemoSection(var Memo: String; Section, NewLine: String);
begin
  if Section = '' then
    Exit;
  if Memo <> '' then
    Memo := Memo + NewLine + NewLine;
  Memo := Memo + Section;
end;

// The Ready page: Setup's own sections, then the thumbnail formats, as it listed them when they
// were tasks.
function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo,
  MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
var
  Formats: String;
  I: Integer;
begin
  Result := '';
  AddMemoSection(Result, MemoUserInfoInfo, NewLine);
  AddMemoSection(Result, MemoDirInfo, NewLine);
  AddMemoSection(Result, MemoTypeInfo, NewLine);
  AddMemoSection(Result, MemoComponentsInfo, NewLine);
  AddMemoSection(Result, MemoGroupInfo, NewLine);
  AddMemoSection(Result, MemoTasksInfo, NewLine);
  Formats := '';
  for I := 0 to GetArrayLength(ThumbFormats) - 1 do
    if ThumbFormats[I].List.Checked[ThumbFormats[I].Row] then
      Formats := Formats + NewLine + Space + ThumbFormats[I].Caption;
  if Formats <> '' then
    AddMemoSection(Result, 'Explorer thumbnails:' + Formats, NewLine);
end;

// --- the "addtopath" task ---------------------------------------------------------------------
// The user's Path lives under HKCU\Environment, which a per-user install may write. Read as stored
// (%VARIABLES% unexpanded) and written back as REG_EXPAND_SZ, the type Windows gives it, so those
// entries keep working. [Registry] can't do this: on uninstall it could only delete the whole value.
const
  UserEnvKey = 'Environment';

// Whether a Path entry names Dir. Case, surrounding blanks and a trailing \ don't matter.
function SameDir(Entry, Dir: String): Boolean;
begin
  Result := CompareText(RemoveBackslashUnlessRoot(Trim(Entry)), RemoveBackslashUnlessRoot(Dir)) = 0;
end;

// Puts Dir at the end of the user's Path (Wanted), or takes every entry naming it off. The rest of
// the value is kept exactly as it was, and a Path that already says what is wanted isn't written.
procedure UpdateUserPath(Dir: String; Wanted: Boolean);
var
  Path, Rest, Entry, Kept, NewPath: String;
  P: Integer;
  Found, First: Boolean;
begin
  if not RegQueryStringValue(HKCU, UserEnvKey, 'Path', Path) then
    Path := '';

  // Every entry but Dir's, in order. Empty entries are kept too, so a trailing ';' survives.
  Kept := '';
  Found := False;
  First := True;
  Rest := Path;
  while True do
  begin
    P := Pos(';', Rest);
    if P = 0 then
      Entry := Rest
    else
      Entry := Copy(Rest, 1, P - 1);
    if SameDir(Entry, Dir) then
      Found := True
    else
    begin
      if not First then
        Kept := Kept + ';';
      Kept := Kept + Entry;
      First := False;
    end;
    if P = 0 then
      Break;
    Rest := Copy(Rest, P + 1, Length(Rest));
  end;

  if Wanted then
  begin
    if Found then
      Exit;
    if Path = '' then
      NewPath := Dir
    else if Path[Length(Path)] = ';' then
      NewPath := Path + Dir
    else
      NewPath := Path + ';' + Dir;
  end else
  begin
    if not Found then
      Exit;
    NewPath := Kept;
  end;

  if NewPath = '' then
    RegDeleteValue(HKCU, UserEnvKey, 'Path')
  else if not RegWriteExpandStringValue(HKCU, UserEnvKey, 'Path', NewPath) then
    Log('Could not write the user''s Path: ' + NewPath);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  // Setup's environment broadcast (ChangesEnvironment) comes after this step, so it carries the
  // change. Unticked on a reinstall means off the Path, not "leave it as it was".
  if CurStep = ssPostInstall then
    UpdateUserPath(ExpandConstant('{app}'), WizardIsTaskSelected('addtopath'));
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  // The folder is about to go, so its Path entry goes too, however it got there. usUninstall comes
  // before the uninstaller's own environment broadcast.
  if CurUninstallStep = usUninstall then
    UpdateUserPath(ExpandConstant('{app}'), False);
end;
