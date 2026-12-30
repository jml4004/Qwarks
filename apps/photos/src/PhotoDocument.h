#pragma once

#include <QColor>
#include <QImage>
#include <QObject>
#include <QPointF>
#include <QQuickImageProvider>
#include <QString>
#include <QVariantList>
#include <QVector>

class PhotoDocument : public QObject
{
    Q_OBJECT

    Q_PROPERTY(bool hasImage READ hasImage NOTIFY imageChanged)
    Q_PROPERTY(QString filePath READ filePath NOTIFY imageChanged)
    Q_PROPERTY(QString fileName READ fileName NOTIFY imageChanged)
    Q_PROPERTY(int imageWidth READ imageWidth NOTIFY imageChanged)
    Q_PROPERTY(int imageHeight READ imageHeight NOTIFY imageChanged)
    Q_PROPERTY(int revision READ revision NOTIFY imageChanged)
    Q_PROPERTY(bool modified READ modified NOTIFY imageChanged)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY historyChanged)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY historyChanged)
    Q_PROPERTY(bool showingOriginal READ showingOriginal WRITE setShowingOriginal NOTIFY imageChanged)

    // Non-destructive adjustments
    Q_PROPERTY(int brightness READ brightness WRITE setBrightness NOTIFY adjustmentsChanged)
    Q_PROPERTY(int exposure READ exposure WRITE setExposure NOTIFY adjustmentsChanged)
    Q_PROPERTY(int contrast READ contrast WRITE setContrast NOTIFY adjustmentsChanged)
    Q_PROPERTY(int saturation READ saturation WRITE setSaturation NOTIFY adjustmentsChanged)
    Q_PROPERTY(int warmth READ warmth WRITE setWarmth NOTIFY adjustmentsChanged)
    Q_PROPERTY(int vignette READ vignette WRITE setVignette NOTIFY adjustmentsChanged)
    Q_PROPERTY(int blur READ blur WRITE setBlur NOTIFY adjustmentsChanged)
    Q_PROPERTY(QString filterName READ filterName WRITE setFilterName NOTIFY adjustmentsChanged)

public:
    explicit PhotoDocument(QObject *parent = nullptr);

    bool hasImage() const { return !m_baseImage.isNull(); }
    QString filePath() const { return m_filePath; }
    QString fileName() const;
    int imageWidth() const { return m_baseImage.width(); }
    int imageHeight() const { return m_baseImage.height(); }
    int revision() const { return m_revision; }
    bool modified() const { return m_modified; }
    bool canUndo() const { return m_undoIndex > 0; }
    bool canRedo() const { return m_undoIndex >= 0 && m_undoIndex + 1 < m_history.size(); }
    bool showingOriginal() const { return m_showingOriginal; }
    void setShowingOriginal(bool show);

    int brightness() const { return m_adj.brightness; }
    void setBrightness(int v);
    int exposure() const { return m_adj.exposure; }
    void setExposure(int v);
    int contrast() const { return m_adj.contrast; }
    void setContrast(int v);
    int saturation() const { return m_adj.saturation; }
    void setSaturation(int v);
    int warmth() const { return m_adj.warmth; }
    void setWarmth(int v);
    int vignette() const { return m_adj.vignette; }
    void setVignette(int v);
    int blur() const { return m_adj.blur; }
    void setBlur(int v);
    QString filterName() const { return m_adj.filter; }
    void setFilterName(const QString &f);

    QImage currentRenderImage() const;

    // File operations
    Q_INVOKABLE bool openImage(const QString &path);
    Q_INVOKABLE void createSampleCanvas();
    Q_INVOKABLE bool saveImage(const QString &path, int jpegQuality = 92);

    // Edits & Undo/Redo
    Q_INVOKABLE void rotateLeft();
    Q_INVOKABLE void rotateRight();
    Q_INVOKABLE void flipHorizontal();
    Q_INVOKABLE void flipVertical();
    Q_INVOKABLE void cropNormalized(qreal nx, qreal ny, qreal nw, qreal nh);
    Q_INVOKABLE void resizeImage(int newW, int newH);
    Q_INVOKABLE void commitAdjustmentsSnapshot();
    Q_INVOKABLE void resetAdjustments();
    Q_INVOKABLE void resetAll();
    Q_INVOKABLE void undo();
    Q_INVOKABLE void redo();

    // Freehand annotation strokes (normalized 0..1 coordinates on image)
    Q_INVOKABLE void beginStroke(qreal nx, qreal ny, const QColor &color, qreal widthPx);
    Q_INVOKABLE void extendStroke(qreal nx, qreal ny);
    Q_INVOKABLE void endStroke();

    // Safe built-in directory browsing for Open / Save As modal
    Q_INVOKABLE QString homeDir() const;
    Q_INVOKABLE QString picturesDir() const;
    Q_INVOKABLE QString parentDir(const QString &dirPath) const;
    Q_INVOKABLE QString joinPath(const QString &dirPath, const QString &name) const;
    Q_INVOKABLE QVariantList quickPlaces() const;
    Q_INVOKABLE QVariantList listDirectory(const QString &dirPath, bool showHidden = false) const;

signals:
    void imageChanged();
    void adjustmentsChanged();
    void historyChanged();
    void statusToast(const QString &message, bool isError = false);

private:
    struct Adjustments {
        int brightness = 0;
        int exposure = 0;
        int contrast = 0;
        int saturation = 0;
        int warmth = 0;
        int vignette = 0;
        int blur = 0;
        QString filter = QStringLiteral("Original");

        bool isDefault() const
        {
            return brightness == 0 && exposure == 0 && contrast == 0
                && saturation == 0 && warmth == 0 && vignette == 0
                && blur == 0 && filter == QStringLiteral("Original");
        }
    };

    struct Snapshot {
        QImage baseImage;
        Adjustments adj;
    };

    void pushSnapshot();
    void rebuildRendered();
    static QImage applyPipeline(const QImage &src, const Adjustments &adj);
    static QImage fastBoxBlur(const QImage &src, int radius);

    QString m_filePath;
    QImage m_originalImage;
    QImage m_baseImage;
    QImage m_renderedImage;
    Adjustments m_adj;

    QVector<Snapshot> m_history;
    int m_undoIndex = -1;
    int m_revision = 1;
    bool m_modified = false;
    bool m_showingOriginal = false;

    // Active stroke state
    bool m_drawingStroke = false;
    QPointF m_lastStrokePt;
    QColor m_strokeColor;
    qreal m_strokeWidth = 6.0;
};

class PhotoImageProvider : public QQuickImageProvider
{
public:
    explicit PhotoImageProvider(PhotoDocument *doc);
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

private:
    PhotoDocument *m_doc = nullptr;
};
