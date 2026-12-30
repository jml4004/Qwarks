#include <QCommandLineParser>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "PhotoDocument.h"

int main(int argc, char *argv[])
{
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("qwarks-photos"));
    app.setApplicationDisplayName(QStringLiteral("Qwarks Photos"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setOrganizationName(QStringLiteral("Qwarks"));

    if (QIcon::themeName().isEmpty()) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks native Qt 6 / QML Photo Editor"));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addPositionalArgument(QStringLiteral("image"),
                                 QStringLiteral("Optional image file to open"));
    parser.process(app);

    PhotoDocument photoDoc;
    const QStringList args = parser.positionalArguments();
    if (!args.isEmpty() && QFileInfo::exists(args.first())) {
        if (!photoDoc.openImage(args.first())) {
            photoDoc.createSampleCanvas();
        }
    } else {
        photoDoc.createSampleCanvas();
    }

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("photo"), new PhotoImageProvider(&photoDoc));
    engine.rootContext()->setContextProperty(QStringLiteral("Photo"), &photoDoc);

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(-1); },
                     Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("Qwarks.Photos"), QStringLiteral("Main"));
    return app.exec();
}
