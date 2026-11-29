#include "engine.h"

#include <QColor>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QDirIterator>
#include <QCryptographicHash>
#include <QRegularExpression>
#include <QGuiApplication>
#include <QClipboard>
#include <QImage>
#include <QMutexLocker>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QThread>
#include <QtConcurrent/QtConcurrent>
#include <QPainter>
#include <QTransform>
#include <QtMath>

#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <cstring>

extern "C" {
#include "fos.h"
#include "fos_dev.h"
}

namespace {

QString colour(QRgb c)
{
    return QString::asprintf("#%02X%02X%02X", qRed(c), qGreen(c), qBlue(c));
}

/* Film.java's canister colours: the box look of the brand. */
void canisterColours(const QString &brand, const QString &group, QString *bg, QString *band,
                     QString *accent, QString *ink)
{
    const QString b = brand.toUpper();
    QRgb c[4];
    if (b.contains("KODAK")) { c[0] = 0xFFF4E4BD; c[1] = 0xFFC8102E; c[2] = 0xFFE9B93C; c[3] = 0xFF241A12; }
    else if (b.contains("FUJI")) { c[0] = 0xFFF1F5EE; c[1] = 0xFF0E7A3C; c[2] = 0xFFC8102E; c[3] = 0xFF12160F; }
    else if (b.contains("ILFORD")) { c[0] = 0xFFF3F3F1; c[1] = 0xFF161616; c[2] = 0xFF8D8D8D; c[3] = 0xFF111111; }
    else if (b.contains("AGFA")) { c[0] = 0xFFE9ECEF; c[1] = 0xFF003C8F; c[2] = 0xFFD8232A; c[3] = 0xFF0D1526; }
    else if (b.contains("ROLLEI")) { c[0] = 0xFF1B1B1B; c[1] = 0xFFEDEDED; c[2] = 0xFFC9A227; c[3] = 0xFFF2F2F2; }
    else if (b.contains("LOMO")) { c[0] = 0xFF121212; c[1] = 0xFF7C4DFF; c[2] = 0xFFE0A33E; c[3] = 0xFFF5F5F5; }
    else if (b.contains("CINESTILL") || b.contains("CINE")) { c[0] = 0xFF171717; c[1] = 0xFFB3252C; c[2] = 0xFFE6C15A; c[3] = 0xFFF7F3EA; }
    else if (group == "B&W") { c[0] = 0xFFF2F2F0; c[1] = 0xFF151515; c[2] = 0xFF8F8F8F; c[3] = 0xFF121212; }
    else if (group == "SLIDE") { c[0] = 0xFF1C2B45; c[1] = 0xFFE3B34A; c[2] = 0xFF3E7CC4; c[3] = 0xFFF3F6FA; }
    else if (group == "CINE") { c[0] = 0xFF171717; c[1] = 0xFFB3252C; c[2] = 0xFFE6C15A; c[3] = 0xFFF7F3EA; }
    else { c[0] = 0xFFF1E3C4; c[1] = 0xFFC0642A; c[2] = 0xFF8A6E4B; c[3] = 0xFF221A12; }
    *bg = colour(c[0]); *band = colour(c[1]); *accent = colour(c[2]); *ink = colour(c[3]);
}

} // namespace

namespace {

int appSegment(const QByteArray &d, int p)
{
    if (p + 4 > d.size() || (quint8)d[p] != 0xFF) return 0;
    const int m = (quint8)d[p + 1];
    if (m < 0xE0 || m > 0xEF) return 0;
    const int len = ((quint8)d[p + 2] << 8) | (quint8)d[p + 3];
    return len >= 2 && p + 2 + len <= d.size() ? 2 + len : 0;
}

int segmentEnd(const QByteArray &d, int from)
{
    int p = from;
    while (int n = appSegment(d, p)) p += n;
    return p;
}

/* Keep the engine's EXIF/caption APP segments on a JPEG we wrote again. */
void keepJpegMetadata(const QString &original, const QString &encoded, const QString &out)
{
    QFile a(original), b(encoded);
    if (!a.open(QIODevice::ReadOnly) || !b.open(QIODevice::ReadOnly)) return;
    const QByteArray da = a.readAll(), db = b.readAll();
    if (da.size() < 4 || db.size() < 4 || (quint8)da[0] != 0xFF || (quint8)da[1] != 0xD8) return;
    const int p = segmentEnd(da, 2);
    const int q = segmentEnd(db, 2);
    QSaveFile f(out);
    if (!f.open(QIODevice::WriteOnly)) return;
    f.write(da.constData(), 2);
    if (p > 2) f.write(da.constData() + 2, p - 2);
    f.write(db.constData() + q, db.size() - q);
    f.commit();
}

QImage geometry(const QImage &src, int tenths, int shape, int zoom)
{
    if (tenths == 0 && shape <= 0 && zoom == 100) return src;
    static const int n[5] = {0, 1, 4, 3, 16};
    static const int d[5] = {0, 1, 5, 2, 9};
    const double t = qDegreesToRadians(tenths / 10.0);
    const double c = qAbs(qCos(t)), s = qAbs(qSin(t));
    const double a = (shape > 0 && shape < 5) ? double(n[shape]) / d[shape]
                                             : double(src.width()) / src.height();
    double hh = qMin(src.width() / (2 * (a * c + s)), src.height() / (2 * (a * s + c)));
    hh *= 0.998;
    hh /= qMax(1, zoom) / 100.0;
    const int w = qMax(1, qRound(2 * a * hh));
    const int h = qMax(1, qRound(2 * hh));
    QImage out(w, h, QImage::Format_RGB32);
    out.fill(Qt::black);
    QPainter p(&out);
    p.setRenderHint(QPainter::SmoothPixmapTransform, true);
    p.translate(w / 2.0, h / 2.0);
    p.rotate(tenths / 10.0);
    p.translate(-src.width() / 2.0, -src.height() / 2.0);
    p.drawImage(0, 0, src);
    return out;
}

inline int luma(QRgb p)
{
    return (qRed(p) * 77 + qGreen(p) * 150 + qBlue(p) * 29) >> 8;
}

QImage unsharp(const QImage &src, int amount)
{
    if (amount <= 0 || src.width() < 3 || src.height() < 3) return src;
    const QImage in = src.convertToFormat(QImage::Format_RGB32);
    const int w = in.width(), h = in.height();
    const int k = qRound(amount * 4096 / 100.0);
    QVector<int> up(w), cur(w), down(w), upH(w), curH(w), downH(w);
    QImage out(w, h, QImage::Format_RGB32);
    for (int y = 0; y < h; ++y) {
        const bool hasUp = y > 0, hasDown = y + 1 < h;
        const QRgb *rc = reinterpret_cast<const QRgb *>(in.constScanLine(y));
        const QRgb *ru = hasUp ? reinterpret_cast<const QRgb *>(in.constScanLine(y - 1)) : rc;
        const QRgb *rd = hasDown ? reinterpret_cast<const QRgb *>(in.constScanLine(y + 1)) : rc;
        for (int x = 0; x < w; ++x) { cur[x] = rc[x]; up[x] = ru[x]; down[x] = rd[x]; }
        for (int x = 0; x < w; ++x) {
            const int l = luma(cur[x > 0 ? x - 1 : 0]), m = luma(cur[x]), r = luma(cur[x + 1 < w ? x + 1 : w - 1]);
            curH[x] = (l + 2 * m + r + 2) >> 2;
            const int lu = luma(up[x > 0 ? x - 1 : 0]), mu = luma(up[x]), ru2 = luma(up[x + 1 < w ? x + 1 : w - 1]);
            upH[x] = (lu + 2 * mu + ru2 + 2) >> 2;
            const int ld = luma(down[x > 0 ? x - 1 : 0]), md = luma(down[x]), rd2 = luma(down[x + 1 < w ? x + 1 : w - 1]);
            downH[x] = (ld + 2 * md + rd2 + 2) >> 2;
        }
        QRgb *line = reinterpret_cast<QRgb *>(out.scanLine(y));
        for (int x = 0; x < w; ++x) {
            const int blur = (2 * curH[x] + (hasUp ? upH[x] : curH[x])
                              + (hasDown ? downH[x] : curH[x]) + 2) >> 2;
            const QRgb p = cur[x];
            const int diff = int(qint64(luma(p) - blur) * k / 4096);
            auto cl = [](int v) { return v < 0 ? 0 : (v > 255 ? 255 : v); };
            line[x] = qRgb(cl(qRed(p) + diff), cl(qGreen(p) + diff), cl(qBlue(p) + diff));
        }
    }
    return out;
}

} // namespace

namespace { QVariantList histogramOf(const QString &path); }

Engine::Engine(QObject *parent)
    : QObject(parent)
{
#ifdef MFILM_VERSION
    m_version = QString::fromUtf8(MFILM_VERSION);
#else
    m_version = QStringLiteral("?");
#endif
    m_appDir = QCoreApplication::applicationDirPath() + QStringLiteral("/mfilm");
    if (!QDir(m_appDir).exists() && QDir(QStringLiteral("/usr/share/mfilm-darkroom/mfilm")).exists())
        m_appDir = QStringLiteral("/usr/share/mfilm-darkroom/mfilm");
    m_cacheDir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    m_picturesDir = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation)
                    + QStringLiteral("/M-Film");
    QDir().mkpath(m_picturesDir);
    m_assetsDir = QCoreApplication::applicationDirPath() + QStringLiteral("/assets");
    if (!QDir(m_assetsDir).exists() && QDir(QStringLiteral("/usr/share/mfilm-darkroom/assets")).exists())
        m_assetsDir = QStringLiteral("/usr/share/mfilm-darkroom/assets");
    QDir().mkpath(m_cacheDir);
}

Engine::~Engine()
{
    fos_dev_release();
    free(m_filmBlob);
}

bool Engine::load(const QString &dir)
{
    const QString listPath = QDir(dir).filePath(QStringLiteral("FOSFILMS.BIN"));
    QFile f(listPath);
    if (!f.open(QIODevice::ReadOnly)) {
        setError(QStringLiteral("no film list at %1").arg(listPath));
        return false;
    }
    const QByteArray blob = f.readAll();
    f.close();
    uint8_t *copy = static_cast<uint8_t *>(std::malloc(static_cast<size_t>(blob.size())));
    if (!copy) {
        setError(QStringLiteral("out of memory for the film list"));
        return false;
    }
    std::memcpy(copy, blob.constData(), static_cast<size_t>(blob.size()));
    if (!fos_films_load(copy, blob.size())) {
        std::free(copy);
        setError(QStringLiteral("not a film file: %1").arg(listPath));
        return false;
    }
    std::free(m_filmBlob);
    m_filmBlob = copy;

    const QByteArray tables = QDir(dir).filePath(QStringLiteral("tables")).toUtf8();
    fos_dev_cache(tables.constData());

    QVariantList list;
    list.reserve(fos_nfilms);
    for (int i = 0; i < fos_nfilms; ++i) {
        const struct fos_film *film = &fos_films[i];
        const QString group = QString::fromUtf8(fos_group_names[film->group]);
        QVariantMap m;
        m.insert(QStringLiteral("index"), i);
        m.insert(QStringLiteral("brand"), QString::fromUtf8(film->brand ? film->brand : ""));
        m.insert(QStringLiteral("name"), QString::fromUtf8(film->name ? film->name : ""));
        m.insert(QStringLiteral("iso"), film->box_iso);
        m.insert(QStringLiteral("process"), QString::fromUtf8(film->process ? film->process : ""));
        m.insert(QStringLiteral("group"), group);
        m.insert(QStringLiteral("key"), QString::fromUtf8(film->key ? film->key : ""));
        m.insert(QStringLiteral("desc"), QString::fromUtf8(film->desc ? film->desc : ""));
        m.insert(QStringLiteral("shortname"), QString::fromUtf8(film->shortname ? film->shortname : ""));
        m.insert(QStringLiteral("grain"), film->grain);
        m.insert(QStringLiteral("punch"), film->punch);
        m.insert(QStringLiteral("colour"), film->colour);
        m.insert(QStringLiteral("warmth"), film->warmth);
        QString bg, band, accent, ink;
        canisterColours(m.value(QStringLiteral("brand")).toString(), group, &bg, &band, &accent, &ink);
        m.insert(QStringLiteral("bg"), bg);
        m.insert(QStringLiteral("band"), band);
        m.insert(QStringLiteral("accent"), accent);
        m.insert(QStringLiteral("ink"), ink);
        list.append(m);
    }
    m_films = list;
    emit filmsChanged();
    setError(QString());
    fos_port_log(qPrintable(QStringLiteral("loaded %1 films from %2").arg(fos_nfilms).arg(listPath)));
#ifdef MFILM_SPECTRAL
    QString spectralError;
    QString spectralDir = QCoreApplication::applicationDirPath() + QStringLiteral("/spectral");
    if (!QDir(spectralDir).exists() && QDir(QStringLiteral("/usr/share/mfilm-darkroom/spectral")).exists())
        spectralDir = QStringLiteral("/usr/share/mfilm-darkroom/spectral");
    m_spectralReady = m_spectral.init(spectralDir, &spectralError);
    if (!m_spectralReady)
        fos_port_log(qPrintable(QStringLiteral("spectral: ") + spectralError));
    emit spectralReadyChanged();
#endif
    return true;
}

bool Engine::developSync(const QString &cr2, const QString &out, const Options &o, QString *error,
                         const std::function<void(int)> &progress)
{
#ifdef MFILM_SPECTRAL
    if (m_spectralOn && m_spectralReady && o.film >= 0 && o.film < fos_nfilms)
    {
        const QString key = QString::fromUtf8(fos_films[o.film].key);
        if (!SpectralEngine::filmStockFor(key).isEmpty())
        {
            QString spectralError;
            m_spectral.setFilmFormat(m_spectralFormat);
            if (m_spectral.open(cr2, key, m_spectralPaper, o.grain,
                                o.style == 3 ? o.amount : 0, o.exposure, &spectralError)
                && m_spectral.develop(out, o.png, o.quality,
                                      o.size == FOS_SIZE_M ? m_spectral.width() / 3
                                      : o.size == FOS_SIZE_L ? m_spectral.width() / 2 : 0,
                                      &spectralError))
            {
                Options finish = o;
                finish.exposure = 0;       /* the spectral engine applied it */
                finishOutput(out, finish);
                return true;
            }
            const QString note = QStringLiteral("spectral: ") + spectralError
                                 + QStringLiteral("; using M-Film's table");
            fos_port_log(qPrintable(note));
            emit logMessage(note);
        }
    }
#endif
    const QByteArray cr2b = cr2.toUtf8();
    const QByteArray outb = out.toUtf8();
    const QString printPath = out + QStringLiteral(".fop");
    const QByteArray printb = printPath.toUtf8();
    const QByteArray whenb = o.when.toUtf8();

    struct fos_dev *d = fos_dev_start(cr2b.constData(), printb.constData(), o.film, 1,
                                      whenb.constData(), "");
    if (!d) {
        *error = QStringLiteral("can't start the frame: %1").arg(cr2);
        return false;
    }
    fos_dev_adjust(d, o.shadows, o.style, o.amount, o.range, o.spread, o.warmth);
    fos_dev_grain(d, o.grain);
    fos_dev_quality(d, o.quality);
    if (o.png) fos_dev_png(d, outb.constData());
    else fos_dev_jpeg(d, outb.constData());
    if (o.size > FOS_SIZE_S) fos_dev_big(d, o.size, nullptr);
    if (o.stamp) fos_dev_stamp(d, 1);

    int p = 0;
    while ((p = fos_dev_step(d, 40)) >= 0 && p < 1000) {
        progress(p);
        QThread::yieldCurrentThread();
    }
    const bool ok = p >= 1000;
    if (!ok) {
        const char *err = fos_dev_error(d);
        *error = QString::fromUtf8(err && *err ? err : "develop failed");
    }
    fos_dev_free(d);
    QFile::remove(printPath);
    if (ok) finishOutput(out, o);
    return ok;
}

void Engine::finishOutput(const QString &path, const Options &o)
{
    if (o.straighten == 0 && o.shape <= 0 && o.zoom == 100 && o.sharpen <= 0 && o.exposure == 0) return;
    QImage image(path);
    if (image.isNull()) return;
    image = geometry(image, o.straighten, o.shape, o.zoom);
    if (o.sharpen > 0) image = unsharp(image, o.sharpen);
    if (o.exposure != 0) {
        const double gain = std::pow(2.0, o.exposure);
        image = image.convertToFormat(QImage::Format_RGB32);
        for (int y = 0; y < image.height(); ++y) {
            QRgb *line = reinterpret_cast<QRgb *>(image.scanLine(y));
            for (int x = 0; x < image.width(); ++x) {
                const QRgb p = line[x];
                auto cl = [gain](int v) { return int(qBound(0.0, v * gain, 255.0)); };
                line[x] = qRgb(cl(qRed(p)), cl(qGreen(p)), cl(qBlue(p)));
            }
        }
    }
    const QString tmp = path + QStringLiteral(".finish");
    if (o.png) {
        if (image.save(tmp, "PNG")) {
            QFile::remove(path);
            QFile::rename(tmp, path);
        }
    } else if (image.save(tmp, "JPEG", 95)) {
        keepJpegMetadata(path, tmp, path);
        QFile::remove(tmp);
    }
}

void Engine::setFinish(int straighten, int shape, int zoom, int sharpen)
{
    m_straighten = straighten;
    m_shape = shape;
    m_zoom = zoom;
    m_sharpen = sharpen;
}

void Engine::setExposure(double ev)
{
    if (qFuzzyCompare(m_exposure, ev)) return;
    m_exposure = ev;
    emit exposureChanged();
}

qint64 Engine::freeBytes(const QString &path) const
{
    QString probe = path;
    while (!probe.isEmpty() && !QFileInfo::exists(probe)) {
        const QString up = QFileInfo(probe).absolutePath();
        if (up == probe) break;
        probe = up;
    }
    QStorageInfo storage(probe.isEmpty() ? QDir::homePath() : probe);
    return storage.isValid() ? storage.bytesAvailable() : 0;
}

void Engine::setSpectralPaper(const QString &paper)
{
    if (m_spectralPaper == paper) return;
    m_spectralPaper = paper;
    emit spectralPaperChanged();
}

void Engine::setSpectral(bool on)
{
    if (m_spectralOn == on) return;
    m_spectralOn = on;
    emit spectralChanged();
}

bool Engine::hasSpectral(int film) const
{
#ifdef MFILM_SPECTRAL
    if (film >= 0 && film < fos_nfilms)
        return !SpectralEngine::filmStockFor(QString::fromUtf8(fos_films[film].key)).isEmpty();
#endif
    return false;
}

void Engine::develop(const QString &cr2, const QString &out, int film, int size, bool stamp,
                     int shadows, int style, int amount, int range, int spread, int warmth,
                     int grain, bool png, int quality, const QString &when)
{
    if (m_busy) return;
    Options o;
    o.film = film; o.size = size; o.stamp = stamp;
    o.shadows = shadows; o.style = style; o.amount = amount; o.range = range;
    o.spread = spread; o.warmth = warmth; o.grain = grain;
    o.png = png; o.quality = quality; o.when = when;
    o.exposure = m_exposure;
    o.straighten = m_straighten; o.shape = m_shape; o.zoom = m_zoom; o.sharpen = m_sharpen;

    setBusy(true);
    setProgress(0);
    QDir().mkpath(QFileInfo(out).absolutePath());

    QtConcurrent::run([this, cr2, out, o] {
        QMutexLocker lock(&m_mutex);
        QString error;
        const bool ok = developSync(cr2, out, o, &error, [this](int p) {
            QMetaObject::invokeMethod(this, [this, p] { setProgress(p); }, Qt::QueuedConnection);
        });
        QMetaObject::invokeMethod(this, [this, ok, out, error] {
            setProgress(ok ? 1000 : m_progress);
            setBusy(false);
            if (!ok) setError(error);
            emit developed(ok, out, error);
        }, Qt::QueuedConnection);
    });
}

void Engine::preview(const QString &cr2, int film, bool stamp)
{
    if (m_busy || cr2.isEmpty()) return;
    Options o;
    o.film = film;
    o.size = FOS_SIZE_S;
    o.stamp = stamp;
    o.quality = 92;
    o.exposure = m_exposure;
    o.straighten = m_straighten; o.shape = m_shape; o.zoom = m_zoom; o.sharpen = m_sharpen;
    Options plain = o;
    plain.shadows = 0; plain.style = 0; plain.amount = 50; plain.range = 50;
    plain.spread = 50; plain.warmth = 0; plain.grain = 100; plain.sharpen = 0;
    const QString out = QDir(m_cacheDir).filePath(QStringLiteral("preview.jpg"));
    const QString plainOut = QDir(m_cacheDir).filePath(QStringLiteral("preview-plain.jpg"));

    setBusy(true);
    setProgress(0);
    QtConcurrent::run([this, cr2, out, plainOut, o, plain] {
        QMutexLocker lock(&m_mutex);
        QString error;
        bool ok = false, plainOk = false;
#ifdef MFILM_SPECTRAL
        if (m_spectralOn && m_spectralReady && o.film >= 0 && o.film < fos_nfilms)
        {
            const QString key = QString::fromUtf8(fos_films[o.film].key);
            if (!SpectralEngine::filmStockFor(key).isEmpty())
            {
                QString spectralError;
                if (m_spectral.open(cr2, key, m_spectralPaper, o.grain,
                                    o.style == 3 ? o.amount : 0, o.exposure, &spectralError)
                    && m_spectral.renderPreview(out, &spectralError))
                {
                    finishOutput(out, o);
                    ok = true;
                }
                else
                {
                    error = spectralError;
                    const QString note = QStringLiteral("spectral: ") + spectralError
                                         + QStringLiteral("; using M-Film's table");
                    fos_port_log(qPrintable(note));
                    emit logMessage(note);
                }
            }
        }
#endif
        if (!ok)
        {
            ok = developSync(cr2, out, o, &error, [this](int p) {
                QMetaObject::invokeMethod(this, [this, p] { setProgress(p); }, Qt::QueuedConnection);
            });
            QString plainError;
            plainOk = ok && developSync(cr2, plainOut, plain, &plainError, [](int) {});
        }
        QMetaObject::invokeMethod(this, [this, ok, out, plainOk, plainOut, error] {
            setBusy(false);
            setProgress(ok ? 1000 : 0);
            if (!ok) setError(error);
            if (ok) {
                m_previewPath = out;
                m_plainPath = plainOk ? plainOut : QString();
                m_histogram = histogramOf(out);
                emit histogramChanged();
                emit previewPathChanged();
                emit plainPathChanged();
            }
            emit previewReady(ok, out, error);
        }, Qt::QueuedConnection);
    });
}

namespace {
QVariantList histogramOf(const QString &path)
{
    QImage image(path);
    QVariantList bins;
    bins.reserve(64);
    for (int i = 0; i < 64; ++i) bins.append(0);
    if (image.isNull()) return bins;
    image = image.scaled(480, 480, Qt::KeepAspectRatio, Qt::SmoothTransformation)
                 .convertToFormat(QImage::Format_RGB32);
    QVector<int> counts(64, 0);
    for (int y = 0; y < image.height(); ++y) {
        const QRgb *line = reinterpret_cast<const QRgb *>(image.constScanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            const QRgb p = line[x];
            const int l = (qRed(p) * 77 + qGreen(p) * 150 + qBlue(p) * 29) >> 8;
            counts[qBound(0, l >> 2, 63)]++;
        }
    }
    for (int i = 0; i < 64; ++i) bins[i] = counts[i];
    return bins;
}
} // namespace

QVariantMap Engine::readRoll(const QString &path)
{
    QVariantMap out;
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        out.insert(QStringLiteral("ok"), false);
        out.insert(QStringLiteral("error"), QStringLiteral("can't read %1").arg(path));
        return out;
    }
    const QString text = QString::fromUtf8(f.readAll());
    f.close();

    QString roll, film, loaded;
    int exposures = 0;
    QList<QPair<int, QString>> listed;
    QList<QStringList> listedParts;
    const QRegularExpression space(QStringLiteral("\\s+"));
    for (const QString &raw : text.split(QLatin1Char('\n'))) {
        const QString line = raw.trimmed();
        if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) continue;
        if (line.startsWith(QStringLiteral("roll")) && line.contains(QLatin1Char('=')))
            roll = line.section(QLatin1Char('='), 1).trimmed();
        else if (line.startsWith(QStringLiteral("film")) && line.contains(QLatin1Char('=')))
            film = line.section(QLatin1Char('='), 1).trimmed();
        else if (line.startsWith(QStringLiteral("exposures")) && line.contains(QLatin1Char('=')))
            exposures = line.section(QLatin1Char('='), 1).trimmed().toInt();
        else if (line.startsWith(QStringLiteral("loaded")) && line.contains(QLatin1Char('=')))
            loaded = line.section(QLatin1Char('='), 1).trimmed();
        else {
            const QStringList parts = line.split(space, Qt::SkipEmptyParts);
            if (parts.size() >= 2) {
                bool ok = false;
                const int number = parts[0].toInt(&ok);
                if (ok && number > 0) { listed.append({number, parts[1]}); listedParts.append(parts); }
            }
        }
    }

    const QDir dir = QFileInfo(path).absoluteDir();
    const QStringList files = dir.entryList(QDir::Files);
    QVariantList frames;
    int found = 0;
    for (const auto &entry : listed) {
        QString match;
        for (const QString &name : files) {
            if (name.compare(entry.second, Qt::CaseInsensitive) == 0) { match = name; break; }
        }
        if (match.isEmpty()) {
            const QRegularExpression digits(QStringLiteral("(\\d+)"));
            const auto want = digits.match(entry.second);
            for (const QString &name : files) {
                const auto have = digits.match(name);
                if (want.hasMatch() && have.hasMatch() && want.captured(1) == have.captured(1)) {
                    match = name;
                    break;
                }
            }
        }
        QVariantMap frame;
        frame.insert(QStringLiteral("number"), entry.first);
        frame.insert(QStringLiteral("name"), entry.second);
        frame.insert(QStringLiteral("exists"), !match.isEmpty());
        frame.insert(QStringLiteral("path"), match.isEmpty() ? QString() : dir.absoluteFilePath(match));
        const int at = listed.indexOf(entry);
        const QStringList parts = at >= 0 && at < listedParts.size() ? listedParts.at(at) : QStringList();
        frame.insert(QStringLiteral("time"), parts.size() > 3 ? parts[3] : QString());
        frame.insert(QStringLiteral("fstop"), parts.size() > 4 ? parts[4] : QString());
        if (!match.isEmpty()) ++found;
        frames.append(frame);
    }

    int filmIndex = -1;
    for (int i = 0; i < fos_nfilms; ++i) {
        if (film.compare(QString::fromUtf8(fos_films[i].key), Qt::CaseInsensitive) == 0) {
            filmIndex = i;
            break;
        }
    }

    out.insert(QStringLiteral("ok"), true);
    out.insert(QStringLiteral("roll"), roll);
    out.insert(QStringLiteral("film"), film);
    out.insert(QStringLiteral("filmIndex"), filmIndex);
    out.insert(QStringLiteral("exposures"), exposures);
    out.insert(QStringLiteral("loaded"), loaded);
    out.insert(QStringLiteral("frames"), frames);
    out.insert(QStringLiteral("found"), found);
    return out;
}

void Engine::copyToClipboard(const QString &text)
{
    if (QClipboard *clipboard = QGuiApplication::clipboard())
        clipboard->setText(text);
}

QVariantList Engine::scanRolls(const QString &dir)
{
    QVariantList rolls;
    QDirIterator it(dir, {QStringLiteral("ROLL_*.TXT"), QStringLiteral("ROLL_*.txt")},
                    QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const QString logPath = it.next();
        QVariantMap roll = readRoll(logPath);
        if (!roll.value(QStringLiteral("ok")).toBool()) continue;
        const QVariantList all = roll.value(QStringLiteral("frames")).toList();
        QVariantList frames;
        qint64 bytes = 0;
        for (const QVariant &v : all) {
            const QVariantMap f = v.toMap();
            if (!f.value(QStringLiteral("exists")).toBool()) continue;
            frames.append(f);
            bytes += QFileInfo(f.value(QStringLiteral("path")).toString()).size();
        }
        if (frames.isEmpty()) continue;
        roll.insert(QStringLiteral("frames"), frames);
        roll.insert(QStringLiteral("count"), frames.size());
        roll.insert(QStringLiteral("bytes"), bytes);
        const int filmIndex = roll.value(QStringLiteral("filmIndex")).toInt();
        if (filmIndex >= 0 && filmIndex < fos_nfilms) {
            const struct fos_film *film = &fos_films[filmIndex];
            roll.insert(QStringLiteral("filmName"), QString::fromUtf8(film->name ? film->name : ""));
            roll.insert(QStringLiteral("filmBrand"), QString::fromUtf8(film->brand ? film->brand : ""));
            roll.insert(QStringLiteral("filmProcess"), QString::fromUtf8(film->process ? film->process : ""));
            roll.insert(QStringLiteral("filmIso"), film->box_iso);
            roll.insert(QStringLiteral("filmGroup"), QString::fromUtf8(fos_group_names[film->group]));
        }
        rolls.append(roll);
    }
    std::sort(rolls.begin(), rolls.end(), [](const QVariant &a, const QVariant &b) {
        const auto x = a.toMap(), y = b.toMap();
        return x.value(QStringLiteral("roll")).toString() > y.value(QStringLiteral("roll")).toString();
    });
    return rolls;
}

bool Engine::ensureDir(const QString &path)
{
    return QDir().mkpath(path);
}

bool Engine::fileExists(const QString &path) const
{
    return QFileInfo::exists(path);
}

QVariantMap Engine::rawSize(const QString &src)
{
    int w = 0, h = 0;
    if (!fos_dev_probe(src.toUtf8().constData(), &w, &h)) return {};
    return {{QStringLiteral("width"), w}, {QStringLiteral("height"), h}};
}

QString Engine::thumbnail(const QString &src, int longEdge)
{
#ifdef MFILM_SPECTRAL
    const QFileInfo info(src);
    if (!info.exists()) return QString();
    const QByteArray key = QCryptographicHash::hash(
        (info.absoluteFilePath() + QLatin1Char('|') + QString::number(longEdge) + QLatin1Char('|')
         + QString::number(info.lastModified().toMSecsSinceEpoch())).toUtf8(),
        QCryptographicHash::Sha1).toHex().left(24);
    const QString dir = QDir(m_cacheDir).filePath(QStringLiteral("thumbs"));
    QDir().mkpath(dir);
    const QString out = QDir(dir).filePath(QString::fromLatin1(key) + QStringLiteral(".jpg"));
    if (QFileInfo::exists(out)) return out;
    spkhost::Rgba8 rgba;
    std::string source, failure;
    if (!spkhost::thumbnail(src.toStdString(), uint32_t(longEdge), rgba, source, failure))
        return QString();
    const QImage image(rgba.rgba.data(), int(rgba.width), int(rgba.height), QImage::Format_RGBA8888);
    if (!image.save(out, "JPEG", 85)) return QString();
    return out;
#else
    Q_UNUSED(src);
    Q_UNUSED(longEdge);
    return QString();
#endif
}

void Engine::clearPreview()
{
    m_previewPath.clear();
    emit previewPathChanged();
}

void Engine::setBusy(bool busy)
{
    if (m_busy == busy) return;
    m_busy = busy;
    emit busyChanged();
}

void Engine::setProgress(int value)
{
    if (m_progress == value) return;
    m_progress = value;
    emit progressChanged(value);
}

void Engine::setError(const QString &error)
{
    if (m_lastError == error) return;
    m_lastError = error;
    emit lastErrorChanged();
}
