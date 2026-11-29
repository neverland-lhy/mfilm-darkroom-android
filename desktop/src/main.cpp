#include <QCommandLineParser>
#include <QGuiApplication>
#include <QFontDatabase>
#include <QDir>
#include <QDirIterator>
#include <QQuickWindow>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTimer>

#include "engine.h"

int main(int argc, char *argv[])
{
    if (qEnvironmentVariableIsSet("MFILM_SOFTWARE"))
        qputenv("QT_QUICK_BACKEND", "software");

    qputenv("QT_QUICK_CONTROLS_STYLE", "Basic");
    QGuiApplication app(argc, argv);

    // Barlow, the typeface Darkrooms draws its interface with.
    for (const QString &dir : {QCoreApplication::applicationDirPath() + QStringLiteral("/assets/fonts"),
                               QStringLiteral("/usr/share/mfilm-darkroom/fonts")}) {
        QDirIterator it(dir, {QStringLiteral("*.ttf")}, QDir::Files);
        while (it.hasNext()) QFontDatabase::addApplicationFont(it.next());
    }
    app.setApplicationName(QStringLiteral("M-Film Darkroom"));
    app.setOrganizationName(QStringLiteral("M-Film"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("M-Film darkroom for the desktop"));
    parser.addHelpOption();
    QCommandLineOption engineDir(QStringLiteral("engine-dir"), QStringLiteral("FOSFILMS.BIN and tables/"), QStringLiteral("dir"));
    QCommandLineOption develop(QStringLiteral("develop"), QStringLiteral("Develop one frame, no window"), QStringLiteral("cr2"));
    QCommandLineOption output(QStringLiteral("out"), QStringLiteral("Where the print goes"), QStringLiteral("path"));
    QCommandLineOption film(QStringLiteral("film"), QStringLiteral("Film key, e.g. portra400"), QStringLiteral("key"), QStringLiteral("portra400"));
    QCommandLineOption size(QStringLiteral("size"), QStringLiteral("0 screen, 1 medium, 2 large, 3 full"), QStringLiteral("n"), QStringLiteral("3"));
    QCommandLineOption png(QStringLiteral("png"), QStringLiteral("Write a lossless PNG"));
    QCommandLineOption stamp(QStringLiteral("stamp"), QStringLiteral("Print the date in the corner"));
    QCommandLineOption openFile(QStringLiteral("open"), QStringLiteral("Open this frame at startup"), QStringLiteral("path"));
    QCommandLineOption openRoll(QStringLiteral("roll"), QStringLiteral("Open this ROLL_NNN.TXT at startup"), QStringLiteral("path"));
    QCommandLineOption library(QStringLiteral("library"), QStringLiteral("Scan this folder for rolls at startup"), QStringLiteral("dir"));
    QCommandLineOption straighten(QStringLiteral("straighten"), QStringLiteral("Straighten in tenths of a degree"), QStringLiteral("n"), QStringLiteral("0"));
    QCommandLineOption crop(QStringLiteral("crop"), QStringLiteral("Crop shape 0..4"), QStringLiteral("n"), QStringLiteral("0"));
    QCommandLineOption zoom(QStringLiteral("zoom"), QStringLiteral("Crop zoom 100..200"), QStringLiteral("n"), QStringLiteral("100"));
    QCommandLineOption sharpen(QStringLiteral("sharpen"), QStringLiteral("Sharpen 0..100"), QStringLiteral("n"), QStringLiteral("0"));
    QCommandLineOption scrollBottom(QStringLiteral("scroll-bottom"), QStringLiteral("Scroll to the bottom before the screenshot"));
    QCommandLineOption scrollTo(QStringLiteral("scroll-to"), QStringLiteral("Scroll to this fraction (0..1) before the screenshot"), QStringLiteral("fraction"));
    QCommandLineOption screenshot(QStringLiteral("screenshot"), QStringLiteral("Save the window and quit"), QStringLiteral("path"));
    QCommandLineOption screenshotDelay(QStringLiteral("screenshot-delay"), QStringLiteral("Milliseconds before the screenshot"), QStringLiteral("ms"), QStringLiteral("1500"));
    QCommandLineOption spectralPaper(QStringLiteral("spectral-paper"), QStringLiteral("SpektraLab paper id, e.g. kodak_portra_endura"), QStringLiteral("id"));
    QCommandLineOption noSpectral(QStringLiteral("no-spectral"), QStringLiteral("Use the M-Film colour tables only"));
    QCommandLineOption developUi(QStringLiteral("develop-ui"), QStringLiteral("Start developing the opened frames in the window"));
    QCommandLineOption drawer(QStringLiteral("drawer"), QStringLiteral("Open the Develop panel at startup"));
    QCommandLineOption exposure(QStringLiteral("exposure"), QStringLiteral("Exposure compensation in stops"), QStringLiteral("ev"), QStringLiteral("0"));
    QCommandLineOption quality(QStringLiteral("quality"), QStringLiteral("JPEG quality 80..100"), QStringLiteral("n"), QStringLiteral("95"));
    QCommandLineOption filmFormat(QStringLiteral("film-format"), QStringLiteral("Film format long edge in mm (35, 56, 70, 127)"), QStringLiteral("mm"), QStringLiteral("35"));
    QCommandLineOption thumb(QStringLiteral("thumb"), QStringLiteral("Write a thumbnail for this file and exit"), QStringLiteral("src"));
    QCommandLineOption probe(QStringLiteral("probe"), QStringLiteral("Print a RAW file's picture width and height and exit"), QStringLiteral("src"));
    QCommandLineOption thumbOut(QStringLiteral("thumb-out"), QStringLiteral("Thumbnail destination"), QStringLiteral("path"));
    QCommandLineOption thumbEdge(QStringLiteral("thumb-edge"), QStringLiteral("Thumbnail long edge"), QStringLiteral("n"), QStringLiteral("360"));
    parser.addOptions({engineDir, develop, output, film, size, png, stamp, openFile, openRoll, library, straighten, crop, zoom, sharpen, scrollBottom, scrollTo, screenshot, screenshotDelay, spectralPaper, noSpectral, developUi, drawer, exposure, quality, filmFormat, thumb, thumbOut, thumbEdge, probe});
    parser.process(app);

    Engine engine;
    if (parser.isSet(openFile)) engine.setStartupFile(parser.value(openFile));
    if (parser.isSet(openRoll)) engine.setStartupRoll(parser.value(openRoll));
    if (parser.isSet(library)) engine.setStartupLibrary(parser.value(library));
    if (parser.isSet(film)) engine.setStartupFilm(parser.value(film));
    if (parser.isSet(spectralPaper)) engine.setSpectralPaper(parser.value(spectralPaper));
    if (parser.isSet(noSpectral)) engine.setSpectral(false);
    if (parser.isSet(exposure)) engine.setExposure(parser.value(exposure).toDouble());
    if (parser.isSet(filmFormat)) engine.setSpectralFormat(parser.value(filmFormat).toDouble());

    if (parser.isSet(probe)) {
        const QVariantMap size = engine.rawSize(parser.value(probe));
        if (size.isEmpty()) return 1;
        fprintf(stdout, "%d %d\n", size.value(QStringLiteral("width")).toInt(),
                size.value(QStringLiteral("height")).toInt());
        return 0;
    }

    if (parser.isSet(thumb)) {
        const QString src = parser.value(thumb);
        const QString out = parser.value(thumbOut);
        const QString path = engine.thumbnail(src, parser.value(thumbEdge).toInt());
        if (path.isEmpty()) { qCritical("can't make a thumbnail of %s", qPrintable(src)); return 1; }
        if (!out.isEmpty()) {
            QFile::remove(out);
            if (!QFile::copy(path, out)) { qCritical("can't write %s", qPrintable(out)); return 1; }
        } else {
            qInfo("%s", qPrintable(path));
        }
        return 0;
    }
    engine.setFinish(parser.value(straighten).toInt(), parser.value(crop).toInt(),
                     parser.value(zoom).toInt(), parser.value(sharpen).toInt());
    const QString dir = parser.value(engineDir).isEmpty() ? engine.appDir() : parser.value(engineDir);
    if (!engine.load(dir)) {
        fprintf(stderr, "engine load failed\n");
        return 1;
    }

    if (parser.isSet(develop)) {
        if (!parser.isSet(output)) {
            qCritical("--develop needs --out");
            return 2;
        }
        int index = -1;
        const QVariantList films = engine.films();
        for (int i = 0; i < films.size(); ++i) {
            if (films.at(i).toMap().value(QStringLiteral("key")).toString() == parser.value(film)) {
                index = i;
                break;
            }
        }
        if (index < 0) {
            qCritical("no such film: %s", qPrintable(parser.value(film)));
            return 2;
        }
        QObject::connect(&engine, &Engine::developed, &app,
                         [&app](bool ok, const QString &path, const QString &error) {
                             if (ok) qInfo("wrote %s", qPrintable(path));
                             else qCritical("%s", qPrintable(error));
                             app.exit(ok ? 0 : 1);
                         });
        engine.develop(parser.value(develop), parser.value(output), index,
                       parser.value(size).toInt(), parser.isSet(stamp),
                       0, 0, 50, 50, 50, 0, 100, parser.isSet(png), parser.value(quality).toInt(), QString());
        return app.exec();
    }

    QQmlApplicationEngine qml;
    QObject::connect(&qml, &QQmlEngine::warnings, [](const QList<QQmlError> &warnings) {
        for (const QQmlError &warning : warnings) qWarning().noquote() << warning.toString();
    });
    qml.rootContext()->setContextProperty(QStringLiteral("engine"), &engine);
    qml.rootContext()->setContextProperty(QStringLiteral("startupScrollBottom"), parser.isSet(scrollBottom));
    qml.rootContext()->setContextProperty(QStringLiteral("startupDevelop"), parser.isSet(developUi));
    qml.rootContext()->setContextProperty(QStringLiteral("startupDrawer"), parser.isSet(drawer));
    const double scrollFraction = parser.isSet(scrollTo) ? parser.value(scrollTo).toDouble() : -1.0;
    qml.rootContext()->setContextProperty(QStringLiteral("startupScrollTo"), scrollFraction);
    qml.loadFromModule(QStringLiteral("Mfilm"), QStringLiteral("Main"));
    if (qml.rootObjects().isEmpty()) return 1;

    if (parser.isSet(screenshot)) {
        const QString path = parser.value(screenshot);
        QTimer::singleShot(parser.value(screenshotDelay).toInt(), &app, [&qml, path, &app] {
            auto *window = qobject_cast<QQuickWindow *>(qml.rootObjects().constFirst());
            if (window) {
                const QImage shot = window->grabWindow();
                if (!shot.isNull() && shot.save(path))
                    qInfo("screenshot %s", qPrintable(path));
            }
            app.quit();
        });
    }
    return app.exec();
}
