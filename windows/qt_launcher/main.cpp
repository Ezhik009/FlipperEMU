#include "mainwindow.h"

#include <QApplication>
#include <QIcon>

int main(int argc, char* argv[]) {
    QApplication app(argc, argv);
    QApplication::setApplicationName("Flipper Zero Emulator");
    QApplication::setOrganizationName("FlipperZeroEmu");
    app.setWindowIcon(QIcon(":/icons/flipper-zero-emu.png"));
    MainWindow window;
    window.show();
    return app.exec();
}
