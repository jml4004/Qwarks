#include "ClockBackend.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("Qwarks"));
    app.setApplicationName(QStringLiteral("Qwarks Clock"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setDesktopFileName(QStringLiteral("qwarks-clock"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    ClockBackend backend;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("clockBackend"), &backend);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/QwarksClock/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    return app.exec();
}
