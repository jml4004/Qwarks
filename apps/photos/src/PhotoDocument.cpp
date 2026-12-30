#include "PhotoDocument.h"

#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QPainter>
#include <QStandardPaths>
#include <QSvgRenderer>
#include <QTransform>
#include <QVariantMap>
#include <QtMath>
#include <algorithm>
#include <cmath>

namespace {

constexpr int kMaxUndoStates = 25;

inline int clampByte(double v)
{
    return v <= 0.0 ? 0 : (v >= 255.0 ? 255 : static_cast<int>(v + 0.5));
}

bool isImageFile(const QFileInfo &fi)
{
    static const QStringList exts = {
        QStringLiteral("png"), QStringLiteral("jpg"), QStringLiteral("jpeg"),
        QStringLiteral("webp"), QStringLiteral("bmp"), QStringLiteral("gif"),
        QStringLiteral("svg")
    };
    return exts.contains(fi.suffix().toLower());
}

} // namespace

PhotoDocument::PhotoDocument(QObject *parent)
    : QObject(parent)
{
}

QString PhotoDocument::fileName() const
{
    if (m_filePath.isEmpty()) {
        return QStringLiteral("Sample Artwork");
    }
    return QFileInfo(m_filePath).fileName();
}

void PhotoDocument::setShowingOriginal(bool show)
{
    if (m_showingOriginal == show) {
        return;
    }
    m_showingOriginal = show;
    ++m_revision;
    emit imageChanged();
}

void PhotoDocument::setBrightness(int v)
{
    v = qBound(-100, v, 100);
    if (m_adj.brightness == v) return;
    m_adj.brightness = v;
    m_modified = true;
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::setExposure(int v)
{
    v = qBound(-100, v, 100);
    if (m_adj.exposure == v) return;
    m_adj.exposure = v;
    m_modified = true;
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::setContrast(int v)
{
    v = qBound(-100, v, 100);
    if (m_adj.contrast == v) return;
    m_adj.contrast = v;
    m_modified = true;
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::setSaturation(int v)
{
    v = qBound(-100, v, 100);
    if (m_adj.saturation == v) return;
    m_adj.saturation = v;
    m_modified = true;
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::setWarmth(int v)
{
    v = qBound(-100, v, 100);
    if (m_adj.warmth == v) return;
    m_adj.warmth = v;
    m_modified = true;
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::setVignette(int v)
{
    v = qBound(0, v, 100);
    if (m_adj.vignette == v) return;
    m_adj.vignette = v;
    m_modified = true;
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::setBlur(int v)
{
    v = qBound(0, v, 100);
    if (m_adj.blur == v) return;
    m_adj.blur = v;
    m_modified = true;
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::setFilterName(const QString &f)
{
    if (m_adj.filter == f) return;
    m_adj.filter = f;
    m_modified = true;
    emit adjustmentsChanged();
    rebuildRendered();
    pushSnapshot();
}

QImage PhotoDocument::currentRenderImage() const
{
    if (m_showingOriginal && !m_originalImage.isNull()) {
        return m_originalImage;
    }
    return m_renderedImage;
}

bool PhotoDocument::openImage(const QString &path)
{
    QFileInfo fi(path);
    if (!fi.exists() || !fi.isFile()) {
        emit statusToast(QStringLiteral("Image not found"), true);
        return false;
    }

    QImage loaded;
    if (fi.suffix().compare(QStringLiteral("svg"), Qt::CaseInsensitive) == 0) {
        QSvgRenderer svg(fi.absoluteFilePath());
        if (!svg.isValid()) {
            emit statusToast(QStringLiteral("Could not load SVG"), true);
            return false;
        }
        QSize sz = svg.defaultSize();
        if (sz.isEmpty()) sz = QSize(1600, 900);
        if (sz.width() > 2048 || sz.height() > 2048) {
            sz.scale(2048, 2048, Qt::KeepAspectRatio);
        }
        loaded = QImage(sz, QImage::Format_ARGB32);
        loaded.fill(Qt::transparent);
        QPainter p(&loaded);
        svg.render(&p);
    } else {
        QImageReader reader(fi.absoluteFilePath());
        reader.setAutoTransform(true);
        loaded = reader.read();
    }

    if (loaded.isNull()) {
        emit statusToast(QStringLiteral("Unsupported or corrupted image"), true);
        return false;
    }

    m_filePath = fi.absoluteFilePath();
    m_originalImage = loaded.convertToFormat(QImage::Format_ARGB32);
    m_baseImage = m_originalImage;
    m_adj = Adjustments{};
    m_modified = false;
    m_showingOriginal = false;

    m_history.clear();
    m_undoIndex = -1;
    pushSnapshot();

    emit adjustmentsChanged();
    rebuildRendered();
    emit statusToast(QStringLiteral("Opened %1 (%2×%3)").arg(fi.fileName()).arg(m_baseImage.width()).arg(m_baseImage.height()));
    return true;
}

void PhotoDocument::createSampleCanvas()
{
    QImage img(1280, 800, QImage::Format_ARGB32);
    QPainter p(&img);
    p.setRenderHint(QPainter::Antialiasing, true);

    QLinearGradient sky(0, 0, 1280, 800);
    sky.setColorAt(0.0, QColor("#0E1F47"));
    sky.setColorAt(0.45, QColor("#1E56A0"));
    sky.setColorAt(0.82, QColor("#3695C9"));
    sky.setColorAt(1.0, QColor("#74D4EE"));
    p.fillRect(img.rect(), sky);

    QRadialGradient sun(960, 210, 320);
    sun.setColorAt(0.0, QColor(255, 232, 178, 220));
    sun.setColorAt(0.4, QColor(251, 146, 60, 110));
    sun.setColorAt(1.0, QColor(14, 31, 71, 0));
    p.fillRect(img.rect(), sun);

    QRadialGradient glow(280, 620, 420);
    glow.setColorAt(0.0, QColor(167, 139, 250, 150));
    glow.setColorAt(1.0, QColor(14, 31, 71, 0));
    p.fillRect(img.rect(), glow);

    // Stylized layered mountains
    QPolygonF m1;
    m1 << QPointF(0, 800) << QPointF(0, 560) << QPointF(260, 390)
       << QPointF(540, 520) << QPointF(860, 340) << QPointF(1120, 470)
       << QPointF(1280, 410) << QPointF(1280, 800);
    p.setPen(Qt::NoPen);
    p.setBrush(QColor(17, 36, 78, 210));
    p.drawPolygon(m1);

    QPolygonF m2;
    m2 << QPointF(0, 800) << QPointF(0, 640) << QPointF(340, 490)
       << QPointF(680, 620) << QPointF(1010, 460) << QPointF(1280, 570)
       << QPointF(1280, 800);
    p.setBrush(QColor(10, 22, 52, 235));
    p.drawPolygon(m2);

    m_filePath.clear();
    m_originalImage = img;
    m_baseImage = img;
    m_adj = Adjustments{};
    m_modified = false;
    m_showingOriginal = false;

    m_history.clear();
    m_undoIndex = -1;
    pushSnapshot();

    emit adjustmentsChanged();
    rebuildRendered();
}

bool PhotoDocument::saveImage(const QString &path, int jpegQuality)
{
    if (m_renderedImage.isNull() || path.trimmed().isEmpty()) {
        return false;
    }

    const QFileInfo fi(path);
    const QString ext = fi.suffix().toLower();
    QImage toSave = m_renderedImage;
    if (ext == QStringLiteral("jpg") || ext == QStringLiteral("jpeg")) {
        toSave = m_renderedImage.convertToFormat(QImage::Format_RGB32);
    }

    const int q = (ext == QStringLiteral("jpg") || ext == QStringLiteral("jpeg") || ext == QStringLiteral("webp"))
        ? qBound(50, jpegQuality, 100)
        : -1;

    if (!toSave.save(path, nullptr, q)) {
        emit statusToast(QStringLiteral("Failed to save %1").arg(fi.fileName()), true);
        return false;
    }

    m_filePath = fi.absoluteFilePath();
    m_modified = false;
    emit imageChanged();
    emit statusToast(QStringLiteral("Saved %1").arg(fi.fileName()));
    return true;
}

void PhotoDocument::rotateLeft()
{
    if (m_baseImage.isNull()) return;
    QTransform t;
    t.rotate(-90);
    m_baseImage = m_baseImage.transformed(t, Qt::SmoothTransformation);
    m_modified = true;
    pushSnapshot();
    rebuildRendered();
}

void PhotoDocument::rotateRight()
{
    if (m_baseImage.isNull()) return;
    QTransform t;
    t.rotate(90);
    m_baseImage = m_baseImage.transformed(t, Qt::SmoothTransformation);
    m_modified = true;
    pushSnapshot();
    rebuildRendered();
}

void PhotoDocument::flipHorizontal()
{
    if (m_baseImage.isNull()) return;
    m_baseImage = m_baseImage.mirrored(true, false);
    m_modified = true;
    pushSnapshot();
    rebuildRendered();
}

void PhotoDocument::flipVertical()
{
    if (m_baseImage.isNull()) return;
    m_baseImage = m_baseImage.mirrored(false, true);
    m_modified = true;
    pushSnapshot();
    rebuildRendered();
}

void PhotoDocument::cropNormalized(qreal nx, qreal ny, qreal nw, qreal nh)
{
    if (m_baseImage.isNull()) return;
    const int w = m_baseImage.width();
    const int h = m_baseImage.height();
    const int x = qBound(0, qRound(nx * w), w - 2);
    const int y = qBound(0, qRound(ny * h), h - 2);
    const int cw = qBound(8, qRound(nw * w), w - x);
    const int ch = qBound(8, qRound(nh * h), h - y);

    m_baseImage = m_baseImage.copy(x, y, cw, ch);
    m_modified = true;
    pushSnapshot();
    rebuildRendered();
    emit statusToast(QStringLiteral("Cropped to %1×%2").arg(cw).arg(ch));
}

void PhotoDocument::resizeImage(int newW, int newH)
{
    if (m_baseImage.isNull()) return;
    newW = qBound(16, newW, 8192);
    newH = qBound(16, newH, 8192);
    if (newW == m_baseImage.width() && newH == m_baseImage.height()) {
        return;
    }
    m_baseImage = m_baseImage.scaled(newW, newH, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    m_modified = true;
    pushSnapshot();
    rebuildRendered();
    emit statusToast(QStringLiteral("Resized to %1×%2").arg(newW).arg(newH));
}

void PhotoDocument::commitAdjustmentsSnapshot()
{
    if (m_baseImage.isNull()) return;
    pushSnapshot();
}

void PhotoDocument::resetAdjustments()
{
    if (m_adj.isDefault()) return;
    m_adj = Adjustments{};
    emit adjustmentsChanged();
    pushSnapshot();
    rebuildRendered();
    emit statusToast(QStringLiteral("Adjustments reset"));
}

void PhotoDocument::resetAll()
{
    if (m_originalImage.isNull()) return;
    m_baseImage = m_originalImage;
    m_adj = Adjustments{};
    m_modified = false;
    emit adjustmentsChanged();
    pushSnapshot();
    rebuildRendered();
    emit statusToast(QStringLiteral("Restored original image"));
}

void PhotoDocument::undo()
{
    if (!canUndo()) return;
    --m_undoIndex;
    const Snapshot &snap = m_history.at(m_undoIndex);
    m_baseImage = snap.baseImage;
    m_adj = snap.adj;
    m_modified = (m_undoIndex > 0);
    emit historyChanged();
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::redo()
{
    if (!canRedo()) return;
    ++m_undoIndex;
    const Snapshot &snap = m_history.at(m_undoIndex);
    m_baseImage = snap.baseImage;
    m_adj = snap.adj;
    m_modified = true;
    emit historyChanged();
    emit adjustmentsChanged();
    rebuildRendered();
}

void PhotoDocument::beginStroke(qreal nx, qreal ny, const QColor &color, qreal widthPx)
{
    if (m_baseImage.isNull()) return;
    m_drawingStroke = true;
    m_strokeColor = color;
    m_strokeWidth = qMax(2.0, widthPx);
    m_lastStrokePt = QPointF(nx * m_baseImage.width(), ny * m_baseImage.height());

    QPainter p(&m_baseImage);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setPen(Qt::NoPen);
    p.setBrush(m_strokeColor);
    p.drawEllipse(m_lastStrokePt, m_strokeWidth * 0.5, m_strokeWidth * 0.5);
    m_modified = true;
    rebuildRendered();
}

void PhotoDocument::extendStroke(qreal nx, qreal ny)
{
    if (!m_drawingStroke || m_baseImage.isNull()) return;
    const QPointF pt(nx * m_baseImage.width(), ny * m_baseImage.height());

    QPainter p(&m_baseImage);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setPen(QPen(m_strokeColor, m_strokeWidth, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p.drawLine(m_lastStrokePt, pt);
    m_lastStrokePt = pt;
    rebuildRendered();
}

void PhotoDocument::endStroke()
{
    if (!m_drawingStroke) return;
    m_drawingStroke = false;
    pushSnapshot();
}

QString PhotoDocument::homeDir() const
{
    return QDir::homePath();
}

QString PhotoDocument::picturesDir() const
{
    const QString pics = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    return QFileInfo::exists(pics) ? pics : QDir::currentPath();
}

QString PhotoDocument::parentDir(const QString &dirPath) const
{
    QDir d(dirPath.isEmpty() ? QDir::homePath() : dirPath);
    if (d.cdUp()) return d.absolutePath();
    return d.absolutePath();
}

QString PhotoDocument::joinPath(const QString &dirPath, const QString &name) const
{
    return QDir(dirPath).absoluteFilePath(name.trimmed());
}

QVariantList PhotoDocument::quickPlaces() const
{
    QVariantList list;
    auto add = [&](const QString &label, const QString &path, bool requireExists) {
        if (path.isEmpty()) return;
        if (requireExists && !QFileInfo::exists(path)) return;
        const QString clean = QDir::cleanPath(path);
        for (const QVariant &v : list) {
            if (v.toMap().value(QStringLiteral("path")).toString() == clean) return;
        }
        QVariantMap item;
        item[QStringLiteral("name")] = label;
        item[QStringLiteral("path")] = clean;
        list.append(item);
    };

    add(QStringLiteral("Pictures"), QStandardPaths::writableLocation(QStandardPaths::PicturesLocation), true);
    add(QStringLiteral("Current Folder"), QDir::currentPath(), true);
    add(QStringLiteral("Home"), QDir::homePath(), false);
    add(QStringLiteral("Downloads"), QStandardPaths::writableLocation(QStandardPaths::DownloadLocation), true);
    add(QStringLiteral("Desktop"), QStandardPaths::writableLocation(QStandardPaths::DesktopLocation), true);
    return list;
}

QVariantList PhotoDocument::listDirectory(const QString &dirPath, bool showHidden) const
{
    QVariantList result;
    QDir dir(dirPath.isEmpty() ? QDir::homePath() : dirPath);
    if (!dir.exists()) return result;

    QDir::Filters filters = QDir::AllEntries | QDir::NoDotAndDotDot;
    if (showHidden) filters |= QDir::Hidden;

    QFileInfoList entries = dir.entryInfoList(filters);
    std::sort(entries.begin(), entries.end(), [](const QFileInfo &a, const QFileInfo &b) {
        if (a.isDir() != b.isDir()) return a.isDir();
        return a.fileName().compare(b.fileName(), Qt::CaseInsensitive) < 0;
    });

    for (const QFileInfo &fi : entries) {
        if (!fi.isDir() && !isImageFile(fi)) {
            continue;
        }
        QVariantMap row;
        row[QStringLiteral("name")] = fi.fileName();
        row[QStringLiteral("filePath")] = fi.absoluteFilePath();
        row[QStringLiteral("isDir")] = fi.isDir();
        row[QStringLiteral("sizeDisplay")] = fi.isDir()
            ? QStringLiteral("Folder")
            : (fi.size() < 1024 ? QStringLiteral("%1 B").arg(fi.size())
                                : (fi.size() < 1024 * 1024
                                   ? QStringLiteral("%1 KB").arg(fi.size() / 1024.0, 0, 'f', 1)
                                   : QStringLiteral("%1 MB").arg(fi.size() / (1024.0 * 1024.0), 0, 'f', 1)));
        result.append(row);
    }
    return result;
}

void PhotoDocument::pushSnapshot()
{
    while (m_history.size() > m_undoIndex + 1) {
        m_history.removeLast();
    }
    m_history.append({ m_baseImage, m_adj });
    if (m_history.size() > kMaxUndoStates) {
        m_history.removeFirst();
    }
    m_undoIndex = m_history.size() - 1;
    emit historyChanged();
}

void PhotoDocument::rebuildRendered()
{
    if (m_baseImage.isNull()) {
        return;
    }
    m_renderedImage = applyPipeline(m_baseImage, m_adj);
    ++m_revision;
    emit imageChanged();
}

QImage PhotoDocument::applyPipeline(const QImage &src, const Adjustments &adj)
{
    if (adj.isDefault()) {
        return src;
    }

    QImage img = (adj.blur > 0) ? fastBoxBlur(src, qMax(1, adj.blur / 8)) : src.copy();
    img = img.convertToFormat(QImage::Format_ARGB32);

    const int w = img.width();
    const int h = img.height();

    // Combine filter presets with user sliders
    double bright = adj.brightness * 1.4;
    double expMul = std::pow(2.0, adj.exposure / 60.0);
    double contrast = 1.0 + adj.contrast / 100.0;
    double sat = 1.0 + adj.saturation / 100.0;
    double warm = adj.warmth * 0.45;
    bool sepia = false;
    bool noir = false;
    bool fade = false;

    if (adj.filter == QStringLiteral("Vivid")) {
        contrast *= 1.16;
        sat *= 1.38;
    } else if (adj.filter == QStringLiteral("Warm")) {
        warm += 22.0;
        sat *= 1.12;
    } else if (adj.filter == QStringLiteral("Cool")) {
        warm -= 24.0;
        contrast *= 1.06;
    } else if (adj.filter == QStringLiteral("Noir")) {
        noir = true;
        contrast *= 1.24;
    } else if (adj.filter == QStringLiteral("Sepia")) {
        sepia = true;
    } else if (adj.filter == QStringLiteral("Fade")) {
        fade = true;
        contrast *= 0.86;
        sat *= 0.78;
    }

    const double vigStrength = adj.vignette / 100.0;
    const double cx = w * 0.5;
    const double cy = h * 0.5;
    const double invMaxR2 = (cx > 0 && cy > 0) ? (1.0 / (cx * cx + cy * cy)) : 0.0;

    for (int y = 0; y < h; ++y) {
        auto *row = reinterpret_cast<QRgb *>(img.scanLine(y));
        const double dy = y - cy;
        const double dy2 = dy * dy;

        for (int x = 0; x < w; ++x) {
            const QRgb px = row[x];
            const int a = qAlpha(px);
            double r = qRed(px);
            double g = qGreen(px);
            double b = qBlue(px);

            // Exposure + Brightness
            r = r * expMul + bright;
            g = g * expMul + bright;
            b = b * expMul + bright;

            // Warmth (amber vs cool blue)
            r += warm;
            g += warm * 0.25;
            b -= warm * 0.85;

            // Contrast around midpoint 128
            r = (r - 128.0) * contrast + 128.0;
            g = (g - 128.0) * contrast + 128.0;
            b = (b - 128.0) * contrast + 128.0;

            // Saturation / Noir / Sepia
            const double luma = 0.299 * r + 0.587 * g + 0.114 * b;
            if (noir) {
                r = g = b = luma;
            } else if (sepia) {
                const double nr = 0.393 * r + 0.769 * g + 0.189 * b;
                const double ng = 0.349 * r + 0.686 * g + 0.168 * b;
                const double nb = 0.272 * r + 0.534 * g + 0.131 * b;
                r = nr; g = ng; b = nb;
            } else if (std::fabs(sat - 1.0) > 0.001) {
                r = luma + (r - luma) * sat;
                g = luma + (g - luma) * sat;
                b = luma + (b - luma) * sat;
            }

            if (fade) {
                r = r * 0.90 + 22.0;
                g = g * 0.90 + 20.0;
                b = b * 0.90 + 24.0;
            }

            if (vigStrength > 0.001) {
                const double dx = x - cx;
                const double d2 = (dx * dx + dy2) * invMaxR2;
                const double factor = qBound(0.18, 1.0 - vigStrength * d2 * 1.15, 1.0);
                r *= factor;
                g *= factor;
                b *= factor;
            }

            row[x] = qRgba(clampByte(r), clampByte(g), clampByte(b), a);
        }
    }

    return img;
}

QImage PhotoDocument::fastBoxBlur(const QImage &src, int radius)
{
    radius = qBound(1, radius, 16);
    QImage tmp = src.convertToFormat(QImage::Format_ARGB32);
    QImage out(tmp.size(), QImage::Format_ARGB32);
    const int w = tmp.width();
    const int h = tmp.height();
    const int diam = radius * 2 + 1;

    // Horizontal pass
    for (int y = 0; y < h; ++y) {
        const auto *inRow = reinterpret_cast<const QRgb *>(tmp.constScanLine(y));
        auto *outRow = reinterpret_cast<QRgb *>(out.scanLine(y));
        int sr = 0, sg = 0, sb = 0, sa = 0;
        for (int i = -radius; i <= radius; ++i) {
            const QRgb px = inRow[qBound(0, i, w - 1)];
            sr += qRed(px); sg += qGreen(px); sb += qBlue(px); sa += qAlpha(px);
        }
        for (int x = 0; x < w; ++x) {
            outRow[x] = qRgba(sr / diam, sg / diam, sb / diam, sa / diam);
            const QRgb pOut = inRow[qBound(0, x - radius, w - 1)];
            const QRgb pIn  = inRow[qBound(0, x + radius + 1, w - 1)];
            sr += qRed(pIn) - qRed(pOut);
            sg += qGreen(pIn) - qGreen(pOut);
            sb += qBlue(pIn) - qBlue(pOut);
            sa += qAlpha(pIn) - qAlpha(pOut);
        }
    }

    // Vertical pass
    QImage res(tmp.size(), QImage::Format_ARGB32);
    for (int x = 0; x < w; ++x) {
        int sr = 0, sg = 0, sb = 0, sa = 0;
        for (int i = -radius; i <= radius; ++i) {
            const QRgb px = reinterpret_cast<const QRgb *>(out.constScanLine(qBound(0, i, h - 1)))[x];
            sr += qRed(px); sg += qGreen(px); sb += qBlue(px); sa += qAlpha(px);
        }
        for (int y = 0; y < h; ++y) {
            reinterpret_cast<QRgb *>(res.scanLine(y))[x] = qRgba(sr / diam, sg / diam, sb / diam, sa / diam);
            const QRgb pOut = reinterpret_cast<const QRgb *>(out.constScanLine(qBound(0, y - radius, h - 1)))[x];
            const QRgb pIn  = reinterpret_cast<const QRgb *>(out.constScanLine(qBound(0, y + radius + 1, h - 1)))[x];
            sr += qRed(pIn) - qRed(pOut);
            sg += qGreen(pIn) - qGreen(pOut);
            sb += qBlue(pIn) - qBlue(pOut);
            sa += qAlpha(pIn) - qAlpha(pOut);
        }
    }
    return res;
}

PhotoImageProvider::PhotoImageProvider(PhotoDocument *doc)
    : QQuickImageProvider(QQuickImageProvider::Image)
    , m_doc(doc)
{
}

QImage PhotoImageProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    Q_UNUSED(id);
    QImage img = m_doc ? m_doc->currentRenderImage() : QImage();
    if (img.isNull()) {
        img = QImage(1, 1, QImage::Format_ARGB32);
        img.fill(Qt::transparent);
    }
    if (size) {
        *size = img.size();
    }
    if (requestedSize.isValid() && !requestedSize.isEmpty()) {
        return img.scaled(requestedSize, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    return img;
}
