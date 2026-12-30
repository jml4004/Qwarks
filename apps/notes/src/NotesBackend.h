#pragma once

#include <QObject>
#include <QSet>
#include <QString>
#include <QTimer>
#include <QVariantList>

class NotesBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString rootDirectory READ rootDirectory CONSTANT)
    Q_PROPERTY(QVariantList folders READ folders NOTIFY foldersChanged)
    Q_PROPERTY(QString selectedFolder READ selectedFolder WRITE selectFolder NOTIFY selectedFolderChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY searchQueryChanged)
    Q_PROPERTY(QVariantList notes READ notes NOTIFY notesChanged)
    Q_PROPERTY(QString selectedNotePath READ selectedNotePath NOTIFY currentNoteChanged)
    Q_PROPERTY(QString selectedRelPath READ selectedRelPath NOTIFY currentNoteChanged)
    Q_PROPERTY(QString currentTitle READ currentTitle NOTIFY currentNoteChanged)
    Q_PROPERTY(QString currentContent READ currentContent NOTIFY currentNoteChanged)
    Q_PROPERTY(QString currentFolder READ currentFolder NOTIFY currentNoteChanged)
    Q_PROPERTY(bool currentPinned READ currentPinned NOTIFY currentNoteChanged)
    Q_PROPERTY(int wordCount READ wordCount NOTIFY statsChanged)
    Q_PROPERTY(int charCount READ charCount NOTIFY statsChanged)
    Q_PROPERTY(QString saveStatus READ saveStatus NOTIFY saveStatusChanged)

public:
    explicit NotesBackend(QObject *parent = nullptr);
    ~NotesBackend() override;

    QString rootDirectory() const { return m_rootDirectory; }
    QVariantList folders() const { return m_folders; }
    QString selectedFolder() const { return m_selectedFolder; }
    QString searchQuery() const { return m_searchQuery; }
    QVariantList notes() const { return m_notes; }
    QString selectedNotePath() const { return m_selectedNotePath; }
    QString selectedRelPath() const { return m_selectedRelPath; }
    QString currentTitle() const { return m_currentTitle; }
    QString currentContent() const { return m_currentContent; }
    QString currentFolder() const { return m_currentFolder; }
    bool currentPinned() const { return m_currentPinned; }
    int wordCount() const { return m_wordCount; }
    int charCount() const { return m_charCount; }
    QString saveStatus() const { return m_saveStatus; }

    Q_INVOKABLE void selectFolder(const QString &folder);
    Q_INVOKABLE void setSearchQuery(const QString &query);
    Q_INVOKABLE void createFolder(const QString &name);
    Q_INVOKABLE void selectNote(const QString &path);
    Q_INVOKABLE void createNote();
    Q_INVOKABLE void renameCurrentNote(const QString &newTitle);
    Q_INVOKABLE void updateContent(const QString &content);
    Q_INVOKABLE void togglePin(const QString &relPath);
    Q_INVOKABLE void deleteNote(const QString &path);
    Q_INVOKABLE void flushSave();
    Q_INVOKABLE void openNotesFolder();

signals:
    void foldersChanged();
    void selectedFolderChanged();
    void searchQueryChanged();
    void notesChanged();
    void currentNoteChanged();
    void statsChanged();
    void saveStatusChanged();

private:
    struct NoteRecord {
        QString path;
        QString relPath;
        QString folder;
        QString title;
        QString excerpt;
        qint64 modifiedMs = 0;
        QString modifiedText;
        bool pinned = false;
    };

    void ensureDefaultStructure();
    void loadPinnedSet();
    void savePinnedSet();
    void scanAll();
    void rebuildVisibleNotes();
    void updateWordStats(const QString &text);
    void setSaveStatus(const QString &status);
    static QString sanitizeName(const QString &raw);
    static QString extractExcerpt(const QString &content);

    QString m_rootDirectory;
    QSet<QString> m_pinnedRelPaths;
    QList<NoteRecord> m_allNotes;
    QVariantList m_folders;
    QVariantList m_notes;

    QString m_selectedFolder = QStringLiteral("All Notes");
    QString m_searchQuery;

    QString m_selectedNotePath;
    QString m_selectedRelPath;
    QString m_currentTitle;
    QString m_currentContent;
    QString m_currentFolder;
    bool m_currentPinned = false;
    bool m_dirty = false;

    int m_wordCount = 0;
    int m_charCount = 0;
    QString m_saveStatus = QStringLiteral("Saved");

    QTimer m_autoSaveTimer;
};
