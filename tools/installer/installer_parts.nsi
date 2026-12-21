; Iron Vanguard - Windows installer (NSIS)
Unicode True
!include "MUI2.nsh"

!define APPNAME "Iron Vanguard"
!define APPKEY "IronVanguard"
!define VERSION "0.6.0"
!define EXE "IronVanguard.exe"
!include "parts.nsh"

Name "${APPNAME}"
OutFile "IronVanguard_Setup_v${VERSION}_Parts.exe"
InstallDir "$PROGRAMFILES64\${APPNAME}"
InstallDirRegKey HKLM "Software\${APPKEY}" "InstallDir"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
BrandingText "${APPNAME} ${VERSION}"

VIProductVersion "0.6.0.0"
VIAddVersionKey "ProductName" "${APPNAME}"
VIAddVersionKey "FileDescription" "${APPNAME} Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "${APPNAME}"

!define MUI_ICON "icon.ico"
!define MUI_UNICON "icon.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "Welcome to ${APPNAME} Setup"
!define MUI_WELCOMEPAGE_TEXT "This will install ${APPNAME} (v${VERSION}) on your computer: missions 1-10 of the campaign, with voice-over.$\r$\n$\r$\nA tactical stealth shooter. Parachute into enemy territory, sabotage, infiltrate, and get out alive.$\r$\n$\r$\nClick Next to continue."
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Play ${APPNAME} now"
!define MUI_FINISHPAGE_SHOWREADME "$INSTDIR\README.txt"
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Show controls (README)"
!define MUI_FINISHPAGE_SHOWREADME_NOTCHECKED

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; Every part must sit next to this setup and have exactly the right size,
; so a broken or half-finished download is caught before anything is installed.
!macro CheckPart NAME SIZE
  IfFileExists "$EXEDIR\${NAME}" +3 0
    MessageBox MB_ICONSTOP "Missing file: ${NAME}$\r$\n$\r$\nDownload ALL ${NPARTS} part files into the same folder as this setup, then run it again." /SD IDOK
    Abort
  FileOpen $0 "$EXEDIR\${NAME}" r
  FileSeek $0 0 END $1
  FileClose $0
  StrCmp $1 "${SIZE}" +3 0
    MessageBox MB_ICONSTOP "${NAME} is incomplete ($1 of ${SIZE} bytes).$\r$\n$\r$\nPlease download only this part again, then run the setup." /SD IDOK
    Abort
!macroend

Function .onInit
  !insertmacro CheckParts
FunctionEnd

Section "Install"
  SetOutPath "$INSTDIR"
  File "${EXE}"
  DetailPrint "Joining ${NPARTS} game data parts..."
  nsExec::ExecToLog 'cmd /c copy /b /y ${JOIN_SRC} "$INSTDIR\IronVanguard.pck"'
  Pop $2
  FileOpen $0 "$INSTDIR\IronVanguard.pck" r
  FileSeek $0 0 END $1
  FileClose $0
  StrCmp $1 "${PCK_SIZE}" +3 0
    MessageBox MB_ICONSTOP "Could not join the game data (got $1 of ${PCK_SIZE} bytes, code $2). Check free disk space and try again." /SD IDOK
    Abort
  File "icon.ico"
  File "README.txt"
  WriteUninstaller "$INSTDIR\Uninstall.exe"

  CreateDirectory "$SMPROGRAMS\${APPNAME}"
  CreateShortcut "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\icon.ico" 0
  CreateShortcut "$SMPROGRAMS\${APPNAME}\Uninstall ${APPNAME}.lnk" "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\${APPNAME}.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\icon.ico" 0

  WriteRegStr HKLM "Software\${APPKEY}" "InstallDir" "$INSTDIR"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "DisplayName" "${APPNAME}"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "DisplayIcon" "$INSTDIR\icon.ico"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "Publisher" "${APPNAME}"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "InstallLocation" "$INSTDIR"
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "EstimatedSize" 900000
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "NoModify" 1
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\${EXE}"
  Delete "$INSTDIR\IronVanguard.pck"
  Delete "$INSTDIR\icon.ico"
  Delete "$INSTDIR\README.txt"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk"
  Delete "$SMPROGRAMS\${APPNAME}\Uninstall ${APPNAME}.lnk"
  RMDir "$SMPROGRAMS\${APPNAME}"
  Delete "$DESKTOP\${APPNAME}.lnk"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPKEY}"
  DeleteRegKey HKLM "Software\${APPKEY}"
SectionEnd
