#include "ThemeIconProvider.h"

#include <QColor>
#include <QDir>
#include <QFileInfo>
#include <QFont>
#include <QHashFunctions>
#include <QIcon>
#include <QLinearGradient>
#include <QPainter>
#include <QPainterPath>
#include <QPen>
#include <QtMath>

namespace {

bool drawCustomVectorLogo(const QString &rawId, QPainter &p, qreal s)
{
    const QString key = rawId.trimmed().toLower();

    auto fillSquircle = [&](const QColor &c1, const QColor &c2) {
        const qreal m = s * 0.05;
        const qreal w = s - 2 * m;
        QPainterPath bg;
        bg.addRoundedRect(QRectF(m, m, w, w), s * 0.24, s * 0.24);
        QLinearGradient grad(m, m, m + w, m + w);
        grad.setColorAt(0.0, c1);
        grad.setColorAt(1.0, c2);
        p.fillPath(bg, grad);
        p.setPen(QPen(QColor(255, 255, 255, 70), qMax(1.0, s * 0.02)));
        p.drawPath(bg);
    };

    // 1. Files / Folder
    if (key.contains(QLatin1String("file-manager")) || key == QLatin1String("qwarks-files") || key == QLatin1String("folder")) {
        fillSquircle(QColor("#38BDF8"), QColor("#0284C7"));
        p.setPen(Qt::NoPen);
        p.setBrush(QColor(255, 255, 255, 215));
        QPainterPath tab;
        tab.addRoundedRect(QRectF(s * 0.20, s * 0.27, s * 0.26, s * 0.14), s * 0.05, s * 0.05);
        p.fillPath(tab, QColor(255, 255, 255, 195));
        QPainterPath body;
        body.addRoundedRect(QRectF(s * 0.20, s * 0.34, s * 0.60, s * 0.40), s * 0.07, s * 0.07);
        p.fillPath(body, Qt::white);
        return true;
    }

    // 2. Terminal
    if (key.contains(QLatin1String("terminal")) || key == QLatin1String("qwarks-terminal")) {
        fillSquircle(QColor("#334155"), QColor("#0F172A"));
        p.setPen(QPen(QColor("#38BDF8"), s * 0.08, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.setBrush(Qt::NoBrush);
        QPainterPath chev;
        chev.moveTo(s * 0.25, s * 0.36);
        chev.lineTo(s * 0.42, s * 0.50);
        chev.lineTo(s * 0.25, s * 0.64);
        p.drawPath(chev);
        p.setPen(QPen(Qt::white, s * 0.08, Qt::SolidLine, Qt::RoundCap));
        p.drawLine(QPointF(s * 0.50, s * 0.64), QPointF(s * 0.74, s * 0.64));
        return true;
    }

    // 3. Horizon Mail
    if (key.contains(QLatin1String("mail")) || key.contains(QLatin1String("horizon"))) {
        fillSquircle(QColor("#6366F1"), QColor("#0EA5E9"));
        p.setPen(QPen(Qt::white, s * 0.065, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.setBrush(QColor(255, 255, 255, 36));
        QRectF env(s * 0.20, s * 0.29, s * 0.60, s * 0.42);
        p.drawRoundedRect(env, s * 0.06, s * 0.06);
        QPainterPath flap;
        flap.moveTo(env.left() + s * 0.03, env.top() + s * 0.04);
        flap.lineTo(s * 0.50, s * 0.53);
        flap.lineTo(env.right() - s * 0.03, env.top() + s * 0.04);
        p.drawPath(flap);
        return true;
    }

    // 4. Software Center / Store
    if (key.contains(QLatin1String("software")) || key == QLatin1String("qwarks-store")) {
        fillSquircle(QColor("#10B981"), QColor("#047857"));
        p.setPen(QPen(Qt::white, s * 0.065, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.setBrush(Qt::NoBrush);
        p.drawArc(QRectF(s * 0.35, s * 0.20, s * 0.30, s * 0.24), 0, 180 * 16);
        p.setBrush(QColor(255, 255, 255, 235));
        p.setPen(Qt::NoPen);
        p.drawRoundedRect(QRectF(s * 0.24, s * 0.34, s * 0.52, s * 0.44), s * 0.08, s * 0.08);
        p.setPen(QPen(QColor("#059669"), s * 0.07, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.drawLine(QPointF(s * 0.50, s * 0.46), QPointF(s * 0.50, s * 0.66));
        p.drawLine(QPointF(s * 0.40, s * 0.56), QPointF(s * 0.60, s * 0.56));
        return true;
    }

    // 5. Notes / Text Editor
    if (key.contains(QLatin1String("notes")) || key == QLatin1String("qwarks-notes")) {
        fillSquircle(QColor("#FBBF24"), QColor("#D97706"));
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::white);
        p.drawRoundedRect(QRectF(s * 0.24, s * 0.20, s * 0.52, s * 0.60), s * 0.07, s * 0.07);
        p.setPen(QPen(QColor("#D97706"), s * 0.055, Qt::SolidLine, Qt::RoundCap));
        p.drawLine(QPointF(s * 0.34, s * 0.36), QPointF(s * 0.66, s * 0.36));
        p.drawLine(QPointF(s * 0.34, s * 0.50), QPointF(s * 0.66, s * 0.50));
        p.drawLine(QPointF(s * 0.34, s * 0.64), QPointF(s * 0.54, s * 0.64));
        return true;
    }

    if (key.contains(QLatin1String("text-editor")) || key == QLatin1String("qwarks-editor")) {
        fillSquircle(QColor("#8B5CF6"), QColor("#5B21B6"));
        p.setPen(QPen(Qt::white, s * 0.07, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.setBrush(Qt::NoBrush);
        QPainterPath leftB;
        leftB.moveTo(s * 0.36, s * 0.34); leftB.lineTo(s * 0.22, s * 0.50); leftB.lineTo(s * 0.36, s * 0.66);
        p.drawPath(leftB);
        QPainterPath rightB;
        rightB.moveTo(s * 0.64, s * 0.34); rightB.lineTo(s * 0.78, s * 0.50); rightB.lineTo(s * 0.64, s * 0.66);
        p.drawPath(rightB);
        p.drawLine(QPointF(s * 0.54, s * 0.30), QPointF(s * 0.46, s * 0.70));
        return true;
    }

    // 6. Calculator
    if (key.contains(QLatin1String("calculator"))) {
        fillSquircle(QColor("#475569"), QColor("#1E293B"));
        p.setPen(Qt::NoPen);
        p.setBrush(QColor("#CBD5E1"));
        p.drawRoundedRect(QRectF(s * 0.22, s * 0.20, s * 0.56, s * 0.16), s * 0.04, s * 0.04);
        const qreal bx[2] = { s * 0.22, s * 0.53 };
        const qreal by[2] = { s * 0.44, s * 0.63 };
        for (int r = 0; r < 2; ++r) {
            for (int c = 0; c < 2; ++c) {
                p.setBrush((r == 1 && c == 1) ? QColor("#F97316") : QColor(255, 255, 255, 220));
                p.drawRoundedRect(QRectF(bx[c], by[r], s * 0.25, s * 0.15), s * 0.04, s * 0.04);
            }
        }
        return true;
    }

    // 7. Photos
    if (key.contains(QLatin1String("image")) || key.contains(QLatin1String("photo"))) {
        fillSquircle(QColor("#F43F5E"), QColor("#F59E0B"));
        p.setPen(Qt::NoPen);
        p.setBrush(QColor("#FEF08A"));
        p.drawEllipse(QPointF(s * 0.66, s * 0.33), s * 0.10, s * 0.10);
        QPainterPath mtn;
        mtn.moveTo(s * 0.16, s * 0.78);
        mtn.lineTo(s * 0.42, s * 0.44);
        mtn.lineTo(s * 0.60, s * 0.62);
        mtn.lineTo(s * 0.72, s * 0.50);
        mtn.lineTo(s * 0.86, s * 0.78);
        mtn.closeSubpath();
        p.fillPath(mtn, QColor(255, 255, 255, 235));
        return true;
    }

    // 8. Music
    if (key.contains(QLatin1String("music")) || key.contains(QLatin1String("audio-player"))) {
        fillSquircle(QColor("#EC4899"), QColor("#9333EA"));
        p.setPen(QPen(Qt::white, s * 0.075, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.drawLine(QPointF(s * 0.42, s * 0.64), QPointF(s * 0.42, s * 0.28));
        p.drawLine(QPointF(s * 0.68, s * 0.58), QPointF(s * 0.68, s * 0.24));
        p.drawLine(QPointF(s * 0.42, s * 0.28), QPointF(s * 0.68, s * 0.24));
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::white);
        p.drawEllipse(QPointF(s * 0.35, s * 0.66), s * 0.095, s * 0.075);
        p.drawEllipse(QPointF(s * 0.61, s * 0.60), s * 0.095, s * 0.075);
        return true;
    }

    // 9. Videos
    if (key.contains(QLatin1String("video"))) {
        fillSquircle(QColor("#EF4444"), QColor("#7C3AED"));
        QPainterPath play;
        play.moveTo(s * 0.38, s * 0.28);
        play.lineTo(s * 0.72, s * 0.50);
        play.lineTo(s * 0.38, s * 0.72);
        play.closeSubpath();
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::white);
        p.drawPath(play);
        return true;
    }

    // 10. System Settings
    if (key.contains(QLatin1String("preferences-system")) || key == QLatin1String("qwarks-settings")) {
        fillSquircle(QColor("#64748B"), QColor("#334155"));
        p.save();
        p.translate(s * 0.5, s * 0.5);
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::white);
        for (int i = 0; i < 8; ++i) {
            p.drawRoundedRect(QRectF(-s * 0.06, -s * 0.32, s * 0.12, s * 0.16), s * 0.03, s * 0.03);
            p.rotate(45);
        }
        p.drawEllipse(QPointF(0, 0), s * 0.23, s * 0.23);
        p.setBrush(QColor("#334155"));
        p.drawEllipse(QPointF(0, 0), s * 0.10, s * 0.10);
        p.restore();
        return true;
    }

    // 11. System Monitor
    if (key.contains(QLatin1String("system-monitor")) || key == QLatin1String("qwarks-monitor")) {
        fillSquircle(QColor("#0F766E"), QColor("#115E59"));
        p.setPen(QPen(QColor("#5EEAD4"), s * 0.07, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.setBrush(Qt::NoBrush);
        QPainterPath pulse;
        pulse.moveTo(s * 0.16, s * 0.54);
        pulse.lineTo(s * 0.33, s * 0.54);
        pulse.lineTo(s * 0.43, s * 0.28);
        pulse.lineTo(s * 0.55, s * 0.72);
        pulse.lineTo(s * 0.66, s * 0.46);
        pulse.lineTo(s * 0.84, s * 0.46);
        p.drawPath(pulse);
        return true;
    }

    // 12. Capture / Screenshot
    if (key.contains(QLatin1String("screenshooter")) || key == QLatin1String("qwarks-capture")) {
        fillSquircle(QColor("#06B6D4"), QColor("#0284C7"));
        p.setPen(QPen(Qt::white, s * 0.07));
        p.setBrush(Qt::NoBrush);
        p.drawEllipse(QPointF(s * 0.50, s * 0.50), s * 0.22, s * 0.22);
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::white);
        p.drawEllipse(QPointF(s * 0.50, s * 0.50), s * 0.09, s * 0.09);
        return true;
    }

    // 13. Clock
    if (key.contains(QLatin1String("system-time")) || key == QLatin1String("qwarks-clock")) {
        fillSquircle(QColor("#2563EB"), QColor("#1E3A8A"));
        p.setPen(QPen(Qt::white, s * 0.06));
        p.setBrush(Qt::NoBrush);
        p.drawEllipse(QPointF(s * 0.50, s * 0.50), s * 0.28, s * 0.28);
        p.setPen(QPen(Qt::white, s * 0.065, Qt::SolidLine, Qt::RoundCap));
        p.drawLine(QPointF(s * 0.50, s * 0.50), QPointF(s * 0.50, s * 0.31));
        p.drawLine(QPointF(s * 0.50, s * 0.50), QPointF(s * 0.65, s * 0.56));
        return true;
    }

    // 14. Archive Manager
    if (key.contains(QLatin1String("archiver")) || key == QLatin1String("qwarks-archive")) {
        fillSquircle(QColor("#D97706"), QColor("#92400E"));
        p.setPen(Qt::NoPen);
        p.setBrush(QColor(255, 255, 255, 230));
        p.drawRoundedRect(QRectF(s * 0.22, s * 0.24, s * 0.56, s * 0.52), s * 0.07, s * 0.07);
        p.setBrush(QColor("#B45309"));
        p.drawRect(QRectF(s * 0.45, s * 0.24, s * 0.10, s * 0.52));
        return true;
    }

    // 15. Welcome / Qwarks Logo
    if (key.contains(QLatin1String("distributor-logo")) || key == QLatin1String("qwarks-welcome")) {
        fillSquircle(QColor("#38BDF8"), QColor("#0066E0"));
        p.setPen(QPen(Qt::white, s * 0.09, Qt::SolidLine, Qt::RoundCap));
        p.setBrush(Qt::NoBrush);
        p.drawEllipse(QPointF(s * 0.49, s * 0.49), s * 0.22, s * 0.22);
        p.drawLine(QPointF(s * 0.57, s * 0.57), QPointF(s * 0.75, s * 0.75));
        return true;
    }

    // 16. Install Qwarks / Calamares
    if (key.contains(QLatin1String("install-qwarks")) || key.contains(QLatin1String("calamares")) || key == QLatin1String("qwarks-install")) {
        fillSquircle(QColor("#0EA5E9"), QColor("#10B981"));
        p.setPen(QPen(Qt::white, s * 0.08, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p.drawLine(QPointF(s * 0.50, s * 0.24), QPointF(s * 0.50, s * 0.62));
        QPainterPath arr;
        arr.moveTo(s * 0.34, s * 0.48); arr.lineTo(s * 0.50, s * 0.64); arr.lineTo(s * 0.66, s * 0.48);
        p.drawPath(arr);
        p.drawLine(QPointF(s * 0.26, s * 0.76), QPointF(s * 0.74, s * 0.76));
        return true;
    }

    return false;
}

QIcon resolveSystemIcon(const QString &id)
{
    if (id.isEmpty()) return {};
    if (QFileInfo::exists(id)) {
        return QIcon(id);
    }

    QIcon icon = QIcon::fromTheme(id);
    if (!icon.isNull()) return icon;

    // Direct lookup fallback in Papirus / hicolor / pixmaps
    const QStringList dirs = {
        QStringLiteral("/usr/share/icons/Papirus/64x64/apps"),
        QStringLiteral("/usr/share/icons/Papirus/48x48/apps"),
        QStringLiteral("/usr/share/icons/hicolor/scalable/apps"),
        QStringLiteral("/usr/share/icons/hicolor/128x128/apps"),
        QStringLiteral("/usr/share/icons/hicolor/64x64/apps"),
        QStringLiteral("/usr/share/icons/hicolor/48x48/apps"),
        QStringLiteral("/usr/share/pixmaps"),
    };
    const QStringList exts = { QStringLiteral(".svg"), QStringLiteral(".png"), QStringLiteral(".xpm") };
    for (const QString &dir : dirs) {
        for (const QString &ext : exts) {
            const QString cand = dir + QLatin1Char('/') + id + ext;
            if (QFileInfo::exists(cand)) {
                return QIcon(cand);
            }
        }
    }
    return {};
}

} // namespace

ThemeIconProvider::ThemeIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap ThemeIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    const int width = requestedSize.width() > 0 ? requestedSize.width() : 64;
    const int height = requestedSize.height() > 0 ? requestedSize.height() : 64;
    const QSize targetSize(width, height);

    if (size) {
        *size = targetSize;
    }

    // 1. Prefer bespoke Qwarks vector squircle logos for our native apps + Horizon Mail + Installer
    {
        QPixmap custom(targetSize);
        custom.fill(Qt::transparent);
        QPainter painter(&custom);
        painter.setRenderHint(QPainter::Antialiasing, true);
        if (drawCustomVectorLogo(id, painter, qMin(width, height))) {
            return custom;
        }
    }

    // 2. Look up real system / Papirus / hicolor / pixmaps icon (Firefox, GIMP, LibreOffice, etc.)
    const QIcon icon = resolveSystemIcon(id);
    if (!icon.isNull()) {
        const QPixmap px = icon.pixmap(targetSize);
        if (!px.isNull()) {
            return px;
        }
    }

    // 3. Crisp Deepin-style rounded fallback badge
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
