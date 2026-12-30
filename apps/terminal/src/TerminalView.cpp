#include "TerminalView.h"

#include <QClipboard>
#include <QDir>
#include <QFileInfo>
#include <QFontDatabase>
#include <QFontMetricsF>
#include <QGuiApplication>
#include <QInputMethod>
#include <QInputMethodEvent>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QPainter>
#include <QWheelEvent>
#include <QtMath>

#include <algorithm>
#include <cerrno>
#include <csignal>
#include <cstdlib>
#include <fcntl.h>
#include <pty.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <unistd.h>

namespace {

QString detectDefaultShell()
{
    const QString envShell = qEnvironmentVariable("SHELL");
    if (!envShell.isEmpty() && QFileInfo::exists(envShell)) {
        return envShell;
    }
    if (QFileInfo::exists(QStringLiteral("/bin/bash"))) {
        return QStringLiteral("/bin/bash");
    }
    return QStringLiteral("/bin/sh");
}

QString pickAvailableMonospaceFont()
{
    const QStringList preferred = {
        QStringLiteral("JetBrains Mono"),
        QStringLiteral("Fira Code"),
        QStringLiteral("Cascadia Code"),
        QStringLiteral("DejaVu Sans Mono"),
        QStringLiteral("Liberation Mono"),
        QStringLiteral("Ubuntu Mono"),
        QStringLiteral("Noto Sans Mono"),
    };
    const QStringList families = QFontDatabase::families();
    for (const QString &name : preferred) {
        if (families.contains(name, Qt::CaseInsensitive)) {
            return name;
        }
    }
    return QFontDatabase::systemFont(QFontDatabase::FixedFont).family();
}

} // namespace

TerminalView::TerminalView(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setFlag(ItemAcceptsInputMethod, true);
    setAcceptedMouseButtons(Qt::LeftButton | Qt::RightButton | Qt::MiddleButton);
    setActiveFocusOnTab(false);
    setAntialiasing(true);

    m_fontFamily = pickAvailableMonospaceFont();
    m_workingDirectory = QDir::homePath();

    updatePalette();
    updateFontMetrics();
    resizeGrid(24, 80);

    m_blinkTimer.setInterval(560);
    connect(&m_blinkTimer, &QTimer::timeout, this, [this]() {
        if (hasActiveFocus()) {
            m_cursorBlinkOn = !m_cursorBlinkOn;
            update();
        }
    });
    m_blinkTimer.start();
}

TerminalView::~TerminalView()
{
    if (m_readNotifier) {
        m_readNotifier->setEnabled(false);
        delete m_readNotifier;
        m_readNotifier = nullptr;
    }
    if (m_masterFd >= 0) {
        ::close(m_masterFd);
        m_masterFd = -1;
    }
    if (m_childPid > 0) {
        ::kill(m_childPid, SIGHUP);
        int status = 0;
        ::waitpid(m_childPid, &status, WNOHANG);
        m_childPid = -1;
    }
}

void TerminalView::setWorkingDirectory(const QString &dir)
{
    if (m_workingDirectory == dir || dir.isEmpty()) {
        return;
    }
    m_workingDirectory = dir;
    emit workingDirectoryChanged();
}

void TerminalView::setFontFamily(const QString &family)
{
    if (m_fontFamily == family || family.isEmpty()) {
        return;
    }
    m_fontFamily = family;
    updateFontMetrics();
    geometryChange(boundingRect(), boundingRect());
    emit appearanceChanged();
    update();
}

void TerminalView::setFontSize(int size)
{
    const int clamped = qBound(9, size, 28);
    if (m_fontSize == clamped) {
        return;
    }
    m_fontSize = clamped;
    updateFontMetrics();
    geometryChange(boundingRect(), boundingRect());
    emit appearanceChanged();
    update();
}

void TerminalView::setColorScheme(const QString &scheme)
{
    if (m_colorScheme == scheme) {
        return;
    }
    m_colorScheme = scheme;
    updatePalette();
    emit appearanceChanged();
    update();
}

bool TerminalView::hasSelection() const
{
    return m_selStartRow >= 0 && m_selEndRow >= 0
        && (m_selStartRow != m_selEndRow || m_selStartCol != m_selEndCol);
}

void TerminalView::setSearchQuery(const QString &query)
{
    if (m_searchQuery == query) {
        return;
    }
    m_searchQuery = query;
    recomputeSearchMatches();
    emit searchChanged();
    update();
}

void TerminalView::startShell(const QString &startDir)
{
    if (m_masterFd >= 0) {
        return;
    }

    const QString targetDir = (!startDir.isEmpty() && QFileInfo::exists(startDir))
        ? startDir
        : (QFileInfo::exists(m_workingDirectory) ? m_workingDirectory : QDir::homePath());
    m_workingDirectory = targetDir;

    struct winsize ws {};
    ws.ws_row = static_cast<unsigned short>(qMax(1, m_rows));
    ws.ws_col = static_cast<unsigned short>(qMax(1, m_cols));
    ws.ws_xpixel = static_cast<unsigned short>(qMax(1, int(width())));
    ws.ws_ypixel = static_cast<unsigned short>(qMax(1, int(height())));

    int masterFd = -1;
    const pid_t pid = ::forkpty(&masterFd, nullptr, nullptr, &ws);
    if (pid < 0) {
        processBytes(QByteArray("Failed to allocate PTY.\r\n"));
        return;
    }

    if (pid == 0) {
        // Child shell process
        const QByteArray dirBytes = targetDir.toUtf8();
        if (::chdir(dirBytes.constData()) != 0) {
            const QByteArray homeBytes = QDir::homePath().toUtf8();
            if (::chdir(homeBytes.constData()) != 0) {
                // ignore
            }
        }

        ::setenv("TERM", "xterm-256color", 1);
        ::setenv("COLORTERM", "truecolor", 1);
        ::setenv("TERM_PROGRAM", "QwarksTerminal", 1);

        const QString shell = detectDefaultShell();
        const QByteArray shellBytes = shell.toUtf8();
        const QByteArray argv0 = QFileInfo(shell).fileName().toUtf8();
        ::execl(shellBytes.constData(), argv0.constData(), nullptr);
        ::_exit(127);
    }

    // Parent process
    m_masterFd = masterFd;
    m_childPid = pid;
    const int flags = ::fcntl(m_masterFd, F_GETFL, 0);
    if (flags >= 0) {
        ::fcntl(m_masterFd, F_SETFL, flags | O_NONBLOCK);
    }

    m_title = QFileInfo(detectDefaultShell()).fileName();
    emit titleChanged();

    m_running = true;
    emit runningChanged();

    m_readNotifier = new QSocketNotifier(m_masterFd, QSocketNotifier::Read, this);
    connect(m_readNotifier, &QSocketNotifier::activated, this, &TerminalView::readFromPty);
}

void TerminalView::sendText(const QString &text)
{
    if (text.isEmpty()) {
        return;
    }
    scrollToBottom();
    writeToPty(text.toUtf8());
}

void TerminalView::copySelection()
{
    const QString text = extractSelectedText();
    if (!text.isEmpty()) {
        if (auto *cb = QGuiApplication::clipboard()) {
            cb->setText(text);
        }
    }
}

void TerminalView::pasteClipboard()
{
    auto *cb = QGuiApplication::clipboard();
    if (!cb) {
        return;
    }
    QString text = cb->text();
    if (text.isEmpty()) {
        return;
    }
    text.replace(QStringLiteral("\r\n"), QStringLiteral("\r"));
    text.replace(QLatin1Char('\n'), QLatin1Char('\r'));

    scrollToBottom();
    if (m_bracketedPaste) {
        writeToPty("\x1b[200~" + text.toUtf8() + "\x1b[201~");
    } else {
        writeToPty(text.toUtf8());
    }
}

void TerminalView::selectAll()
{
    const int total = totalLineCount();
    if (total <= 0) {
        return;
    }
    m_selStartRow = 0;
    m_selStartCol = 0;
    m_selEndRow = total - 1;
    m_selEndCol = qMax(0, m_cols - 1);
    emit selectionChanged();
    update();
}

void TerminalView::clearSelection()
{
    if (!hasSelection() && m_selStartRow < 0) {
        return;
    }
    m_selStartRow = m_selStartCol = m_selEndRow = m_selEndCol = -1;
    m_selecting = false;
    emit selectionChanged();
    update();
}

void TerminalView::clearScrollback()
{
    m_scrollback.clear();
    m_scrollOffset = 0;
    clearSelection();
    emit scrollChanged();
    recomputeSearchMatches();
    update();
}

void TerminalView::scrollByLines(int delta)
{
    if (m_usingAltScreen) {
        return;
    }
    const int maxOff = maxScrollOffset();
    const int next = qBound(0, m_scrollOffset + delta, maxOff);
    if (next != m_scrollOffset) {
        m_scrollOffset = next;
        emit scrollChanged();
        update();
    }
}

void TerminalView::scrollToBottom()
{
    if (m_scrollOffset != 0) {
        m_scrollOffset = 0;
        emit scrollChanged();
        update();
    }
}

QString TerminalView::currentProcessCwd() const
{
    if (m_childPid > 0) {
        const QString link = QFileInfo(QStringLiteral("/proc/%1/cwd").arg(m_childPid)).symLinkTarget();
        if (!link.isEmpty() && QFileInfo::exists(link)) {
            return link;
        }
    }
    return m_workingDirectory;
}

void TerminalView::updateFontMetrics()
{
    m_font = QFont(m_fontFamily);
    m_font.setPixelSize(m_fontSize);
    m_font.setStyleHint(QFont::Monospace);
    m_font.setFixedPitch(true);

    QFontMetricsF fm(m_font);
    m_cellWidth = qMax(6.0, fm.horizontalAdvance(QLatin1Char('M')));
    m_cellHeight = qMax(12.0, std::ceil(fm.height() * 1.18));
    m_ascent = fm.ascent() + (m_cellHeight - fm.height()) * 0.5;
}

void TerminalView::updatePalette()
{
    if (m_colorScheme == QStringLiteral("light")) {
        m_palette.bg = QColor("#F7F9FD");
        m_palette.fg = QColor("#1A2233");
        m_palette.cursor = QColor("#0081FF");
        m_palette.selection = QColor(0, 129, 255, 58);
        const char *c[16] = {
            "#1E293B", "#DC2626", "#16A34A", "#CA8A04",
            "#0073E6", "#9333EA", "#0891B2", "#64748B",
            "#475569", "#EF4444", "#22C55E", "#EAB308",
            "#2563EB", "#A855F7", "#06B6D4", "#0F172A"
        };
        for (int i = 0; i < 16; ++i) m_palette.ansi[i] = QColor(c[i]);
    } else if (m_colorScheme == QStringLiteral("aurora")) {
        m_palette.bg = QColor("#11131C");
        m_palette.fg = QColor("#E8EEF8");
        m_palette.cursor = QColor("#38BDF8");
        m_palette.selection = QColor(56, 189, 248, 72);
        const char *c[16] = {
            "#1E2436", "#F87171", "#34D399", "#FBBF24",
            "#60A5FA", "#C084FC", "#22D3EE", "#CBD5E1",
            "#475569", "#FCA5A5", "#6EE7B7", "#FDE68A",
            "#93C5FD", "#D8B4FE", "#67E8F9", "#F8FAFC"
        };
        for (int i = 0; i < 16; ++i) m_palette.ansi[i] = QColor(c[i]);
    } else {
        // Default: Qwarks Midnight
        m_palette.bg = QColor("#0E1525");
        m_palette.fg = QColor("#EAF0FA");
        m_palette.cursor = QColor("#2697FF");
        m_palette.selection = QColor(38, 151, 255, 82);
        const char *c[16] = {
            "#1D273D", "#F05252", "#2ED47A", "#F6B93B",
            "#3B9EFF", "#A78BFA", "#22D3EE", "#CBD5E1",
            "#526382", "#FF7675", "#55EFC4", "#FFEAA7",
            "#74B9FF", "#C4B5FD", "#67E8F9", "#FFFFFF"
        };
        for (int i = 0; i < 16; ++i) m_palette.ansi[i] = QColor(c[i]);
    }
}

void TerminalView::resizeGrid(int newRows, int newCols)
{
    newRows = qBound(4, newRows, 300);
    newCols = qBound(16, newCols, 500);

    if (newRows == m_rows && newCols == m_cols && !m_screen.empty()) {
        return;
    }

    auto resizeBuf = [&](std::vector<Line> &buf) {
        if (buf.empty()) {
            buf.assign(static_cast<size_t>(newRows), Line(static_cast<size_t>(newCols), blankCell()));
            return;
        }
        // If shrinking rows on primary screen while cursor is near bottom, push excess top rows to scrollback
        if (&buf == &m_screen && !m_usingAltScreen && newRows < m_rows) {
            const int overflow = qMax(0, m_cursorRow - (newRows - 1));
            for (int i = 0; i < overflow && !buf.empty(); ++i) {
                m_scrollback.push_back(std::move(buf.front()));
                buf.erase(buf.begin());
                if (m_scrollback.size() > kMaxScrollback) {
                    m_scrollback.pop_front();
                }
            }
            m_cursorRow = qMax(0, m_cursorRow - overflow);
        }
        buf.resize(static_cast<size_t>(newRows), Line(static_cast<size_t>(newCols), blankCell()));
        for (auto &line : buf) {
            line.resize(static_cast<size_t>(newCols), blankCell());
        }
    };

    resizeBuf(m_screen);
    if (!m_altScreen.empty()) {
        resizeBuf(m_altScreen);
    }

    m_rows = newRows;
    m_cols = newCols;
    m_scrollTop = 0;
    m_scrollBottom = m_rows - 1;
    m_cursorRow = qBound(0, m_cursorRow, m_rows - 1);
    m_cursorCol = qBound(0, m_cursorCol, m_cols - 1);
    m_wrapPending = false;

    syncPtySize();
    emit scrollChanged();
}

void TerminalView::syncPtySize()
{
    if (m_masterFd < 0) {
        return;
    }
    struct winsize ws {};
    ws.ws_row = static_cast<unsigned short>(qMax(1, m_rows));
    ws.ws_col = static_cast<unsigned short>(qMax(1, m_cols));
    ws.ws_xpixel = static_cast<unsigned short>(qMax(1, int(width())));
    ws.ws_ypixel = static_cast<unsigned short>(qMax(1, int(height())));
    ::ioctl(m_masterFd, TIOCSWINSZ, &ws);
}

void TerminalView::writeToPty(const QByteArray &data)
{
    if (m_masterFd < 0 || data.isEmpty()) {
        return;
    }
    const char *ptr = data.constData();
    ssize_t remaining = data.size();
    while (remaining > 0) {
        const ssize_t written = ::write(m_masterFd, ptr, static_cast<size_t>(remaining));
        if (written > 0) {
            ptr += written;
            remaining -= written;
        } else if (written < 0 && errno == EINTR) {
            continue;
        } else {
            break;
        }
    }
}

void TerminalView::readFromPty()
{
    if (m_masterFd < 0) {
        return;
    }

    QByteArray batch;
    char buf[8192];
    bool closed = false;

    for (;;) {
        const ssize_t n = ::read(m_masterFd, buf, sizeof(buf));
        if (n > 0) {
            batch.append(buf, static_cast<int>(n));
            if (batch.size() >= 65536) {
                break;
            }
        } else if (n == 0) {
            closed = true;
            break;
        } else {
            if (errno == EAGAIN || errno == EWOULDBLOCK) {
                break;
            }
            if (errno == EIO) {
                closed = true;
                break;
            }
            break;
        }
    }

    if (!batch.isEmpty()) {
        processBytes(batch);
        m_cursorBlinkOn = true;
        if (!m_searchQuery.isEmpty()) {
            recomputeSearchMatches();
        }
        update();
    }

    if (closed) {
        if (m_readNotifier) {
            m_readNotifier->setEnabled(false);
        }
        int status = 0;
        int exitCode = 0;
        if (m_childPid > 0) {
            if (::waitpid(m_childPid, &status, WNOHANG) > 0 && WIFEXITED(status)) {
                exitCode = WEXITSTATUS(status);
            }
            m_childPid = -1;
        }
        if (m_masterFd >= 0) {
            ::close(m_masterFd);
            m_masterFd = -1;
        }
        m_running = false;
        emit runningChanged();
        emit processExited(exitCode);
    }
}

void TerminalView::processBytes(const QByteArray &bytes)
{
    m_utf8Buffer.append(bytes);
    int i = 0;
    const int n = m_utf8Buffer.size();

    while (i < n) {
        const unsigned char b = static_cast<unsigned char>(m_utf8Buffer.at(i));
        if (b < 0x80) {
            processCodepoint(b);
            ++i;
            continue;
        }

        int seqLen = 0;
        char32_t cp = 0;
        if ((b & 0xE0) == 0xC0) {
            seqLen = 2;
            cp = b & 0x1F;
        } else if ((b & 0xF0) == 0xE0) {
            seqLen = 3;
            cp = b & 0x0F;
        } else if ((b & 0xF8) == 0xF0) {
            seqLen = 4;
            cp = b & 0x07;
        } else {
            ++i;
            continue;
        }

        if (i + seqLen > n) {
            break; // wait for remaining UTF-8 bytes
        }

        bool valid = true;
        for (int k = 1; k < seqLen; ++k) {
            const unsigned char cb = static_cast<unsigned char>(m_utf8Buffer.at(i + k));
            if ((cb & 0xC0) != 0x80) {
                valid = false;
                break;
            }
            cp = (cp << 6) | (cb & 0x3F);
        }

        if (valid) {
            processCodepoint(cp);
            i += seqLen;
        } else {
            ++i;
        }
    }

    if (i > 0) {
        m_utf8Buffer.remove(0, i);
    }
}

void TerminalView::processCodepoint(char32_t cp)
{
    switch (m_parseState) {
    case ParseState::Normal:
        if (cp == 0x1B) {
            m_parseState = ParseState::Esc;
        } else if (cp < 0x20 || cp == 0x7F) {
            handleControlChar(cp);
        } else {
            putChar(cp);
        }
        break;

    case ParseState::Esc:
        if (cp == U'[') {
            m_csiBuffer.clear();
            m_parseState = ParseState::Csi;
        } else if (cp == U']') {
            m_oscBuffer.clear();
            m_parseState = ParseState::Osc;
        } else if (cp == U'(' || cp == U')' || cp == U'*' || cp == U'+') {
            m_parseState = ParseState::EscCharset;
        } else {
            handleEscFinal(cp);
            m_parseState = ParseState::Normal;
        }
        break;

    case ParseState::EscCharset:
        m_parseState = ParseState::Normal;
        break;

    case ParseState::Csi:
        if (cp >= 0x40 && cp <= 0x7E) {
            handleCsi(cp);
            m_parseState = ParseState::Normal;
        } else if (cp == 0x1B) {
            m_parseState = ParseState::Esc;
        } else if (cp < 0x20) {
            handleControlChar(cp);
        } else if (m_csiBuffer.size() < 128) {
            m_csiBuffer.append(QChar(static_cast<char16_t>(cp)));
        }
        break;

    case ParseState::Osc:
        if (cp == 0x07) {
            handleOsc(m_oscBuffer);
            m_parseState = ParseState::Normal;
        } else if (cp == 0x1B) {
            m_parseState = ParseState::OscEsc;
        } else if (m_oscBuffer.size() < 512) {
            m_oscBuffer.append(QChar::fromUcs4(cp));
        }
        break;

    case ParseState::OscEsc:
        if (cp == U'\\') {
            handleOsc(m_oscBuffer);
        }
        m_parseState = ParseState::Normal;
        break;
    }
}

void TerminalView::handleControlChar(char32_t cp)
{
    switch (cp) {
    case '\r':
        m_cursorCol = 0;
        m_wrapPending = false;
        break;
    case '\n':
    case '\v':
    case '\f':
        newLine();
        break;
    case '\b':
        m_wrapPending = false;
        if (m_cursorCol > 0) {
            --m_cursorCol;
        }
        break;
    case '\t': {
        m_wrapPending = false;
        const int nextTab = ((m_cursorCol / 8) + 1) * 8;
        m_cursorCol = qMin(m_cols - 1, nextTab);
        break;
    }
    case '\a':
        // BEL - ignore silently
        break;
    default:
        break;
    }
}

void TerminalView::handleEscFinal(char32_t cp)
{
    switch (cp) {
    case U'7': { // DECSC
        SavedCursor &sc = m_usingAltScreen ? m_savedAlt : m_savedMain;
        sc.row = m_cursorRow;
        sc.col = m_cursorCol;
        sc.attrs = m_currentAttrs;
        sc.valid = true;
        break;
    }
    case U'8': { // DECRC
        const SavedCursor &sc = m_usingAltScreen ? m_savedAlt : m_savedMain;
        if (sc.valid) {
            m_cursorRow = qBound(0, sc.row, m_rows - 1);
            m_cursorCol = qBound(0, sc.col, m_cols - 1);
            m_currentAttrs = sc.attrs;
            m_wrapPending = false;
        }
        break;
    }
    case U'D': // IND
        newLine();
        break;
    case U'E': // NEL
        m_cursorCol = 0;
        newLine();
        break;
    case U'M': // RI
        reverseIndex();
        break;
    case U'c': // RIS (Full reset)
        m_currentAttrs = Cell{};
        m_cursorRow = 0;
        m_cursorCol = 0;
        m_wrapPending = false;
        m_scrollTop = 0;
        m_scrollBottom = m_rows - 1;
        clearScreen(2);
        break;
    default:
        break;
    }
}

void TerminalView::handleCsi(char32_t finalChar)
{
    bool isPrivate = false;
    QString raw = m_csiBuffer;
    if (raw.startsWith(QLatin1Char('?'))) {
        isPrivate = true;
        raw.remove(0, 1);
    } else if (raw.startsWith(QLatin1Char('>')) || raw.startsWith(QLatin1Char('!'))) {
        return;
    }

    QVector<int> params;
    if (!raw.isEmpty()) {
        const QStringList parts = raw.split(QLatin1Char(';'));
        for (const QString &p : parts) {
            bool ok = false;
            const int v = p.toInt(&ok);
            params.append(ok ? v : 0);
        }
    }

    auto param = [&](int idx, int defVal) {
        if (idx < params.size() && params.at(idx) > 0) {
            return params.at(idx);
        }
        return defVal;
    };

    if (isPrivate) {
        if (finalChar == U'h' || finalChar == U'l') {
            const bool enable = (finalChar == U'h');
            for (int p : params) {
                switch (p) {
                case 1:
                    m_appCursorKeys = enable;
                    break;
                case 25:
                    m_cursorVisible = enable;
                    break;
                case 47:
                case 1047:
                case 1049:
                    if (enable) enterAltScreen();
                    else leaveAltScreen();
                    break;
                case 2004:
                    m_bracketedPaste = enable;
                    break;
                default:
                    break;
                }
            }
        }
        return;
    }

    m_wrapPending = false;

    switch (finalChar) {
    case U'A': // CUU
        m_cursorRow = qMax(m_scrollTop, m_cursorRow - param(0, 1));
        break;
    case U'B': // CUD
        m_cursorRow = qMin(m_scrollBottom, m_cursorRow + param(0, 1));
        break;
    case U'C': // CUF
        m_cursorCol = qMin(m_cols - 1, m_cursorCol + param(0, 1));
        break;
    case U'D': // CUB
        m_cursorCol = qMax(0, m_cursorCol - param(0, 1));
        break;
    case U'E': // CNL
        m_cursorRow = qMin(m_scrollBottom, m_cursorRow + param(0, 1));
        m_cursorCol = 0;
        break;
    case U'F': // CPL
        m_cursorRow = qMax(m_scrollTop, m_cursorRow - param(0, 1));
        m_cursorCol = 0;
        break;
    case U'G': // CHA
        m_cursorCol = qBound(0, param(0, 1) - 1, m_cols - 1);
        break;
    case U'd': // VPA
        m_cursorRow = qBound(0, param(0, 1) - 1, m_rows - 1);
        break;
    case U'H': // CUP
    case U'f': // HVP
        m_cursorRow = qBound(0, param(0, 1) - 1, m_rows - 1);
        m_cursorCol = qBound(0, param(1, 1) - 1, m_cols - 1);
        break;
    case U'J': // ED
        clearScreen(params.isEmpty() ? 0 : params.at(0));
        break;
    case U'K': // EL
        clearLine(params.isEmpty() ? 0 : params.at(0));
        break;
    case U'L': // IL
        if (m_cursorRow >= m_scrollTop && m_cursorRow <= m_scrollBottom) {
            scrollDown(m_cursorRow, m_scrollBottom, param(0, 1));
        }
        break;
    case U'M': // DL
        if (m_cursorRow >= m_scrollTop && m_cursorRow <= m_scrollBottom) {
            scrollUp(m_cursorRow, m_scrollBottom, param(0, 1), false);
        }
        break;
    case U'P': // DCH
        deleteChars(param(0, 1));
        break;
    case U'@': // ICH
        insertChars(param(0, 1));
        break;
    case U'X': // ECH
        eraseChars(param(0, 1));
        break;
    case U'S': // SU
        scrollUp(m_scrollTop, m_scrollBottom, param(0, 1), false);
        break;
    case U'T': // SD
        scrollDown(m_scrollTop, m_scrollBottom, param(0, 1));
        break;
    case U'r': { // DECSTBM
        const int top = qBound(0, param(0, 1) - 1, m_rows - 1);
        const int bot = qBound(0, param(1, m_rows) - 1, m_rows - 1);
        if (top < bot) {
            m_scrollTop = top;
            m_scrollBottom = bot;
        } else {
            m_scrollTop = 0;
            m_scrollBottom = m_rows - 1;
        }
        m_cursorRow = 0;
        m_cursorCol = 0;
        break;
    }
    case U's': { // Save cursor
        SavedCursor &sc = m_usingAltScreen ? m_savedAlt : m_savedMain;
        sc.row = m_cursorRow;
        sc.col = m_cursorCol;
        sc.attrs = m_currentAttrs;
        sc.valid = true;
        break;
    }
    case U'u': { // Restore cursor
        const SavedCursor &sc = m_usingAltScreen ? m_savedAlt : m_savedMain;
        if (sc.valid) {
            m_cursorRow = qBound(0, sc.row, m_rows - 1);
            m_cursorCol = qBound(0, sc.col, m_cols - 1);
            m_currentAttrs = sc.attrs;
        }
        break;
    }
    case U'm': // SGR
        handleSgr(params);
        break;
    case U'n': // DSR
        if (!params.isEmpty() && params.at(0) == 6) {
            const QByteArray resp = QStringLiteral("\x1b[%1;%2R")
                .arg(m_cursorRow + 1)
                .arg(m_cursorCol + 1)
                .toLatin1();
            writeToPty(resp);
        }
        break;
    case U'c': // DA
        writeToPty("\x1b[?62;c");
        break;
    default:
        break;
    }
}

void TerminalView::handleSgr(const QVector<int> &params)
{
    if (params.isEmpty()) {
        m_currentAttrs = Cell{};
        return;
    }

    for (int i = 0; i < params.size(); ++i) {
        const int p = params.at(i);
        if (p == 0) {
            m_currentAttrs = Cell{};
        } else if (p == 1) {
            m_currentAttrs.bold = true;
        } else if (p == 2) {
            m_currentAttrs.dim = true;
        } else if (p == 3) {
            m_currentAttrs.italic = true;
        } else if (p == 4) {
            m_currentAttrs.underline = true;
        } else if (p == 7) {
            m_currentAttrs.inverse = true;
        } else if (p == 9) {
            m_currentAttrs.strike = true;
        } else if (p == 22) {
            m_currentAttrs.bold = false;
            m_currentAttrs.dim = false;
        } else if (p == 23) {
            m_currentAttrs.italic = false;
        } else if (p == 24) {
            m_currentAttrs.underline = false;
        } else if (p == 27) {
            m_currentAttrs.inverse = false;
        } else if (p == 29) {
            m_currentAttrs.strike = false;
        } else if (p >= 30 && p <= 37) {
            m_currentAttrs.fg = m_palette.ansi[p - 30];
            m_currentAttrs.hasFg = true;
        } else if (p == 39) {
            m_currentAttrs.hasFg = false;
        } else if (p >= 40 && p <= 47) {
            m_currentAttrs.bg = m_palette.ansi[p - 40];
            m_currentAttrs.hasBg = true;
        } else if (p == 49) {
            m_currentAttrs.hasBg = false;
        } else if (p >= 90 && p <= 97) {
            m_currentAttrs.fg = m_palette.ansi[p - 90 + 8];
            m_currentAttrs.hasFg = true;
        } else if (p >= 100 && p <= 107) {
            m_currentAttrs.bg = m_palette.ansi[p - 100 + 8];
            m_currentAttrs.hasBg = true;
        } else if (p == 38 || p == 48) {
            const bool isFg = (p == 38);
            if (i + 2 < params.size() && params.at(i + 1) == 5) {
                const QColor c = indexed256Color(params.at(i + 2));
                if (isFg) { m_currentAttrs.fg = c; m_currentAttrs.hasFg = true; }
                else { m_currentAttrs.bg = c; m_currentAttrs.hasBg = true; }
                i += 2;
            } else if (i + 4 < params.size() && params.at(i + 1) == 2) {
                const QColor c(qBound(0, params.at(i + 2), 255),
                               qBound(0, params.at(i + 3), 255),
                               qBound(0, params.at(i + 4), 255));
                if (isFg) { m_currentAttrs.fg = c; m_currentAttrs.hasFg = true; }
                else { m_currentAttrs.bg = c; m_currentAttrs.hasBg = true; }
                i += 4;
            }
        }
    }
}

void TerminalView::handleOsc(const QString &osc)
{
    const int sep = osc.indexOf(QLatin1Char(';'));
    if (sep <= 0) {
        return;
    }
    const QString code = osc.left(sep);
    const QString payload = osc.mid(sep + 1);
    if (code == QStringLiteral("0") || code == QStringLiteral("2")) {
        if (m_title != payload && !payload.isEmpty()) {
            m_title = payload;
            emit titleChanged();
        }
    } else if (code == QStringLiteral("7")) {
        const QUrl url(payload);
        if (url.isLocalFile()) {
            setWorkingDirectory(url.toLocalFile());
        }
    }
}

void TerminalView::putChar(char32_t cp)
{
    if (m_wrapPending) {
        m_cursorCol = 0;
        newLine();
        m_wrapPending = false;
    }

    auto &buf = m_usingAltScreen ? m_altScreen : m_screen;
    if (m_cursorRow >= 0 && m_cursorRow < m_rows && m_cursorCol >= 0 && m_cursorCol < m_cols) {
        Cell cell = m_currentAttrs;
        cell.ch = cp;
        buf[static_cast<size_t>(m_cursorRow)][static_cast<size_t>(m_cursorCol)] = cell;
    }

    if (m_cursorCol + 1 >= m_cols) {
        m_wrapPending = true;
    } else {
        ++m_cursorCol;
    }
}

void TerminalView::newLine()
{
    m_wrapPending = false;
    if (m_cursorRow == m_scrollBottom) {
        const bool pushScrollback = (!m_usingAltScreen && m_scrollTop == 0 && m_scrollBottom == m_rows - 1);
        scrollUp(m_scrollTop, m_scrollBottom, 1, pushScrollback);
    } else if (m_cursorRow + 1 < m_rows) {
        ++m_cursorRow;
    }
}

void TerminalView::reverseIndex()
{
    m_wrapPending = false;
    if (m_cursorRow == m_scrollTop) {
        scrollDown(m_scrollTop, m_scrollBottom, 1);
    } else if (m_cursorRow > 0) {
        --m_cursorRow;
    }
}

void TerminalView::scrollUp(int top, int bottom, int count, bool pushToScrollback)
{
    auto &buf = m_usingAltScreen ? m_altScreen : m_screen;
    count = qBound(1, count, bottom - top + 1);

    for (int i = 0; i < count; ++i) {
        if (pushToScrollback && top == 0) {
            m_scrollback.push_back(buf[0]);
            if (m_scrollback.size() > kMaxScrollback) {
                m_scrollback.pop_front();
            }
            if (m_scrollOffset > 0) {
                m_scrollOffset = qMin(m_scrollOffset + 1, maxScrollOffset());
            }
            emit scrollChanged();
        }
        for (int r = top; r < bottom; ++r) {
            buf[static_cast<size_t>(r)] = std::move(buf[static_cast<size_t>(r + 1)]);
        }
        buf[static_cast<size_t>(bottom)] = Line(static_cast<size_t>(m_cols), blankCell());
    }
}

void TerminalView::scrollDown(int top, int bottom, int count)
{
    auto &buf = m_usingAltScreen ? m_altScreen : m_screen;
    count = qBound(1, count, bottom - top + 1);

    for (int i = 0; i < count; ++i) {
        for (int r = bottom; r > top; --r) {
            buf[static_cast<size_t>(r)] = std::move(buf[static_cast<size_t>(r - 1)]);
        }
        buf[static_cast<size_t>(top)] = Line(static_cast<size_t>(m_cols), blankCell());
    }
}

void TerminalView::clearScreen(int mode)
{
    auto &buf = m_usingAltScreen ? m_altScreen : m_screen;
    if (mode == 2 || mode == 3) {
        for (int r = 0; r < m_rows; ++r) {
            std::fill(buf[static_cast<size_t>(r)].begin(), buf[static_cast<size_t>(r)].end(), blankCell());
        }
        if (mode == 3 && !m_usingAltScreen) {
            m_scrollback.clear();
            m_scrollOffset = 0;
            emit scrollChanged();
        }
    } else if (mode == 0) {
        clearLine(0);
        for (int r = m_cursorRow + 1; r < m_rows; ++r) {
            std::fill(buf[static_cast<size_t>(r)].begin(), buf[static_cast<size_t>(r)].end(), blankCell());
        }
    } else if (mode == 1) {
        for (int r = 0; r < m_cursorRow; ++r) {
            std::fill(buf[static_cast<size_t>(r)].begin(), buf[static_cast<size_t>(r)].end(), blankCell());
        }
        clearLine(1);
    }
}

void TerminalView::clearLine(int mode)
{
    auto &buf = m_usingAltScreen ? m_altScreen : m_screen;
    if (m_cursorRow < 0 || m_cursorRow >= m_rows) {
        return;
    }
    Line &line = buf[static_cast<size_t>(m_cursorRow)];
    if (mode == 0) {
        for (int c = m_cursorCol; c < m_cols; ++c) line[static_cast<size_t>(c)] = blankCell();
    } else if (mode == 1) {
        for (int c = 0; c <= m_cursorCol && c < m_cols; ++c) line[static_cast<size_t>(c)] = blankCell();
    } else if (mode == 2) {
        std::fill(line.begin(), line.end(), blankCell());
    }
}

void TerminalView::insertChars(int count)
{
    auto &buf = m_usingAltScreen ? m_altScreen : m_screen;
    Line &line = buf[static_cast<size_t>(m_cursorRow)];
    count = qBound(1, count, m_cols - m_cursorCol);
    for (int c = m_cols - 1; c >= m_cursorCol + count; --c) {
        line[static_cast<size_t>(c)] = line[static_cast<size_t>(c - count)];
    }
    for (int c = m_cursorCol; c < m_cursorCol + count; ++c) {
        line[static_cast<size_t>(c)] = blankCell();
    }
}

void TerminalView::deleteChars(int count)
{
    auto &buf = m_usingAltScreen ? m_altScreen : m_screen;
    Line &line = buf[static_cast<size_t>(m_cursorRow)];
    count = qBound(1, count, m_cols - m_cursorCol);
    for (int c = m_cursorCol; c < m_cols - count; ++c) {
        line[static_cast<size_t>(c)] = line[static_cast<size_t>(c + count)];
    }
    for (int c = m_cols - count; c < m_cols; ++c) {
        line[static_cast<size_t>(c)] = blankCell();
    }
}

void TerminalView::eraseChars(int count)
{
    auto &buf = m_usingAltScreen ? m_altScreen : m_screen;
    Line &line = buf[static_cast<size_t>(m_cursorRow)];
    count = qBound(1, count, m_cols - m_cursorCol);
    for (int c = m_cursorCol; c < m_cursorCol + count; ++c) {
        line[static_cast<size_t>(c)] = blankCell();
    }
}

void TerminalView::enterAltScreen()
{
    if (m_usingAltScreen) {
        return;
    }
    m_savedMain.row = m_cursorRow;
    m_savedMain.col = m_cursorCol;
    m_savedMain.attrs = m_currentAttrs;
    m_savedMain.valid = true;

    m_altScreen.assign(static_cast<size_t>(m_rows), Line(static_cast<size_t>(m_cols), blankCell()));
    m_usingAltScreen = true;
    m_cursorRow = 0;
    m_cursorCol = 0;
    m_scrollTop = 0;
    m_scrollBottom = m_rows - 1;
    m_scrollOffset = 0;
    clearSelection();
    emit scrollChanged();
}

void TerminalView::leaveAltScreen()
{
    if (!m_usingAltScreen) {
        return;
    }
    m_usingAltScreen = false;
    m_altScreen.clear();
    if (m_savedMain.valid) {
        m_cursorRow = qBound(0, m_savedMain.row, m_rows - 1);
        m_cursorCol = qBound(0, m_savedMain.col, m_cols - 1);
        m_currentAttrs = m_savedMain.attrs;
    }
    m_scrollTop = 0;
    m_scrollBottom = m_rows - 1;
    clearSelection();
    emit scrollChanged();
}

TerminalView::Cell TerminalView::blankCell() const
{
    Cell c;
    c.ch = U' ';
    c.bg = m_currentAttrs.bg;
    c.hasBg = m_currentAttrs.hasBg;
    return c;
}

QColor TerminalView::indexed256Color(int idx) const
{
    idx = qBound(0, idx, 255);
    if (idx < 16) {
        return m_palette.ansi[idx];
    }
    if (idx < 232) {
        const int v = idx - 16;
        const int r = v / 36;
        const int g = (v / 6) % 6;
        const int b = v % 6;
        static const int levels[6] = { 0, 95, 135, 175, 215, 255 };
        return QColor(levels[r], levels[g], levels[b]);
    }
    const int gray = 8 + (idx - 232) * 10;
    return QColor(gray, gray, gray);
}

int TerminalView::totalLineCount() const
{
    return m_usingAltScreen ? m_rows : (static_cast<int>(m_scrollback.size()) + m_rows);
}

const TerminalView::Line &TerminalView::lineAtAbsolute(int absRow) const
{
    if (m_usingAltScreen) {
        return m_altScreen[static_cast<size_t>(qBound(0, absRow, m_rows - 1))];
    }
    const int sbCount = static_cast<int>(m_scrollback.size());
    if (absRow < sbCount) {
        return m_scrollback[static_cast<size_t>(qMax(0, absRow))];
    }
    return m_screen[static_cast<size_t>(qBound(0, absRow - sbCount, m_rows - 1))];
}

QPoint TerminalView::pointToCell(const QPointF &pt) const
{
    const int col = qBound(0, int((pt.x() - kPaddingX) / m_cellWidth), m_cols - 1);
    const int visRow = qBound(0, int((pt.y() - kPaddingY) / m_cellHeight), m_rows - 1);
    const int topAbs = m_usingAltScreen
        ? 0
        : qMax(0, static_cast<int>(m_scrollback.size()) - m_scrollOffset);
    return QPoint(col, topAbs + visRow);
}

bool TerminalView::isCellSelected(int absRow, int col) const
{
    if (!hasSelection()) {
        return false;
    }
    int r1 = m_selStartRow, c1 = m_selStartCol;
    int r2 = m_selEndRow, c2 = m_selEndCol;
    if (r1 > r2 || (r1 == r2 && c1 > c2)) {
        std::swap(r1, r2);
        std::swap(c1, c2);
    }
    if (absRow < r1 || absRow > r2) return false;
    if (absRow == r1 && absRow == r2) return col >= c1 && col <= c2;
    if (absRow == r1) return col >= c1;
    if (absRow == r2) return col <= c2;
    return true;
}

QString TerminalView::extractSelectedText() const
{
    if (!hasSelection()) {
        return {};
    }
    int r1 = m_selStartRow, c1 = m_selStartCol;
    int r2 = m_selEndRow, c2 = m_selEndCol;
    if (r1 > r2 || (r1 == r2 && c1 > c2)) {
        std::swap(r1, r2);
        std::swap(c1, c2);
    }

    QStringList lines;
    const int total = totalLineCount();
    r1 = qBound(0, r1, total - 1);
    r2 = qBound(0, r2, total - 1);

    for (int r = r1; r <= r2; ++r) {
        const Line &line = lineAtAbsolute(r);
        const int startC = (r == r1) ? qBound(0, c1, int(line.size())) : 0;
        const int endC = (r == r2) ? qBound(0, c2, int(line.size()) - 1) : (int(line.size()) - 1);
        QString rowStr;
        for (int c = startC; c <= endC && c < int(line.size()); ++c) {
            rowStr.append(QString::fromUcs4(&line[static_cast<size_t>(c)].ch, 1));
        }
        while (rowStr.endsWith(QLatin1Char(' '))) {
            rowStr.chop(1);
        }
        lines.append(rowStr);
    }
    return lines.join(QLatin1Char('\n'));
}

void TerminalView::recomputeSearchMatches()
{
    m_searchMatchCount = 0;
    const QString needle = m_searchQuery.trimmed().toLower();
    if (needle.isEmpty()) {
        return;
    }
    const int total = totalLineCount();
    for (int r = 0; r < total; ++r) {
        const Line &line = lineAtAbsolute(r);
        QString rowText;
        rowText.reserve(int(line.size()));
        for (const Cell &cell : line) {
            rowText.append(QString::fromUcs4(&cell.ch, 1));
        }
        int pos = 0;
        const QString lower = rowText.toLower();
        while ((pos = lower.indexOf(needle, pos)) >= 0) {
            ++m_searchMatchCount;
            pos += needle.size();
        }
    }
}

void TerminalView::paint(QPainter *painter)
{
    painter->fillRect(boundingRect(), m_palette.bg);
    painter->setRenderHint(QPainter::TextAntialiasing, true);

    const int sbCount = m_usingAltScreen ? 0 : static_cast<int>(m_scrollback.size());
    const int topAbs = m_usingAltScreen ? 0 : qMax(0, sbCount - m_scrollOffset);
    const QString needle = m_searchQuery.trimmed().toLower();

    for (int visRow = 0; visRow < m_rows; ++visRow) {
        const int absRow = topAbs + visRow;
        if (absRow >= totalLineCount()) {
            break;
        }
        const Line &line = lineAtAbsolute(absRow);
        const qreal y = kPaddingY + visRow * m_cellHeight;

        // Build lowercase row text for search highlight if active
        QString rowLower;
        if (!needle.isEmpty()) {
            rowLower.reserve(int(line.size()));
            for (const Cell &c : line) {
                rowLower.append(QString::fromUcs4(&c.ch, 1));
            }
            rowLower = rowLower.toLower();
        }

        for (int col = 0; col < m_cols && col < int(line.size()); ++col) {
            const Cell &cell = line[static_cast<size_t>(col)];
            const qreal x = kPaddingX + col * m_cellWidth;

            QColor fg = cell.hasFg ? cell.fg : m_palette.fg;
            QColor bg = cell.hasBg ? cell.bg : m_palette.bg;
            if (cell.inverse) {
                std::swap(fg, bg);
            }
            if (cell.dim) {
                fg.setAlphaF(0.6);
            }

            if (bg != m_palette.bg) {
                painter->fillRect(QRectF(x, y, m_cellWidth + 0.5, m_cellHeight + 0.5), bg);
            }

            if (isCellSelected(absRow, col)) {
                painter->fillRect(QRectF(x, y, m_cellWidth + 0.5, m_cellHeight + 0.5), m_palette.selection);
            }

            if (cell.ch != U' ' && cell.ch != 0) {
                QFont f = m_font;
                if (cell.bold) f.setBold(true);
                if (cell.italic) f.setItalic(true);
                painter->setFont(f);
                painter->setPen(fg);
                painter->drawText(QPointF(x, y + m_ascent), QString::fromUcs4(&cell.ch, 1));
            }

            if (cell.underline) {
                painter->setPen(fg);
                painter->drawLine(QPointF(x, y + m_cellHeight - 2), QPointF(x + m_cellWidth, y + m_cellHeight - 2));
            }
            if (cell.strike) {
                painter->setPen(fg);
                painter->drawLine(QPointF(x, y + m_cellHeight * 0.5), QPointF(x + m_cellWidth, y + m_cellHeight * 0.5));
            }
        }

        // Highlight search matches cleanly
        if (!needle.isEmpty()) {
            int pos = 0;
            while ((pos = rowLower.indexOf(needle, pos)) >= 0) {
                painter->fillRect(QRectF(kPaddingX + pos * m_cellWidth, y, needle.size() * m_cellWidth, m_cellHeight),
                                  QColor(250, 204, 21, 90));
                pos += needle.size();
            }
        }
    }

    // Draw modern rounded bar/block cursor when viewing live bottom screen
    if (m_cursorVisible && m_scrollOffset == 0 && m_running) {
        const qreal cx = kPaddingX + m_cursorCol * m_cellWidth;
        const qreal cy = kPaddingY + m_cursorRow * m_cellHeight;
        if (hasActiveFocus()) {
            if (m_cursorBlinkOn) {
                painter->setPen(Qt::NoPen);
                painter->setBrush(m_palette.cursor);
                painter->drawRoundedRect(QRectF(cx, cy + 2, 2.4, m_cellHeight - 4), 1.2, 1.2);
            }
        } else {
            painter->setPen(QPen(m_palette.cursor, 1.2));
            painter->setBrush(Qt::NoBrush);
            painter->drawRoundedRect(QRectF(cx + 0.5, cy + 1.5, m_cellWidth - 1.0, m_cellHeight - 3.0), 2, 2);
        }
    }
}

bool TerminalView::event(QEvent *event)
{
    // Ensure Tab / Backtab go straight to the shell (for tab-completion) instead of focus navigation
    if (event->type() == QEvent::KeyPress) {
        auto *ke = static_cast<QKeyEvent *>(event);
        if ((ke->key() == Qt::Key_Tab || ke->key() == Qt::Key_Backtab)
            && !(ke->modifiers() & Qt::ControlModifier)) {
            keyPressEvent(ke);
            return true;
        }
    }
    return QQuickPaintedItem::event(event);
}

void TerminalView::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickPaintedItem::geometryChange(newGeometry, oldGeometry);
    const qreal availW = newGeometry.width() - kPaddingX * 2;
    const qreal availH = newGeometry.height() - kPaddingY * 2;
    if (availW > 20 && availH > 20) {
        const int newCols = qMax(16, int(availW / m_cellWidth));
        const int newRows = qMax(4, int(availH / m_cellHeight));
        resizeGrid(newRows, newCols);
        update();
    }
}

void TerminalView::keyPressEvent(QKeyEvent *event)
{
    const auto mods = event->modifiers();
    const int key = event->key();

    // Terminal clipboard shortcuts
    if ((mods & Qt::ControlModifier) && (mods & Qt::ShiftModifier)) {
        if (key == Qt::Key_C) {
            copySelection();
            event->accept();
            return;
        }
        if (key == Qt::Key_V) {
            pasteClipboard();
            event->accept();
            return;
        }
        // Let window handle Ctrl+Shift+T/W/F/N etc.
        event->ignore();
        return;
    }

    // Shift+PageUp / Shift+PageDown for scrollback
    if ((mods & Qt::ShiftModifier) && key == Qt::Key_PageUp) {
        scrollByLines(qMax(1, m_rows - 2));
        event->accept();
        return;
    }
    if ((mods & Qt::ShiftModifier) && key == Qt::Key_PageDown) {
        scrollByLines(-qMax(1, m_rows - 2));
        event->accept();
        return;
    }

    // Let Ctrl+Plus / Ctrl+Minus / Ctrl+0 / Ctrl+Tab bubble to window shortcuts
    if ((mods & Qt::ControlModifier) && (key == Qt::Key_Plus || key == Qt::Key_Equal
                                         || key == Qt::Key_Minus || key == Qt::Key_0
                                         || key == Qt::Key_Tab || key == Qt::Key_Backtab)) {
        event->ignore();
        return;
    }

    QByteArray seq;
    const char cursorPrefix = m_appCursorKeys ? 'O' : '[';

    switch (key) {
    case Qt::Key_Return:
    case Qt::Key_Enter:
        seq = "\r";
        break;
    case Qt::Key_Backspace:
        seq = (mods & Qt::AltModifier) ? "\x1b\x7f" : "\x7f";
        break;
    case Qt::Key_Tab:
        seq = "\t";
        break;
    case Qt::Key_Backtab:
        seq = "\x1b[Z";
        break;
    case Qt::Key_Escape:
        seq = "\x1b";
        break;
    case Qt::Key_Up:
        seq = (mods & Qt::ControlModifier) ? "\x1b[1;5A" : QByteArray("\x1b") + cursorPrefix + "A";
        break;
    case Qt::Key_Down:
        seq = (mods & Qt::ControlModifier) ? "\x1b[1;5B" : QByteArray("\x1b") + cursorPrefix + "B";
        break;
    case Qt::Key_Right:
        seq = (mods & Qt::ControlModifier) ? "\x1b[1;5C" : QByteArray("\x1b") + cursorPrefix + "C";
        break;
    case Qt::Key_Left:
        seq = (mods & Qt::ControlModifier) ? "\x1b[1;5D" : QByteArray("\x1b") + cursorPrefix + "D";
        break;
    case Qt::Key_Home:
        seq = "\x1b[H";
        break;
    case Qt::Key_End:
        seq = "\x1b[F";
        break;
    case Qt::Key_Insert:
        seq = "\x1b[2~";
        break;
    case Qt::Key_Delete:
        seq = "\x1b[3~";
        break;
    case Qt::Key_PageUp:
        seq = "\x1b[5~";
        break;
    case Qt::Key_PageDown:
        seq = "\x1b[6~";
        break;
    case Qt::Key_F1:  seq = "\x1bOP"; break;
    case Qt::Key_F2:  seq = "\x1bOQ"; break;
    case Qt::Key_F3:  seq = "\x1bOR"; break;
    case Qt::Key_F4:  seq = "\x1bOS"; break;
    case Qt::Key_F5:  seq = "\x1b[15~"; break;
    case Qt::Key_F6:  seq = "\x1b[17~"; break;
    case Qt::Key_F7:  seq = "\x1b[18~"; break;
    case Qt::Key_F8:  seq = "\x1b[19~"; break;
    case Qt::Key_F9:  seq = "\x1b[20~"; break;
    case Qt::Key_F10: seq = "\x1b[21~"; break;
    case Qt::Key_F11: seq = "\x1b[23~"; break;
    case Qt::Key_F12: seq = "\x1b[24~"; break;
    default: {
        if ((mods & Qt::ControlModifier) && key >= Qt::Key_A && key <= Qt::Key_Z) {
            const char ctrl = static_cast<char>(key - Qt::Key_A + 1);
            seq = QByteArray(1, ctrl);
        } else if ((mods & Qt::ControlModifier) && key == Qt::Key_BracketLeft) {
            seq = "\x1b";
        } else if ((mods & Qt::ControlModifier) && key == Qt::Key_Backslash) {
            seq = "\x1c";
        } else if ((mods & Qt::ControlModifier) && key == Qt::Key_BracketRight) {
            seq = "\x1d";
        } else if (!event->text().isEmpty()) {
            if (mods & Qt::AltModifier) {
                seq = "\x1b" + event->text().toUtf8();
            } else {
                seq = event->text().toUtf8();
            }
        }
        break;
    }
    }

    if (!seq.isEmpty()) {
        clearSelection();
        scrollToBottom();
        writeToPty(seq);
        m_cursorBlinkOn = true;
        update();
        event->accept();
    } else {
        event->ignore();
    }
}

void TerminalView::inputMethodEvent(QInputMethodEvent *event)
{
    const QString committed = event->commitString();
    if (!committed.isEmpty()) {
        clearSelection();
        scrollToBottom();
        writeToPty(committed.toUtf8());
        m_cursorBlinkOn = true;
        update();
    }
    event->accept();
}

QVariant TerminalView::inputMethodQuery(Qt::InputMethodQuery query) const
{
    switch (query) {
    case Qt::ImEnabled:
        return hasActiveFocus() && m_running;
    case Qt::ImHints:
        return int(Qt::ImhNoPredictiveText | Qt::ImhNoAutoUppercase | Qt::ImhSensitiveData);
    case Qt::ImCursorRectangle:
        return QRectF(kPaddingX + m_cursorCol * m_cellWidth,
                      kPaddingY + m_cursorRow * m_cellHeight,
                      qMax(2.0, m_cellWidth),
                      m_cellHeight);
    default:
        return QQuickPaintedItem::inputMethodQuery(query);
    }
}

void TerminalView::mousePressEvent(QMouseEvent *event)
{
    forceActiveFocus(Qt::MouseFocusReason);

    if (event->button() == Qt::RightButton) {
        emit contextMenuRequested(event->position().x(), event->position().y());
        event->accept();
        return;
    }

    if (event->button() == Qt::MiddleButton) {
        pasteClipboard();
        event->accept();
        return;
    }

    if (event->button() == Qt::LeftButton) {
        const QPoint cell = pointToCell(event->position());
        m_selecting = true;
        m_selStartRow = m_selEndRow = cell.y();
        m_selStartCol = m_selEndCol = cell.x();
        emit selectionChanged();
        update();
        event->accept();
    }
}

void TerminalView::mouseMoveEvent(QMouseEvent *event)
{
    if (m_selecting) {
        const QPoint cell = pointToCell(event->position());
        if (cell.y() != m_selEndRow || cell.x() != m_selEndCol) {
            m_selEndRow = cell.y();
            m_selEndCol = cell.x();
            emit selectionChanged();
            update();
        }
        event->accept();
    }
}

void TerminalView::mouseReleaseEvent(QMouseEvent *event)
{
    if (event->button() == Qt::LeftButton && m_selecting) {
        m_selecting = false;
        if (m_selStartRow == m_selEndRow && m_selStartCol == m_selEndCol) {
            clearSelection();
        }
        event->accept();
    }
}

void TerminalView::mouseDoubleClickEvent(QMouseEvent *event)
{
    if (event->button() != Qt::LeftButton) {
        return;
    }
    const QPoint cell = pointToCell(event->position());
    const int absRow = qBound(0, cell.y(), totalLineCount() - 1);
    const Line &line = lineAtAbsolute(absRow);
    const int col = qBound(0, cell.x(), int(line.size()) - 1);

    auto isWord = [](char32_t ch) {
        return ch > 0x20 && ch != U'/' && ch != U':' && ch != U'"' && ch != U'\'' && ch != U'(' && ch != U')';
    };

    int startC = col;
    int endC = col;
    while (startC > 0 && isWord(line[static_cast<size_t>(startC - 1)].ch)) --startC;
    while (endC + 1 < int(line.size()) && isWord(line[static_cast<size_t>(endC + 1)].ch)) ++endC;

    m_selStartRow = m_selEndRow = absRow;
    m_selStartCol = startC;
    m_selEndCol = endC;
    m_selecting = false;
    emit selectionChanged();
    update();
    event->accept();
}

void TerminalView::wheelEvent(QWheelEvent *event)
{
    const int dy = event->angleDelta().y();
    if (dy == 0) {
        return;
    }
    if (m_usingAltScreen) {
        // Send wheel up/down arrow keys for pagers like less/man
        writeToPty(dy > 0 ? "\x1b[A\x1b[A\x1b[A" : "\x1b[B\x1b[B\x1b[B");
    } else {
        scrollByLines(dy > 0 ? 3 : -3);
    }
    event->accept();
}

void TerminalView::focusInEvent(QFocusEvent *event)
{
    QQuickPaintedItem::focusInEvent(event);
    m_cursorBlinkOn = true;
    if (auto *im = QGuiApplication::inputMethod()) {
        im->update(Qt::ImEnabled | Qt::ImHints | Qt::ImCursorRectangle);
    }
    update();
}

void TerminalView::focusOutEvent(QFocusEvent *event)
{
    QQuickPaintedItem::focusOutEvent(event);
    if (auto *im = QGuiApplication::inputMethod()) {
        im->update(Qt::ImEnabled);
    }
    update();
}
