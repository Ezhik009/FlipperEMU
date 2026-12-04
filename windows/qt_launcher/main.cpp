#include "mainwindow.h"

#include <QApplication>

int main(int argc, char* argv[]) {
    QApplication app(argc, argv);
    QApplication::setApplicationName("Flipper Zero Emulator");
    QApplication::setOrganizationName("FlipperZeroEmu");
    MainWindow window;
    window.show();
    return app.exec();
}
