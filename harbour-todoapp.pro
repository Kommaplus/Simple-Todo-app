# Sailfish OS app with a C++ core (src/main.cpp) + QML UI.
# CONFIG += sailfishapp compiles the binary, installs it to /usr/bin and
# sets up SailfishApp deployment. This is the foundation for the upcoming
# OCR integration (Trin 2-3).
TARGET = harbour-todoapp

CONFIG += sailfishapp

QT += concurrent network
SOURCES += src/main.cpp \
    src/ocrhandler.cpp

HEADERS += src/ocrhandler.h

qml.files = qml
qml.path = /usr/share/$${TARGET}
desktop.files = harbour-todoapp.desktop
desktop.path = /usr/share/applications
appicon.files = harbour-todoapp.png
appicon.path = /usr/share/$${TARGET}
icon86.files = harbour-todoapp.png
icon86.path = /usr/share/icons/hicolor/86x86/apps
icon108.files = harbour-todoapp.png
icon108.path = /usr/share/icons/hicolor/108x108/apps
icon128.files = harbour-todoapp.png
icon128.path = /usr/share/icons/hicolor/128x128/apps
icon172.files = harbour-todoapp.png
icon172.path = /usr/share/icons/hicolor/172x172/apps
INSTALLS += qml desktop appicon icon86 icon108 icon128 icon172

DISTFILES += \
    qml/harbour-todoapp.qml \
    qml/FirstPage.qml \
    qml/SecondPage.qml \
    qml/MyButton.qml \
    qml/PunktDialog.qml \
    qml/TodoCover.qml \
    qml/RecipePage.qml \
    qml/recipeparser.js \
    rpm/harbour-todoapp.spec \
    packaging/harbour-todoapp.desktop
