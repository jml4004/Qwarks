#pragma once

#include <QObject>
#include <QString>
#include <QWindow>

class LayerHelper : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool previewMode READ previewMode CONSTANT)
    Q_PROPERTY(bool hasLayerShell READ hasLayerShell CONSTANT)

public:
    explicit LayerHelper(bool previewMode, QObject *parent = nullptr);

    bool previewMode() const { return m_previewMode; }
    bool hasLayerShell() const;

    Q_INVOKABLE void configureLayerWindow(QWindow *window, const QString &role, int exclusiveZone = 0) const;

private:
    bool m_previewMode;
};
