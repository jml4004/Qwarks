#include "CaptureBackend.h"

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("Qwarks"));
    app.setApplicationName(QStringLiteral("Qwarks Capture"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setDesktopFileName(QStringLiteral("qwarks-capture"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks Screenshot & Screen Recorder"));
    parser.addHelpOption();
    parser.addVersionOption();
    QCommandLineOption regionOpt(QStringList{QStringLiteral("r"), QStringLiteral("region")},
                                 QStringLiteral("Start in Region capture mode"));
    QCommandLineOption recordOpt(QStringList{QStringLiteral("c"), QStringLiteral("record")},
                                 QStringLiteral("Start in Screen Recording mode"));
    parser.addOption(regionOpt);
    parser.addOption(recordOpt);
    parser.process(app);

    CaptureBackend backend;
    if (parser.isSet(regionOpt)) {
        backend.setCaptureMode(1);
    } else if (parser.isSet(recordOpt)) {
        backend.setCaptureMode(2);
    }

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("captureBackend"), &backend);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/QwarksCapture/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    return app.exec();
}
