#include "NotesBackend.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("Qwarks"));
    app.setApplicationName(QStringLiteral("Qwarks Notes"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setDesktopFileName(QStringLiteral("qwarks-notes"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    NotesBackend backend;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("notesBackend"), &backend);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/QwarksNotes/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    return app.exec();
}
