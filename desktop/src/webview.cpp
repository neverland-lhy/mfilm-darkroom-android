#include <QApplication>
#include <QCommandLineParser>
#include <QDir>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QTcpServer>
#include <QTimer>
#include <QWebEnginePage>
#include <QWebEngineView>

int main(int argc, char **argv)
{
    QCoreApplication::setAttribute(Qt::AA_ShareOpenGLContexts);
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("Darkrooms"));
    app.setOrganizationName(QStringLiteral("M-Film"));

    QCommandLineParser parser;
    parser.addHelpOption();
    QCommandLineOption library(QStringLiteral("library"), QStringLiteral("Folder of rolls to open"), QStringLiteral("dir"));
    QCommandLineOption engine(QStringLiteral("engine"), QStringLiteral("M-Film engine executable"), QStringLiteral("path"));
    QCommandLineOption root(QStringLiteral("webui"), QStringLiteral("The web UI directory"), QStringLiteral("dir"));
    QCommandLineOption screenshot(QStringLiteral("screenshot"), QStringLiteral("Save a screenshot and quit"), QStringLiteral("path"));
    QCommandLineOption delay(QStringLiteral("screenshot-delay"), QStringLiteral("Milliseconds before the screenshot"), QStringLiteral("ms"), QStringLiteral("6000"));
    QCommandLineOption drawer(QStringLiteral("drawer"), QStringLiteral("Open the Develop panel"));
    QCommandLineOption developUi(QStringLiteral("develop-ui"), QStringLiteral("Select all and start developing"));
    QCommandLineOption fast(QStringLiteral("fast"), QStringLiteral("Develop with the M-Film engine (no spectral)"));
    QCommandLineOption fps(QStringLiteral("fps"), QStringLiteral("Measure requestAnimationFrame rate and quit"));
    QCommandLineOption eval(QStringLiteral("eval"), QStringLiteral("Run JavaScript and print the result"), QStringLiteral("js"));
    parser.addOptions({library, engine, root, screenshot, delay, drawer, developUi, fast, fps, eval});
    parser.process(app);

    const QString appDir = QCoreApplication::applicationDirPath();
    auto pick = [&](const QString &rel, const QString &installed) {
        const QString local = appDir + QLatin1Char('/') + rel;
        if (QFileInfo::exists(local)) return local;
#ifdef Q_OS_WIN
        return appDir + QLatin1Char('/') + installed;
#else
        return QStringLiteral("/usr/share/mfilm-darkroom/") + installed;
#endif
    };
    const QString webRoot = parser.value(root).isEmpty() ? pick(QStringLiteral("webui"), QStringLiteral("webui"))
                                                          : parser.value(root);
    const QString script = pick(QStringLiteral("webui_server.py"), QStringLiteral("webui_server.py"));
#ifdef Q_OS_WIN
    const QString engineName = QStringLiteral("mfilm-darkroom.exe");
#else
    const QString engineName = QStringLiteral("mfilm-darkroom");
#endif
    const QString enginePath = parser.value(engine).isEmpty() ? pick(engineName, engineName)
                                                              : parser.value(engine);
    QString python;
    for (const QString &name : {QStringLiteral("python3"), QStringLiteral("python"), QStringLiteral("py")}) {
        python = QStandardPaths::findExecutable(name);
        if (!python.isEmpty()) break;
    }
#ifdef Q_OS_WIN
    if (python.isEmpty()) {
        const QString local = appDir + QStringLiteral("/python.exe");
        if (QFileInfo::exists(local)) python = local;
    }
#endif

    QWebEngineView view;
    view.resize(1200, 750);
    view.setWindowTitle(QStringLiteral("Darkrooms"));
    view.show();

    QTcpServer probe;
    int port = 8765;
    if (probe.listen(QHostAddress::LocalHost, 0)) {
        port = probe.serverPort();
        probe.close();
    }

    QProcess server;
    QStringList args{script, QStringLiteral("--root"), webRoot,
                     QStringLiteral("--engine"), enginePath,
                     QStringLiteral("--port"), QString::number(port)};
    if (parser.isSet(library))
        args << QStringLiteral("--library") << parser.value(library);
    if (parser.isSet(fast))
        args << QStringLiteral("--no-spectral");
    server.setProcessChannelMode(QProcess::MergedChannels);
    QObject::connect(&server, &QProcess::readyRead, &view, [&]() {
        while (server.canReadLine()) {
            const QByteArray line = server.readLine();
            if (line.startsWith("READY ")) {
                const int port = line.mid(6).trimmed().toInt();
                qInfo("web server on %d", port);
                view.load(QUrl(QStringLiteral("http://127.0.0.1:%1/").arg(port)));
            } else if (!line.trimmed().isEmpty()) {
                fprintf(stderr, "web: %s", line.constData());
            }
        }
    });
    QObject::connect(view.page(), &QWebEnginePage::loadFinished, [](bool ok) {
        qInfo("page load finished: %d", ok);
    });
    QTimer::singleShot(6000, &view, [&view]() {
        view.page()->runJavaScript(
            "JSON.stringify({screen:document.body.dataset.screen,rolls:document.querySelectorAll('.roll').length,"
            "title:document.title,text:document.body.innerText.slice(0,300)})",
            [](const QVariant &v) { qInfo("page: %s", v.toString().toUtf8().constData()); });
    });
    fprintf(stderr, "python=%s\nscript=%s\nroot=%s\nengine=%s\n",
            qPrintable(python), qPrintable(script), qPrintable(webRoot), qPrintable(enginePath));
    QObject::connect(&server, &QProcess::errorOccurred, [](QProcess::ProcessError e) {
        fprintf(stderr, "server error %d\n", int(e));
    });
    QObject::connect(&server, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
                     [](int code, QProcess::ExitStatus) { fprintf(stderr, "server exited %d\n", code); });
    server.start(python, args);
    fprintf(stderr, "wait started=%d\n", int(server.waitForStarted(5000)));
    QTimer::singleShot(1800, &view, [&view, port]() {
        view.load(QUrl(QStringLiteral("http://127.0.0.1:%1/").arg(port)));
    });
    QTimer::singleShot(8000, &view, [&]() {
        view.page()->runJavaScript(
            "JSON.stringify({toggle:typeof toggleAll,open:typeof openDevelop,"
            "rolls:document.querySelectorAll('.roll').length,"
            "sel:(typeof S!=='undefined'&&S.sel)?Object.keys(S.sel).length:-1})",
            [](const QVariant &v) { fprintf(stderr, "probe %s\n", v.toString().toUtf8().constData()); });
        if (parser.isSet(drawer))
            view.page()->runJavaScript("try{toggleAll(); openDevelop(); 'opened'}catch(e){'err '+e}",
                [](const QVariant &v) { fprintf(stderr, "drawer %s\n", v.toString().toUtf8().constData()); });
        if (parser.isSet(developUi))
            view.page()->runJavaScript(
                "try{for(const r of S.data.rolls){const s=S.sel[r.id]; if(s){s.on=true;s.frames=null;}}"
                "openDevelop(); const b=document.querySelector('[data-go]');"
                "if(b){b.click(); 'started '+plan().list.length}else{'no drawer '+plan().list.length}}"
                "catch(e){'err '+e}",
                [](const QVariant &v) { fprintf(stderr, "develop %s\n", v.toString().toUtf8().constData()); });
    });

    if (parser.isSet(eval)) {
        QTimer::singleShot(7000, &app, [&]() {
            view.page()->runJavaScript(parser.value(eval), [&](const QVariant &v) {
                fprintf(stderr, "EVAL %s\n", v.toString().toUtf8().constData());
                app.quit();
            });
        });
    }

    if (parser.isSet(fps)) {
        QTimer::singleShot(9000, &view, [&]() {
            view.page()->runJavaScript(
                "window.__fps=0;window.__t0=performance.now();"
                "(function f(){window.__fps++;if(performance.now()-window.__t0<3000)requestAnimationFrame(f)})();");
        });
        QTimer::singleShot(13000, &app, [&]() {
            view.page()->runJavaScript(
                "JSON.stringify({fps:(window.__fps/3).toFixed(1),dpr:devicePixelRatio,"
                "w:innerWidth,h:innerHeight,screen:[screen.width,screen.height]})",
                [&](const QVariant &v) {
                    fprintf(stderr, "FPS %s\n", v.toString().toUtf8().constData());
                    app.quit();
                });
        });
    }

    if (parser.isSet(screenshot)) {
        const QString path = parser.value(screenshot);
        QTimer::singleShot(parser.value(delay).toInt(), &app, [&]() {
            const QPixmap shot = view.grab();
            if (!shot.isNull() && shot.save(path)) qInfo("screenshot %s", qPrintable(path));
            app.quit();
        });
    }

    const int rc = app.exec();
    server.terminate();
    if (!server.waitForFinished(3000)) server.kill();
    return rc;
}
