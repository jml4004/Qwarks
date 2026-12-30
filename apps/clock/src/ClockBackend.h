#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>

class ClockBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString localTimeText READ localTimeText NOTIFY tickChanged)
    Q_PROPERTY(QString localDateText READ localDateText NOTIFY tickChanged)
    Q_PROPERTY(QString localTimeZone READ localTimeZone CONSTANT)
    Q_PROPERTY(QVariantList worldClocks READ worldClocks NOTIFY worldClocksChanged)
    Q_PROPERTY(QVariantList availableCities READ availableCities CONSTANT)

    Q_PROPERTY(QVariantList alarms READ alarms NOTIFY alarmsChanged)

    Q_PROPERTY(bool stopwatchRunning READ stopwatchRunning NOTIFY stopwatchChanged)
    Q_PROPERTY(QString stopwatchText READ stopwatchText NOTIFY stopwatchChanged)
    Q_PROPERTY(QVariantList laps READ laps NOTIFY lapsChanged)

    Q_PROPERTY(bool timerRunning READ timerRunning NOTIFY timerChanged)
    Q_PROPERTY(int timerTotalSeconds READ timerTotalSeconds NOTIFY timerChanged)
    Q_PROPERTY(int timerRemainingSeconds READ timerRemainingSeconds NOTIFY timerChanged)
    Q_PROPERTY(double timerProgress READ timerProgress NOTIFY timerChanged)
    Q_PROPERTY(QString timerText READ timerText NOTIFY timerChanged)

    Q_PROPERTY(bool ringing READ ringing NOTIFY ringingChanged)
    Q_PROPERTY(QString ringingTitle READ ringingTitle NOTIFY ringingChanged)
    Q_PROPERTY(QString ringingSubtitle READ ringingSubtitle NOTIFY ringingChanged)

public:
    explicit ClockBackend(QObject *parent = nullptr);

    QString localTimeText() const { return m_localTimeText; }
    QString localDateText() const { return m_localDateText; }
    QString localTimeZone() const { return m_localTimeZone; }
    QVariantList worldClocks() const { return m_worldClocks; }
    QVariantList availableCities() const { return m_availableCities; }

    QVariantList alarms() const { return m_alarms; }

    bool stopwatchRunning() const { return m_stopwatchRunning; }
    QString stopwatchText() const { return m_stopwatchText; }
    QVariantList laps() const { return m_laps; }

    bool timerRunning() const { return m_timerRunning; }
    int timerTotalSeconds() const { return m_timerTotalSeconds; }
    int timerRemainingSeconds() const { return m_timerRemainingSeconds; }
    double timerProgress() const;
    QString timerText() const;

    bool ringing() const { return m_ringing; }
    QString ringingTitle() const { return m_ringingTitle; }
    QString ringingSubtitle() const { return m_ringingSubtitle; }

    Q_INVOKABLE void addWorldClock(const QString &tzId, const QString &city);
    Q_INVOKABLE void removeWorldClock(int index);

    Q_INVOKABLE void addAlarm(int hour, int minute, const QString &label);
    Q_INVOKABLE void toggleAlarm(int id);
    Q_INVOKABLE void deleteAlarm(int id);
    Q_INVOKABLE void dismissRinging();

    Q_INVOKABLE void toggleStopwatch();
    Q_INVOKABLE void resetStopwatch();
    Q_INVOKABLE void recordLap();

    Q_INVOKABLE void setTimerPreset(int seconds);
    Q_INVOKABLE void setCustomTimer(int hours, int minutes, int seconds);
    Q_INVOKABLE void toggleTimer();
    Q_INVOKABLE void resetTimer();

signals:
    void tickChanged();
    void worldClocksChanged();
    void alarmsChanged();
    void stopwatchChanged();
    void lapsChanged();
    void timerChanged();
    void ringingChanged();

private:
    struct SavedCity {
        QString city;
        QString tzId;
    };

    struct AlarmItem {
        int id = 0;
        int hour = 7;
        int minute = 0;
        QString label;
        bool enabled = true;
        int lastTriggeredMinuteKey = -1;
    };

    void onSecondTick();
    void onStopwatchTick();
    void rebuildWorldClocks();
    void rebuildAlarmsModel();
    void loadSettings();
    void saveCities();
    void saveAlarms();
    void triggerRing(const QString &title, const QString &subtitle);
    void sendDesktopNotification(const QString &summary, const QString &body);
    static QString formatStopwatchMs(qint64 ms);

    QTimer m_secondTimer;
    QTimer m_stopwatchTimer;

    QString m_localTimeText;
    QString m_localDateText;
    QString m_localTimeZone;

    QList<SavedCity> m_cities;
    QVariantList m_worldClocks;
    QVariantList m_availableCities;

    QList<AlarmItem> m_alarmItems;
    QVariantList m_alarms;
    int m_nextAlarmId = 1;

    bool m_stopwatchRunning = false;
    qint64 m_stopwatchAccumMs = 0;
    qint64 m_lastLapTotalMs = 0;
    QElapsedTimer m_stopwatchClock;
    QString m_stopwatchText = QStringLiteral("00:00.00");
    QVariantList m_laps;

    bool m_timerRunning = false;
    int m_timerTotalSeconds = 300;
    int m_timerRemainingSeconds = 300;

    bool m_ringing = false;
    QString m_ringingTitle;
    QString m_ringingSubtitle;
};
