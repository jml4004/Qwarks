#pragma once

#include <QColor>
#include <QFont>
#include <QQuickPaintedItem>
#include <QSocketNotifier>
#include <QString>
#include <QTimer>
#include <QVector>
#include <deque>
#include <vector>

class TerminalView : public QQuickPaintedItem
{
    Q_OBJECT

    Q_PROPERTY(QString title READ title NOTIFY titleChanged)
    Q_PROPERTY(QString workingDirectory READ workingDirectory WRITE setWorkingDirectory NOTIFY workingDirectoryChanged)
    Q_PROPERTY(QString fontFamily READ fontFamily WRITE setFontFamily NOTIFY appearanceChanged)
    Q_PROPERTY(int fontSize READ fontSize WRITE setFontSize NOTIFY appearanceChanged)
    Q_PROPERTY(QString colorScheme READ colorScheme WRITE setColorScheme NOTIFY appearanceChanged)
    Q_PROPERTY(bool running READ running NOTIFY runningChanged)
    Q_PROPERTY(int scrollOffset READ scrollOffset NOTIFY scrollChanged)
    Q_PROPERTY(int maxScrollOffset READ maxScrollOffset NOTIFY scrollChanged)
    Q_PROPERTY(bool hasSelection READ hasSelection NOTIFY selectionChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY searchChanged)
    Q_PROPERTY(int searchMatchCount READ searchMatchCount NOTIFY searchChanged)

public:
    explicit TerminalView(QQuickItem *parent = nullptr);
    ~TerminalView() override;

    void paint(QPainter *painter) override;

    QString title() const { return m_title; }
    QString workingDirectory() const { return m_workingDirectory; }
    void setWorkingDirectory(const QString &dir);

    QString fontFamily() const { return m_fontFamily; }
    void setFontFamily(const QString &family);

    int fontSize() const { return m_fontSize; }
    void setFontSize(int size);

    QString colorScheme() const { return m_colorScheme; }
    void setColorScheme(const QString &scheme);

    bool running() const { return m_running; }
    int scrollOffset() const { return m_scrollOffset; }
    int maxScrollOffset() const { return static_cast<int>(m_scrollback.size()); }
    bool hasSelection() const;

    QString searchQuery() const { return m_searchQuery; }
    void setSearchQuery(const QString &query);
    int searchMatchCount() const { return m_searchMatchCount; }

    Q_INVOKABLE void startShell(const QString &startDir = QString());
    Q_INVOKABLE void sendText(const QString &text);
    Q_INVOKABLE void copySelection();
    Q_INVOKABLE void pasteClipboard();
    Q_INVOKABLE void selectAll();
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE void clearScrollback();
    Q_INVOKABLE void scrollByLines(int delta);
    Q_INVOKABLE void scrollToBottom();
    Q_INVOKABLE QString currentProcessCwd() const;

signals:
    void titleChanged();
    void workingDirectoryChanged();
    void appearanceChanged();
    void runningChanged();
    void scrollChanged();
    void selectionChanged();
    void searchChanged();
    void processExited(int exitCode);
    void contextMenuRequested(qreal x, qreal y);

protected:
    bool event(QEvent *event) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void keyPressEvent(QKeyEvent *event) override;
    void inputMethodEvent(QInputMethodEvent *event) override;
    QVariant inputMethodQuery(Qt::InputMethodQuery query) const override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseDoubleClickEvent(QMouseEvent *event) override;
    void wheelEvent(QWheelEvent *event) override;
    void focusInEvent(QFocusEvent *event) override;
    void focusOutEvent(QFocusEvent *event) override;

private:
    struct Cell {
        char32_t ch = U' ';
        QColor fg;
        QColor bg;
        bool hasFg = false;
        bool hasBg = false;
        bool bold = false;
        bool dim = false;
        bool italic = false;
        bool underline = false;
        bool inverse = false;
        bool strike = false;
    };

    using Line = std::vector<Cell>;

    struct Palette {
        QColor bg;
        QColor fg;
        QColor cursor;
        QColor selection;
        QColor ansi[16];
    };

    struct SavedCursor {
        int row = 0;
        int col = 0;
        Cell attrs;
        bool valid = false;
    };

    void updateFontMetrics();
    void updatePalette();
    void resizeGrid(int newRows, int newCols);
    void syncPtySize();
    void writeToPty(const QByteArray &data);
    void readFromPty();

    // VT100 / ANSI parser
    void processBytes(const QByteArray &bytes);
    void processCodepoint(char32_t cp);
    void handleControlChar(char32_t cp);
    void handleEscFinal(char32_t cp);
    void handleCsi(char32_t finalChar);
    void handleSgr(const QVector<int> &params);
    void handleOsc(const QString &osc);

    // Screen buffer manipulation
    void putChar(char32_t cp);
    void newLine();
    void reverseIndex();
    void scrollUp(int top, int bottom, int count, bool pushToScrollback);
    void scrollDown(int top, int bottom, int count);
    void clearScreen(int mode);
    void clearLine(int mode);
    void insertChars(int count);
    void deleteChars(int count);
    void eraseChars(int count);
    void enterAltScreen();
    void leaveAltScreen();
    Cell blankCell() const;
    QColor indexed256Color(int idx) const;

    // Coordinates & selection
    QPoint pointToCell(const QPointF &pt) const;
    int totalLineCount() const;
    const Line &lineAtAbsolute(int absRow) const;
    bool isCellSelected(int absRow, int col) const;
    QString extractSelectedText() const;
    void recomputeSearchMatches();

    // Process & PTY
    int m_masterFd = -1;
    pid_t m_childPid = -1;
    QSocketNotifier *m_readNotifier = nullptr;
    bool m_running = false;
    QString m_title = QStringLiteral("bash");
    QString m_workingDirectory;

    // Appearance & metrics
    QString m_fontFamily = QStringLiteral("DejaVu Sans Mono");
    int m_fontSize = 13;
    QString m_colorScheme = QStringLiteral("midnight");
    QFont m_font;
    qreal m_cellWidth = 8.0;
    qreal m_cellHeight = 18.0;
    qreal m_ascent = 14.0;
    static constexpr int kPaddingX = 12;
    static constexpr int kPaddingY = 10;
    Palette m_palette;

    // Screen buffers
    int m_rows = 24;
    int m_cols = 80;
    std::vector<Line> m_screen;
    std::vector<Line> m_altScreen;
    std::deque<Line> m_scrollback;
    static constexpr size_t kMaxScrollback = 4000;
    bool m_usingAltScreen = false;

    int m_cursorRow = 0;
    int m_cursorCol = 0;
    bool m_wrapPending = false;
    bool m_cursorVisible = true;
    bool m_cursorBlinkOn = true;
    bool m_appCursorKeys = false;
    bool m_bracketedPaste = false;
    int m_scrollTop = 0;
    int m_scrollBottom = 23;
    Cell m_currentAttrs;
    SavedCursor m_savedMain;
    SavedCursor m_savedAlt;

    // Parser state machine
    enum class ParseState {
        Normal,
        Esc,
        EscCharset,
        Csi,
        Osc,
        OscEsc
    };
    ParseState m_parseState = ParseState::Normal;
    QString m_csiBuffer;
    QString m_oscBuffer;
    QByteArray m_utf8Buffer;

    // Scroll, Selection & Search
    int m_scrollOffset = 0;
    bool m_selecting = false;
    int m_selStartRow = -1;
    int m_selStartCol = -1;
    int m_selEndRow = -1;
    int m_selEndCol = -1;
    QString m_searchQuery;
    int m_searchMatchCount = 0;

    QTimer m_blinkTimer;
};
