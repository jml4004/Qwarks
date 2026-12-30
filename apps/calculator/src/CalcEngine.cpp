#include "CalcEngine.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QVariantMap>
#include <QtMath>
#include <cmath>
#include <limits>

namespace {

constexpr double kPi = 3.14159265358979323846;
constexpr double kE  = 2.71828182845904523536;

// Clean recursive-descent parser for standard & scientific math expressions
class ExprParser
{
public:
    ExprParser(const QString &src, bool degrees)
        : m_src(src)
        , m_degrees(degrees)
    {
    }

    bool parse(double &result, QString &error)
    {
        m_pos = 0;
        m_error.clear();
        skipSpaces();
        if (m_pos >= m_src.size()) {
            result = 0.0;
            return true;
        }
        result = parseAddSub();
        skipSpaces();
        if (!m_error.isEmpty()) {
            error = m_error;
            return false;
        }
        if (m_pos < m_src.size()) {
            error = QStringLiteral("Syntax error");
            return false;
        }
        if (std::isnan(result) || std::isinf(result)) {
            error = QStringLiteral("Math error");
            return false;
        }
        return true;
    }

private:
    void skipSpaces()
    {
        while (m_pos < m_src.size() && m_src.at(m_pos).isSpace()) {
            ++m_pos;
        }
    }

    QChar peek() const
    {
        return (m_pos < m_src.size()) ? m_src.at(m_pos) : QChar();
    }

    bool consume(QChar ch)
    {
        skipSpaces();
        if (peek() == ch) {
            ++m_pos;
            return true;
        }
        return false;
    }

    double parseAddSub()
    {
        double lhs = parseMulDiv();
        while (m_error.isEmpty()) {
            skipSpaces();
            const QChar c = peek();
            if (c == QLatin1Char('+')) {
                ++m_pos;
                lhs += parseMulDiv();
            } else if (c == QLatin1Char('-') || c == QChar(0x2212)) {
                ++m_pos;
                lhs -= parseMulDiv();
            } else {
                break;
            }
        }
        return lhs;
    }

    double parseMulDiv()
    {
        double lhs = parsePower();
        while (m_error.isEmpty()) {
            skipSpaces();
            const QChar c = peek();
            if (c == QLatin1Char('*') || c == QChar(0x00D7)) {
                ++m_pos;
                lhs *= parsePower();
            } else if (c == QLatin1Char('/') || c == QChar(0x00F7)) {
                ++m_pos;
                const double rhs = parsePower();
                if (rhs == 0.0) {
                    m_error = QStringLiteral("Cannot divide by zero");
                    return 0.0;
                }
                lhs /= rhs;
            } else if (c == QLatin1Char('(') || c == QChar(0x03C0) || c.isLetter()) {
                // Implicit multiplication e.g. 2(3+4), 3π, 2sin(30)
                lhs *= parsePower();
            } else {
                break;
            }
        }
        return lhs;
    }

    double parsePower()
    {
        double base = parseUnary();
        skipSpaces();
        if (peek() == QLatin1Char('^')) {
            ++m_pos;
            const double expVal = parsePower(); // right-associative
            base = std::pow(base, expVal);
        }
        return base;
    }

    double parseUnary()
    {
        skipSpaces();
        const QChar c = peek();
        if (c == QLatin1Char('+')) {
            ++m_pos;
            return parseUnary();
        }
        if (c == QLatin1Char('-') || c == QChar(0x2212)) {
            ++m_pos;
            return -parseUnary();
        }
        return parsePostfix();
    }

    double parsePostfix()
    {
        double val = parsePrimary();
        while (m_error.isEmpty()) {
            skipSpaces();
            const QChar c = peek();
            if (c == QLatin1Char('%')) {
                ++m_pos;
                val /= 100.0;
            } else if (c == QLatin1Char('!')) {
                ++m_pos;
                if (val < 0.0 || val > 170.0 || std::floor(val) != val) {
                    m_error = QStringLiteral("Invalid factorial");
                    return 0.0;
                }
                double f = 1.0;
                for (int i = 2; i <= static_cast<int>(val); ++i) {
                    f *= i;
                }
                val = f;
            } else if (c == QChar(0x00B2)) { // ²
                ++m_pos;
                val = val * val;
            } else if (c == QChar(0x00B3)) { // ³
                ++m_pos;
                val = val * val * val;
            } else {
                break;
            }
        }
        return val;
    }

    double parsePrimary()
    {
        skipSpaces();
        if (m_pos >= m_src.size()) {
            m_error = QStringLiteral("Incomplete expression");
            return 0.0;
        }

        const QChar c = peek();

        // Parenthesized expression
        if (c == QLatin1Char('(')) {
            ++m_pos;
            const double val = parseAddSub();
            skipSpaces();
            if (peek() == QLatin1Char(')')) {
                ++m_pos;
            }
            return val;
        }

        // Square root symbol √
        if (c == QChar(0x221A)) {
            ++m_pos;
            const double inner = parseUnary();
            if (inner < 0.0) {
                m_error = QStringLiteral("Domain error");
                return 0.0;
            }
            return std::sqrt(inner);
        }

        // Pi symbol π
        if (c == QChar(0x03C0)) {
            ++m_pos;
            return kPi;
        }

        // Number literal
        if (c.isDigit() || c == QLatin1Char('.')) {
            const int start = m_pos;
            bool seenDot = false;
            while (m_pos < m_src.size()) {
                const QChar ch = m_src.at(m_pos);
                if (ch.isDigit()) {
                    ++m_pos;
                } else if (ch == QLatin1Char('.') && !seenDot) {
                    seenDot = true;
                    ++m_pos;
                } else {
                    break;
                }
            }
            // Optional scientific exponent e.g. 1.5e-4
            if (m_pos < m_src.size() && (m_src.at(m_pos) == QLatin1Char('e') || m_src.at(m_pos) == QLatin1Char('E'))) {
                int expPos = m_pos + 1;
                if (expPos < m_src.size() && (m_src.at(expPos) == QLatin1Char('+') || m_src.at(expPos) == QLatin1Char('-'))) {
                    ++expPos;
                }
                if (expPos < m_src.size() && m_src.at(expPos).isDigit()) {
                    m_pos = expPos;
                    while (m_pos < m_src.size() && m_src.at(m_pos).isDigit()) {
                        ++m_pos;
                    }
                }
            }
            bool ok = false;
            const double num = m_src.mid(start, m_pos - start).toDouble(&ok);
            if (!ok) {
                m_error = QStringLiteral("Invalid number");
                return 0.0;
            }
            return num;
        }

        // Named constants & functions
        if (c.isLetter()) {
            const int start = m_pos;
            while (m_pos < m_src.size() && m_src.at(m_pos).isLetter()) {
                ++m_pos;
            }
            const QString ident = m_src.mid(start, m_pos - start).toLower();
            if (ident == QStringLiteral("pi")) return kPi;
            if (ident == QStringLiteral("e")) return kE;

            skipSpaces();
            double arg = 0.0;
            if (consume(QLatin1Char('('))) {
                arg = parseAddSub();
                skipSpaces();
                if (peek() == QLatin1Char(')')) {
                    ++m_pos;
                }
            } else {
                arg = parseUnary();
            }

            if (!m_error.isEmpty()) return 0.0;

            const double rad = m_degrees ? (arg * kPi / 180.0) : arg;
            if (ident == QStringLiteral("sin")) {
                const double r = std::sin(rad);
                return (std::fabs(r) < 1e-15) ? 0.0 : r;
            }
            if (ident == QStringLiteral("cos")) {
                const double r = std::cos(rad);
                return (std::fabs(r) < 1e-15) ? 0.0 : r;
            }
            if (ident == QStringLiteral("tan")) {
                if (std::fabs(std::cos(rad)) < 1e-15) {
                    m_error = QStringLiteral("Undefined");
                    return 0.0;
                }
                const double r = std::tan(rad);
                return (std::fabs(r) < 1e-15) ? 0.0 : r;
            }
            if (ident == QStringLiteral("asin")) {
                if (arg < -1.0 || arg > 1.0) { m_error = QStringLiteral("Domain error"); return 0.0; }
                const double r = std::asin(arg);
                return m_degrees ? (r * 180.0 / kPi) : r;
            }
            if (ident == QStringLiteral("acos")) {
                if (arg < -1.0 || arg > 1.0) { m_error = QStringLiteral("Domain error"); return 0.0; }
                const double r = std::acos(arg);
                return m_degrees ? (r * 180.0 / kPi) : r;
            }
            if (ident == QStringLiteral("atan")) {
                const double r = std::atan(arg);
                return m_degrees ? (r * 180.0 / kPi) : r;
            }
            if (ident == QStringLiteral("ln")) {
                if (arg <= 0.0) { m_error = QStringLiteral("Domain error"); return 0.0; }
                return std::log(arg);
            }
            if (ident == QStringLiteral("log")) {
                if (arg <= 0.0) { m_error = QStringLiteral("Domain error"); return 0.0; }
                return std::log10(arg);
            }
            if (ident == QStringLiteral("sqrt")) {
                if (arg < 0.0) { m_error = QStringLiteral("Domain error"); return 0.0; }
                return std::sqrt(arg);
            }
            if (ident == QStringLiteral("abs")) {
                return std::fabs(arg);
            }
            if (ident == QStringLiteral("exp")) {
                return std::exp(arg);
            }

            m_error = QStringLiteral("Unknown function");
            return 0.0;
        }

        m_error = QStringLiteral("Syntax error");
        return 0.0;
    }

    QString m_src;
    bool m_degrees = true;
    int m_pos = 0;
    QString m_error;
};

bool isOperatorChar(QChar ch)
{
    return ch == QLatin1Char('+') || ch == QLatin1Char('-') || ch == QChar(0x2212)
        || ch == QLatin1Char('*') || ch == QChar(0x00D7)
        || ch == QLatin1Char('/') || ch == QChar(0x00F7)
        || ch == QLatin1Char('^');
}

} // namespace

CalcEngine::CalcEngine(QObject *parent)
    : QObject(parent)
{
}

void CalcEngine::setMode(const QString &mode)
{
    if (m_mode == mode) {
        return;
    }
    m_mode = mode;
    emit modeChanged();
}

void CalcEngine::setAngleDegrees(bool deg)
{
    if (m_angleDegrees == deg) {
        return;
    }
    m_angleDegrees = deg;
    emit settingsChanged();
    updateLivePreview();
}

QString CalcEngine::memoryText() const
{
    return formatNumber(m_memoryValue);
}

void CalcEngine::setProgBase(int base)
{
    if (base != 16 && base != 10 && base != 8 && base != 2) {
        return;
    }
    if (m_progBase == base) {
        return;
    }
    m_progBase = base;
    emit progChanged();
}

QString CalcEngine::hexValue() const
{
    return QString::number(static_cast<quint64>(m_progCurrent), 16).toUpper();
}

QString CalcEngine::decValue() const
{
    return QString::number(m_progCurrent, 10);
}

QString CalcEngine::octValue() const
{
    return QString::number(static_cast<quint64>(m_progCurrent), 8);
}

QString CalcEngine::binValue() const
{
    return formatBinaryGrouped(m_progCurrent);
}

void CalcEngine::inputToken(const QString &rawToken)
{
    QString token = rawToken;
    if (token == QStringLiteral("*")) token = QStringLiteral("×");
    else if (token == QStringLiteral("/")) token = QStringLiteral("÷");
    else if (token == QStringLiteral("-")) token = QStringLiteral("−");

    if (m_hasError) {
        m_hasError = false;
        m_expression.clear();
        m_displayText = QStringLiteral("0");
    }

    const bool tokenIsOp = (token.size() == 1 && isOperatorChar(token.at(0)));

    if (m_justEvaluated) {
        m_justEvaluated = false;
        if (tokenIsOp || token == QStringLiteral("%") || token == QStringLiteral("²") || token == QStringLiteral("!")) {
            // Continue calculation from previous result
            m_expression = m_displayText;
        } else {
            // Start fresh expression
            m_expression.clear();
        }
    }

    if (token == QStringLiteral(".")) {
        // Prevent double decimal points in current number segment
        int i = m_expression.size() - 1;
        while (i >= 0 && (m_expression.at(i).isDigit() || m_expression.at(i) == QLatin1Char('.'))) {
            if (m_expression.at(i) == QLatin1Char('.')) {
                return;
            }
            --i;
        }
        if (m_expression.isEmpty() || !m_expression.back().isDigit()) {
            m_expression += QStringLiteral("0.");
        } else {
            m_expression += QLatin1Char('.');
        }
    } else if (tokenIsOp) {
        if (m_expression.isEmpty()) {
            if (token == QStringLiteral("−")) {
                m_expression = QStringLiteral("−");
            } else {
                m_expression = QStringLiteral("0") + token;
            }
        } else if (isOperatorChar(m_expression.back())) {
            m_expression.chop(1);
            m_expression += token;
        } else {
            m_expression += token;
        }
    } else {
        // Digit, parenthesis, constant, or postfix
        if (m_expression == QStringLiteral("0") && token.size() == 1 && token.at(0).isDigit()) {
            m_expression = token;
        } else {
            m_expression += token;
        }
    }

    m_displayText = m_expression.isEmpty() ? QStringLiteral("0") : m_expression;
    updateLivePreview();
    emit displayChanged();
}

void CalcEngine::inputFunction(const QString &funcName)
{
    if (m_hasError) {
        clearAll();
    }

    if (funcName == QStringLiteral("inv")) {
        if (m_justEvaluated) {
            m_expression = QStringLiteral("1÷(") + m_displayText + QStringLiteral(")");
            m_justEvaluated = false;
        } else if (!m_expression.isEmpty()) {
            m_expression = QStringLiteral("1÷(") + m_expression + QStringLiteral(")");
        } else {
            m_expression = QStringLiteral("1÷(");
        }
    } else if (funcName == QStringLiteral("sq")) {
        inputToken(QStringLiteral("²"));
        return;
    } else if (funcName == QStringLiteral("pow10")) {
        if (m_justEvaluated) {
            m_expression = QStringLiteral("10^(") + m_displayText + QStringLiteral(")");
            m_justEvaluated = false;
        } else {
            m_expression += QStringLiteral("10^(");
        }
    } else if (funcName == QStringLiteral("fact")) {
        inputToken(QStringLiteral("!"));
        return;
    } else {
        // sin, cos, tan, asin, acos, atan, ln, log, sqrt, abs, exp
        if (m_justEvaluated) {
            m_expression = funcName + QStringLiteral("(") + m_displayText + QStringLiteral(")");
            m_justEvaluated = false;
        } else {
            m_expression += funcName + QStringLiteral("(");
        }
    }

    m_displayText = m_expression.isEmpty() ? QStringLiteral("0") : m_expression;
    updateLivePreview();
    emit displayChanged();
}

void CalcEngine::toggleSign()
{
    if (m_hasError) {
        clearAll();
        return;
    }

    if (m_justEvaluated) {
        m_justEvaluated = false;
        m_expression = m_displayText;
    }

    if (m_expression.isEmpty() || m_expression == QStringLiteral("0")) {
        return;
    }

    if (m_expression.startsWith(QStringLiteral("−")) || m_expression.startsWith(QLatin1Char('-'))) {
        m_expression.remove(0, 1);
    } else {
        m_expression.prepend(QStringLiteral("−"));
    }

    m_displayText = m_expression;
    updateLivePreview();
    emit displayChanged();
}

void CalcEngine::backspace()
{
    if (m_hasError || m_justEvaluated) {
        clearAll();
        return;
    }
    if (!m_expression.isEmpty()) {
        m_expression.chop(1);
    }
    m_displayText = m_expression.isEmpty() ? QStringLiteral("0") : m_expression;
    updateLivePreview();
    emit displayChanged();
}

void CalcEngine::clearAll()
{
    m_expression.clear();
    m_displayText = QStringLiteral("0");
    m_livePreview.clear();
    m_hasError = false;
    m_justEvaluated = false;
    emit displayChanged();
}

void CalcEngine::clearEntry()
{
    clearAll();
}

void CalcEngine::evaluate()
{
    if (m_expression.isEmpty()) {
        return;
    }

    // Auto-close any open parentheses for user friendliness
    QString balanced = m_expression;
    int openParens = balanced.count(QLatin1Char('(')) - balanced.count(QLatin1Char(')'));
    while (openParens > 0) {
        balanced += QLatin1Char(')');
        --openParens;
    }

    double val = 0.0;
    QString err;
    if (!tryEvaluateExpression(balanced, val, err)) {
        m_hasError = true;
        m_displayText = err;
        m_livePreview.clear();
        m_justEvaluated = false;
        emit displayChanged();
        return;
    }

    const QString formatted = formatNumber(val);
    pushHistory(balanced, formatted);

    m_expression = balanced + QStringLiteral(" =");
    m_displayText = formatted;
    m_livePreview.clear();
    m_hasError = false;
    m_justEvaluated = true;
    emit displayChanged();
}

void CalcEngine::memoryClear()
{
    m_memoryValue = 0.0;
    m_hasMemory = false;
    emit memoryChanged();
    emit statusToast(QStringLiteral("Memory cleared"));
}

void CalcEngine::memoryRecall()
{
    if (!m_hasMemory) {
        return;
    }
    inputToken(formatNumber(m_memoryValue));
}

void CalcEngine::memoryAdd()
{
    double val = 0.0;
    QString err;
    const QString src = m_justEvaluated ? m_displayText : m_expression;
    if (src.isEmpty() || !tryEvaluateExpression(src, val, err)) {
        return;
    }
    m_memoryValue += val;
    m_hasMemory = true;
    emit memoryChanged();
    emit statusToast(QStringLiteral("Memory: %1").arg(formatNumber(m_memoryValue)));
}

void CalcEngine::memorySubtract()
{
    double val = 0.0;
    QString err;
    const QString src = m_justEvaluated ? m_displayText : m_expression;
    if (src.isEmpty() || !tryEvaluateExpression(src, val, err)) {
        return;
    }
    m_memoryValue -= val;
    m_hasMemory = true;
    emit memoryChanged();
    emit statusToast(QStringLiteral("Memory: %1").arg(formatNumber(m_memoryValue)));
}

void CalcEngine::progInputDigit(const QString &digit)
{
    bool ok = false;
    const int d = digit.toInt(&ok, m_progBase);
    if (!ok || d < 0 || d >= m_progBase) {
        return;
    }

    if (!m_progEntering) {
        m_progCurrent = 0;
        m_progEntering = true;
    }

    const qint64 next = m_progCurrent * m_progBase + d;
    m_progCurrent = next;
    emit progChanged();
}

void CalcEngine::progOperator(const QString &op)
{
    if (!m_progPendingOp.isEmpty() && m_progEntering) {
        progEvaluate();
    }
    m_progAcc = m_progCurrent;
    m_progPendingOp = op;
    m_progEntering = false;

    const QString lhsStr = (m_progBase == 16) ? hexValue()
                         : (m_progBase == 8) ? octValue()
                         : (m_progBase == 2) ? binValue() : decValue();
    m_progExpr = lhsStr + QStringLiteral(" ") + op;
    emit progChanged();
}

void CalcEngine::progBitwiseNot()
{
    m_progCurrent = ~m_progCurrent;
    m_progEntering = false;
    emit progChanged();
}

void CalcEngine::progToggleSign()
{
    m_progCurrent = -m_progCurrent;
    emit progChanged();
}

void CalcEngine::progBackspace()
{
    m_progCurrent /= m_progBase;
    emit progChanged();
}

void CalcEngine::progClear()
{
    m_progCurrent = 0;
    m_progAcc = 0;
    m_progPendingOp.clear();
    m_progExpr.clear();
    m_progEntering = false;
    emit progChanged();
}

void CalcEngine::progEvaluate()
{
    if (m_progPendingOp.isEmpty()) {
        return;
    }

    const qint64 rhs = m_progCurrent;
    qint64 res = m_progCurrent;

    if (m_progPendingOp == QStringLiteral("+")) res = m_progAcc + rhs;
    else if (m_progPendingOp == QStringLiteral("−")) res = m_progAcc - rhs;
    else if (m_progPendingOp == QStringLiteral("×")) res = m_progAcc * rhs;
    else if (m_progPendingOp == QStringLiteral("÷")) res = (rhs != 0) ? (m_progAcc / rhs) : 0;
    else if (m_progPendingOp == QStringLiteral("MOD")) res = (rhs != 0) ? (m_progAcc % rhs) : 0;
    else if (m_progPendingOp == QStringLiteral("AND")) res = m_progAcc & rhs;
    else if (m_progPendingOp == QStringLiteral("OR")) res = m_progAcc | rhs;
    else if (m_progPendingOp == QStringLiteral("XOR")) res = m_progAcc ^ rhs;
    else if (m_progPendingOp == QStringLiteral("<<")) res = m_progAcc << qBound(qint64(0), rhs, qint64(63));
    else if (m_progPendingOp == QStringLiteral(">>")) res = m_progAcc >> qBound(qint64(0), rhs, qint64(63));

    const QString rhsStr = (m_progBase == 16) ? hexValue()
                         : (m_progBase == 8) ? octValue()
                         : (m_progBase == 2) ? binValue() : decValue();
    const QString fullExpr = m_progExpr + QStringLiteral(" ") + rhsStr;

    m_progCurrent = res;
    m_progPendingOp.clear();
    m_progExpr = fullExpr + QStringLiteral(" =");
    m_progEntering = false;

    const QString resStr = (m_progBase == 16) ? (QStringLiteral("0x") + hexValue())
                         : (m_progBase == 8) ? (QStringLiteral("0o") + octValue())
                         : (m_progBase == 2) ? (QStringLiteral("0b") + binValue()) : decValue();
    pushHistory(fullExpr, resStr);
    emit progChanged();
}

void CalcEngine::recallHistory(int index)
{
    if (index < 0 || index >= m_history.size()) {
        return;
    }
    const QVariantMap item = m_history.at(index).toMap();
    const QString res = item.value(QStringLiteral("result")).toString();

    if (m_mode == QStringLiteral("programmer")) {
        bool ok = false;
        qint64 val = 0;
        if (res.startsWith(QStringLiteral("0x"))) val = res.mid(2).toLongLong(&ok, 16);
        else if (res.startsWith(QStringLiteral("0o"))) val = res.mid(2).toLongLong(&ok, 8);
        else if (res.startsWith(QStringLiteral("0b"))) val = QString(res.mid(2)).remove(QLatin1Char(' ')).toLongLong(&ok, 2);
        else val = res.toLongLong(&ok, 10);
        if (ok) {
            m_progCurrent = val;
            m_progEntering = true;
            emit progChanged();
        }
        return;
    }

    m_expression = res;
    m_displayText = res;
    m_livePreview.clear();
    m_hasError = false;
    m_justEvaluated = true;
    emit displayChanged();
}

void CalcEngine::clearHistory()
{
    if (m_history.isEmpty()) {
        return;
    }
    m_history.clear();
    emit historyChanged();
}

void CalcEngine::copyResult()
{
    QString text;
    if (m_mode == QStringLiteral("programmer")) {
        if (m_progBase == 16) text = hexValue();
        else if (m_progBase == 8) text = octValue();
        else if (m_progBase == 2) text = binValue().remove(QLatin1Char(' '));
        else text = decValue();
    } else {
        text = m_displayText;
    }

    if (auto *cb = QGuiApplication::clipboard()) {
        cb->setText(text);
        emit statusToast(QStringLiteral("Copied '%1'").arg(text));
    }
}

bool CalcEngine::tryEvaluateExpression(const QString &expr, double &outValue, QString &outError) const
{
    ExprParser parser(expr, m_angleDegrees);
    return parser.parse(outValue, outError);
}

void CalcEngine::updateLivePreview()
{
    m_livePreview.clear();
    if (m_expression.isEmpty() || m_justEvaluated) {
        return;
    }

    // Only show preview if expression contains an operator or function
    bool hasOpOrFn = false;
    for (int i = 1; i < m_expression.size(); ++i) {
        const QChar c = m_expression.at(i);
        if (isOperatorChar(c) || c == QLatin1Char('%') || c == QLatin1Char('!') || c == QChar(0x00B2) || c == QLatin1Char('(')) {
            hasOpOrFn = true;
            break;
        }
    }
    if (!hasOpOrFn && !m_expression.startsWith(QChar(0x221A)) && !m_expression.at(0).isLetter()) {
        return;
    }

    QString balanced = m_expression;
    int openParens = balanced.count(QLatin1Char('(')) - balanced.count(QLatin1Char(')'));
    while (openParens > 0) {
        balanced += QLatin1Char(')');
        --openParens;
    }

    double val = 0.0;
    QString err;
    if (tryEvaluateExpression(balanced, val, err)) {
        const QString formatted = formatNumber(val);
        if (formatted != m_expression) {
            m_livePreview = QStringLiteral("= ") + formatted;
        }
    }
}

QString CalcEngine::formatNumber(double value)
{
    if (std::fabs(value) < 1e-14) {
        return QStringLiteral("0");
    }
    QString str = QString::number(value, 'g', 14);
    if (str == QStringLiteral("-0")) {
        return QStringLiteral("0");
    }
    return str;
}

QString CalcEngine::formatBinaryGrouped(qint64 value)
{
    if (value == 0) {
        return QStringLiteral("0");
    }
    QString raw = QString::number(static_cast<quint64>(value), 2);
    QString grouped;
    const int n = raw.size();
    for (int i = 0; i < n; ++i) {
        if (i > 0 && (n - i) % 4 == 0) {
            grouped += QLatin1Char(' ');
        }
        grouped += raw.at(i);
    }
    return grouped;
}

void CalcEngine::pushHistory(const QString &expr, const QString &result)
{
    QVariantMap entry;
    entry[QStringLiteral("expression")] = expr;
    entry[QStringLiteral("result")] = result;
    m_history.prepend(entry);
    while (m_history.size() > 40) {
        m_history.removeLast();
    }
    emit historyChanged();
}
