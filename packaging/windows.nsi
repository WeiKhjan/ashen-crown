; The Windows installer. makensis -DVERSION=0.2.0 packaging/windows.nsi
; Installs for the current user, so Windows does not ask for an administrator.
Unicode true
!include "MUI2.nsh"
!ifndef VERSION
  !define VERSION "0.0.0"
!endif
!define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\AshenCrown"
Name "灰冠纪 Ashen Crown"
OutFile "..\build\AshenCrown-Windows-Setup.exe"
InstallDir "$LOCALAPPDATA\Programs\AshenCrown"
InstallDirRegKey HKCU "Software\AshenCrown" "Dir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "Ashen Crown"
VIAddVersionKey "FileDescription" "Ashen Crown installer"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "See CREDITS.md"
!define MUI_ICON "icons\windows.ico"
!define MUI_UNICON "icons\windows.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\AshenCrown.exe"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "SimpChinese"
!insertmacro MUI_LANGUAGE "English"

Section "Game"
  SetOutPath "$INSTDIR"
  File "..\build\windows\AshenCrown.exe"
  File "..\CREDITS.md"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortCut "$DESKTOP\灰冠纪.lnk" "$INSTDIR\AshenCrown.exe"
  CreateDirectory "$SMPROGRAMS\灰冠纪"
  CreateShortCut "$SMPROGRAMS\灰冠纪\灰冠纪.lnk" "$INSTDIR\AshenCrown.exe"
  CreateShortCut "$SMPROGRAMS\灰冠纪\卸载.lnk" "$INSTDIR\Uninstall.exe"
  WriteRegStr HKCU "Software\AshenCrown" "Dir" "$INSTDIR"
  WriteRegStr HKCU "${KEY}" "DisplayName" "灰冠纪 Ashen Crown"
  WriteRegStr HKCU "${KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${KEY}" "DisplayIcon" "$INSTDIR\AshenCrown.exe"
  WriteRegStr HKCU "${KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${KEY}" "NoRepair" 1
SectionEnd

; Saves (in %APPDATA%\Godot\app_userdata) are left alone.
Section "Uninstall"
  Delete "$INSTDIR\AshenCrown.exe"
  Delete "$INSTDIR\CREDITS.md"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$DESKTOP\灰冠纪.lnk"
  Delete "$SMPROGRAMS\灰冠纪\灰冠纪.lnk"
  Delete "$SMPROGRAMS\灰冠纪\卸载.lnk"
  RMDir "$SMPROGRAMS\灰冠纪"
  DeleteRegKey HKCU "Software\AshenCrown"
  DeleteRegKey HKCU "${KEY}"
SectionEnd
