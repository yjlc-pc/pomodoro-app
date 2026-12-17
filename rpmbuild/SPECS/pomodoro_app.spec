Name:           pomodoro_app
Version:        0.1.0
Release:        1%{?dist}
Summary:        A Material Design 3 Pomodoro timer app built with Flutter.

License:        MIT
URL:            https://github.com/yjlc-pc/pomodoro-app

Source0:        pomodoro_app-%{version}.tar.gz
Source1:        pomodoro_app.desktop
Source2:        pomodoro_app.png

BuildArch:      x86_64

%define debug_package %{nil}
# Background music plays through the system libmpv (loaded at runtime over FFI
# by media_kit); nothing is bundled for it. Without this the music feature
# degrades to an error message but the timer still works.
Requires:       mpv-libs

%description
A Material Design 3 Pomodoro timer app built with Flutter.
Features customizable work/break durations, background music from your own
folders, a todo list with sub-steps / priority / notes, and focus statistics.

%prep
# No -c / -n here. The tarball already carries its own top-level directory
# (%{name}-%{version}), which autosetup cds into on its own. Asking for a dir
# it also creates (-c) nests a second copy, so `cp -a *` then installed
# /opt/pomodoro_app/%{name}-%{version}/%{name}-%{version}/... and broke the
# Exec= path in the .desktop file.
%autosetup

%build
# Pre-built Flutter app, nothing to build.

%install
mkdir -p %{buildroot}/opt/%{name}
# Copy out of the extracted source directory by explicit path rather than a bare
# `*`, so the result does not depend on where %prep's symlink chain happened to
# leave the cwd. A bare `*` silently installed
# /opt/pomodoro_app/%{name}-%{version}/... one level too deep, which breaks the
# Exec= path in the .desktop file.
cd %{_builddir}/%{name}-%{version}
cp -a * %{buildroot}/opt/%{name}/

mkdir -p %{buildroot}/usr/share/applications
install -m 644 %{SOURCE1} %{buildroot}/usr/share/applications/%{name}.desktop
mkdir -p %{buildroot}/usr/share/icons/hicolor/192x192/apps
install -m 644 %{SOURCE2} %{buildroot}/usr/share/icons/hicolor/192x192/apps/%{name}.png

%files
/opt/%{name}/
/usr/share/applications/%{name}.desktop
/usr/share/icons/hicolor/192x192/apps/%{name}.png

%changelog
* Fri Dec 18 2026 yjlc <yjlc.18979607766@outlook.com> - 0.1.0-1
- First public source release: self-contained build (vendored player packages),
  i18n scaffolding (zh/en ARB, Chinese default), GitHub Actions CI and release
  packaging, binary renamed to pomodoro_app, private companion integration
  removed from the public tree.
* Tue Dec 15 2026 yjlc <yjlc.18979607766@outlook.com> - 0.0.4-1
- UX pass over all four pages, reviewed three times from a user's seat.
- Timer: content is vertically centred and the ring sizes itself to the
  window; 专注/短休/长休 are selectable directly instead of walking the cycle;
  the "which todo?" modal is gone (the chip above the button links one); the
  ring states when this round ends, alternating with an encouraging line every
  forty-five seconds; Space / R / S work as shortcuts.
- Todos: inline add field instead of a FAB and a modal, a start-focus button on
  every row and card, the 普通 priority label is gone, wide layouts are a real
  grid, and the session's todo shows 「专注中」 (or 「已暂停」) on both the todo
  page and the timer sidebar.
- Stats: a 近 7 天 heading with 「N/7 天」, bar values on hover, today emphasised.
- History: totals bar, one 日/周/月 segment at a time, units printed once per
  list, and ten years of history paged ninety days at a time.
* Sun Nov 29 2026 yjlc <yjlc.18979607766@outlook.com> - 0.0.3-1
- Background music replaces the built-in white-noise tracks: pick your own
  music folders (one folder is one playlist) and play them through an m3e
  player sheet from the timer app bar. Playback goes through the system
  libmpv, so the package now Requires mpv-libs.
- Sidecar .lrc lyrics files no longer turn playback into an error state.
- Restoring the library no longer leaks a fraction of a second of audio.
* Sun Oct 18 2026 yjlc <yjlc.18979607766@outlook.com> - 0.0.2-1
- Ticking a todo animates again. Rows are keyed, so re-sorting the list no
  longer recycles a row's checkbox animation onto a different todo, and a todo
  that is already completed renders as ticked from the first frame.
- Switching pages fades the incoming one in, and a phase change is announced
  with a SnackBar (plus haptics on mobile).
- Todos gain sub-steps, priority and notes, plus a detail sheet.
- The countdown ring now consumes rather than accumulates, and is colour-coded
  per phase.
- Ticking a todo animates (fill, then a drawn tick).
- Text colours are pinned to Material 3 colour roles.
- Website and packager contact filled in.
* Wed Sep 09 2026 yjlc <yjlc@example.com> - 1.0.0-1
- Initial RPM release.