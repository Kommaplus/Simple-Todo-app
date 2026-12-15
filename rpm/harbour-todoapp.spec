Name:           harbour-todoapp
Version:        0.3
Release:        3
Summary:        Simple todo app for Sailfish OS
License:        MIT
URL:            https://github.com/Kommaplus/Simple-Todo-app
Source0:        %{name}-%{version}.tar.bz2
Requires:       sailfishsilica-qt5 >= 0.10.9
Requires:       libsailfishapp
Requires:       tesseract
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5Concurrent)
BuildRequires:  pkgconfig(Qt5Network)
BuildRequires:  desktop-file-utils

%description
A simple and friendly todo app for Sailfish OS, built with Qt and
Sailfish Silica. Keeps lists of todos with deadlines in a local database.
Can build a shopping list from a recipe: paste the recipe text or attach
a photo of it.

%prep
%setup -q -n %{name}-%{version}

%build

%qmake5

%make_build

%install
%qmake5_install

desktop-file-install --delete-original --dir %{buildroot}%{_datadir}/applications %{buildroot}%{_datadir}/applications/*.desktop

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png

%changelog
* Tue Dec 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.3-3
- Fixed online OCR: OCR.space expects language code "dan" (ISO 639-2),
  not "da", which made every online scan fail with error E201.
- Fixed QML compile error: Sailfish's JS engine does not accept Danish
  letters in identifiers, so the settings functions and SQL columns are
  renamed to ASCII (noegle/vaerdi).
* Tue Dec 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.3-2
- Fixed recipe page failing to load: the API key field bound to a
  non-existent editingFinished signal on Silica TextField; the key is now
  saved on every change and settings loading can no longer abort the page.
* Tue Dec 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.3-1
- Online OCR via OCR.space (engine 2, Danish): a "Skan online" button
  sends the prepared photo to the OCR.space API, which reads even
  difficult two-column cookbook pages far more accurately than local
  Tesseract. Free API key (25k pages/month) is entered in a new field and
  stored in the app database. The offline Tesseract button remains as a
  fallback without network. Also includes 0.2-12: 3000 px OCR resolution
  and blur warning.
* Tue Dec 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-12
- OCR resolution raised to 3000 px: small cookbook print needs more
  pixels for reliable recognition than the previous 2000 px limit.
- Blur warning: the app now measures photo sharpness while preparing
  the image and warns "fotoet ser uskarpt ud" in the status line, so a
  bad photo can be retaken before wasting time on OCR.
* Tue Dec 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-11
- Scan more: a new OCR scan is appended to the recipe text instead of
  replacing it, so a full page can be captured in several photos.
- OCR now runs with Danish language data only (dan), which reads Danish
  ingredient names more accurately than the previous dan+eng mix.
- Ingredient parser: clip lines at cooking verbs from the method column
  (skær, steg, tilsæt...), recognize ½ written as "Y2"/"¥%" by OCR, strip
  glued noise fragments ("serrano meds"), reject oven temperatures, and
  split merged lines also at step numbers ("4. Opvarm"). Tested against
  real two-column cookbook scans: 13/13 ingredients, no step fragments.
- Fixed status text typo ("tjef" -> "tjek").
* Tue Dec 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-10
- Ingredient parser: split OCR-merged lines at each quantity and at "salt"
  so merged ingredients like "Salt og peber 50 g Serano 1/4 bundt
  persille" are found individually, and reject time spans ("2 minutter")
  so preparation steps cannot leak in as ingredients.
* Tue Dec 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-9
- Ingredient parser: clip detected lines at section headings ("Sådan gør
  du", "Fremgangsmåde" etc.) and cap them at 10 words, so text merged onto
  the ingredient line by OCR no longer sneaks into the shopping list.
* Tue Dec 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-8
- Smooth OCR experience: image preparation (EXIF normalization, grayscale,
  downscaling to ~2000 px) now runs off the UI thread so the app no longer
  freezes while preparing a camera photo, and Tesseract gets a smaller,
  cleaner image that scans faster with less noise.
* Mon Dec 14 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-7
- Automatic orientation detection for OCR (--psm 1 with osd.traineddata):
  recipe photos taken in landscape are now also read correctly.
* Mon Dec 14 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-6
- Built-in OCR: read the recipe text from the attached photo with
  Tesseract (dan+eng) via the new Ocr bridge (src/ocrhandler) and fill
  the recipe field before ingredient parsing.
* Sun Dec 13 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-5
- Convert the app to a C++ core (src/main.cpp + sailfishapp template) with
  the same QML UI. Foundation for the upcoming built-in OCR.
* Sun Dec 13 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-4
- Camera page: whole-screen touch (tap to focus, press-and-hold for
  3 s self-timer), version raised to make the RPM name unique.
* Sun Dec 13 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-3
- Take a photo of the recipe directly from the app with the camera
  (new Camera permission in the desktop file).
* Sat Dec 12 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-2
- Recipe import: paste recipe text to auto-detect ingredients, or attach
  a photo of the recipe, and build a shopping list.
* Sun Nov 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.2-1
- Harbour-ready release: sandboxed, sailfish-qml launcher, full icon set.
* Sun Nov 15 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.1-2
- Launch via sailfish-qml with the silica booster.
* Sat Nov 14 2026 Peter Laustsen <Kommaplus@users.noreply.github.com> - 0.1-1
- Initial RPM package of the Todo app.
