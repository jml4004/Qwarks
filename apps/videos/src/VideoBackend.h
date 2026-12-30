#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>

class VideoBackend : public QObject
{
    Q_OBJECT

    Q_PROPERTY(QStringList initialFiles READ initialFiles CONSTANT)
    Q_PROPERTY(QVariantList sampleStreams READ sampleStreams CONSTANT)

public:
    explicit VideoBackend(const QStringList &initialFiles, QObject *parent = nullptr);

    QStringList initialFiles() const { return m_initialFiles; }
    QVariantList sampleStreams() const { return m_sampleStreams; }

    Q_INVOKABLE QString homeDir() const;
    Q_INVOKABLE QString videosDir() const;
    Q_INVOKABLE QString picturesDir() const;
    Q_INVOKABLE QString parentDir(const QString &dirPath) const;
    Q_INVOKABLE QString fileName(const QString &pathOrUrl) const;
    Q_INVOKABLE QString toMediaUrl(const QString &pathOrUrl) const;
    Q_INVOKABLE QString nextScreenshotPath() const;

    Q_INVOKABLE QVariantList quickPlaces() const;
    Q_INVOKABLE QVariantList listDirectory(const QString &dirPath, bool showHidden = false) const;
    Q_INVOKABLE QVariantList siblingVideos(const QString &filePath) const;

private:
    static bool isVideoFile(const QString &suffix);

    QStringList m_initialFiles;
    QVariantList m_sampleStreams;
};
