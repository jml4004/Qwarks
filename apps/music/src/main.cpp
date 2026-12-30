#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "ExternalServices.h"
#include "MediaServerClients.h"
#include "MusicEngine.h"

int main(int argc, char *argv[])
{
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("qwarks-music"));
    app.setApplicationDisplayName(QStringLiteral("Qwarks Music"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setOrganizationName(QStringLiteral("Qwarks"));

    if (QIcon::themeName().isEmpty()) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    MusicEngine musicEngine;
    JellyfinClient jellyfinClient;
    SubsonicClient subsonicClient;
    ExternalServices externalServices;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("Music"), &musicEngine);
    engine.rootContext()->setContextProperty(QStringLiteral("Jellyfin"), &jellyfinClient);
    engine.rootContext()->setContextProperty(QStringLiteral("Subsonic"), &subsonicClient);
    engine.rootContext()->setContextProperty(QStringLiteral("Services"), &externalServices);

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(-1); },
                     Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("Qwarks.Music"), QStringLiteral("Main"));
    return app.exec();
}
