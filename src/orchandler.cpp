#include "ocrhandler.h"

#include <QProcess>
#include <QFile>
#include <QImage>
#include <QImageReader>
#include <QStandardPaths>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QHttpMultiPart>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QtConcurrent>

namespace {

// Longest side of the image handed to the OCR engines. Full-resolution
// camera photos slow them down and add noise; ~3000 px keeps small
// cookbook print readable while still avoiding the full 12+ MP frame.
const int kMaxSide = 3000;

// Måler skarpheden som Laplacian-varians: sløret tekst giver lav varians.
// Kun en tommelfingerregel, så resultatet bruges alene til en advarsel.
qreal skarphed(const QImage &image)
{
    QImage img = image.scaledToWidth(800, Qt::SmoothTransformation);
    if (img.width() < 3 || img.height() < 3)
        return 0;
    qint64 sum = 0;
    qint64 sumSq = 0;
    int n = 0;
    for (int y = 1; y + 1 < img.height(); y += 2) {
        for (int x = 1; x + 1 < img.width(); x += 2) {
            const int c = qGray(img.pixel(x, y));
            const int lap = 4 * c
                    - qGray(img.pixel(x - 1, y))
                    - qGray(img.pixel(x + 1, y))
                    - qGray(img.pixel(x, y - 1))
                    - qGray(img.pixel(x, y + 1));
            sum += lap;
            sumSq += qint64(lap) * lap;
            n++;
        }
    }
    if (n == 0)
        return 0;
    const double mean = double(sum) / n;
    return double(sumSq) / n - mean * mean;
}

QString tesseractBinary()
{
    // Sandboxed apps may run with a minimal PATH, so prefer the absolute
    // location of the RPM-installed binary and fall back to a PATH lookup.
    QString exe = QStringLiteral("/usr/bin/tesseract");
    if (!QFile::exists(exe)) {
        const QString found = QStandardPaths::findExecutable(QStringLiteral("tesseract"));
        if (!found.isEmpty())
            exe = found;
    }
    return exe;
}

} // namespace

OcrHandler::OcrHandler(QObject *parent)
    : QObject(parent)
    , m_process(new QProcess(this))
    , m_nam(new QNetworkAccessManager(this))
    , m_reply(0)
    , m_busy(false)
    , m_blurry(false)
    , m_workerBlurry(false)
    , m_cloud(false)
{
    // Image preparation runs in a worker thread so the UI never freezes
    // while a big camera photo is decoded, rotated and re-encoded.
    connect(&m_watcher, &QFutureWatcher<QString>::finished, this, [this]() {
        m_blurry = m_workerBlurry;
        emit blurryChanged();
        const QString inputPath = m_watcher.result();
        if (inputPath.isEmpty()) {
            m_busy = false;
            emit busyChanged();
            emit ocrFailed(tr("Billedet kunne ikke læses"));
            return;
        }
        if (m_cloud)
            startCloud(inputPath);
        else
            startTesseract(inputPath);
    });

    connect(m_process, static_cast<void (QProcess::*)(int, QProcess::ExitStatus)>(&QProcess::finished),
            this, [this](int exitCode, QProcess::ExitStatus status) {
        m_busy = false;
        emit busyChanged();
        cleanupTemp();

        if (status != QProcess::NormalExit || exitCode != 0) {
            const QString err = QString::fromUtf8(m_process->readAllStandardError());
            emit ocrFailed(tr("OCR fejlede (exit code %1)%2")
                           .arg(exitCode)
                           .arg(err.isEmpty() ? QString() : QStringLiteral(": ") + err.trimmed()));
            return;
        }

        emit ocrFinished(QString::fromUtf8(m_process->readAllStandardOutput()));
    });

    connect(m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        m_busy = false;
        emit busyChanged();
        cleanupTemp();
        emit ocrFailed(tr("Kunne ikke starte Tesseract (%1). Er tesseract-pakken installeret?")
                       .arg(error));
    });
}

bool OcrHandler::busy() const
{
    return m_busy;
}

bool OcrHandler::blurry() const
{
    return m_blurry;
}

bool OcrHandler::available() const
{
    return QFile::exists(QStringLiteral("/usr/bin/tesseract"))
            || !QStandardPaths::findExecutable(QStringLiteral("tesseract")).isEmpty();
}

// Fælles forberedelse i baggrundstråden. Returnerer stien til et
// forberedt temp-billede (JPEG), originalstien hvis forberedelsen
// mislykkedes, eller en tom streng hvis billedet ikke kan afkodes.
void OcrHandler::ocrImage(const QString &imagePath, const QString &langs)
{
    if (m_busy || imagePath.isEmpty())
        return;

    m_busy = true;
    emit busyChanged();

    m_cloud = false;
    m_langs = langs;
    cleanupTemp();
    m_workerBlurry = false;

    m_watcher.setFuture(QtConcurrent::run([this, imagePath]() -> QString {
        QImageReader reader(imagePath);
        reader.setAutoTransform(true);
        QImage image = reader.read();
        if (image.isNull())
            return QString();

        QImage prepared = image.convertToFormat(QImage::Format_Grayscale8);
        // Skarphedsmåling på et lille eksemplar: billigt og godt nok
        // til at skelne et skarpt foto fra et sløret.
        m_workerBlurry = skarphed(prepared) < 60.0;
        if (qMax(prepared.width(), prepared.height()) > kMaxSide) {
            const qreal scale = qreal(kMaxSide) / qMax(prepared.width(), prepared.height());
            prepared = prepared.scaled(qMax(1, int(prepared.width() * scale)),
                                       qMax(1, int(prepared.height() * scale)),
                                       Qt::IgnoreAspectRatio,
                                       Qt::SmoothTransformation);
        }

        // JPEG holder filen under OCR.space' gratisgrænse på 1 MB og er
        // også hurtigere at gemme end PNG; Tesseract læser JPEG fint.
        const QString tempPath = QStandardPaths::writableLocation(QStandardPaths::TempLocation)
                + QStringLiteral("/todoapp-ocr.jpg");
        if (!prepared.save(tempPath, "JPEG", 85))
            return imagePath;
        return tempPath;
    }));
}

void OcrHandler::ocrImageCloud(const QString &imagePath, const QString &apiKey)
{
    if (apiKey.trimmed().isEmpty()) {
        emit ocrFailed(tr("Ingen OCR.space API-nøgle angivet"));
        return;
    }
    m_apiKey = apiKey.trimmed();
    // Billedforberedelsen er den samme; derefter vælges online-stien.
    ocrImage(imagePath);
    m_cloud = true;
}

void OcrHandler::startTesseract(const QString &inputPath)
{
    // Remember the temp file (if any) so it can be removed afterwards.
    if (inputPath.endsWith(QStringLiteral("todoapp-ocr.jpg")))
        m_tempPath = inputPath;

    // --psm 1 = automatic page segmentation with orientation and script
    // detection (osd), so photos taken in landscape are also read right.
    m_process->start(tesseractBinary(),
                     QStringList() << inputPath << QStringLiteral("stdout")
                                   << QStringLiteral("--psm") << QStringLiteral("1")
                                   << QStringLiteral("-l") << m_langs);
}

void OcrHandler::startCloud(const QString &inputPath)
{
    // Remember the temp file (if any) so it can be removed afterwards.
    if (inputPath.endsWith(QStringLiteral("todoapp-ocr.jpg")))
        m_tempPath = inputPath;

    QHttpMultiPart *multiPart = new QHttpMultiPart(QHttpMultiPart::FormDataType, this);

    QHttpPart keyPart;
    keyPart.setHeader(QNetworkRequest::ContentDispositionHeader,
                      QStringLiteral("form-data; name=\"apikey\""));
    keyPart.setBody(m_apiKey.toUtf8());
    multiPart->append(keyPart);

    QHttpPart langPart;
    langPart.setHeader(QNetworkRequest::ContentDispositionHeader,
                       QStringLiteral("form-data; name=\"language\""));
    // OCR.space bruger "dan" (ISO 639-2), ikke "da", som sprogkode.
    langPart.setBody("dan");
    multiPart->append(langPart);

    QHttpPart enginePart;
    enginePart.setHeader(QNetworkRequest::ContentDispositionHeader,
                         QStringLiteral("form-data; name=\"OCREngine\""));
    enginePart.setBody("2");
    multiPart->append(enginePart);

    QHttpPart filePart;
    filePart.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("image/jpeg"));
    filePart.setHeader(QNetworkRequest::ContentDispositionHeader,
                       QStringLiteral("form-data; name=\"file\"; filename=\"opskrift.jpg\""));
    QFile *file = new QFile(inputPath);
    if (!file->open(QIODevice::ReadOnly)) {
        delete file;
        multiPart->deleteLater();
        m_busy = false;
        emit busyChanged();
        emit ocrFailed(tr("Kunne ikke åbne det forberedte billede"));
        return;
    }
    file->setParent(multiPart);
    filePart.setBodyDevice(file);
    multiPart->append(filePart);

    QNetworkRequest request(QUrl(QStringLiteral("https://api.ocr.space/parse/image")));
    m_reply = m_nam->post(request, multiPart);
    multiPart->setParent(m_reply);   // ryddes op når reply slettes

    connect(m_reply, &QNetworkReply::finished, this, [this]() {
        m_busy = false;
        emit busyChanged();
        cleanupTemp();

        QNetworkReply *reply = m_reply;
        m_reply = 0;
        reply->deleteLater();

        if (reply->error() != QNetworkReply::NoError) {
            emit ocrFailed(tr("Netværksfejl: %1").arg(reply->errorString()));
            return;
        }

        const QJsonObject obj = QJsonDocument::fromJson(reply->readAll()).object();
        if (obj.value(QStringLiteral("IsErroredOnProcessing")).toBool()) {
            const QJsonArray errs = obj.value(QStringLiteral("ErrorMessage")).toArray();
            QString e;
            for (int i = 0; i < errs.size(); i++)
                e += (e.isEmpty() ? QString() : QStringLiteral(" ")) + errs.at(i).toString();
            emit ocrFailed(tr("OCR.space fejlede: %1").arg(e));
            return;
        }

        const QJsonArray results = obj.value(QStringLiteral("ParsedResults")).toArray();
        QString text;
        for (int i = 0; i < results.size(); i++)
            text += results.at(i).toObject().value(QStringLiteral("ParsedText")).toString();
        emit ocrFinished(text);
    });
}

void OcrHandler::cleanupTemp()
{
    if (!m_tempPath.isEmpty()) {
        QFile::remove(m_tempPath);
        m_tempPath.clear();
    }
}
