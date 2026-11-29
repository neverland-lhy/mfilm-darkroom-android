#pragma once

#include <QObject>
#include <QVariantList>
#include <QString>
#include <QMutex>
#include <functional>

#ifdef MFILM_SPECTRAL
#include "spectral.h"
#endif

/* The camera's own darkroom (fos_dev.c) behind a Qt object. */
class Engine : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList films READ films NOTIFY filmsChanged)
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(QString appDir READ appDir CONSTANT)
    Q_PROPERTY(QString cacheDir READ cacheDir CONSTANT)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(int progress READ progress NOTIFY progressChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)
    Q_PROPERTY(QString previewPath READ previewPath NOTIFY previewPathChanged)
    Q_PROPERTY(QString plainPath READ plainPath NOTIFY plainPathChanged)
    Q_PROPERTY(QVariantList histogram READ histogram NOTIFY histogramChanged)
    Q_PROPERTY(QString startupFile READ startupFile CONSTANT)
    Q_PROPERTY(QString startupRoll READ startupRoll CONSTANT)
    Q_PROPERTY(QString startupFilm READ startupFilm CONSTANT)
    Q_PROPERTY(QString startupLibrary READ startupLibrary CONSTANT)
    Q_PROPERTY(QString picturesDir READ picturesDir CONSTANT)
    Q_PROPERTY(QString assetsDir READ assetsDir CONSTANT)
    Q_PROPERTY(double exposure READ exposure WRITE setExposure NOTIFY exposureChanged)
    Q_PROPERTY(bool spectral READ spectral WRITE setSpectral NOTIFY spectralChanged)
    Q_PROPERTY(bool spectralReady READ spectralReady NOTIFY spectralReadyChanged)
    Q_PROPERTY(QString spectralPaper READ spectralPaper WRITE setSpectralPaper NOTIFY spectralPaperChanged)

public:
    explicit Engine(QObject *parent = nullptr);
    ~Engine() override;

    QVariantList films() const { return m_films; }
    QString version() const { return m_version; }
    QString appDir() const { return m_appDir; }
    QString cacheDir() const { return m_cacheDir; }
    bool busy() const { return m_busy; }
    int progress() const { return m_progress; }
    QString lastError() const { return m_lastError; }
    QString previewPath() const { return m_previewPath; }
    QString plainPath() const { return m_plainPath; }
    QVariantList histogram() const { return m_histogram; }
    QString startupFile() const { return m_startupFile; }
    void setStartupFile(const QString &path) { m_startupFile = path; }
    QString startupRoll() const { return m_startupRoll; }
    void setStartupRoll(const QString &path) { m_startupRoll = path; }
    QString startupFilm() const { return m_startupFilm; }
    void setStartupFilm(const QString &key) { m_startupFilm = key; }
    QString startupLibrary() const { return m_startupLibrary; }
    void setStartupLibrary(const QString &dir) { m_startupLibrary = dir; }
    QString picturesDir() const { return m_picturesDir; }
    QString assetsDir() const { return m_assetsDir; }
    double exposure() const { return m_exposure; }
    void setExposure(double ev);
    Q_INVOKABLE qint64 freeBytes(const QString &path) const;
    bool spectral() const { return m_spectralOn; }
    void setSpectral(bool on);
    bool spectralReady() const { return m_spectralReady; }
    QString spectralPaper() const { return m_spectralPaper; }
    void setSpectralPaper(const QString &paper);
    void setSpectralFormat(double mm) { m_spectralFormat = qBound(4.0, mm, 200.0); }
    Q_INVOKABLE bool hasSpectral(int film) const;

    /* FOSFILMS.BIN and the LOOKnn.LUT tables, as the Android assets lay them out */
    Q_INVOKABLE bool load(const QString &dir);
    Q_INVOKABLE void develop(const QString &cr2, const QString &out, int film, int size, bool stamp,
                             int shadows, int style, int amount, int range, int spread, int warmth,
                             int grain, bool png, int quality, const QString &when);
    Q_INVOKABLE void preview(const QString &cr2, int film, bool stamp);
    Q_INVOKABLE void clearPreview();
    Q_INVOKABLE QVariantMap readRoll(const QString &path);
    Q_INVOKABLE void copyToClipboard(const QString &text);
    Q_INVOKABLE QVariantList scanRolls(const QString &dir);
    Q_INVOKABLE QString thumbnail(const QString &src, int longEdge);
    Q_INVOKABLE QVariantMap rawSize(const QString &src);
    Q_INVOKABLE bool ensureDir(const QString &path);
    Q_INVOKABLE bool fileExists(const QString &path) const;
    Q_INVOKABLE void setFinish(int straighten, int shape, int zoom, int sharpen);

signals:
    void filmsChanged();
    void busyChanged();
    void progressChanged(int value);
    void lastErrorChanged();
    void previewPathChanged();
    void plainPathChanged();
    void histogramChanged();
    void developed(bool ok, const QString &path, const QString &error);
    void spectralChanged();
    void spectralReadyChanged();
    void spectralPaperChanged();
    void exposureChanged();
    void logMessage(const QString &text);
    void previewReady(bool ok, const QString &path, const QString &error);

private:
    struct Options
    {
        int film = 0;
        int size = 0;
        bool stamp = false;
        int shadows = 0;
        int style = 0;
        int amount = 50;
        int range = 50;
        int spread = 50;
        int warmth = 0;
        int grain = 100;
        bool png = false;
        int quality = 92;
        double exposure = 0;
        int straighten = 0;
        int shape = 0;
        int zoom = 100;
        int sharpen = 0;
        QString when;
    };

    bool developSync(const QString &cr2, const QString &out, const Options &o, QString *error,
                     const std::function<void(int)> &progress);
    void finishOutput(const QString &path, const Options &o);
    void setBusy(bool busy);
    void setProgress(int value);
    void setError(const QString &error);

    QVariantList m_films;
    QString m_version;
    QString m_appDir;
    QString m_cacheDir;
    bool m_busy = false;
    int m_progress = 0;
    QString m_lastError;
    QString m_previewPath;
    QString m_plainPath;
    int m_straighten = 0;
    int m_shape = 0;
    int m_zoom = 100;
    int m_sharpen = 0;
    QVariantList m_histogram;
    QString m_startupFile;
    QString m_startupRoll;
    QString m_startupFilm;
    QString m_startupLibrary;
    QString m_picturesDir;
    QString m_assetsDir;
    double m_exposure = 0;
    QMutex m_mutex;
    uint8_t *m_filmBlob = nullptr;
#ifdef MFILM_SPECTRAL
    SpectralEngine m_spectral;
#endif
    bool m_spectralOn = true;
    bool m_spectralReady = false;
    QString m_spectralPaper;
    double m_spectralFormat = 35.0;
};
