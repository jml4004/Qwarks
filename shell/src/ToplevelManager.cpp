#include "ToplevelManager.h"

#include <QFileInfo>
#include <QGuiApplication>
#include <QProcess>
#include <QTimer>

#ifdef HAVE_WLR_TOPLEVEL
#include <wayland-client.h>
#include "wlr-foreign-toplevel-management-unstable-v1-client-protocol.h"
#endif

namespace {

QString normalizeToken(const QString &raw)
{
    QString s = raw.trimmed().toLower();
    if (s.endsWith(QStringLiteral(".desktop"))) {
        s.chop(8);
    }
    return s;
}

QString extractExecBasename(const QString &execCmd)
{
    const QStringList parts = QProcess::splitCommand(execCmd);
    for (const QString &p : parts) {
        if (p == QLatin1String("env") || p.contains(QLatin1Char('='))) {
            continue;
        }
        return QFileInfo(p).fileName().toLower();
    }
    return {};
}

bool tokensMatch(const QString &winAppId, const QString &candidateId, const QString &execBase)
{
    const QString w = normalizeToken(winAppId);
    if (w.isEmpty()) {
        return false;
    }

    const QString c = normalizeToken(candidateId);
    const QString e = normalizeToken(execBase);

    auto exactOrSuffix = [&](const QString &target) {
        if (target.isEmpty()) return false;
        if (w == target) return true;
        if (w.endsWith(QLatin1Char('.') + target) || target.endsWith(QLatin1Char('.') + w)) return true;
        // Handle firefox-esr <-> firefox, horizon-mail <-> Horizon-Mail
        if (w.startsWith(QStringLiteral("firefox")) && target.startsWith(QStringLiteral("firefox"))) return true;
        if (w.contains(QStringLiteral("horizon")) && target.contains(QStringLiteral("horizon"))) return true;
        if (w.contains(QStringLiteral("calamares")) && target.contains(QStringLiteral("calamares"))) return true;
        return false;
    };

    return exactOrSuffix(c) || exactOrSuffix(e);
}

#ifdef HAVE_WLR_TOPLEVEL
const wl_registry_listener kRegistryListener = {
    &ToplevelManager::onRegistryGlobal,
    &ToplevelManager::onRegistryGlobalRemove,
};

const zwlr_foreign_toplevel_manager_v1_listener kManagerListener = {
    &ToplevelManager::onManagerToplevel,
    &ToplevelManager::onManagerFinished,
};

const zwlr_foreign_toplevel_handle_v1_listener kToplevelListener = {
    &ToplevelManager::onToplevelTitle,
    &ToplevelManager::onToplevelAppId,
    &ToplevelManager::onToplevelOutputEnter,
    &ToplevelManager::onToplevelOutputLeave,
    &ToplevelManager::onToplevelState,
    &ToplevelManager::onToplevelDone,
    &ToplevelManager::onToplevelClosed,
    &ToplevelManager::onToplevelParent,
};
#endif

} // namespace

ToplevelManager::ToplevelManager(bool previewMode, QObject *parent)
    : QObject(parent)
    , m_previewMode(previewMode)
{
    if (!m_previewMode) {
        QTimer::singleShot(0, this, &ToplevelManager::initWayland);
    }
}

ToplevelManager::~ToplevelManager()
{
#ifdef HAVE_WLR_TOPLEVEL
    for (TrackedWindow &w : m_windows) {
        if (w.handle) {
            zwlr_foreign_toplevel_handle_v1_destroy(w.handle);
        }
    }
    m_windows.clear();
    if (m_manager) {
        zwlr_foreign_toplevel_manager_v1_stop(m_manager);
        zwlr_foreign_toplevel_manager_v1_destroy(m_manager);
    }
    if (m_registry) {
        wl_registry_destroy(m_registry);
    }
#endif
}

void ToplevelManager::initWayland()
{
#ifdef HAVE_WLR_TOPLEVEL
    auto *wlApp = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
    if (!wlApp) {
        return;
    }
    m_display = wlApp->display();
    m_seat = wlApp->seat();
    if (!m_display) {
        return;
    }

    m_registry = wl_display_get_registry(m_display);
    if (!m_registry) {
        return;
    }
    wl_registry_add_listener(m_registry, &kRegistryListener, this);
    wl_display_roundtrip(m_display);
#endif
}

QVector<ToplevelInfo> ToplevelManager::toplevels() const
{
    QVector<ToplevelInfo> out;
    out.reserve(m_windows.size());
    for (const TrackedWindow &w : m_windows) {
        // Ignore our own shell surfaces if any ever report as toplevel
        if (w.appId.compare(QStringLiteral("qwarks-shell"), Qt::CaseInsensitive) == 0) {
            continue;
        }
        ToplevelInfo info;
        info.id = w.id;
        info.appId = w.appId;
        info.title = w.title;
        info.activated = w.activated;
        info.minimized = w.minimized;
        info.maximized = w.maximized;
        info.fullscreen = w.fullscreen;
        out.append(info);
    }
    return out;
}

quint64 ToplevelManager::findWindowId(const QString &appId, const QString &execCmd) const
{
    const QString execBase = extractExecBasename(execCmd);
    quint64 fallbackId = 0;

    for (const TrackedWindow &w : m_windows) {
        if (!tokensMatch(w.appId, appId, execBase)) {
            continue;
        }
        if (w.activated) {
            return w.id;
        }
        if (fallbackId == 0) {
            fallbackId = w.id;
        }
    }
    return fallbackId;
}

bool ToplevelManager::activateOrToggle(quint64 windowId)
{
#ifdef HAVE_WLR_TOPLEVEL
    TrackedWindow *w = findTracked(windowId);
    if (!w || !w->handle) {
        return false;
    }
    if (w->activated && !w->minimized) {
        zwlr_foreign_toplevel_handle_v1_set_minimized(w->handle);
    } else {
        if (w->minimized) {
            zwlr_foreign_toplevel_handle_v1_unset_minimized(w->handle);
        }
        auto *wlApp = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
        wl_seat *seat = wlApp ? wlApp->seat() : m_seat;
        if (seat) {
            zwlr_foreign_toplevel_handle_v1_activate(w->handle, seat);
        }
    }
    if (m_display) {
        wl_display_flush(m_display);
    }
    return true;
#else
    Q_UNUSED(windowId);
    return false;
#endif
}

bool ToplevelManager::focusWindow(quint64 windowId)
{
#ifdef HAVE_WLR_TOPLEVEL
    TrackedWindow *w = findTracked(windowId);
    if (!w || !w->handle) {
        return false;
    }
    if (w->minimized) {
        zwlr_foreign_toplevel_handle_v1_unset_minimized(w->handle);
    }
    auto *wlApp = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
    wl_seat *seat = wlApp ? wlApp->seat() : m_seat;
    if (seat) {
        zwlr_foreign_toplevel_handle_v1_activate(w->handle, seat);
    }
    if (m_display) {
        wl_display_flush(m_display);
    }
    return true;
#else
    Q_UNUSED(windowId);
    return false;
#endif
}

bool ToplevelManager::minimizeWindow(quint64 windowId)
{
#ifdef HAVE_WLR_TOPLEVEL
    TrackedWindow *w = findTracked(windowId);
    if (!w || !w->handle) {
        return false;
    }
    zwlr_foreign_toplevel_handle_v1_set_minimized(w->handle);
    if (m_display) {
        wl_display_flush(m_display);
    }
    return true;
#else
    Q_UNUSED(windowId);
    return false;
#endif
}

bool ToplevelManager::closeWindow(quint64 windowId)
{
#ifdef HAVE_WLR_TOPLEVEL
    TrackedWindow *w = findTracked(windowId);
    if (!w || !w->handle) {
        return false;
    }
    zwlr_foreign_toplevel_handle_v1_close(w->handle);
    if (m_display) {
        wl_display_flush(m_display);
    }
    return true;
#else
    Q_UNUSED(windowId);
    return false;
#endif
}

ToplevelManager::TrackedWindow *ToplevelManager::findTracked(quint64 windowId)
{
    for (TrackedWindow &w : m_windows) {
        if (w.id == windowId) return &w;
    }
    return nullptr;
}

const ToplevelManager::TrackedWindow *ToplevelManager::findTracked(quint64 windowId) const
{
    for (const TrackedWindow &w : m_windows) {
        if (w.id == windowId) return &w;
    }
    return nullptr;
}

ToplevelManager::TrackedWindow *ToplevelManager::findByHandle(zwlr_foreign_toplevel_handle_v1 *handle)
{
    for (TrackedWindow &w : m_windows) {
        if (w.handle == handle) return &w;
    }
    return nullptr;
}

void ToplevelManager::onRegistryGlobal(void *data, wl_registry *registry, uint32_t name,
                                       const char *interface, uint32_t version)
{
#ifdef HAVE_WLR_TOPLEVEL
    auto *self = static_cast<ToplevelManager *>(data);
    if (QByteArrayView(interface) == zwlr_foreign_toplevel_manager_v1_interface.name) {
        const uint32_t bindVer = qMin<uint32_t>(version, 3);
        self->m_manager = static_cast<zwlr_foreign_toplevel_manager_v1 *>(
            wl_registry_bind(registry, name, &zwlr_foreign_toplevel_manager_v1_interface, bindVer));
        if (self->m_manager) {
            zwlr_foreign_toplevel_manager_v1_add_listener(self->m_manager, &kManagerListener, self);
            self->m_available = true;
            emit self->availableChanged();
        }
    }
#else
    Q_UNUSED(data); Q_UNUSED(registry); Q_UNUSED(name); Q_UNUSED(interface); Q_UNUSED(version);
#endif
}

void ToplevelManager::onRegistryGlobalRemove(void *, wl_registry *, uint32_t) {}

void ToplevelManager::onManagerToplevel(void *data, zwlr_foreign_toplevel_manager_v1 *,
                                        zwlr_foreign_toplevel_handle_v1 *handle)
{
#ifdef HAVE_WLR_TOPLEVEL
    auto *self = static_cast<ToplevelManager *>(data);
    TrackedWindow w;
    w.id = self->m_nextId++;
    w.handle = handle;
    self->m_windows.append(w);
    zwlr_foreign_toplevel_handle_v1_add_listener(handle, &kToplevelListener, self);
#else
    Q_UNUSED(data); Q_UNUSED(handle);
#endif
}

void ToplevelManager::onManagerFinished(void *data, zwlr_foreign_toplevel_manager_v1 *)
{
    auto *self = static_cast<ToplevelManager *>(data);
    self->m_available = false;
    emit self->availableChanged();
}

void ToplevelManager::onToplevelTitle(void *data, zwlr_foreign_toplevel_handle_v1 *handle, const char *title)
{
    auto *self = static_cast<ToplevelManager *>(data);
    if (auto *w = self->findByHandle(handle)) {
        w->title = QString::fromUtf8(title ? title : "");
    }
}

void ToplevelManager::onToplevelAppId(void *data, zwlr_foreign_toplevel_handle_v1 *handle, const char *app_id)
{
    auto *self = static_cast<ToplevelManager *>(data);
    if (auto *w = self->findByHandle(handle)) {
        w->appId = QString::fromUtf8(app_id ? app_id : "");
    }
}

void ToplevelManager::onToplevelOutputEnter(void *, zwlr_foreign_toplevel_handle_v1 *, struct wl_output *) {}
void ToplevelManager::onToplevelOutputLeave(void *, zwlr_foreign_toplevel_handle_v1 *, struct wl_output *) {}

void ToplevelManager::onToplevelState(void *data, zwlr_foreign_toplevel_handle_v1 *handle, struct wl_array *state)
{
#ifdef HAVE_WLR_TOPLEVEL
    auto *self = static_cast<ToplevelManager *>(data);
    auto *w = self->findByHandle(handle);
    if (!w || !state) return;

    w->maximized = false;
    w->minimized = false;
    w->activated = false;
    w->fullscreen = false;

    const auto *begin = static_cast<const uint32_t *>(state->data);
    const size_t count = state->size / sizeof(uint32_t);
    for (size_t i = 0; i < count; ++i) {
        switch (begin[i]) {
        case ZWLR_FOREIGN_TOPLEVEL_HANDLE_V1_STATE_MAXIMIZED:  w->maximized = true; break;
        case ZWLR_FOREIGN_TOPLEVEL_HANDLE_V1_STATE_MINIMIZED:  w->minimized = true; break;
        case ZWLR_FOREIGN_TOPLEVEL_HANDLE_V1_STATE_ACTIVATED:  w->activated = true; break;
        case ZWLR_FOREIGN_TOPLEVEL_HANDLE_V1_STATE_FULLSCREEN: w->fullscreen = true; break;
        default: break;
        }
    }
#else
    Q_UNUSED(data); Q_UNUSED(handle); Q_UNUSED(state);
#endif
}

void ToplevelManager::onToplevelDone(void *data, zwlr_foreign_toplevel_handle_v1 *)
{
    auto *self = static_cast<ToplevelManager *>(data);
    emit self->toplevelsChanged();
}

void ToplevelManager::onToplevelClosed(void *data, zwlr_foreign_toplevel_handle_v1 *handle)
{
#ifdef HAVE_WLR_TOPLEVEL
    auto *self = static_cast<ToplevelManager *>(data);
    for (int i = 0; i < self->m_windows.size(); ++i) {
        if (self->m_windows.at(i).handle == handle) {
            zwlr_foreign_toplevel_handle_v1_destroy(handle);
            self->m_windows.removeAt(i);
            emit self->toplevelsChanged();
            return;
        }
    }
#else
    Q_UNUSED(data); Q_UNUSED(handle);
#endif
}

void ToplevelManager::onToplevelParent(void *, zwlr_foreign_toplevel_handle_v1 *, zwlr_foreign_toplevel_handle_v1 *) {}
