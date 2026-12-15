#include <QtQuick>
#include <sailfishapp.h>
#include "ocrhandler.h"

int main(int argc, char *argv[])
{
    // QGuiApplication setup via SailfishApp (booster-friendly launcher)
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));

    // Keep the sandboxed data location identical to the pure-QML era:
    // ~/.local/share/io.github.kommaplus/TodoApp/ (X-Sailjail profile in the
    // desktop file), so the existing LocalStorage database keeps working.
    app->setOrganizationName(QStringLiteral("io.github.kommaplus"));
    app->setApplicationName(QStringLiteral("TodoApp"));

    // OCR bridge for RecipePage.qml ("Ocr.ocrImage(...)")
    OcrHandler *ocr = new OcrHandler(app.data());

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    QObject::connect(view->engine(), &QQmlEngine::quit,
                     app.data(), &QGuiApplication::quit);
    view->rootContext()->setContextProperty(QStringLiteral("Ocr"), ocr);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/harbour-todoapp.qml")));
    view->show();
    return app->exec();
}
