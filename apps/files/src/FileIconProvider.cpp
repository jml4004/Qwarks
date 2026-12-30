#include "FileIconProvider.h"

#include <QColor>
#include <QFont>
#include <QIcon>
#include <QPainter>
#include <QPainterPath>

FileIconProvider::FileIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap FileIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    const int w = requestedSize.width() > 0 ? requestedSize.width() : 48;
    const int h = requestedSize.height() > 0 ? requestedSize.height() : 48;
    const QSize target(w, h);
    if (size) {
        *size = target;
    }

    if (!id.isEmpty()) {
        QIcon icon = QIcon::fromTheme(id);
        if (!icon.isNull()) {
            const QPixmap px = icon.pixmap(target);
            if (!px.isNull()) {
                return px;
            }
        }
    }

    // Crisp Deepin-inspired vector fallback when theme icon isn't installed
    QPixmap px(target);
    px.fill(Qt::transparent);

    QPainter p(&px);
    p.setRenderHint(QPainter::Antialiasing, true);

    const QString lower = id.toLower();
    if (lower.startsWith(QStringLiteral("folder")) || lower == QStringLiteral("user-home") || lower == QStringLiteral("user-desktop")) {
        // Sleek rounded cerulean folder
        const qreal m = w * 0.08;
        QPainterPath tab;
        tab.addRoundedRect(QRectF(m, h * 0.16, w * 0.40, h * 0.24), w * 0.08, w * 0.08);
        p.fillPath(tab, QColor("#006AE0"));

        QLinearGradient grad(0, h * 0.24, 0, h * 0.90);
        grad.setColorAt(0.0, QColor("#45B3FF"));
        grad.setColorAt(1.0, QColor("#007BFF"));

        QPainterPath body;
        body.addRoundedRect(QRectF(m, h * 0.26, w - m * 2, h * 0.62), w * 0.14, w * 0.14);
        p.fillPath(body, grad);

        // Soft glass highlight strip
        p.setPen(QPen(QColor(255, 255, 255, 90), qMax(1.0, w * 0.025)));
        p.drawLine(QPointF(m + w * 0.12, h * 0.30), QPointF(w - m - w * 0.12, h * 0.30));
        return px;
    }

    // Document/file badge color by category
    QColor accent("#3B82F6");
    QString badge = QStringLiteral("FILE");
    if (lower.contains(QStringLiteral("image"))) {
        accent = QColor("#8B5CF6");
        badge = QStringLiteral("IMG");
    } else if (lower.contains(QStringLiteral("video"))) {
        accent = QColor("#EC4899");
        badge = QStringLiteral("VID");
    } else if (lower.contains(QStringLiteral("audio"))) {
        accent = QColor("#14B8A6");
        badge = QStringLiteral("AUD");
    } else if (lower.contains(QStringLiteral("pdf"))) {
        accent = QColor("#EF4444");
        badge = QStringLiteral("PDF");
    } else if (lower.contains(QStringLiteral("archive")) || lower.contains(QStringLiteral("zip")) || lower.contains(QStringLiteral("tar"))) {
        accent = QColor("#F59E0B");
        badge = QStringLiteral("ZIP");
    } else if (lower.contains(QStringLiteral("script")) || lower.contains(QStringLiteral("source")) || lower.contains(QStringLiteral("code")) || lower.contains(QStringLiteral("c++")) || lower.contains(QStringLiteral("python"))) {
        accent = QColor("#10B981");
        badge = QStringLiteral("</>");
    } else if (lower.contains(QStringLiteral("trash"))) {
        accent = QColor("#64748B");
        badge = QStringLiteral("🗑");
    } else if (lower.contains(QStringLiteral("drive"))) {
        accent = QColor("#0EA5E9");
        badge = QStringLiteral("SSD");
    }

    const qreal mx = w * 0.14;
    const qreal my = h * 0.08;
    QPainterPath doc;
    doc.addRoundedRect(QRectF(mx, my, w - mx * 2, h - my * 2), w * 0.14, w * 0.14);

    QLinearGradient docGrad(0, my, 0, h - my);
    docGrad.setColorAt(0.0, accent.lighter(120));
    docGrad.setColorAt(1.0, accent.darker(108));
    p.fillPath(doc, docGrad);

    p.setPen(Qt::white);
    QFont font(QStringLiteral("Inter"));
    font.setPixelSize(qMax(9, int(h * 0.24)));
    font.setWeight(QFont::Bold);
    p.setFont(font);
    p.drawText(QRectF(mx, my, w - mx * 2, h - my * 2), Qt::AlignCenter, badge);
    return px;
}
