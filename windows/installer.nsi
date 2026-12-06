; Rusa Windows installer (NSIS 3 / Modern UI 2)
;
; Produces a per-user installer: no admin rights, no machine-wide changes.
; The app itself stays portable, so a plain "portable zip" is still published
; next to this installer by `.github/workflows/build-windows.yml`.
;
; Compile it from the repository root (or anywhere - relative paths below are
; resolved against this file's own directory):
;
;   makensis /DAPP_VERSION=1.1.3 /DAPP_VERSION_QUAD=1.1.3.0 /DAPP_ARCH=x64 ^
;            /DSRCDIR=C:\...\build\windows\x64\runner\Release ^
;            /DOUTFILE=C:\...\dist\rusa-community_1.1.3_windows_x64_setup.exe ^
;            windows\installer.nsi
;
; The Release directory must contain rusa.exe plus the usual Flutter bundle
; (data\, *.dll, ...). It is copied recursively.
;
; Note: makensis always emits a 32-bit x86 installer stub. That is expected and
; runs fine on Arm64 Windows (x86 emulation) while installing the Arm64 bundle
; from SRCDIR; only the payload's architecture changes per matrix leg.

Unicode true

!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "FileFunc.nsh"

; --- Build inputs -----------------------------------------------------------
; Relative paths in this script resolve against this file's own directory
; (windows\), so the defaults below point at the repository root and makensis
; can be invoked from anywhere. The workflow passes absolute paths instead.
!ifndef APP_VERSION
  !define APP_VERSION "0.0.0-dev"
!endif
!ifndef APP_VERSION_QUAD
  !define APP_VERSION_QUAD "0.0.0.0"
!endif
!ifndef APP_ARCH
  !define APP_ARCH "x64"
!endif
!ifndef SRCDIR
  !define SRCDIR "..\build\windows\${APP_ARCH}\runner\Release"
!endif
!ifndef OUTFILE
  !define OUTFILE "..\dist\rusa-community_${APP_VERSION}_windows_${APP_ARCH}_setup.exe"
!endif
; Installer icon. Generated from assets/icon/setup.png by
; `dart run tool/generate_installer_icon.dart`; a different, non-square image
; from the app icon, so the installer is visually distinct in Explorer.
!ifndef ICONFILE
  !define ICONFILE "runner\resources\setup_icon.ico"
!endif

; --- App identity (must match windows/runner/Runner.rc and the Linux packages)
!define APP_NAME "Rusa"
!define APP_EXE "rusa.exe"
!define APP_PUBLISHER "Kodebineri Software"
!define APP_URL "https://github.com/kodebineri/rusa-community"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Rusa"

Name "${APP_NAME} ${APP_VERSION} (${APP_ARCH})"
BrandingText "${APP_NAME} ${APP_VERSION} - a MongoDB database client"
OutFile "${OUTFILE}"
InstallDir "$LOCALAPPDATA\Programs\${APP_NAME}"

; Reuse the directory of a previous install so upgrades replace it in place.
InstallDirRegKey HKCU "${UNINST_KEY}" "InstallLocation"

; Per-user install: no UAC prompt, no admin rights, no HKLM writes.
RequestExecutionLevel user

SetCompressor /SOLID lzma
SetCompressorDictSize 32

VIProductVersion "${APP_VERSION_QUAD}"
VIAddVersionKey /LANG=1033 "ProductName" "${APP_NAME}"
VIAddVersionKey /LANG=1033 "ProductVersion" "${APP_VERSION}"
VIAddVersionKey /LANG=1033 "FileDescription" "${APP_NAME} installer"
VIAddVersionKey /LANG=1033 "FileVersion" "${APP_VERSION}"
VIAddVersionKey /LANG=1033 "CompanyName" "${APP_PUBLISHER}"
VIAddVersionKey /LANG=1033 "LegalCopyright" "Copyright (C) 2026 ${APP_PUBLISHER}. All rights reserved."

!define MUI_ABORTWARNING
!define MUI_ICON "${ICONFILE}"
!define MUI_UNICON "${ICONFILE}"
!define MUI_FINISHPAGE_RUN "$INSTDIR\${APP_EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Launch ${APP_NAME}"
!define MUI_FINISHPAGE_LINK "Project homepage"
!define MUI_FINISHPAGE_LINK_LOCATION "${APP_URL}"
!define MUI_WELCOMEPAGE_TEXT "This will install ${APP_NAME} ${APP_VERSION} (${APP_ARCH}) on your computer.$\r$\n$\r$\n${APP_NAME} installs for the current user only - no administrator rights are required - and can be uninstalled from Settings > Apps."

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

; --- Sections ---------------------------------------------------------------
Section "!${APP_NAME} (required)" SEC_CORE
  SectionIn RO

  SetOutPath "$INSTDIR"
  ; Copy the whole Flutter release bundle (rusa.exe, data\, DLLs, ...).
  File /r "${SRCDIR}\*.*"

  WriteUninstaller "$INSTDIR\uninstall.exe"

  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}" "" "$INSTDIR\${APP_EXE}" 0
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\Uninstall ${APP_NAME}.lnk" "$INSTDIR\uninstall.exe"

  WriteRegStr HKCU "${UNINST_KEY}" "DisplayName" "${APP_NAME}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayVersion" "${APP_VERSION}"
  WriteRegStr HKCU "${UNINST_KEY}" "Publisher" "${APP_PUBLISHER}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayIcon" "$INSTDIR\${APP_EXE}"
  WriteRegStr HKCU "${UNINST_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINST_KEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "${UNINST_KEY}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegStr HKCU "${UNINST_KEY}" "URLInfoAbout" "${APP_URL}"
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoRepair" 1

  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKCU "${UNINST_KEY}" "EstimatedSize" "$0"
SectionEnd

Section "Desktop shortcut" SEC_DESKTOP
  CreateShortCut "$DESKTOP\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}" "" "$INSTDIR\${APP_EXE}" 0
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SEC_CORE} "The ${APP_NAME} application and its required files."
  !insertmacro MUI_DESCRIPTION_TEXT ${SEC_DESKTOP} "Add a ${APP_NAME} shortcut to the desktop."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

; --- Uninstall --------------------------------------------------------------
Section "Uninstall"
  ; Remove shortcuts even if the user moved the install directory.
  Delete "$DESKTOP\${APP_NAME}.lnk"
  Delete "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk"
  Delete "$SMPROGRAMS\${APP_NAME}\Uninstall ${APP_NAME}.lnk"
  RMDir "$SMPROGRAMS\${APP_NAME}"

  DeleteRegKey HKCU "${UNINST_KEY}"

  RMDir /r "$INSTDIR"
SectionEnd
