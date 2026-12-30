#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>
#include <cstdint>

class CalcEngine : public QObject
{
    Q_OBJECT

    Q_PROPERTY(QString mode READ mode WRITE setMode NOTIFY modeChanged)
    Q_PROPERTY(QString expression READ expression NOTIFY displayChanged)
    Q_PROPERTY(QString displayText READ displayText NOTIFY displayChanged)
    Q_PROPERTY(QString livePreview READ livePreview NOTIFY displayChanged)
    Q_PROPERTY(bool hasError READ hasError NOTIFY displayChanged)
    Q_PROPERTY(bool angleDegrees READ angleDegrees WRITE setAngleDegrees NOTIFY settingsChanged)
    Q_PROPERTY(bool hasMemory READ hasMemory NOTIFY memoryChanged)
    Q_PROPERTY(QString memoryText READ memoryText NOTIFY memoryChanged)
    Q_PROPERTY(QVariantList history READ history NOTIFY historyChanged)

    // Programmer mode properties (64-bit integer)
    Q_PROPERTY(int progBase READ progBase WRITE setProgBase NOTIFY progChanged)
    Q_PROPERTY(QString hexValue READ hexValue NOTIFY progChanged)
    Q_PROPERTY(QString decValue READ decValue NOTIFY progChanged)
    Q_PROPERTY(QString octValue READ octValue NOTIFY progChanged)
    Q_PROPERTY(QString binValue READ binValue NOTIFY progChanged)
    Q_PROPERTY(QString progExpr READ progExpr NOTIFY progChanged)

public:
    explicit CalcEngine(QObject *parent = nullptr);

    QString mode() const { return m_mode; }
    void setMode(const QString &mode);

    QString expression() const { return m_expression; }
    QString displayText() const { return m_displayText; }
    QString livePreview() const { return m_livePreview; }
    bool hasError() const { return m_hasError; }

    bool angleDegrees() const { return m_angleDegrees; }
    void setAngleDegrees(bool deg);

    bool hasMemory() const { return m_hasMemory; }
    QString memoryText() const;
    QVariantList history() const { return m_history; }

    int progBase() const { return m_progBase; }
    void setProgBase(int base);
    QString hexValue() const;
    QString decValue() const;
    QString octValue() const;
    QString binValue() const;
    QString progExpr() const { return m_progExpr; }

    // Standard & Scientific inputs
    Q_INVOKABLE void inputToken(const QString &token);
    Q_INVOKABLE void inputFunction(const QString &funcName);
    Q_INVOKABLE void toggleSign();
    Q_INVOKABLE void backspace();
    Q_INVOKABLE void clearAll();
    Q_INVOKABLE void clearEntry();
    Q_INVOKABLE void evaluate();

    // Memory operations
    Q_INVOKABLE void memoryClear();
    Q_INVOKABLE void memoryRecall();
    Q_INVOKABLE void memoryAdd();
    Q_INVOKABLE void memorySubtract();

    // Programmer mode inputs
    Q_INVOKABLE void progInputDigit(const QString &digit);
    Q_INVOKABLE void progOperator(const QString &op);
    Q_INVOKABLE void progBitwiseNot();
    Q_INVOKABLE void progToggleSign();
    Q_INVOKABLE void progBackspace();
    Q_INVOKABLE void progClear();
    Q_INVOKABLE void progEvaluate();

    // History & Clipboard
    Q_INVOKABLE void recallHistory(int index);
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE void copyResult();

signals:
    void modeChanged();
    void displayChanged();
    void settingsChanged();
    void memoryChanged();
    void historyChanged();
    void progChanged();
    void statusToast(const QString &message);

private:
    bool tryEvaluateExpression(const QString &expr, double &outValue, QString &outError) const;
    void updateLivePreview();
    static QString formatNumber(double value);
    static QString formatBinaryGrouped(qint64 value);
    void pushHistory(const QString &expr, const QString &result);

    QString m_mode = QStringLiteral("standard"); // "standard" | "scientific" | "programmer"
    QString m_expression;
    QString m_displayText = QStringLiteral("0");
    QString m_livePreview;
    bool m_hasError = false;
    bool m_justEvaluated = false;
    bool m_angleDegrees = true;

    double m_memoryValue = 0.0;
    bool m_hasMemory = false;

    QVariantList m_history;

    // Programmer mode state
    int m_progBase = 10; // 16, 10, 8, 2
    qint64 m_progCurrent = 0;
    qint64 m_progAcc = 0;
    QString m_progPendingOp;
    QString m_progExpr;
    bool m_progEntering = false;
};
