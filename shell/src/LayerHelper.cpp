#include "LayerHelper.h"

#include <QMargins>

#ifdef HAVE_LAYERSHELL_QT
#include <LayerShellQt/Window>
#endif

LayerHelper::LayerHelper(bool previewMode, QObject *parent)
    : QObject(parent)
    , m_previewMode(previewMode)
{
}

bool LayerHelper::hasLayerShell() const
{
#ifdef HAVE_LAYERSHELL_QT
    return !m_previewMode;
#else
    return false;
#endif
}

void LayerHelper::configureLayerWindow(QWindow *window, const QString &role, int exclusiveZone) const
{
    if (!window || m_previewMode) {
        return;
    }

#ifdef HAVE_LAYERSHELL_QT
    auto *layerWin = LayerShellQt::Window::get(window);
    if (!layerWin) {
        return;
    }

    if (role == QStringLiteral("dock")) {
        layerWin->setLayer(LayerShellQt::Window::LayerTop);
        layerWin->setAnchors(LayerShellQt::Window::AnchorBottom);
        layerWin->setExclusiveZone(exclusiveZone);
        layerWin->setMargins(QMargins(0, 0, 0, 10));
        layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
        layerWin->setScope(QStringLiteral("qwarks-dock"));
    } else if (role == QStringLiteral("control-center")) {
        layerWin->setLayer(LayerShellQt::Window::LayerOverlay);
        layerWin->setAnchors(LayerShellQt::Window::Anchors(
            LayerShellQt::Window::AnchorTop |
            LayerShellQt::Window::AnchorRight |
            LayerShellQt::Window::AnchorBottom));
        layerWin->setExclusiveZone(0);
        layerWin->setMargins(QMargins(0, 14, 14, 84));
        layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityOnDemand);
        layerWin->setScope(QStringLiteral("qwarks-control-center"));
    } else if (role == QStringLiteral("launcher")) {
        layerWin->setLayer(LayerShellQt::Window::LayerOverlay);
        layerWin->setAnchors(LayerShellQt::Window::Anchors(
            LayerShellQt::Window::AnchorTop |
            LayerShellQt::Window::AnchorBottom |
            LayerShellQt::Window::AnchorLeft |
            LayerShellQt::Window::AnchorRight));
        layerWin->setExclusiveZone(-1);
        layerWin->setMargins(QMargins(0, 0, 0, 0));
        layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityExclusive);
        layerWin->setScope(QStringLiteral("qwarks-launcher"));
    } else if (role == QStringLiteral("notifications")) {
        layerWin->setLayer(LayerShellQt::Window::LayerOverlay);
        layerWin->setAnchors(LayerShellQt::Window::Anchors(
            LayerShellQt::Window::AnchorTop |
            LayerShellQt::Window::AnchorRight));
        layerWin->setExclusiveZone(0);
        layerWin->setMargins(QMargins(0, 16, 16, 0));
        layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
        layerWin->setScope(QStringLiteral("qwarks-notifications"));
    } else if (role == QStringLiteral("dock-menu")) {
        layerWin->setLayer(LayerShellQt::Window::LayerOverlay);
        layerWin->setAnchors(LayerShellQt::Window::Anchors(
            LayerShellQt::Window::AnchorTop |
            LayerShellQt::Window::AnchorBottom |
            LayerShellQt::Window::AnchorLeft |
            LayerShellQt::Window::AnchorRight));
        layerWin->setExclusiveZone(-1);
        layerWin->setMargins(QMargins(0, 0, 0, 0));
        layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityOnDemand);
        layerWin->setScope(QStringLiteral("qwarks-dock-menu"));
    } else if (role == QStringLiteral("osd")) {
        layerWin->setLayer(LayerShellQt::Window::LayerOverlay);
        layerWin->setAnchors(LayerShellQt::Window::AnchorBottom);
        layerWin->setExclusiveZone(0);
        layerWin->setMargins(QMargins(0, 0, 0, 96));
        layerWin->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
        layerWin->setScope(QStringLiteral("qwarks-osd"));
    }
#else
    Q_UNUSED(role);
    Q_UNUSED(exclusiveZone);
#endif
}
