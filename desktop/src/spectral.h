#pragma once

#include <QString>
#include <cstdint>
#include <vector>

#include "image_io.hpp"

struct spk_engine;
struct spk_session;

/*
 * The SpektraLab engine, in this process: LibRaw decodes the RAW to linear
 * ProPhoto, spk_* develops it spectrally, and spkhost's output transform
 * writes sRGB JPEG/PNG. No child process and no protocol.
 */
class SpectralEngine
{
public:
    SpectralEngine() = default;
    ~SpectralEngine();

    bool init(const QString &resourcesDir, QString *error);
    bool ready() const { return m_engine != nullptr; }

    /* The SpektraLab profile for an M-Film film key, or empty when the shelf's
     * film has no spectral profile. */
    static QString filmStockFor(const QString &mfilmKey);
    static QString paperFor(const QString &mfilmKey);
    static bool isSlide(const QString &mfilmKey);

    void setFilmFormat(double mm) { m_filmFormat = mm; }
    double filmFormat() const { return m_filmFormat; }

    bool open(const QString &path, const QString &mfilmKey, const QString &paperOverride,
              int grainPercent, int halationAmount, double exposure, QString *error);
    bool renderPreview(const QString &outPath, QString *error);
    bool develop(const QString &outPath, bool png, int quality, int longEdge, QString *error);
    void close();

    const QString &filmStock() const { return m_filmStock; }
    const QString &paper() const { return m_paper; }
    int width() const { return m_width; }
    int height() const { return m_height; }

private:
    bool render(const char *tier, QString *error, std::vector<uint8_t> *rgba,
                int *width, int *height);
    spk_engine *m_engine = nullptr;
    spk_session *m_session = nullptr;
    spkhost::Probe m_probe;
    QString m_resources;
    QString m_filmKey;
    QString m_filmStock;
    QString m_paper;
    bool m_slide = false;
    double m_filmFormat = 35.0;
    int m_width = 0;
    int m_height = 0;
};
