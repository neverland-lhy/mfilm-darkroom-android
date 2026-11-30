#include "spectral.h"

#include <QFile>
#include <QHash>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>

#include <cstring>
#include <vector>

#include "spektrafilm/spk_engine.h"
#include "image_io.hpp"
#include "output.hpp"

namespace {

const QHash<QString, QString> &profileMap()
{
    static const QHash<QString, QString> map = {
        {QStringLiteral("portra160"), QStringLiteral("kodak_portra_160")},
        {QStringLiteral("portra160nc"), QStringLiteral("kodak_portra_160")},
        {QStringLiteral("portra160vc"), QStringLiteral("kodak_portra_160")},
        {QStringLiteral("portra400"), QStringLiteral("kodak_portra_400")},
        {QStringLiteral("portra400nc"), QStringLiteral("kodak_portra_400")},
        {QStringLiteral("portra400vc"), QStringLiteral("kodak_portra_400")},
        {QStringLiteral("portra400uc"), QStringLiteral("kodak_portra_400")},
        {QStringLiteral("portra800"), QStringLiteral("kodak_portra_800")},
        {QStringLiteral("ektar100"), QStringLiteral("kodak_ektar_100")},
        {QStringLiteral("gold200"), QStringLiteral("kodak_gold_200")},
        {QStringLiteral("ultramax400"), QStringLiteral("kodak_ultramax_400")},
        {QStringLiteral("pro400h"), QStringLiteral("fujifilm_pro_400h")},
        {QStringLiteral("pro160c"), QStringLiteral("fujifilm_pro_400h")},
        {QStringLiteral("pro800z"), QStringLiteral("fujifilm_pro_400h")},
        {QStringLiteral("c200"), QStringLiteral("fujifilm_c200")},
        {QStringLiteral("superia100"), QStringLiteral("fujifilm_c200")},
        {QStringLiteral("superia200"), QStringLiteral("fujifilm_c200")},
        {QStringLiteral("superia400"), QStringLiteral("fujifilm_xtra_400")},
        {QStringLiteral("superia800"), QStringLiteral("fujifilm_xtra_400")},
        {QStringLiteral("superia1600"), QStringLiteral("fujifilm_xtra_400")},
        {QStringLiteral("xtra800"), QStringLiteral("fujifilm_xtra_400")},
        {QStringLiteral("velvia50"), QStringLiteral("fujifilm_velvia_100")},
        {QStringLiteral("velvia100"), QStringLiteral("fujifilm_velvia_100")},
        {QStringLiteral("provia100f"), QStringLiteral("fujifilm_provia_100f")},
        {QStringLiteral("astia100f"), QStringLiteral("fujifilm_provia_100f")},
        {QStringLiteral("sensia100"), QStringLiteral("fujifilm_provia_100f")},
        {QStringLiteral("kodachrome64"), QStringLiteral("kodak_kodachrome_64")},
        {QStringLiteral("kodachrome25"), QStringLiteral("kodak_kodachrome_64")},
        {QStringLiteral("kodachrome200"), QStringLiteral("kodak_kodachrome_64")},
        {QStringLiteral("ektachrome100"), QStringLiteral("kodak_ektachrome_100")},
        {QStringLiteral("elitechrome200"), QStringLiteral("kodak_ektachrome_100")},
        {QStringLiteral("elitechrome400"), QStringLiteral("kodak_ektachrome_100")},
        {QStringLiteral("cinestill800t"), QStringLiteral("cinestill_800t")},
        {QStringLiteral("cinestill400t"), QStringLiteral("cinestill_800t")},
        {QStringLiteral("hp5"), QStringLiteral("ilford_hp5_plus_400")},
        {QStringLiteral("trix400"), QStringLiteral("kodak_tri_x_400")},
        {QStringLiteral("acros100"), QStringLiteral("fujifilm_neopan_acros_100_ii")},
        {QStringLiteral("tmax100"), QStringLiteral("kodak_tmax_100")},
    };
    return map;
}

bool isBwKey(const QString &key)
{
    static const char *const keys[] = {
        "hp5", "trix400", "acros100", "tmax100", "delta100", "delta400", "delta3200",
        "fp4", "panf50", "apx25", "apx100", "bw400cn", "neopan1600", "ortho25",
        "hie", "ir400", "rollei"
    };
    for (const char *k : keys)
        if (key.startsWith(QLatin1String(k))) return true;
    return false;
}

} // namespace

QString SpectralEngine::filmStockFor(const QString &mfilmKey)
{
    return profileMap().value(mfilmKey);
}

bool SpectralEngine::isSlide(const QString &mfilmKey)
{
    static const char *const keys[] = {
        "velvia", "provia", "astia", "sensia", "kodachrome", "ektachrome",
        "elitechrome", "e100", "e200", "e400", "rdp", "rdpiii", "rvp"
    };
    for (const char *k : keys)
        if (mfilmKey.startsWith(QLatin1String(k))) return true;
    return false;
}

QString SpectralEngine::paperFor(const QString &mfilmKey)
{
    if (isBwKey(mfilmKey)) return QStringLiteral("ilford_multigrade_iv_rc");
    if (mfilmKey.startsWith(QStringLiteral("cinestill")) || mfilmKey.startsWith(QStringLiteral("vision")))
        return QStringLiteral("kodak_2383");
    if (isSlide(mfilmKey)) return QStringLiteral("kodak_2383");
    return QStringLiteral("kodak_portra_endura");
}

SpectralEngine::~SpectralEngine()
{
    close();
    if (m_engine) spk_engine_destroy(m_engine);
    m_engine = nullptr;
}

bool SpectralEngine::init(const QString &resourcesDir, QString *error)
{
    if (m_engine) return true;
    const QByteArray dir = resourcesDir.toUtf8();
    m_resources = resourcesDir;
    m_engine = spk_engine_create(dir.constData(), nullptr);
    if (!m_engine) {
        if (error) *error = QStringLiteral("can't open the spectral engine resources at %1").arg(resourcesDir);
        return false;
    }
    return true;
}

void SpectralEngine::close()
{
    if (m_session) spk_session_release(m_session);
    m_session = nullptr;
    m_width = m_height = 0;
}

bool SpectralEngine::open(const QString &path, const QString &mfilmKey, const QString &paperOverride,
                          int grainPercent, int halationAmount, double exposure, QString *error)
{
    close();
    m_filmKey = mfilmKey;
    m_filmStock = filmStockFor(mfilmKey);
    if (m_filmStock.isEmpty()) {
        if (error) *error = QStringLiteral("no spectral profile for %1").arg(mfilmKey);
        return false;
    }
    m_paper = paperOverride.isEmpty() ? paperFor(mfilmKey) : paperOverride;
    m_slide = isSlide(mfilmKey);

    spkhost::DecodeOptions options;
    spkhost::FloatImage image;
    spkhost::Probe probe;
    std::string failure;
    if (!spkhost::decode_linear_prophoto(path.toStdString(), options, image, probe, failure)) {
        if (error) *error = QStringLiteral("decode: %1").arg(QString::fromStdString(failure));
        return false;
    }

    QJsonObject params;
    params.insert(QStringLiteral("film_stock"), m_filmStock);
    params.insert(QStringLiteral("print_stock"), m_paper);
    params.insert(QStringLiteral("scan_film"), m_slide);
    params.insert(QStringLiteral("auto_exposure"), false);
    params.insert(QStringLiteral("product_defaults"), true);
    params.insert(QStringLiteral("exposure_baseline_ev"), 0.0);
    params.insert(QStringLiteral("exposure_compensation_ev"), exposure);
    params.insert(QStringLiteral("film_format_mm"), qBound(4.0, m_filmFormat, 200.0));
    params.insert(QStringLiteral("grain_active"), grainPercent > 0);
    params.insert(QStringLiteral("grain_amount"), qBound(0.0, grainPercent / 100.0, 2.0));
    if (halationAmount > 0) {
        params.insert(QStringLiteral("halation_active"), true);
        params.insert(QStringLiteral("halation_amount"), qBound(0.0, halationAmount / 50.0, 4.0));
    }
    const QByteArray paramsJson = QJsonDocument(params).toJson(QJsonDocument::Compact);

    const spk_image input{image.rgb.data(), image.width, image.height, 3};
    char *reply = nullptr;
    m_session = spk_open(m_engine, &input, paramsJson.constData(), &reply);
    if (reply) spk_string_free(reply);
    if (!m_session) {
        if (error) *error = QStringLiteral("spectral open: %1").arg(QString::fromUtf8(spk_last_error(m_engine)));
        return false;
    }
    m_probe = std::move(probe);
    m_width = int(image.width);
    m_height = int(image.height);
    return true;
}

bool SpectralEngine::render(const char *tier, QString *error, std::vector<uint8_t> *rgba,
                            int *width, int *height)
{
    if (!m_session) {
        if (error) *error = QStringLiteral("no spectral session");
        return false;
    }
    spk_result result{};
    const spk_status status = spk_render(m_session, tier, &result);
    if (status != SPK_OK) {
        if (error) *error = QStringLiteral("spectral render: %1").arg(QString::fromUtf8(spk_last_error(m_engine)));
        return false;
    }
    spkhost::OutputTransform transform;
    std::string failure;
    if (!transform.fetch(m_engine, "ProPhoto RGB", "sRGB", failure)) {
        spk_result_free(&result);
        if (error) *error = QStringLiteral("output transform: %1").arg(QString::fromStdString(failure));
        return false;
    }
    std::vector<float> linear;
    transform.to_linear(result.rgba16, result.width, result.height, result.row_stride_px, linear);
    std::vector<uint8_t> out;
    transform.encode_rgba8(linear, out);
    if (rgba) rgba->swap(out);
    if (width) *width = int(result.width);
    if (height) *height = int(result.height);
    spk_result_free(&result);
    return true;
}

bool SpectralEngine::renderPreview(const QString &outPath, QString *error)
{
    std::vector<uint8_t> rgba;
    int width = 0, height = 0;
    if (!render("preview", error, &rgba, &width, &height)
        && !render("live", error, &rgba, &width, &height))
        return false;
    QImage image(rgba.data(), width, height, QImage::Format_RGBA8888);
    if (qMax(width, height) > 1600) {
        image = image.scaled(1600, 1600, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    if (!image.save(outPath, "JPEG", 92)) {
        if (error) *error = QStringLiteral("can't write %1").arg(outPath);
        return false;
    }
    return true;
}

bool SpectralEngine::develop(const QString &outPath, bool png, int quality, int longEdge, QString *error)
{
    std::vector<uint8_t> rgba;
    int width = 0, height = 0;
    if (!render("full", error, &rgba, &width, &height)) return false;

    if (longEdge > 0 && qMax(width, height) > longEdge) {
        QImage image(rgba.data(), width, height, QImage::Format_RGBA8888);
        const QImage scaled = image.scaled(longEdge, longEdge, Qt::KeepAspectRatio,
                                           Qt::SmoothTransformation)
                                  .convertToFormat(QImage::Format_RGBA8888);
        width = scaled.width();
        height = scaled.height();
        rgba.assign(scaled.constBits(), scaled.constBits() + scaled.sizeInBytes());
    }

    std::vector<uint8_t> rgb;
    rgb.reserve(size_t(width) * size_t(height) * 3);
    for (size_t i = 0; i + 3 < rgba.size(); i += 4) {
        rgb.push_back(rgba[i]);
        rgb.push_back(rgba[i + 1]);
        rgb.push_back(rgba[i + 2]);
    }

    std::vector<uint8_t> icc;
    std::string failure;
    const std::filesystem::path resources(m_resources.toStdString());
    if (!spkhost::icc_for("sRGB", resources, icc, failure)) {
        if (error) *error = QStringLiteral("sRGB profile: %1").arg(QString::fromStdString(failure));
        return false;
    }

    const spkhost::Probe &probe = m_probe;
    spkhost::Exif exif;
    exif.make = probe.metadata.make;
    exif.model = probe.metadata.model;
    exif.lens = probe.metadata.lens;
    exif.datetime_original = probe.metadata.datetime_original;
    exif.iso = probe.metadata.iso.value_or(0);
    exif.shutter_s = probe.metadata.shutter_s.value_or(0);
    exif.aperture = probe.metadata.aperture.value_or(0);
    exif.focal_mm = probe.metadata.focal_mm.value_or(0);

    std::vector<uint8_t> bytes;
    const bool ok = png
        ? spkhost::encode_png8(rgb.data(), width, height, icc, bytes, failure, &exif)
        : spkhost::encode_jpeg(rgb.data(), width, height, quality, icc, bytes, failure, &exif);
    if (!ok) {
        if (error) *error = QStringLiteral("encode: %1").arg(QString::fromStdString(failure));
        return false;
    }
    QFile file(outPath);
    if (!file.open(QIODevice::WriteOnly)
        || file.write(reinterpret_cast<const char *>(bytes.data()), qint64(bytes.size())) != qint64(bytes.size())) {
        if (error) *error = QStringLiteral("can't write %1").arg(outPath);
        return false;
    }
    file.close();
    return true;
}
