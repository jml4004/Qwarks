#pragma once

#include <QHash>
#include <QObject>
#include <QQuickTextDocument>
#include <QString>
#include <QStringList>
#include <QUrl>
#include <QVariantList>

class CodeSyntaxHighlighter;

class EditorBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QStringList initialFiles READ initialFiles CONSTANT)
    Q_PROPERTY(QString defaultMonoFont READ defaultMonoFont CONSTANT)
    Q_PROPERTY(QStringList languages READ languages CONSTANT)

public:
    explicit EditorBackend(const QStringList &initialFiles, QObject *parent = nullptr);

    QStringList initialFiles() const { return m_initialFiles; }
    QString defaultMonoFont() const { return m_defaultMonoFont; }
    QStringList languages() const;

    Q_INVOKABLE QString urlToLocalFile(const QUrl &url) const;
    Q_INVOKABLE QUrl localFileToUrl(const QString &path) const;
    Q_INVOKABLE QString fileName(const QString &path) const;
    Q_INVOKABLE QString parentDir(const QString &path) const;
    Q_INVOKABLE QString joinPath(const QString &dirPath, const QString &name) const;
    Q_INVOKABLE QString homeDir() const;
    Q_INVOKABLE QString currentWorkingDir() const;
    Q_INVOKABLE QVariantList quickPlaces() const;
    Q_INVOKABLE QVariantList listDirectory(const QString &dirPath, bool showHidden = false) const;
    Q_INVOKABLE bool createFolder(const QString &dirPath, const QString &name);
    Q_INVOKABLE QString readFile(const QString &path);
    Q_INVOKABLE bool writeFile(const QString &path, const QString &content);
    Q_INVOKABLE QString lastError() const { return m_lastError; }
    Q_INVOKABLE QString detectLanguage(const QString &path) const;
    Q_INVOKABLE void configureHighlighter(QQuickTextDocument *quickDoc,
                                          const QString &language,
                                          bool darkMode);
    Q_INVOKABLE QVariantList findMatches(const QString &text,
                                         const QString &query,
                                         bool caseSensitive) const;

private:
    QStringList m_initialFiles;
    QString m_defaultMonoFont;
    QString m_lastError;
    QHash<QTextDocument *, CodeSyntaxHighlighter *> m_highlighters;
};
