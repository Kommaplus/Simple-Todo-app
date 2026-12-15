#ifndef OCRHANDLER_H
#define OCRHANDLER_H

#include <QObject>
#include <QFutureWatcher>

class QProcess;
class QNetworkAccessManager;
class QNetworkReply;

// Prepares the image off the UI thread (EXIF normalization, grayscale,
// downscaling) and then either runs the local Tesseract CLI (offline
// fallback) or sends the image to the OCR.space API (much better
// recognition). The recognized text is delivered to QML asynchronously.
class OcrHandler : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool blurry READ blurry NOTIFY blurryChanged)

public:
    explicit OcrHandler(QObject *parent = 0);

    bool busy() const;
    // True if the last scanned photo looked out of focus. Only a hint:
    // the OCR result is still delivered normally.
    bool blurry() const;

    // Returns true if the tesseract binary can be found.
    Q_INVOKABLE bool available() const;

    // Starts offline OCR on an image file. langs is a Tesseract language
    // spec, e.g. "dan". Ignored while another OCR run is in progress.
    Q_INVOKABLE void ocrImage(const QString &imagePath,
                              const QString &langs = QStringLiteral("dan"));

    // Starts online OCR via the OCR.space API (engine 2, Danish) using the
    // user's free API key. Needs network access.
    Q_INVOKABLE void ocrImageCloud(const QString &imagePath,
                                    const QString &apiKey);

signals:
    void busyChanged();
    void blurryChanged();
    // Emitted with the recognized text on success.
    void ocrFinished(const QString &text);
    // Emitted with a short error message on failure.
    void ocrFailed(const QString &errorMessage);

private:
    void startTesseract(const QString &inputPath);
    void startCloud(const QString &inputPath);
    void cleanupTemp();

    QProcess *m_process;
    QNetworkAccessManager *m_nam;
    QNetworkReply *m_reply;
    QFutureWatcher<QString> m_watcher;
    QString m_langs;
    QString m_apiKey;
    QString m_tempPath;
    bool m_busy;
    bool m_blurry;
    bool m_workerBlurry;
    bool m_cloud;
};

#endif // OCRHANDLER_H
