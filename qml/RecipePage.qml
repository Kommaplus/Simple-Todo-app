import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import QtMultimedia 5.0
import QtQuick.LocalStorage 2.0
import "recipeparser.js" as Parser

Page {
    id: page

    property string fotoSti: ""

    function aabenDb() {
        return LocalStorage.openDatabaseSync("todo8", "1.0", "Lister", 10000)
    }

    // Gemmer og henter appens indstillinger (her: OCR.space API-nøgle).
    // Bemærk: kun ASCII-navne, QMLs JS-motor accepterer ikke æøå i
    // parameternavne og SQL-kolonner.
    function gemIndstilling(noegle, vaerdi) {
        var db = aabenDb()
        db.transaction(function (tx) {
            tx.executeSql("CREATE TABLE IF NOT EXISTS indstillinger (noegle TEXT PRIMARY KEY, vaerdi TEXT)")
            tx.executeSql("INSERT OR REPLACE INTO indstillinger (noegle, vaerdi) VALUES (?, ?)", [noegle, vaerdi])
        })
    }

    function hentIndstilling(noegle) {
        var ud = ""
        var db = aabenDb()
        db.transaction(function (tx) {
            tx.executeSql("CREATE TABLE IF NOT EXISTS indstillinger (noegle TEXT PRIMARY KEY, vaerdi TEXT)")
            var r = tx.executeSql("SELECT vaerdi FROM indstillinger WHERE noegle = ?", [noegle])
            if (r.rows.length > 0) ud = r.rows.item(0).vaerdi
        })
        return ud
    }

    Component.onCompleted: {
        // Hent gemt API-nøgle; fejl her må aldrig forhindre siden i at loade.
        try {
            apiKeyFelt.text = hentIndstilling("ocrspace_key")
        } catch (err) {
            console.log("Indstillinger kunne ikke læses: " + err)
        }
    }

    function findIngredienser() {
        fundne.clear()
        var liste = Parser.parseIngredienser(opskriftTekst.text)
        for (var i = 0; i < liste.length; i++) {
            fundne.append({ tekst: liste[i], brug: true })
        }
        fundneLabel.text = fundne.count === 1
                ? "Fandt 1 ingrediens:"
                : "Fandt " + fundne.count + " ingredienser:"
    }

    function antalValgte() {
        var n = 0
        for (var i = 0; i < fundne.count; i++) {
            if (fundne.get(i).brug) n++
        }
        return n
    }

    function opretListe() {
        var navn = listeNavn.text.length > 0 ? listeNavn.text : "Indkøbsliste"
        var nyId = 0
        var db = aabenDb()
        db.transaction(function (tx) {
            tx.executeSql("INSERT INTO lister (navn) VALUES (?)", [navn])
            var r = tx.executeSql("SELECT last_insert_rowid() AS id")
            nyId = r.rows.item(0).id
            for (var i = 0; i < fundne.count; i++) {
                var o = fundne.get(i)
                if (o.brug) {
                    tx.executeSql("INSERT INTO punkter (liste_id, beskrivelse, faerdig, frist) VALUES (?, ?, 0, '')", [nyId, o.tekst])
                }
            }
        })
        pageStack.pop()
    }

    ListModel { id: fundne }

    // Tekst fra foto: fylder opskriftstekst-feltet, hvorefter
    // "Find ingredienser" parser den som en indsat tekst.
    // Er feltet allerede fyldt, lægges den nye tekst sidst, så man
    // kan skanne en hel opskriftsside i flere fotos ("Skan mere").
    Connections {
        target: Ocr
        onOcrFinished: {
            var ren = text.replace(/\r/g, "").trim()
            if (ren.length === 0) {
                ocrStatus.text = "Fandt ingen tekst i billedet"
            } else {
                var adv = Ocr.blurry ? " — OBS: fotoet ser uskarpt ud, et skarpere foto giver bedre resultat" : ""
                if (opskriftTekst.text.length === 0) {
                    opskriftTekst.text = ren
                    ocrStatus.text = "Tekst læst fra foto — tjek den lige igennem" + adv
                } else {
                    opskriftTekst.text = opskriftTekst.text + "\n" + ren
                    ocrStatus.text = "Teksten er lagt til sidst — tjek den lige igennem (ryd feltet for at starte forfra)" + adv
                }
                fundne.clear()
            }
        }
        onOcrFailed: ocrStatus.text = errorMessage
    }

    // Vælg eksisterende billede fra galleriet/filsystemet
    Component {
        id: fotoPicker
        FilePickerPage {
            nameFilters: [ "*.png", "*.jpg", "*.jpeg" ]
            onSelectedContentPropertiesChanged: page.fotoSti = selectedContentProperties.filePath
        }
    }

    // Tag et nyt billede direkte med kameraet
    Component {
        id: kameraPage
        Page {
            id: kameraSide

            property int nedtaelling: 0

            Component.onCompleted: console.log("KAMERA: side åbnet (v0.2-4)")

            Camera {
                id: kamera
                captureMode: Camera.CaptureStillImage

                // Kontinuerlig autofokus: kameraet justerer løbende,
                // hvilket giver skarpere tekst på 35-50 cm afstand
                focus {
                    focusMode: CameraFocus.FocusContinuous
                }

                imageCapture {
                    onImageSaved: {
                        page.fotoSti = path
                        pageStack.pop()
                    }
                }
            }

            VideoOutput {
                id: kameraVisning
                anchors.fill: parent
                source: kamera
            }

            // Kort tryk = fokuser på punktet.
            // Langt tryk = 3 sek. nedtælling og automatisk billede.
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    console.log("KAMERA: kort tryk")
                    if (nedtaellingsTimer.running) {
                        nedtaellingsTimer.stop()
                        kameraSide.nedtaelling = 0
                    } else {
                        kamera.focus.focusPointMode = CameraFocus.FocusPointCustom
                        kamera.focus.customFocusPoint = Qt.point(mouse.x / width, mouse.y / height)
                    }
                }
                onPressAndHold: {
                    console.log("KAMERA: langt tryk")
                    kameraSide.nedtaelling = 3
                    nedtaellingsTimer.start()
                }
            }

            Timer {
                id: nedtaellingsTimer
                interval: 1000
                repeat: true
                onTriggered: {
                    if (kameraSide.nedtaelling > 1) {
                        kameraSide.nedtaelling--
                    } else {
                        stop()
                        kameraSide.nedtaelling = 0
                        kamera.imageCapture.capture()
                    }
                }
            }

            Label {
                anchors.centerIn: parent
                visible: kameraSide.nedtaelling > 0
                text: kameraSide.nedtaelling
                font.pixelSize: Theme.fontSizeHuge * 2
                color: Theme.highlightColor
            }

            Label {
                anchors.centerIn: parent
                visible: kamera.availability !== Camera.Available
                text: "Kameraet er ikke tilgængeligt"
                color: Theme.secondaryColor
            }

            Row {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.paddingLarge
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingMedium

                Button {
                    text: "–"
                    width: Theme.itemSizeSmall
                    enabled: kamera.digitalZoom > 1.0
                    onClicked: {
                        kamera.digitalZoom = Math.max(1.0, kamera.digitalZoom - 1.0)
                        zoomLabel.text = "Zoom " + kamera.digitalZoom.toFixed(1) + "x"
                    }
                }

                Label {
                    id: zoomLabel
                    text: "Zoom 1.0x"
                    color: Theme.primaryColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                Button {
                    text: "+"
                    width: Theme.itemSizeSmall
                    enabled: kamera.digitalZoom < kamera.maximumDigitalZoom
                    onClicked: {
                        kamera.digitalZoom = Math.min(kamera.maximumDigitalZoom, kamera.digitalZoom + 1.0)
                        zoomLabel.text = "Zoom " + kamera.digitalZoom.toFixed(1) + "x"
                    }
                }

                Button {
                    preferredWidth: Theme.buttonWidthMedium
                    text: "Fotografér"
                    enabled: kamera.availability === Camera.Available
                    onClicked: kamera.imageCapture.capture()
                }
            }
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: kolonne.height + Theme.paddingLarge

        Column {
            id: kolonne
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader { title: "Opskrift → indkøbsliste" }

            TextField {
                id: listeNavn
                width: parent.width
                placeholderText: "Indkøbsliste"
                label: "Navn på listen"
                inputMethodHints: Qt.ImhNoPredictiveText
            }

            TextArea {
                id: opskriftTekst
                width: parent.width
                height: Math.max(Theme.itemSizeExtraLarge * 3, implicitHeight)
                placeholderText: "Indsæt opskriftsteksten her...\n(kopiér fx fra Madens Verden)"
                label: "Opskriftstekst"
                wrapMode: TextEdit.Wrap
            }

            Button {
                text: "Find ingredienser"
                preferredWidth: Theme.buttonWidthMedium
                anchors.horizontalCenter: parent.horizontalCenter
                onClicked: findIngredienser()
            }

            ValueButton {
                width: parent.width
                label: "Tag billede med kamera"
                value: "Åbn kamera"
                onClicked: pageStack.push(kameraPage)
            }

            ValueButton {
                width: parent.width
                label: "Foto af opskrift"
                value: fotoSti === "" ? "Intet valgt" : "Valgt"
                onClicked: pageStack.push(fotoPicker)
            }

            // Foto-visning med knib-zoom og rotation
            Item {
                id: fotoVisning
                visible: page.fotoSti !== ""
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                height: visible ? Math.min(width * 0.75, Theme.itemSizeExtraLarge * 5) : 0

                property real billedeZoom: 1.0
                property real billedeRotation: 0

                onVisibleChanged: {
                    billedeZoom = 1.0
                    billedeRotation = 0
                }

                Image {
                    id: selveFotoet
                    anchors.centerIn: parent
                    width: parent.width
                    height: parent.height
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    cache: false
                    source: page.fotoSti === "" ? "" : "file://" + page.fotoSti

                    transform: [
                        Rotation {
                            origin.x: selveFotoet.width / 2
                            origin.y: selveFotoet.height / 2
                            angle: fotoVisning.billedeRotation
                        },
                        Scale {
                            origin.x: selveFotoet.width / 2
                            origin.y: selveFotoet.height / 2
                            xScale: fotoVisning.billedeZoom
                            yScale: fotoVisning.billedeZoom
                        }
                    ]
                }

                PinchArea {
                    anchors.fill: parent
                    property real zoomVedStart: 1.0

                    onPinchStarted: zoomVedStart = fotoVisning.billedeZoom

                    onPinchUpdated: {
                        fotoVisning.billedeZoom = Math.max(1.0, Math.min(6.0, zoomVedStart * pinch.scale))
                    }
                }

                Row {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.paddingSmall

                    Button {
                        text: "←"
                        width: Theme.itemSizeSmall
                        onClicked: fotoVisning.billedeRotation = fotoVisning.billedeRotation - 90
                    }

                    Button {
                        text: "Nulstil"
                        preferredWidth: Theme.buttonWidthSmall
                        onClicked: {
                            fotoVisning.billedeZoom = 1.0
                            fotoVisning.billedeRotation = 0
                        }
                    }

                    Button {
                        text: "→"
                        width: Theme.itemSizeSmall
                        onClicked: fotoVisning.billedeRotation = fotoVisning.billedeRotation + 90
                    }
                }
            }

            Button {
                text: Ocr.busy ? "Læser teksten..." : "Læs tekst fra foto (offline)"
                enabled: page.fotoSti !== "" && !Ocr.busy
                preferredWidth: Theme.buttonWidthMedium
                anchors.horizontalCenter: parent.horizontalCenter
                onClicked: {
                    ocrStatus.text = "Kører Tesseract..."
                    Ocr.ocrImage(page.fotoSti, "dan")
                }
            }

            Button {
                text: "Skan online (bedste kvalitet)"
                enabled: page.fotoSti !== "" && !Ocr.busy && apiKeyFelt.text.length > 0
                preferredWidth: Theme.buttonWidthMedium
                anchors.horizontalCenter: parent.horizontalCenter
                onClicked: {
                    ocrStatus.text = "Sender foto til OCR.space..."
                    Ocr.ocrImageCloud(page.fotoSti, apiKeyFelt.text)
                }
            }

            TextField {
                id: apiKeyFelt
                width: parent.width
                placeholderText: "Gratis nøgle fra ocr.space/ocrapi"
                label: "OCR.space API-nøgle (til online-scanning)"
                inputMethodHints: Qt.ImhNoPredictiveText
                // Gem løbende, så nøglen aldrig går tabt (Silicas TextField
                // har ikke noget editingFinished-signal at binde sig til).
                onTextChanged: gemIndstilling("ocrspace_key", text)
            }

            Label {
                id: ocrStatus
                visible: text !== ""
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                text: ""
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeSmall
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            Label {
                id: fundneLabel
                visible: fundne.count > 0
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                text: ""
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeSmall
            }

            Column {
                visible: fundne.count > 0
                width: parent.width
                Repeater {
                    model: fundne
                    TextSwitch {
                        text: model.tekst
                        checked: model.brug
                        onCheckedChanged: {
                            fundne.setProperty(index, "brug", checked)
                            opretKnap.text = "Opret indkøbsliste (" + antalValgte() + ")"
                        }
                    }
                }
            }

            Button {
                id: opretKnap
                visible: fundne.count > 0
                text: "Opret indkøbsliste (" + antalValgte() + ")"
                preferredWidth: Theme.buttonWidthMedium
                anchors.horizontalCenter: parent.horizontalCenter
                onClicked: opretListe()
            }
        }
    }
}
