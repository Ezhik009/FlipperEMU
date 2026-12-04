#include "mainwindow.h"

#include <QFileDialog>
#include <QFile>
#include <QFileInfo>
#include <QDir>
#include <QGraphicsDropShadowEffect>
#include <QCoreApplication>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimer>
#include <QButtonGroup>
#include <QApplication>
#include <QByteArray>
#include <QColor>
#include <QFontDatabase>
#include <QHash>
#include <QHBoxLayout>
#include <QLabel>
#include <QLineEdit>
#include <QPainter>
#include <QPixmap>
#include <QPlainTextEdit>
#include <QPushButton>
#include <QSize>
#include <QStringList>
#include <QTextCursor>
#include <QVBoxLayout>
#include <QWidget>

namespace {
QString processText(const QByteArray& bytes) {
    if (bytes.isEmpty()) return {};
    // wsl.exe can report Windows-side startup errors as UTF-16LE even though
    // output from the Linux process is UTF-8. Detect the embedded NUL bytes so
    // those errors stay readable in the console.
    if (bytes.size() >= 2 && bytes.size() % 2 == 0 && bytes.contains('\0')) {
        const auto* text = reinterpret_cast<const char16_t*>(bytes.constData());
        qsizetype length = bytes.size() / 2;
        if (length && text[0] == 0xfeff) {
            ++text;
            --length;
        }
        while (length && text[length - 1] == 0) --length;
        return QString::fromUtf16(text, length);
    }
    return QString::fromUtf8(bytes);
}
}

MainWindow::MainWindow(QWidget* parent) : QMainWindow(parent), process_(new QProcess(this)) {
    command_ = new QProcess(this);
    bootstrap_ = new QProcess(this);
    setWindowTitle("Flipper Zero Firmware Emulator");
    resize(980, 600);
    auto* central = new QWidget(this);
    auto* shell = new QHBoxLayout(central);
    shell->setContentsMargins(0, 0, 0, 0);
    shell->setSpacing(0);

    QString pixelFamily = "Courier New";
    const auto fontId = QFontDatabase::addApplicationFont(
        QDir(projectRoot()).filePath("assets/fonts/PressStart2P-Regular.ttf"));
    const auto families = fontId >= 0 ? QFontDatabase::applicationFontFamilies(fontId) : QStringList{};
    if (!families.isEmpty()) pixelFamily = families.front();
    QApplication::setFont(QFont("Courier New", 10));

    auto* sidebar = new QWidget(central);
    sidebar->setObjectName("navigationRail");
    sidebar->setFixedWidth(150);
    auto* sidebarShadow = new QGraphicsDropShadowEffect(sidebar);
    sidebarShadow->setBlurRadius(18);
    sidebarShadow->setOffset(3, 0);
    sidebarShadow->setColor(QColor(75, 58, 42, 42));
    sidebar->setGraphicsEffect(sidebarShadow);
    auto* sideLayout = new QVBoxLayout(sidebar);
    sideLayout->setContentsMargins(8, 8, 8, 8);
    sideLayout->setSpacing(4);
    auto* brand = new QLabel("FLIPPER\nZERO", sidebar);
    brand->setObjectName("navBrand");
    brand->setFont(QFont(pixelFamily, 8));
    brand->setAlignment(Qt::AlignCenter);
    sideLayout->addWidget(brand);

    const QHash<QString, QStringList> sprites{
        {"DEVICE", {"00111100", "01111110", "11000011", "11011011", "11011011", "11000011", "01111110", "00111100"}},
        {"FIRMWARE", {"00011000", "00011000", "00111100", "01111110", "11011011", "00011000", "00011000", "00111100"}},
        {"HARDWARE", {"00111100", "01111110", "11011011", "11111111", "11111111", "11011011", "01111110", "00111100"}},
        {"CONSOLE", {"11111111", "10000001", "10110001", "10011001", "10000101", "10000001", "11111111", "00000000"}}
    };
    auto makeIcon = [&sprites](const QString& name) {
        QPixmap pix(16, 16);
        pix.fill(Qt::transparent);
        QPainter painter(&pix);
        painter.setRenderHint(QPainter::Antialiasing, false);
        painter.setPen(Qt::NoPen);
        painter.setBrush(QColor("#f26d21"));
        const auto rows = sprites.value(name);
        for (int y = 0; y < rows.size(); ++y)
            for (int x = 0; x < rows[y].size(); ++x)
                if (rows[y][x] == QLatin1Char('1')) painter.drawRect(x * 2, y * 2, 2, 2);
        return QIcon(pix);
    };
    auto* deviceNav = new QPushButton("DEVICE", sidebar);
    auto* firmwareNav = new QPushButton("FIRMWARE", sidebar);
    auto* hardwareNav = new QPushButton("HARDWARE", sidebar);
    auto* consoleNav = new QPushButton("CONSOLE", sidebar);
    auto* navGroup = new QButtonGroup(sidebar);
    navGroup->setExclusive(true);
    for (auto* button : {deviceNav, firmwareNav, hardwareNav, consoleNav}) {
        button->setObjectName("navButton");
        button->setIcon(makeIcon(button->text()));
        button->setIconSize(QSize(16, 16));
        button->setFixedHeight(38);
        button->setCheckable(true);
        navGroup->addButton(button);
        sideLayout->addWidget(button);
    }
    deviceNav->setChecked(true);
    sideLayout->addStretch(1);
    shell->addWidget(sidebar);

    auto* workspace = new QWidget(central);
    auto* layout = new QVBoxLayout(workspace);
    layout->setContentsMargins(14, 10, 14, 12);
    auto* intro = new QLabel("FLIPPER ZERO  /  STM32WB55 EMULATOR", workspace);
    intro->setObjectName("intro");
    intro->setFont(QFont(pixelFamily, 8));
    layout->addWidget(intro);

    auto* fileRow = new QHBoxLayout;
    firmware_ = new QLineEdit(workspace);
    firmware_->setReadOnly(true);
    firmware_->setPlaceholderText("Bundled Momentum mntm-012, or choose another firmware");
    bootButton_ = new QPushButton("Boot", central);
    auto* infoButton = new QPushButton("FW INFO", workspace);
    fileRow->addWidget(firmware_, 1);
    fileRow->addWidget(bootButton_);
    fileRow->addWidget(infoButton);
    layout->addLayout(fileRow);

    auto* controls = new QHBoxLayout;
    pauseButton_ = new QPushButton("PAUSE", workspace);
    resumeButton_ = new QPushButton("RESUME", workspace);
    resetButton_ = new QPushButton("RESET", workspace);
    stopButton_ = new QPushButton("STOP", workspace);
    for (auto* button : {pauseButton_, resumeButton_, resetButton_, stopButton_}) controls->addWidget(button);
    controls->addStretch();
    state_ = new QLabel("STOPPED", workspace);
    state_->setObjectName("state");
    controls->addWidget(state_);
    layout->addLayout(controls);

    log_ = new QPlainTextEdit(workspace);
    log_->setReadOnly(true);
    log_->setPlaceholderText("Emulator output and firmware log appear here. The virtual Flipper display opens in its own WSLg window.");
    layout->addWidget(log_, 1);
    shell->addWidget(workspace, 1);
    setCentralWidget(central);

    const QString appData = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    const QString bundledPath = QDir(appData).filePath("firmware/momentum-mntm-012.zip");
    QDir().mkpath(QFileInfo(bundledPath).absolutePath());
    QFile bundled(":/firmware/momentum-mntm-012.zip");
    QFileInfo existing(bundledPath);
    if (bundled.open(QIODevice::ReadOnly) &&
        (!existing.exists() || existing.size() != bundled.size())) {
        QSaveFile extracted(bundledPath);
        if (extracted.open(QIODevice::WriteOnly)) {
            extracted.write(bundled.readAll());
            extracted.commit();
        }
    }
    if (QFileInfo::exists(bundledPath)) {
        selectedFirmware_ = bundledPath;
        firmware_->setText("Momentum Firmware mntm-012  (embedded in this EXE)");
    } else {
        setState("Bundled Momentum firmware missing");
        appendLog("The Momentum firmware resource could not be extracted from this EXE.");
    }

    connect(bootButton_, &QPushButton::clicked, this, &MainWindow::boot);
    connect(pauseButton_, &QPushButton::clicked, this, &MainWindow::pause);
    connect(resumeButton_, &QPushButton::clicked, this, &MainWindow::resume);
    connect(resetButton_, &QPushButton::clicked, this, &MainWindow::reset);
    connect(stopButton_, &QPushButton::clicked, this, &MainWindow::stop);
    connect(infoButton, &QPushButton::clicked, this, &MainWindow::firmwareInfo);
    connect(firmwareNav, &QPushButton::clicked, this, &MainWindow::chooseFirmware);
    connect(hardwareNav, &QPushButton::clicked, this, &MainWindow::hardwareStatus);
    connect(consoleNav, &QPushButton::clicked, this, [this] { log_->setFocus(); });
    connect(deviceNav, &QPushButton::clicked, this, [this] { firmware_->setFocus(); });
    connect(process_, &QProcess::readyReadStandardOutput, this, &MainWindow::processOutput);
    connect(process_, &QProcess::readyReadStandardError, this, &MainWindow::processOutput);
    connect(process_, qOverload<int, QProcess::ExitStatus>(&QProcess::finished), this, &MainWindow::processFinished);
    connect(command_, &QProcess::readyReadStandardOutput, this, &MainWindow::commandOutput);
    connect(command_, &QProcess::readyReadStandardError, this, &MainWindow::commandOutput);
    connect(command_, qOverload<int, QProcess::ExitStatus>(&QProcess::finished), this, &MainWindow::commandFinished);
    connect(command_, &QProcess::errorOccurred, this, [this](QProcess::ProcessError) {
        appendLog("Backend could not start: " + command_->errorString());
        appendLog("The emulator backend needs WSL 2 with a Linux distribution installed. "
                  "Check `wsl.exe --list --verbose`.");
        setState("WSL backend unavailable");
    });
    connect(bootstrap_, &QProcess::readyReadStandardOutput, this, [this] {
        appendLog(processText(bootstrap_->readAllStandardOutput()));
    });
    connect(bootstrap_, &QProcess::readyReadStandardError, this, [this] {
        appendLog(processText(bootstrap_->readAllStandardError()));
    });
    connect(bootstrap_, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, &MainWindow::backendPrepared);

    setStyleSheet(R"(
        QMainWindow, QWidget { background: #f5f3ef; color: #292725; font: 10pt "Courier New"; }
        QLabel#intro { color: #d85a12; padding: 9px 2px; border-bottom: 1px solid rgba(242,109,33,145); }
        QLabel#state { color: #d85a12; background: rgba(255,255,255,210); padding: 6px 10px; border: 1px solid rgba(242,109,33,145); border-radius: 5px; }
        QWidget#navigationRail { background: rgba(255,255,255,220); border-right: 1px solid #e1dad2; }
        QLabel#navBrand { color: #e96619; padding: 10px 4px; }
        QPushButton#navButton { text-align: left; font: 6pt "Press Start 2P"; color: #37332f; background: rgba(255,255,255,150); border: 0; border-bottom: 1px solid rgba(90,75,60,25); border-left: 3px solid transparent; padding: 4px; }
        QPushButton#navButton:hover { color: #d85a12; background: rgba(255,255,255,245); border-left: 3px solid #f26d21; }
        QPushButton#navButton:checked { color: #d85a12; background: rgba(242,109,33,32); border-left: 3px solid #f26d21; }
        QLineEdit, QPlainTextEdit { background: rgba(255,255,255,220); color: #292725; border: 1px solid #d8d1c9; border-radius: 5px; padding: 7px; selection-background-color: #f26d21; selection-color: white; }
        QPlainTextEdit { font: 10pt "Courier New"; }
        QPushButton { color: #302d29; background: rgba(255,255,255,220); border: 1px solid #d8d1c9; border-radius: 5px; padding: 7px 10px; }
        QPushButton:hover { color: #c94f0b; background: rgba(255,255,255,250); border-color: #f26d21; }
        QPushButton:pressed { color: white; background: #f26d21; }
        QPushButton:disabled { color: #a7a19a; border-color: #e2dcd5; }
    )");
    bootButton_->setEnabled(false);
    setState("Preparing WSL backend");
    QTimer::singleShot(100, this, &MainWindow::prepareBackend);
}

void MainWindow::chooseFirmware() {
    const auto path = QFileDialog::getOpenFileName(this, "Load Flipper firmware", {},
        "Supported firmware (*.zip *.dfu *.elf *.bin *.hex *.tgz *.tar.gz *.tar);;All files (*)");
    if (path.isEmpty()) return;
    selectedFirmware_ = path;
    firmware_->setText(path);
}

void MainWindow::boot() {
    if (!backendReady_) return;
    if (process_->state() != QProcess::NotRunning) return;
    if (selectedFirmware_.isEmpty()) {
        runBackend({"run"}, true);
        return;
    }
    bootAfterFlash_ = true;
    setState("Programming virtual flash…");
    runBackend({"flash", linuxPath(selectedFirmware_)});
}

void MainWindow::runBoot() {
    bootAfterFlash_ = false;
    setState("Starting QEMU / firmware…");
    runBackend({"run"}, true);
}

void MainWindow::prepareBackend() {
    if (bootstrap_->state() != QProcess::NotRunning) return;
    const QString root = linuxPath(projectRoot());
    QStringList args{"--cd", root, "--user", "root", "--", "bash",
                     "windows/bootstrap_wsl.sh"};
    bootstrap_->setProgram("wsl.exe");
    bootstrap_->setArguments(args);
    bootstrap_->start();
}

void MainWindow::backendPrepared(int exitCode, QProcess::ExitStatus status) {
    if (exitCode != 0 || status != QProcess::NormalExit) {
        setState("WSL setup required");
        appendLog("Backend preparation failed. Install a WSL2 Debian distribution, "
                  "then reopen this application. See README.md for setup details.");
        return;
    }
    backendReady_ = true;
    bootButton_->setEnabled(true);
    if (selectedFirmware_.isEmpty()) {
        setState("Choose firmware");
        return;
    }
    setState("Starting bundled Momentum");
    boot();
}

void MainWindow::pause() { runBackend({"pause"}); }
void MainWindow::resume() { runBackend({"continue"}); }
void MainWindow::reset() { runBackend({"reset"}); }
void MainWindow::stop() { runBackend({"stop"}); setState("Stopping…"); }
void MainWindow::firmwareInfo() { runBackend({"info"}); }
void MainWindow::hardwareStatus() { runBackend({"status", "--json"}); }

QString MainWindow::linuxPath(const QString& path) const {
    QString normalized = QDir::toNativeSeparators(QFileInfo(path).absoluteFilePath());
    if (normalized.size() >= 2 && normalized[1] == QLatin1Char(':'))
        normalized = QStringLiteral("/mnt/") + normalized.left(1).toLower() + normalized.mid(2).replace('\\', '/');
    return normalized;
}

QString MainWindow::projectRoot() const {
    const QString appDirectory = QCoreApplication::applicationDirPath();
    if (QFileInfo::exists(QDir(appDirectory).filePath("flipperemu"))) return appDirectory;
    return QStringLiteral(FZEMU_ROOT_DIR);
}

void MainWindow::runBackend(const QStringList& arguments, bool longRunning) {
    QProcess* target = longRunning ? process_ : command_;
    if (target->state() != QProcess::NotRunning) return;
    const QString root = linuxPath(projectRoot());
    QStringList wslArgs{"--cd", root, "--", "bash", "windows/run_backend.sh"};
    wslArgs.append(arguments);
    target->setProgram("wsl.exe");
    target->setArguments(wslArgs);
    target->start();
}

void MainWindow::processOutput() {
    const auto out = processText(process_->readAllStandardOutput());
    const auto err = processText(process_->readAllStandardError());
    if (!out.isEmpty()) appendLog(out);
    if (!err.isEmpty()) appendLog(err);
    if (out.contains("Startup complete", Qt::CaseInsensitive) ||
        err.contains("Startup complete", Qt::CaseInsensitive)) setState("Running");
}

void MainWindow::processFinished(int exitCode, QProcess::ExitStatus status) {
    processOutput();
    setState(status == QProcess::CrashExit ? "Emulator exited unexpectedly" : "Stopped");
}

void MainWindow::commandOutput() {
    const auto out = processText(command_->readAllStandardOutput());
    const auto err = processText(command_->readAllStandardError());
    if (!out.isEmpty()) appendLog(out);
    if (!err.isEmpty()) appendLog(err);
}

void MainWindow::commandFinished(int exitCode, QProcess::ExitStatus status) {
    commandOutput();
    if (bootAfterFlash_ && exitCode == 0 && status == QProcess::NormalExit) {
        runBoot();
        return;
    }
    if (exitCode == 0 && status == QProcess::NormalExit) {
        setState("Command completed");
    } else if (exitCode == -1) {
        setState("WSL backend unavailable");
    } else {
        setState(QString("Command failed (%1)").arg(exitCode));
    }
}

void MainWindow::appendLog(const QString& text) {
    log_->moveCursor(QTextCursor::End);
    log_->insertPlainText(text);
    if (!text.endsWith('\n')) log_->insertPlainText("\n");
    log_->moveCursor(QTextCursor::End);
}

void MainWindow::setState(const QString& text) { state_->setText(text); }
