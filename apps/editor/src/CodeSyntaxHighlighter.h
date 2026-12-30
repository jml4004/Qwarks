#pragma once

#include <QRegularExpression>
#include <QSyntaxHighlighter>
#include <QTextCharFormat>
#include <QVector>

class CodeSyntaxHighlighter : public QSyntaxHighlighter
{
    Q_OBJECT

public:
    explicit CodeSyntaxHighlighter(QTextDocument *parent = nullptr);

    void configure(const QString &language, bool darkMode);

protected:
    void highlightBlock(const QString &text) override;

private:
    struct Rule {
        QRegularExpression pattern;
        QTextCharFormat format;
    };

    void rebuildRules();

    QString m_language = QStringLiteral("Plain Text");
    bool m_darkMode = true;
    QVector<Rule> m_rules;

    bool m_supportsBlockComment = false;
    QRegularExpression m_blockCommentStart;
    QRegularExpression m_blockCommentEnd;
    QTextCharFormat m_commentFormat;
};
