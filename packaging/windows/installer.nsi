; Compile from the staging directory with makensis -NOCD.
; Uses amd64-unicode stubs from Fedora's mingw64-nsis package (runs natively on
; Windows x64 and under x64 emulation on Windows 11 ARM64 without WOW64
; redirection, installing the target architecture tugpgp.exe cleanly).
Target amd64-unicode
Unicode true
RequestExecutionLevel user
AllowSkipFiles off
SetCompressor /SOLID lzma
!include "LogicLib.nsh"
!include "MUI2.nsh"
!include "Sections.nsh"
!include "WordFunc.nsh"
!include "x64.nsh"

!ifndef ARCH
  !define ARCH "x64"
!endif

!define APPKEY "Software\SUNET\Tugpgp"
!define ARP "Software\Microsoft\Windows\CurrentVersion\Uninstall\Tugpgp"
!define WEBVIEW2_GUID "{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"

Name "Tugpgp"
BrandingText "Tugpgp v${VERSION} (${ARCH})  |  SUNET"
OutFile "Tugpgp-${VERSION}-${ARCH}-Setup.exe"
InstallDir "$LOCALAPPDATA\Programs\Tugpgp"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "Tugpgp"
VIAddVersionKey "FileDescription" "Tugpgp Setup (${ARCH})"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "Kushal Das"
!ifndef TEST_BUILD
  !uninstfinalize 'python3 "${SIGN_SCRIPT}" "%1"' = 0
!endif

Var WelcomeText
Var RuntimeHint
!define MUI_ICON "${APP_ICON}"
!define MUI_UNICON "${APP_ICON}"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TEXT "$WelcomeText"
!define MUI_FINISHPAGE_TEXT_LARGE
!define MUI_FINISHPAGE_TEXT "Tugpgp (${ARCH}) has been installed to:$\r$\n$INSTDIR$\r$\n$\r$\n$RuntimeHint"
!define MUI_FINISHPAGE_RUN "$INSTDIR\tugpgp.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Launch Tugpgp"
!define MUI_FINISHPAGE_LINK "Download Microsoft Edge WebView2 Runtime"
!define MUI_FINISHPAGE_LINK_LOCATION "https://go.microsoft.com/fwlink/p/?LinkId=2124703"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "LICENSE"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

!macro Fail message
  MessageBox MB_ICONSTOP|MB_OK "${message}" /SD IDOK
  SetErrorLevel 1
  Abort
!macroend

!macro CheckRunning
  InitPluginsDir
  File /oname=$PLUGINSDIR\check-files.ps1 "${CHECK_SCRIPT}"
  checkFiles:
  nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "$PLUGINSDIR\check-files.ps1"'
  Pop $0
  ${If} $0 == 32
    MessageBox MB_ICONEXCLAMATION|MB_RETRYCANCEL "Close Tugpgp before continuing, then click Retry." /SD IDCANCEL IDRETRY checkFiles
    SetErrorLevel 1
    Abort
  ${EndIf}
  ${If} $0 != 0
    !insertmacro Fail "Could not check running Tugpgp files. See Details for the error."
  ${EndIf}
!macroend

Section "Tugpgp (required)" Core
  SectionIn RO
  !insertmacro CheckRunning
  SetOutPath "$INSTDIR"
  File "tugpgp.exe"
  File "LICENSE"
  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Tugpgp.lnk" "$INSTDIR\tugpgp.exe" "" "$INSTDIR\tugpgp.exe" 0
  WriteRegStr HKCU "${ARP}" "DisplayName" "Tugpgp"
  WriteRegStr HKCU "${ARP}" "DisplayIcon" "$INSTDIR\tugpgp.exe,0"
  WriteRegStr HKCU "${ARP}" "Publisher" "SUNET"
  WriteRegStr HKCU "${ARP}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${ARP}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${ARP}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "${ARP}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegDWORD HKCU "${ARP}" "NoModify" 1
  WriteRegDWORD HKCU "${ARP}" "NoRepair" 1
  WriteRegStr HKCU "${APPKEY}" "Arch" "${ARCH}"
SectionEnd

Section "Desktop shortcut" DesktopOption
SectionEnd

Section -Shortcuts
  SectionGetFlags ${DesktopOption} $1
  IntOp $1 $1 & ${SF_SELECTED}
  ${If} $1 != 0
    CreateShortcut "$DESKTOP\Tugpgp.lnk" "$INSTDIR\tugpgp.exe" "" "$INSTDIR\tugpgp.exe" 0
  ${Else}
    Delete "$DESKTOP\Tugpgp.lnk"
  ${EndIf}
  WriteRegDWORD HKCU "${APPKEY}" "DesktopShortcut" $1
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${Core} "Install Tugpgp (${ARCH}) and a Start Menu shortcut for your account."
  !insertmacro MUI_DESCRIPTION_TEXT ${DesktopOption} "Create a Tugpgp shortcut on your Desktop."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

Function .onInit
  !if "${ARCH}" == "arm64"
    ${IfNot} ${IsNativeARM64}
      !insertmacro Fail "This installer requires Windows on ARM64. Use the x64 installer on x64 Windows."
    ${EndIf}
  !endif

  StrCpy $INSTDIR "$LOCALAPPDATA\Programs\Tugpgp"

  ; Check for Microsoft Edge WebView2 Runtime (system-wide or per-user).
  ReadRegStr $0 HKLM "SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\${WEBVIEW2_GUID}" "pv"
  ${If} $0 == ""
    ReadRegStr $0 HKLM "SOFTWARE\Microsoft\EdgeUpdate\Clients\${WEBVIEW2_GUID}" "pv"
  ${EndIf}
  ${If} $0 == ""
    ReadRegStr $0 HKCU "Software\Microsoft\EdgeUpdate\Clients\${WEBVIEW2_GUID}" "pv"
  ${EndIf}
  ${If} $0 != ""
  ${AndIf} $0 != "0.0.0.0"
    StrCpy $RuntimeHint "Start Tugpgp from the Start Menu or check the box below to launch it now."
  ${Else}
    StrCpy $RuntimeHint "Microsoft Edge WebView2 Runtime was not detected. Use the link below to install it if Tugpgp does not start."
  ${EndIf}

  StrCpy $WelcomeText "Setup will install Tugpgp v${VERSION} (${ARCH}) for your Windows account.$\r$\n$\r$\nInstall location: $INSTDIR"
  ReadRegStr $0 HKCU "${ARP}" "DisplayVersion"
  ${If} $0 != ""
    StrCpy $WelcomeText "Setup will update Tugpgp from v$0 to v${VERSION} (${ARCH}).$\r$\n$\r$\nClose Tugpgp before continuing."
    ${VersionCompare} $0 "${VERSION}" $1
    ${If} $1 == 1
      !insertmacro Fail "A newer version of Tugpgp (v$0) is already installed."
    ${EndIf}
    ReadRegDWORD $0 HKCU "${APPKEY}" "DesktopShortcut"
    ${If} $0 == "0"
      !insertmacro UnselectSection ${DesktopOption}
    ${EndIf}
  ${ElseIf} ${FileExists} "$INSTDIR\*.*"
    !insertmacro Fail "Move the existing Tugpgp directory in LocalAppData\Programs before installing."
  ${EndIf}
FunctionEnd

Section "Uninstall"
  StrCpy $INSTDIR "$LOCALAPPDATA\Programs\Tugpgp"
  ReadRegStr $0 HKCU "${ARP}" "InstallLocation"
  ${If} $0 != $INSTDIR
    !insertmacro Fail "No matching Tugpgp installation was found for this account."
  ${EndIf}
  !insertmacro CheckRunning
  Delete "$SMPROGRAMS\Tugpgp.lnk"
  Delete "$DESKTOP\Tugpgp.lnk"
  ClearErrors
  Delete "$INSTDIR\tugpgp.exe"
  Delete "$INSTDIR\LICENSE"
  ${If} ${Errors}
    !insertmacro Fail "Some Tugpgp files could not be removed. Close Tugpgp and retry."
  ${EndIf}
  ; Keep the registered uninstaller available for retries until the payload is gone.
  Delete "$INSTDIR\uninstall.exe"
  ${If} ${Errors}
    !insertmacro Fail "Could not remove uninstall.exe. Close any other uninstallers and retry."
  ${EndIf}
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${ARP}"
  DeleteRegKey HKCU "${APPKEY}"
SectionEnd
