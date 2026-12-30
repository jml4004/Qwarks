#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVector>

class MonitorBackend : public QObject
{
    Q_OBJECT

    Q_PROPERTY(double cpuPercent READ cpuPercent NOTIFY metricsChanged)
    Q_PROPERTY(QVariantList corePercents READ corePercents NOTIFY metricsChanged)
    Q_PROPERTY(QVariantList cpuHistory READ cpuHistory NOTIFY metricsChanged)

    Q_PROPERTY(double ramPercent READ ramPercent NOTIFY metricsChanged)
    Q_PROPERTY(QString ramUsedText READ ramUsedText NOTIFY metricsChanged)
    Q_PROPERTY(QString ramTotalText READ ramTotalText NOTIFY metricsChanged)
    Q_PROPERTY(QVariantList ramHistory READ ramHistory NOTIFY metricsChanged)
    Q_PROPERTY(double swapPercent READ swapPercent NOTIFY metricsChanged)
    Q_PROPERTY(QString swapText READ swapText NOTIFY metricsChanged)

    Q_PROPERTY(QString netRxText READ netRxText NOTIFY metricsChanged)
    Q_PROPERTY(QString netTxText READ netTxText NOTIFY metricsChanged)
    Q_PROPERTY(QVariantList netHistory READ netHistory NOTIFY metricsChanged)

    Q_PROPERTY(QString uptimeText READ uptimeText NOTIFY metricsChanged)
    Q_PROPERTY(QString loadAvgText READ loadAvgText NOTIFY metricsChanged)
    Q_PROPERTY(QString tempText READ tempText NOTIFY metricsChanged)
    Q_PROPERTY(QVariantList disks READ disks NOTIFY metricsChanged)

    Q_PROPERTY(QVariantList processes READ processes NOTIFY processesChanged)
    Q_PROPERTY(QString processFilter READ processFilter WRITE setProcessFilter NOTIFY processesChanged)
    Q_PROPERTY(QString sortBy READ sortBy WRITE setSortBy NOTIFY processesChanged)

public:
    explicit MonitorBackend(QObject *parent = nullptr);

    double cpuPercent() const { return m_cpuPercent; }
    QVariantList corePercents() const { return m_corePercents; }
    QVariantList cpuHistory() const { return m_cpuHistory; }

    double ramPercent() const { return m_ramPercent; }
    QString ramUsedText() const { return m_ramUsedText; }
    QString ramTotalText() const { return m_ramTotalText; }
    QVariantList ramHistory() const { return m_ramHistory; }
    double swapPercent() const { return m_swapPercent; }
    QString swapText() const { return m_swapText; }

    QString netRxText() const { return m_netRxText; }
    QString netTxText() const { return m_netTxText; }
    QVariantList netHistory() const { return m_netHistory; }

    QString uptimeText() const { return m_uptimeText; }
    QString loadAvgText() const { return m_loadAvgText; }
    QString tempText() const { return m_tempText; }
    QVariantList disks() const { return m_disks; }

    QVariantList processes() const { return m_filteredProcesses; }
    QString processFilter() const { return m_processFilter; }
    void setProcessFilter(const QString &f);
    QString sortBy() const { return m_sortBy; }
    void setSortBy(const QString &s);

    Q_INVOKABLE void terminateProcess(int pid);
    Q_INVOKABLE void killProcess(int pid);
    Q_INVOKABLE void refreshNow();

signals:
    void metricsChanged();
    void processesChanged();
    void statusToast(const QString &message, bool isError = false);

private:
    struct CpuSample {
        quint64 active = 0;
        quint64 total = 0;
    };

    void sampleAll();
    void sampleCpu();
    void sampleMemory();
    void sampleNetwork();
    void sampleMisc();
    void sampleDisks();
    void sampleProcesses();
    void rebuildFilteredProcesses();
    static void pushRolling(QVariantList &list, double val, int maxLen = 60);
    static QString formatRate(double bytesPerSec);

    QTimer m_timer;
    QVector<CpuSample> m_prevCpu;
    double m_cpuPercent = 0.0;
    QVariantList m_corePercents;
    QVariantList m_cpuHistory;

    double m_ramPercent = 0.0;
    QString m_ramUsedText = QStringLiteral("0.0 GB");
    QString m_ramTotalText = QStringLiteral("0.0 GB");
    QVariantList m_ramHistory;
    double m_swapPercent = 0.0;
    QString m_swapText = QStringLiteral("0 / 0 GB");

    quint64 m_prevRx = 0;
    quint64 m_prevTx = 0;
    bool m_hasNetSample = false;
    QString m_netRxText = QStringLiteral("0 KB/s");
    QString m_netTxText = QStringLiteral("0 KB/s");
    QVariantList m_netHistory;

    QString m_uptimeText;
    QString m_loadAvgText;
    QString m_tempText = QStringLiteral("N/A");
    QVariantList m_disks;

    QVariantList m_allProcesses;
    QVariantList m_filteredProcesses;
    QString m_processFilter;
    QString m_sortBy = QStringLiteral("mem"); // "mem" | "name" | "pid"
    int m_tickCounter = 0;
};
