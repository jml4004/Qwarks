#include "ThemeIconProvider.h"

#include <QColor>
#include <QFileInfo>
#include <QFont>
#include <QHashFunctions>
#include <QIcon>
#include <QPainter>
#include <QPainterPath>

ThemeIconProvider::ThemeIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap ThemeIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    const int width = requestedSize.width() > 0 ? requestedSize.width() : 48;
    const int height = requestedSize.height() > 0 ? requestedSize.height() : 48;
    const QSize targetSize(width, height);

    if (size) {
        *size = targetSize;
    }

    QIcon icon;
    if (QFileInfo::exists(id)) {
        icon = QIcon(id);
    } else if (!id.isEmpty()) {
        icon = QIcon::fromTheme(id);
    }

    if (!icon.isNull()) {
        const QPixmap px = icon.pixmap(targetSize);
        if (!px.isNull()) {
            return px;
        }
    }

    // Crisp Deepin-style rounded fallback badge when no theme icon is installed
    QPixmap fallback(targetSize);
    fallback.fill(Qt::transparent);

    QPainter painter(&fallback);
    painter.setRenderHint(QPainter::Antialiasing, true);

    const uint hash = qHash(id);
    static const QColor palette[] = {
        QColor("#0081FF"),
        QColor("#26A69A"),
        QColor("#5C6BC0"),
        QColor("#EC407A"),
        QColor("#FF8F00"),
        QColor("#43A047"),
    };
    const QColor base = palette[hash % (sizeof(palette) / sizeof(palette[0]))];

    QLinearGradient grad(0, 0, width, height);
    grad.setColorAt(0.0, base.lighter(118));
    grad.setColorAt(1.0, base.darker(110));

    QPainterPath path;
    path.addRoundedRect(QRectF(2, 2, width - 4, height - 4), width * 0.24, height * 0.24);
    painter.fillPath(path, grad);

    painter.setPen(Qt::white);
    QFont font(QStringLiteral("Inter"));
    font.setPixelSize(qMax(14, int(height * 0.44)));
    font.setWeight(QFont::DemiBold);
    painter.setFont(font);

    const QString letter = id.isEmpty() ? QStringLiteral("A") : id.left(1).toUpper();
    painter.drawText(fallback.rect(), Qt::AlignCenter, letter);

    return fallback;
}
