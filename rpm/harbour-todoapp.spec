Name:           harbour-todoapp
Version:        0.2
Release:        5
Summary:        Simple todo app for Sailfish OS
License:        MIT
URL:            https://github.com/Kommaplus/Simple-Todo-app
Source0:        %{name}-%{version}.tar.bz2
Requires:       sailfishsilica-qt5 >= 0.10.9
Requires:       libsailfishapp
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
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
