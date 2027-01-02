#pragma once

#include <QObject>
#include <QString>
#include <QVector>

struct wl_display;
struct wl_registry;
struct wl_seat;
struct zwlr_foreign_toplevel_manager_v1;
struct zwlr_foreign_toplevel_handle_v1;

struct ToplevelInfo
{
    quint64 id = 0;
    QString appId;
    QString title;
    bool activated = false;
    bool minimized = false;
    bool maximized = false;
    bool fullscreen = false;
};

class ToplevelManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)

public:
    explicit ToplevelManager(bool previewMode, QObject *parent = nullptr);
    ~ToplevelManager() override;

    bool available() const { return m_available; }
    QVector<ToplevelInfo> toplevels() const;

    Q_INVOKABLE quint64 findWindowId(const QString &appId, const QString &execCmd = QString()) const;
    Q_INVOKABLE bool activateOrToggle(quint64 windowId);
    Q_INVOKABLE bool focusWindow(quint64 windowId);
    Q_INVOKABLE bool minimizeWindow(quint64 windowId);
    Q_INVOKABLE bool closeWindow(quint64 windowId);

    // Wayland C listener callbacks
    static void onRegistryGlobal(void *data, wl_registry *registry, uint32_t name,
                                 const char *interface, uint32_t version);
    static void onRegistryGlobalRemove(void *data, wl_registry *registry, uint32_t name);
    static void onManagerToplevel(void *data, zwlr_foreign_toplevel_manager_v1 *manager,
                                  zwlr_foreign_toplevel_handle_v1 *handle);
    static void onManagerFinished(void *data, zwlr_foreign_toplevel_manager_v1 *manager);
    static void onToplevelTitle(void *data, zwlr_foreign_toplevel_handle_v1 *handle, const char *title);
    static void onToplevelAppId(void *data, zwlr_foreign_toplevel_handle_v1 *handle, const char *app_id);
    static void onToplevelOutputEnter(void *data, zwlr_foreign_toplevel_handle_v1 *handle, struct wl_output *output);
    static void onToplevelOutputLeave(void *data, zwlr_foreign_toplevel_handle_v1 *handle, struct wl_output *output);
    static void onToplevelState(void *data, zwlr_foreign_toplevel_handle_v1 *handle, struct wl_array *state);
    static void onToplevelDone(void *data, zwlr_foreign_toplevel_handle_v1 *handle);
    static void onToplevelClosed(void *data, zwlr_foreign_toplevel_handle_v1 *handle);
    static void onToplevelParent(void *data, zwlr_foreign_toplevel_handle_v1 *handle,
                                 zwlr_foreign_toplevel_handle_v1 *parent);

signals:
    void availableChanged();
    void toplevelsChanged();

private:
    struct TrackedWindow {
        quint64 id = 0;
        zwlr_foreign_toplevel_handle_v1 *handle = nullptr;
        QString appId;
        QString title;
        bool activated = false;
        bool minimized = false;
        bool maximized = false;
        bool fullscreen = false;
    };

    void initWayland();
    TrackedWindow *findTracked(quint64 windowId);
    const TrackedWindow *findTracked(quint64 windowId) const;
    TrackedWindow *findByHandle(zwlr_foreign_toplevel_handle_v1 *handle);

    bool m_previewMode = false;
    bool m_available = false;
    wl_display *m_display = nullptr;
    wl_registry *m_registry = nullptr;
    wl_seat *m_seat = nullptr;
    zwlr_foreign_toplevel_manager_v1 *m_manager = nullptr;
    quint64 m_nextId = 1;
    QVector<TrackedWindow> m_windows;
};
