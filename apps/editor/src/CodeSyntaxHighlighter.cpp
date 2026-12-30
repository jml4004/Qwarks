#include "CodeSyntaxHighlighter.h"

#include <QColor>
#include <QFont>

CodeSyntaxHighlighter::CodeSyntaxHighlighter(QTextDocument *parent)
    : QSyntaxHighlighter(parent)
{
    rebuildRules();
}

void CodeSyntaxHighlighter::configure(const QString &language, bool darkMode)
{
    if (m_language == language && m_darkMode == darkMode) {
        return;
    }
    m_language = language;
    m_darkMode = darkMode;
    rebuildRules();
    rehighlight();
}

void CodeSyntaxHighlighter::rebuildRules()
{
    m_rules.clear();
    m_supportsBlockComment = false;

    if (m_language == QStringLiteral("Plain Text")) {
        return;
    }

    // Theme-harmonized syntax colors (Qwarks Light & Dark palettes)
    QTextCharFormat kwFmt;
    kwFmt.setForeground(QColor(m_darkMode ? "#60A5FA" : "#0066CC"));
    kwFmt.setFontWeight(QFont::DemiBold);

    QTextCharFormat typeFmt;
    typeFmt.setForeground(QColor(m_darkMode ? "#38BDF8" : "#0284C7"));

    QTextCharFormat strFmt;
    strFmt.setForeground(QColor(m_darkMode ? "#34D399" : "#15803D"));

    QTextCharFormat numFmt;
    numFmt.setForeground(QColor(m_darkMode ? "#FBBF24" : "#B45309"));

    QTextCharFormat fnFmt;
    fnFmt.setForeground(QColor(m_darkMode ? "#C084FC" : "#7C3AED"));

    QTextCharFormat preFmt;
    preFmt.setForeground(QColor(m_darkMode ? "#F472B6" : "#BE185D"));

    m_commentFormat = QTextCharFormat();
    m_commentFormat.setForeground(QColor(m_darkMode ? "#6B7C99" : "#7A869A"));
    m_commentFormat.setFontItalic(true);

    auto addKeywords = [&](const QStringList &words, const QTextCharFormat &fmt) {
        if (words.isEmpty()) return;
        const QString rx = QStringLiteral("\\b(") + words.join(QLatin1Char('|')) + QStringLiteral(")\\b");
        m_rules.append({ QRegularExpression(rx), fmt });
    };

    if (m_language == QStringLiteral("C++")) {
        addKeywords({
            "alignas", "alignof", "auto", "bool", "break", "case", "catch", "char", "char16_t", "char32_t",
            "class", "const", "constexpr", "continue", "default", "delete", "do", "double", "else", "enum",
            "explicit", "extern", "false", "float", "for", "friend", "goto", "if", "inline", "int", "long",
            "mutable", "namespace", "new", "noexcept", "nullptr", "operator", "override", "private", "protected",
            "public", "return", "short", "signed", "sizeof", "static", "struct", "switch", "template", "this",
            "throw", "true", "try", "typedef", "typename", "union", "unsigned", "using", "virtual", "void",
            "volatile", "while", "signals", "slots", "emit"
        }, kwFmt);
        m_rules.append({ QRegularExpression(QStringLiteral("\\bQ[A-Z][A-Za-z0-9_]*\\b")), typeFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("^\\s*#[a-zA-Z_]+.*$")), preFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\b[0-9]+(\\.[0-9]+)?[fFuUlL]*\\b")), numFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\"([^\"\\\\]|\\\\.)*\"")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("'([^'\\\\]|\\\\.)*'")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("//[^\n]*")), m_commentFormat });
        m_supportsBlockComment = true;
        m_blockCommentStart = QRegularExpression(QStringLiteral("/\\*"));
        m_blockCommentEnd = QRegularExpression(QStringLiteral("\\*/"));
    } else if (m_language == QStringLiteral("QML") || m_language == QStringLiteral("JavaScript")) {
        addKeywords({
            "import", "property", "readonly", "required", "signal", "function", "var", "let", "const",
            "if", "else", "for", "while", "switch", "case", "default", "break", "continue", "return",
            "true", "false", "null", "undefined", "typeof", "new", "this", "id", "alias", "component",
            "async", "await", "try", "catch", "throw", "export", "from", "class", "extends"
        }, kwFmt);
        m_rules.append({ QRegularExpression(QStringLiteral("\\b[A-Z][A-Za-z0-9_]*\\b")), typeFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\b(on[A-Z][A-Za-z0-9_]*)\\b")), fnFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\b[0-9]+(\\.[0-9]+)?\\b")), numFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\"([^\"\\\\]|\\\\.)*\"")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("'([^'\\\\]|\\\\.)*'")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("//[^\n]*")), m_commentFormat });
        m_supportsBlockComment = true;
        m_blockCommentStart = QRegularExpression(QStringLiteral("/\\*"));
        m_blockCommentEnd = QRegularExpression(QStringLiteral("\\*/"));
    } else if (m_language == QStringLiteral("Python")) {
        addKeywords({
            "and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del",
            "elif", "else", "except", "False", "finally", "for", "from", "global", "if", "import",
            "in", "is", "lambda", "None", "nonlocal", "not", "or", "pass", "raise", "return",
            "True", "try", "while", "with", "yield"
        }, kwFmt);
        m_rules.append({ QRegularExpression(QStringLiteral("@[A-Za-z_][A-Za-z0-9_.]*")), preFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\b[0-9]+(\\.[0-9]+)?\\b")), numFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\"([^\"\\\\]|\\\\.)*\"")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("'([^'\\\\]|\\\\.)*'")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("#[^\n]*")), m_commentFormat });
    } else if (m_language == QStringLiteral("Shell")) {
        addKeywords({
            "if", "then", "else", "elif", "fi", "for", "while", "do", "done", "case", "esac",
            "in", "function", "return", "export", "local", "readonly", "set", "unset", "exec",
            "exit", "source", "echo", "printf", "true", "false"
        }, kwFmt);
        m_rules.append({ QRegularExpression(QStringLiteral("\\$[A-Za-z_][A-Za-z0-9_]*|\\$\\{[^}]+\\}")), typeFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\"([^\"\\\\]|\\\\.)*\"")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("'[^']*'")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("#[^\n]*")), m_commentFormat });
    } else if (m_language == QStringLiteral("JSON")) {
        m_rules.append({ QRegularExpression(QStringLiteral("\"([^\"\\\\]|\\\\.)*\"(?=\\s*:)")), kwFmt });
        m_rules.append({ QRegularExpression(QStringLiteral(":\\s*\"([^\"\\\\]|\\\\.)*\"")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\b(true|false|null)\\b")), preFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\b-?[0-9]+(\\.[0-9]+)?\\b")), numFmt });
    } else if (m_language == QStringLiteral("Config")) {
        m_rules.append({ QRegularExpression(QStringLiteral("^\\s*\\[[^\\]]+\\]")), preFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("^\\s*[A-Za-z0-9_.-]+(?=\\s*=)")), kwFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\"([^\"\\\\]|\\\\.)*\"")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\b(true|false|yes|no)\\b"), QRegularExpression::CaseInsensitiveOption), numFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("(#|;)[^\n]*")), m_commentFormat });
    } else if (m_language == QStringLiteral("CMake")) {
        m_rules.append({ QRegularExpression(QStringLiteral("\\b[a-z_][a-z0-9_]*(?=\\s*\\()")), kwFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\$\\{[^}]+\\}")), typeFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\"([^\"\\\\]|\\\\.)*\"")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("#[^\n]*")), m_commentFormat });
    } else if (m_language == QStringLiteral("Markdown")) {
        QTextCharFormat headingFmt = kwFmt;
        headingFmt.setFontWeight(QFont::Bold);
        m_rules.append({ QRegularExpression(QStringLiteral("^#{1,6}\\s+.*$")), headingFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("`[^`]+`")), strFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\*\\*[^*]+\\*\\*")), preFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("\\[[^\\]]+\\]\\([^)]+\\)")), typeFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("^\\s*[-*+]\\s+")), numFmt });
        m_rules.append({ QRegularExpression(QStringLiteral("^\\s*>.*$")), m_commentFormat });
    }
}

void CodeSyntaxHighlighter::highlightBlock(const QString &text)
{
    for (const Rule &rule : m_rules) {
        auto it = rule.pattern.globalMatch(text);
        while (it.hasNext()) {
            const auto m = it.next();
            setFormat(m.capturedStart(), m.capturedLength(), rule.format);
        }
    }

    if (!m_supportsBlockComment) {
        return;
    }

    setCurrentBlockState(0);
    int startIndex = 0;
    if (previousBlockState() != 1) {
        const auto m = m_blockCommentStart.match(text);
        startIndex = m.hasMatch() ? m.capturedStart() : -1;
    }

    while (startIndex >= 0) {
        const auto endMatch = m_blockCommentEnd.match(text, startIndex + 2);
        const int endIndex = endMatch.hasMatch() ? endMatch.capturedStart() : -1;
        int commentLength = 0;
        if (endIndex == -1) {
            setCurrentBlockState(1);
            commentLength = text.length() - startIndex;
        } else {
            commentLength = endIndex - startIndex + endMatch.capturedLength();
        }
        setFormat(startIndex, commentLength, m_commentFormat);
        const auto nextStart = m_blockCommentStart.match(text, startIndex + commentLength);
        startIndex = nextStart.hasMatch() ? nextStart.capturedStart() : -1;
    }
}
