#pragma once

#include <QMainWindow>
#include <QProcess>

class QLabel;
class QLineEdit;
class QPlainTextEdit;
class QPushButton;

class MainWindow final : public QMainWindow {
    Q_OBJECT
public:
    explicit MainWindow(QWidget* parent = nullptr);

private slots:
    void chooseFirmware();
    void boot();
    void pause();
    void resume();
    void reset();
    void stop();
    void firmwareInfo();
    void hardwareStatus();
    void processOutput();
    void processFinished(int exitCode, QProcess::ExitStatus status);
    void commandOutput();
    void commandFinished(int exitCode, QProcess::ExitStatus status);

private:
    void runBackend(const QStringList& arguments, bool longRunning = false);
    void prepareBackend();
    void backendPrepared(int exitCode, QProcess::ExitStatus status);
    void runBoot();
    QString linuxPath(const QString& windowsPath) const;
    QString projectRoot() const;
    void appendLog(const QString& text);
    void setState(const QString& text);

    QProcess* process_{};
    QProcess* command_{};
    QProcess* bootstrap_{};
    QLineEdit* firmware_{};
    QLabel* state_{};
    QPlainTextEdit* log_{};
    QPushButton* bootButton_{};
    QPushButton* pauseButton_{};
    QPushButton* resumeButton_{};
    QPushButton* resetButton_{};
    QPushButton* stopButton_{};
    QString selectedFirmware_;
    bool bootAfterFlash_{};
    bool backendReady_{};
};
