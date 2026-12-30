#include "ClockBackend.h"

#include <QDateTime>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QSettings>
#include <QTimeZone>

ClockBackend::ClockBackend(QObject *parent)
    : QObject(parent)
{
    m_localTimeZone = QString::fromUtf8(QTimeZone::systemTimeZoneId());

    const QList<QPair<QString, QString>> presets = {
        {QStringLiteral("New York"), QStringLiteral("America/New_York")},
        {QStringLiteral("San Francisco"), QStringLiteral("America/Los_Angeles")},
        {QStringLiteral("Chicago"), QStringLiteral("America/Chicago")},
        {QStringLiteral("Toronto"), QStringLiteral("America/Toronto")},
        {QStringLiteral("São Paulo"), QStringLiteral("America/Sao_Paulo")},
        {QStringLiteral("London"), QStringLiteral("Europe/London")},
        {QStringLiteral("Paris"), QStringLiteral("Europe/Paris")},
        {QStringLiteral("Berlin"), QStringLiteral("Europe/Berlin")},
        {QStringLiteral("Cairo"), QStringLiteral("Africa/Cairo")},
        {QStringLiteral("Dubai"), QStringLiteral("Asia/Dubai")},
        {QStringLiteral("Mumbai"), QStringLiteral("Asia/Kolkata")},
        {QStringLiteral("Singapore"), QStringLiteral("Asia/Singapore")},
        {QStringLiteral("Tokyo"), QStringLiteral("Asia/Tokyo")},
        {QStringLiteral("Seoul"), QStringLiteral("Asia/Seoul")},
        {QStringLiteral("Sydney"), QStringLiteral("Australia/Sydney")},
        {QStringLiteral("Auckland"), QStringLiteral("Pacific/Auckland")},
        {QStringLiteral("UTC"), QStringLiteral("UTC")}
    };

    for (const auto &p : presets) {
        QVariantMap m;
        m.insert(QStringLiteral("city"), p.first);
        m.insert(QStringLiteral("tzId"), p.second);
        m_availableCities.append(m);
    }

    loadSettings();

    m_secondTimer.setInterval(1000);
    connect(&m_secondTimer, &QTimer::timeout, this, &ClockBackend::onSecondTick);
    m_secondTimer.start();

    m_stopwatchTimer.setInterval(33);
    connect(&m_stopwatchTimer, &QTimer::timeout, this, &ClockBackend::onStopwatchTick);

    onSecondTick();
    rebuildAlarmsModel();
}

double ClockBackend::timerProgress() const
{
    if (m_timerTotalSeconds <= 0)
        return 0.0;
    return qBound(0.0, static_cast<double>(m_timerRemainingSeconds) / static_cast<double>(m_timerTotalSeconds), 1.0);
}

QString ClockBackend::timerText() const
{
    const int hrs = m_timerRemainingSeconds / 3600;
    const int mins = (m_timerRemainingSeconds % 3600) / 60;
    const int secs = m_timerRemainingSeconds % 60;
    if (hrs > 0) {
        return QStringLiteral("%1:%2:%3")
            .arg(hrs, 2, 10, QLatin1Char('0'))
            .arg(mins, 2, 10, QLatin1Char('0'))
            .arg(secs, 2, 10, QLatin1Char('0'));
    }
    return QStringLiteral("%1:%2")
        .arg(mins, 2, 10, QLatin1Char('0'))
        .arg(secs, 2, 10, QLatin1Char('0'));
}

void ClockBackend::onSecondTick()
{
    const QDateTime now = QDateTime::currentDateTime();
    m_localTimeText = now.toString(QStringLiteral("HH:mm:ss"));
    m_localDateText = now.toString(QStringLiteral("dddd, MMMM d, yyyy"));
    emit tickChanged();

    rebuildWorldClocks();

    // Check alarms
    const int minuteKey = now.date().dayOfYear() * 1440 + now.time().hour() * 60 + now.time().minute();
    for (AlarmItem &a : m_alarmItems) {
        if (a.enabled && a.hour == now.time().hour() && a.minute == now.time().minute()
            && now.time().second() < 5 && a.lastTriggeredMinuteKey != minuteKey) {
            a.lastTriggeredMinuteKey = minuteKey;
            const QString timeStr = QStringLiteral("%1:%2")
                                        .arg(a.hour, 2, 10, QLatin1Char('0'))
                                        .arg(a.minute, 2, 10, QLatin1Char('0'));
            triggerRing(a.label.isEmpty() ? QStringLiteral("Alarm") : a.label,
                        QStringLiteral("Scheduled for %1").arg(timeStr));
        }
    }

    // Tick countdown timer
    if (m_timerRunning) {
        if (m_timerRemainingSeconds > 0) {
            m_timerRemainingSeconds--;
            emit timerChanged();
        }
        if (m_timerRemainingSeconds <= 0) {
            m_timerRunning = false;
            emit timerChanged();
            triggerRing(QStringLiteral("Timer Finished"), QStringLiteral("Your Qwarks countdown has completed."));
        }
    }
}

void ClockBackend::rebuildWorldClocks()
{
    const QDateTime utcNow = QDateTime::currentDateTimeUtc();
    const int localOffset = QDateTime::currentDateTime().offsetFromUtc();

    QVariantList list;
    for (const SavedCity &c : m_cities) {
        const QTimeZone tz(c.tzId.toUtf8());
        const QDateTime dt = tz.isValid() ? utcNow.toTimeZone(tz) : utcNow;
        const int diffSec = dt.offsetFromUtc() - localOffset;
        const double diffHours = diffSec / 3600.0;

        QString offsetStr;
        if (diffSec == 0) {
            offsetStr = QStringLiteral("Same as local");
        } else if (diffSec % 3600 == 0) {
            offsetStr = QStringLiteral("%1%2h").arg(diffSec > 0 ? QStringLiteral("+") : QString()).arg(diffSec / 3600);
        } else {
            offsetStr = QStringLiteral("%1%2h").arg(diffSec > 0 ? QStringLiteral("+") : QString()).arg(diffHours, 0, 'f', 1);
        }

        const int hr = dt.time().hour();
        const bool isDay = (hr >= 6 && hr < 19);

        QVariantMap item;
        item.insert(QStringLiteral("city"), c.city);
        item.insert(QStringLiteral("tzId"), c.tzId);
        item.insert(QStringLiteral("timeText"), dt.toString(QStringLiteral("HH:mm")));
        item.insert(QStringLiteral("dateText"), dt.toString(QStringLiteral("ddd, MMM d")));
        item.insert(QStringLiteral("offsetText"), offsetStr);
        item.insert(QStringLiteral("isDay"), isDay);
        list.append(item);
    }
    m_worldClocks = list;
    emit worldClocksChanged();
}

void ClockBackend::addWorldClock(const QString &tzId, const QString &city)
{
    if (tzId.isEmpty() || city.isEmpty())
        return;
    for (const SavedCity &c : m_cities) {
        if (c.tzId == tzId && c.city == city)
            return;
    }
    m_cities.append({city, tzId});
    saveCities();
    rebuildWorldClocks();
}

void ClockBackend::removeWorldClock(int index)
{
    if (index < 0 || index >= m_cities.size())
        return;
    m_cities.removeAt(index);
    saveCities();
    rebuildWorldClocks();
}

void ClockBackend::addAlarm(int hour, int minute, const QString &label)
{
    AlarmItem item;
    item.id = m_nextAlarmId++;
    item.hour = qBound(0, hour, 23);
    item.minute = qBound(0, minute, 59);
    item.label = label.trimmed().isEmpty() ? QStringLiteral("Alarm") : label.trimmed();
    item.enabled = true;
    m_alarmItems.append(item);
    saveAlarms();
    rebuildAlarmsModel();
}

void ClockBackend::toggleAlarm(int id)
{
    for (AlarmItem &a : m_alarmItems) {
        if (a.id == id) {
            a.enabled = !a.enabled;
            break;
        }
    }
    saveAlarms();
    rebuildAlarmsModel();
}

void ClockBackend::deleteAlarm(int id)
{
    for (int i = 0; i < m_alarmItems.size(); ++i) {
        if (m_alarmItems.at(i).id == id) {
            m_alarmItems.removeAt(i);
            break;
        }
    }
    saveAlarms();
    rebuildAlarmsModel();
}

void ClockBackend::dismissRinging()
{
    if (!m_ringing)
        return;
    m_ringing = false;
    m_ringingTitle.clear();
    m_ringingSubtitle.clear();
    emit ringingChanged();
}

void ClockBackend::rebuildAlarmsModel()
{
    QVariantList list;
    for (const AlarmItem &a : m_alarmItems) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), a.id);
        m.insert(QStringLiteral("hour"), a.hour);
        m.insert(QStringLiteral("minute"), a.minute);
        m.insert(QStringLiteral("timeText"),
                 QStringLiteral("%1:%2").arg(a.hour, 2, 10, QLatin1Char('0')).arg(a.minute, 2, 10, QLatin1Char('0')));
        m.insert(QStringLiteral("label"), a.label);
        m.insert(QStringLiteral("enabled"), a.enabled);
        list.append(m);
    }
    m_alarms = list;
    emit alarmsChanged();
}

void ClockBackend::toggleStopwatch()
{
    if (m_stopwatchRunning) {
        m_stopwatchAccumMs += m_stopwatchClock.elapsed();
        m_stopwatchRunning = false;
        m_stopwatchTimer.stop();
        m_stopwatchText = formatStopwatchMs(m_stopwatchAccumMs);
    } else {
        m_stopwatchClock.start();
        m_stopwatchRunning = true;
        m_stopwatchTimer.start();
    }
    emit stopwatchChanged();
}

void ClockBackend::resetStopwatch()
{
    m_stopwatchRunning = false;
    m_stopwatchTimer.stop();
    m_stopwatchAccumMs = 0;
    m_lastLapTotalMs = 0;
    m_stopwatchText = QStringLiteral("00:00.00");
    m_laps.clear();
    emit stopwatchChanged();
    emit lapsChanged();
}

void ClockBackend::recordLap()
{
    const qint64 totalMs = m_stopwatchAccumMs + (m_stopwatchRunning ? m_stopwatchClock.elapsed() : 0);
    if (totalMs <= 0)
        return;
    const qint64 deltaMs = totalMs - m_lastLapTotalMs;
    m_lastLapTotalMs = totalMs;

    QVariantMap lap;
    lap.insert(QStringLiteral("number"), m_laps.size() + 1);
    lap.insert(QStringLiteral("delta"), formatStopwatchMs(deltaMs));
    lap.insert(QStringLiteral("total"), formatStopwatchMs(totalMs));
    m_laps.prepend(lap);
    emit lapsChanged();
}

void ClockBackend::onStopwatchTick()
{
    const qint64 totalMs = m_stopwatchAccumMs + m_stopwatchClock.elapsed();
    m_stopwatchText = formatStopwatchMs(totalMs);
    emit stopwatchChanged();
}

void ClockBackend::setTimerPreset(int seconds)
{
    m_timerRunning = false;
    m_timerTotalSeconds = qMax(1, seconds);
    m_timerRemainingSeconds = m_timerTotalSeconds;
    emit timerChanged();
}

void ClockBackend::setCustomTimer(int hours, int minutes, int seconds)
{
    const int total = qBound(0, hours, 23) * 3600 + qBound(0, minutes, 59) * 60 + qBound(0, seconds, 59);
    if (total <= 0)
        return;
    setTimerPreset(total);
}

void ClockBackend::toggleTimer()
{
    if (m_timerRunning) {
        m_timerRunning = false;
    } else {
        if (m_timerRemainingSeconds <= 0) {
            m_timerRemainingSeconds = m_timerTotalSeconds;
        }
        m_timerRunning = true;
    }
    emit timerChanged();
}

void ClockBackend::resetTimer()
{
    m_timerRunning = false;
    m_timerRemainingSeconds = m_timerTotalSeconds;
    emit timerChanged();
}

void ClockBackend::triggerRing(const QString &title, const QString &subtitle)
{
    m_ringing = true;
    m_ringingTitle = title;
    m_ringingSubtitle = subtitle;
    emit ringingChanged();
    sendDesktopNotification(title, subtitle);
}

void ClockBackend::sendDesktopNotification(const QString &summary, const QString &body)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;

    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.Notifications"),
        QStringLiteral("/org/freedesktop/Notifications"),
        QStringLiteral("org.freedesktop.Notifications"),
        QStringLiteral("Notify"));

    QVariantList args;
    args << QStringLiteral("Qwarks Clock")
         << quint32(0)
         << QStringLiteral("preferences-system-time")
         << summary
         << body
         << QStringList()
         << QVariantMap()
         << qint32(8000);
    msg.setArguments(args);
    bus.asyncCall(msg);
}

void ClockBackend::loadSettings()
{
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Clock"));

    const int cityCount = s.beginReadArray(QStringLiteral("WorldClocks"));
    for (int i = 0; i < cityCount; ++i) {
        s.setArrayIndex(i);
        const QString city = s.value(QStringLiteral("city")).toString();
        const QString tz = s.value(QStringLiteral("tzId")).toString();
        if (!city.isEmpty() && !tz.isEmpty()) {
            m_cities.append({city, tz});
        }
    }
    s.endArray();

    if (m_cities.isEmpty()) {
        m_cities = {
            {QStringLiteral("New York"), QStringLiteral("America/New_York")},
            {QStringLiteral("London"), QStringLiteral("Europe/London")},
            {QStringLiteral("Paris"), QStringLiteral("Europe/Paris")},
            {QStringLiteral("Tokyo"), QStringLiteral("Asia/Tokyo")}
        };
    }

    const int alarmCount = s.beginReadArray(QStringLiteral("Alarms"));
    for (int i = 0; i < alarmCount; ++i) {
        s.setArrayIndex(i);
        AlarmItem a;
        a.id = m_nextAlarmId++;
        a.hour = s.value(QStringLiteral("hour"), 7).toInt();
        a.minute = s.value(QStringLiteral("minute"), 0).toInt();
        a.label = s.value(QStringLiteral("label"), QStringLiteral("Alarm")).toString();
        a.enabled = s.value(QStringLiteral("enabled"), true).toBool();
        m_alarmItems.append(a);
    }
    s.endArray();

    if (m_alarmItems.isEmpty()) {
        m_alarmItems.append({m_nextAlarmId++, 7, 30, QStringLiteral("Morning Wake-up"), false, -1});
        m_alarmItems.append({m_nextAlarmId++, 9, 0, QStringLiteral("Daily Standup"), false, -1});
    }
}

void ClockBackend::saveCities()
{
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Clock"));
    s.beginWriteArray(QStringLiteral("WorldClocks"));
    for (int i = 0; i < m_cities.size(); ++i) {
        s.setArrayIndex(i);
        s.setValue(QStringLiteral("city"), m_cities.at(i).city);
        s.setValue(QStringLiteral("tzId"), m_cities.at(i).tzId);
    }
    s.endArray();
}

void ClockBackend::saveAlarms()
{
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Clock"));
    s.beginWriteArray(QStringLiteral("Alarms"));
    for (int i = 0; i < m_alarmItems.size(); ++i) {
        s.setArrayIndex(i);
        s.setValue(QStringLiteral("hour"), m_alarmItems.at(i).hour);
        s.setValue(QStringLiteral("minute"), m_alarmItems.at(i).minute);
        s.setValue(QStringLiteral("label"), m_alarmItems.at(i).label);
        s.setValue(QStringLiteral("enabled"), m_alarmItems.at(i).enabled);
    }
    s.endArray();
}

QString ClockBackend::formatStopwatchMs(qint64 ms)
{
    const qint64 centis = (ms / 10) % 100;
    const qint64 secs = (ms / 1000) % 60;
    const qint64 mins = (ms / 60000) % 60;
    const qint64 hrs = ms / 3600000;
    if (hrs > 0) {
        return QStringLiteral("%1:%2:%3.%4")
            .arg(hrs, 2, 10, QLatin1Char('0'))
            .arg(mins, 2, 10, QLatin1Char('0'))
            .arg(secs, 2, 10, QLatin1Char('0'))
            .arg(centis, 2, 10, QLatin1Char('0'));
    }
    return QStringLiteral("%1:%2.%3")
        .arg(mins, 2, 10, QLatin1Char('0'))
        .arg(secs, 2, 10, QLatin1Char('0'))
        .arg(centis, 2, 10, QLatin1Char('0'));
}
