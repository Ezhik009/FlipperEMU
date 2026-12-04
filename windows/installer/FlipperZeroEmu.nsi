Unicode true
!include "MUI2.nsh"
!include "LogicLib.nsh"
!ifndef FE_REPO
  !error "Set FE_REPO to the project root"
!endif
!define APP "Flipper Zero Emulator"
!define VERSION "0.1.3"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\FlipperZeroEmu"
Name "${APP} ${VERSION}"
OutFile "${FE_REPO}\dist\FlipperZeroEmu-Setup.exe"
InstallDir "$LOCALAPPDATA\Programs\FlipperZeroEmu"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 32
ShowInstDetails show
ShowUninstDetails show
BrandingText "FlipperEmu · firmware emulator"
!define MUI_ABORTWARNING
!define MUI_ICON "${FE_REPO}\assets\icons\FlipperZeroEmu.ico"
!define MUI_UNICON "${FE_REPO}\assets\icons\FlipperZeroEmu.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${FE_REPO}\windows\installer\flipper-sidebar.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "${FE_REPO}\windows\installer\flipper-header.bmp"
!define MUI_HEADERIMAGE_RIGHT
!define MUI_WELCOMEPAGE_TITLE "Добро пожаловать в FlipperEmu"
!define MUI_WELCOMEPAGE_TEXT "Установщик Flipper Zero Emulator.$\r$\n$\r$\nВиртуальный Flipper Zero с прошивкой Momentum для Windows 10 и 11.$\r$\n$\r$\nНовые версии эмулятора можно скачать на странице релизов GitHub (ссылка будет на последнем шаге).$\r$\n$\r$\nНажмите «Далее», чтобы выбрать папку установки."
!define MUI_FINISHPAGE_TITLE "Установка завершена"
!define MUI_FINISHPAGE_TEXT "FlipperEmu установлен. Ярлык добавлен в меню «Пуск»."
!define MUI_FINISHPAGE_RUN "$INSTDIR\FlipperZeroEmu.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Запустить FlipperEmu"
!define MUI_FINISHPAGE_LINK "Проверить обновления FlipperEmu на GitHub"
!define MUI_FINISHPAGE_LINK_LOCATION "https://github.com/Ezhik009/FlipperEMU/releases"
!define MUI_DIRECTORYPAGE_TEXT_TOP "Выберите папку, в которую будет установлен FlipperEmu."
!define MUI_DIRECTORYPAGE_TEXT_DESTINATION "Папка установки"
!define MUI_INSTFILESPAGE_HEADER_TEXT "Установка FlipperEmu"
!define MUI_INSTFILESPAGE_HEADER_SUBTEXT "Пожалуйста, подождите, пока файлы будут установлены."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Russian"

Section "FlipperEmu" SEC_MAIN
  SectionIn RO
  SetOutPath "$PLUGINSDIR"
  File /oname=FlipperZeroEmu-Windows.zip "${FE_REPO}\dist\FlipperZeroEmu-Windows.zip"
  File /oname=Extract.ps1 "${FE_REPO}\windows\installer\Extract.ps1"
  SetOutPath "$INSTDIR"
  DetailPrint "Распаковка файлов приложения..."
  nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$PLUGINSDIR\Extract.ps1" -Archive "$PLUGINSDIR\FlipperZeroEmu-Windows.zip" -Destination "$INSTDIR"'
  Pop $0
  ${If} $0 != 0
    Abort "Не удалось распаковать пакет приложения (код $0)."
  ${EndIf}
  ${IfNot} ${FileExists} "$INSTDIR\FlipperZeroEmu.exe"
    Abort "В пакете не найден FlipperZeroEmu.exe."
  ${EndIf}
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\Flipper Zero Emulator"
  CreateShortcut "$SMPROGRAMS\Flipper Zero Emulator\Flipper Zero Emulator.lnk" "$INSTDIR\FlipperZeroEmu.exe" "" "$INSTDIR\FlipperZeroEmu.exe" 0
  CreateShortcut "$DESKTOP\Flipper Zero Emulator.lnk" "$INSTDIR\FlipperZeroEmu.exe" "" "$INSTDIR\FlipperZeroEmu.exe" 0
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "FlipperEmu contributors"
  WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\Flipper Zero Emulator.lnk"
  Delete "$SMPROGRAMS\Flipper Zero Emulator\Flipper Zero Emulator.lnk"
  RMDir "$SMPROGRAMS\Flipper Zero Emulator"
  DeleteRegKey HKCU "${UNKEY}"
  RMDir /r "$INSTDIR"
SectionEnd
