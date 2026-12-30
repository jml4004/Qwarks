#include "MonitorBackend.h"

#include <QDir>
#include <QFile>
#include <QStorageInfo>
#include <QTextStream>
#include <QVariantMap>
#include <algorithm>
#include <csignal>
#include <unistd.h>

MonitorBackend::MonitorBackend(QObject *parent)
    : QObject(parent)
{
    for (int i = 0; i < 60; ++i) {
        m_cpuHistory.append(0.0);
        m_ramHistory.append(0.0);
        m_netHistory.append(0.0);
    }

    m_timer.setInterval(1200);
    connect(&m_timer, &QTimer::timeout, this, &MonitorBackend::sampleAll);
    sampleAll();
    m_timer.start();
}

void MonitorBackend::setProcessFilter(const QString &f)
{
    if (m_processFilter == f) return;
    m_processFilter = f;
    rebuildFilteredProcesses();
}

void MonitorBackend::setSortBy(const QString &s)
{
    if (m_sortBy == s) return;
    m_sortBy = s;
    rebuildFilteredProcesses();
}

void MonitorBackend::terminateProcess(int pid)
{
    if (pid <= 1) return;
    if (::kill(static_cast<pid_t>(pid), SIGTERM) == 0) {
        emit statusToast(QStringLiteral("Sent SIGTERM to PID %1").arg(pid));
        sampleProcesses();
    } else {
        emit statusToast(QStringLiteral("Permission denied for PID %1").arg(pid), true);
    }
}

void MonitorBackend::killProcess(int pid)
{
    if (pid <= 1) return;
    if (::kill(static_cast<pid_t>(pid), SIGKILL) == 0) {
        emit statusToast(QStringLiteral("Killed PID %1").arg(pid));
        sampleProcesses();
    } else {
        emit statusToast(QStringLiteral("Permission denied for PID %1").arg(pid), true);
    }
}

void MonitorBackend::refreshNow()
{
    sampleAll();
}

void MonitorBackend::sampleAll()
{
    sampleCpu();
    sampleMemory();
    sampleNetwork();
    sampleMisc();
    if (m_tickCounter % 5 == 0) {
        sampleDisks();
    }
    if (m_tickCounter % 2 == 0) {
        sampleProcesses();
    }
    ++m_tickCounter;
    emit metricsChanged();
}

void MonitorBackend::sampleCpu()
{
    QFile f(QStringLiteral("/proc/stat"));
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) return;

    QVector<CpuSample> cur;
    const QString text = QString::fromUtf8(f.readAll());
    for (const QString &line : text.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        if (!line.startsWith(QStringLiteral("cpu"))) break;
        const QStringList parts = line.split(QLatin1Char(' '), Qt::SkipEmptyParts);
        if (parts.size() < 5) continue;

        quint64 user = parts.value(1).toULongLong();
        quint64 nice = parts.value(2).toULongLong();
        quint64 sys = parts.value(3).toULongLong();
        quint64 idle = parts.value(4).toULongLong();
        quint64 iowait = parts.value(5).toULongLong();
        quint64 irq = parts.value(6).toULongLong();
        quint64 softirq = parts.value(7).toULongLong();
        quint64 steal = parts.value(8).toULongLong();

        const quint64 active = user + nice + sys + irq + softirq + steal;
        const quint64 total = active + idle + iowait;
        cur.append({ active, total });
    }

    if (m_prevCpu.size() == cur.size() && !cur.isEmpty()) {
        auto calcPct = [](const CpuSample &a, const CpuSample &b) {
            const quint64 dt = b.total - a.total;
            const quint64 da = b.active - a.active;
            return dt > 0 ? qBound(0.0, (double(da) / double(dt)) * 100.0, 100.0) : 0.0;
        };

        m_cpuPercent = calcPct(m_prevCpu.at(0), cur.at(0));
        pushRolling(m_cpuHistory, m_cpuPercent);

        m_corePercents.clear();
        for (int i = 1; i < cur.size(); ++i) {
            m_corePercents.append(calcPct(m_prevCpu.at(i), cur.at(i)));
        }
    }
    m_prevCpu = cur;
}

void MonitorBackend::sampleMemory()
{
    QFile f(QStringLiteral("/proc/meminfo"));
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) return;

    qint64 memTotal = 0, memAvail = 0, swapTotal = 0, swapFree = 0;
    const QString text = QString::fromUtf8(f.readAll());
    for (const QString &line : text.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QStringList p = line.split(QLatin1Char(' '), Qt::SkipEmptyParts);
        if (p.size() < 2) continue;
        if (p.at(0) == QStringLiteral("MemTotal:")) memTotal = p.at(1).toLongLong();
        else if (p.at(0) == QStringLiteral("MemAvailable:")) memAvail = p.at(1).toLongLong();
        else if (p.at(0) == QStringLiteral("SwapTotal:")) swapTotal = p.at(1).toLongLong();
        else if (p.at(0) == QStringLiteral("SwapFree:")) swapFree = p.at(1).toLongLong();
    }

    if (memTotal > 0) {
        const qint64 used = qMax<qint64>(0, memTotal - memAvail);
        m_ramPercent = (double(used) / double(memTotal)) * 100.0;
        m_ramUsedText = QStringLiteral("%1 GB").arg(used / (1024.0 * 1024.0), 0, 'f', 2);
        m_ramTotalText = QStringLiteral("%1 GB").arg(memTotal / (1024.0 * 1024.0), 0, 'f', 1);
        pushRolling(m_ramHistory, m_ramPercent);
    }

    if (swapTotal > 0) {
        const qint64 sUsed = qMax<qint64>(0, swapTotal - swapFree);
        m_swapPercent = (double(sUsed) / double(swapTotal)) * 100.0;
        m_swapText = QStringLiteral("%1 / %2 GB")
            .arg(sUsed / (1024.0 * 1024.0), 0, 'f', 2)
            .arg(swapTotal / (1024.0 * 1024.0), 0, 'f', 1);
    } else {
        m_swapPercent = 0.0;
        m_swapText = QStringLiteral("None");
    }
}

void MonitorBackend::sampleNetwork()
{
    QFile f(QStringLiteral("/proc/net/dev"));
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) return;

    quint64 rx = 0, tx = 0;
    const QString text = QString::fromUtf8(f.readAll());
    for (const QString &line : text.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const int colon = line.indexOf(QLatin1Char(':'));
        if (colon < 0) continue;
        const QString iface = line.left(colon).trimmed();
        if (iface == QStringLiteral("lo")) continue;
        const QStringList nums = line.mid(colon + 1).split(QLatin1Char(' '), Qt::SkipEmptyParts);
        if (nums.size() >= 9) {
            rx += nums.at(0).toULongLong();
            tx += nums.at(8).toULongLong();
        }
    }

    if (m_hasNetSample) {
        const double sec = m_timer.interval() / 1000.0;
        const double rxRate = (rx >= m_prevRx) ? ((rx - m_prevRx) / sec) : 0.0;
        const double txRate = (tx >= m_prevTx) ? ((tx - m_prevTx) / sec) : 0.0;
        m_netRxText = formatRate(rxRate);
        m_netTxText = formatRate(txRate);
        // Scale 0..100 against 5 MB/s for nice sparkline
        pushRolling(m_netHistory, qBound(0.0, ((rxRate + txRate) / (5.0 * 1024.0 * 1024.0)) * 100.0, 100.0));
    }
    m_prevRx = rx;
    m_prevTx = tx;
    m_hasNetSample = true;
}

void MonitorBackend::sampleMisc()
{
    QFile up(QStringLiteral("/proc/uptime"));
    if (up.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const double secs = QString::fromUtf8(up.readAll()).split(QLatin1Char(' ')).first().toDouble();
        const int h = int(secs) / 3600;
        const int m = (int(secs) % 3600) / 60;
        m_uptimeText = QStringLiteral("%1h %2m").arg(h).arg(m);
    }

    QFile ld(QStringLiteral("/proc/loadavg"));
    if (ld.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QStringList parts = QString::fromUtf8(ld.readAll()).split(QLatin1Char(' '), Qt::SkipEmptyParts);
        if (parts.size() >= 3) {
            m_loadAvgText = parts.at(0) + QStringLiteral("  ") + parts.at(1) + QStringLiteral("  ") + parts.at(2);
        }
    }

    QDir th(QStringLiteral("/sys/class/thermal"));
    for (const QString &entry : th.entryList({ QStringLiteral("thermal_zone*") }, QDir::Dirs)) {
        QFile tf(th.absoluteFilePath(entry + QStringLiteral("/temp")));
        if (tf.open(QIODevice::ReadOnly)) {
            const int mc = tf.readAll().trimmed().toInt();
            if (mc > 1000 && mc < 120000) {
                m_tempText = QStringLiteral("%1 °C").arg(mc / 1000.0, 0, 'f', 1);
                break;
            }
        }
    }
}

void MonitorBackend::sampleDisks()
{
    m_disks.clear();
    for (const QStorageInfo &s : QStorageInfo::mountedVolumes()) {
        if (!s.isValid() || !s.isReady() || s.bytesTotal() <= 0) continue;
        const QString root = s.rootPath();
        const QString fs = QString::fromLatin1(s.fileSystemType());
        if (root != QStringLiteral("/") && !root.startsWith(QStringLiteral("/home")) && !root.startsWith(QStringLiteral("/mnt")) && !root.startsWith(QStringLiteral("/media"))) continue;
        if (fs == QStringLiteral("tmpfs") || fs == QStringLiteral("squashfs")) continue;

        const qint64 used = s.bytesTotal() - s.bytesAvailable();
        QVariantMap d;
        d[QStringLiteral("mount")] = root;
        d[QStringLiteral("fs")] = fs;
        d[QStringLiteral("percent")] = qBound(0.0, (double(used) / double(s.bytesTotal())) * 100.0, 100.0);
        d[QStringLiteral("detail")] = QStringLiteral("%1 / %2 GB")
            .arg(used / (1024.0 * 1024.0 * 1024.0), 0, 'f', 1)
            .arg(s.bytesTotal() / (1024.0 * 1024.0 * 1024.0), 0, 'f', 1);
        m_disks.append(d);
    }
}

void MonitorBackend::sampleProcesses()
{
    m_allProcesses.clear();
    QDir procDir(QStringLiteral("/proc"));
    const QStringList entries = procDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot);

    for (const QString &name : entries) {
        bool ok = false;
        const int pid = name.toInt(&ok);
        if (!ok || pid <= 0) continue;

        QFile sf(QStringLiteral("/proc/%1/status").arg(pid));
        if (!sf.open(QIODevice::ReadOnly | QIODevice::Text)) continue;

        QString procName;
        QString state;
        qint64 rssKb = 0;
        int threads = 1;
        const QString txt = QString::fromUtf8(sf.readAll());
        for (const QString &line : txt.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (line.startsWith(QStringLiteral("Name:"))) procName = line.mid(5).trimmed();
            else if (line.startsWith(QStringLiteral("State:"))) state = line.mid(6).trimmed().section(QLatin1Char(' '), 0, 1);
            else if (line.startsWith(QStringLiteral("VmRSS:"))) rssKb = line.mid(6).trimmed().section(QLatin1Char(' '), 0, 0).toLongLong();
            else if (line.startsWith(QStringLiteral("Threads:"))) threads = line.mid(8).trimmed().toInt();
        }
        if (procName.isEmpty()) continue;

        QVariantMap row;
        row[QStringLiteral("pid")] = pid;
        row[QStringLiteral("name")] = procName;
        row[QStringLiteral("state")] = state;
        row[QStringLiteral("threads")] = threads;
        row[QStringLiteral("memKb")] = rssKb;
        row[QStringLiteral("memText")] = rssKb >= 1024
            ? QStringLiteral("%1 MB").arg(rssKb / 1024.0, 0, 'f', 1)
            : QStringLiteral("%1 KB").arg(rssKb);
        m_allProcesses.append(row);
    }

    rebuildFilteredProcesses();
}

void MonitorBackend::rebuildFilteredProcesses()
{
    m_filteredProcesses.clear();
    const QString q = m_processFilter.trimmed().toLower();
    for (const QVariant &v : m_allProcesses) {
        const QVariantMap m = v.toMap();
        if (!q.isEmpty()
            && !m.value(QStringLiteral("name")).toString().toLower().contains(q)
            && !QString::number(m.value(QStringLiteral("pid")).toInt()).contains(q)) {
            continue;
        }
        m_filteredProcesses.append(m);
    }

    std::sort(m_filteredProcesses.begin(), m_filteredProcesses.end(), [this](const QVariant &a, const QVariant &b) {
        const QVariantMap ma = a.toMap();
        const QVariantMap mb = b.toMap();
        if (m_sortBy == QStringLiteral("name")) {
            return ma.value(QStringLiteral("name")).toString().compare(mb.value(QStringLiteral("name")).toString(), Qt::CaseInsensitive) < 0;
        }
        if (m_sortBy == QStringLiteral("pid")) {
            return ma.value(QStringLiteral("pid")).toInt() < mb.value(QStringLiteral("pid")).toInt();
        }
        return ma.value(QStringLiteral("memKb")).toLongLong() > mb.value(QStringLiteral("memKb")).toLongLong();
    });

    if (m_filteredProcesses.size() > 150) {
        m_filteredProcesses.resize(150);
    }
    emit processesChanged();
}

void MonitorBackend::pushRolling(QVariantList &list, double val, int maxLen)
{
    list.append(val);
    while (list.size() > maxLen) {
        list.removeFirst();
    }
}

QString MonitorBackend::formatRate(double bytesPerSec)
{
    if (bytesPerSec < 1024.0) return QStringLiteral("%1 B/s").arg(qRound(bytesPerSec));
    if (bytesPerSec < 1024.0 * 1024.0) return QStringLiteral("%1 KB/s").arg(bytesPerSec / 1024.0, 0, 'f', 1);
    return QStringLiteral("%1 MB/s").arg(bytesPerSec / (1024.0 * 1024.0), 0, 'f', 2);
}
