#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "CalcEngine.h"

int main(int argc, char *argv[])
{
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("qwarks-calculator"));
    app.setApplicationDisplayName(QStringLiteral("Qwarks Calculator"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setOrganizationName(QStringLiteral("Qwarks"));

    if (QIcon::themeName().isEmpty()) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    CalcEngine engineBackend;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("Calc"), &engineBackend);

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(-1); },
                     Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("Qwarks.Calculator"), QStringLiteral("Main"));
    return app.exec();
}
