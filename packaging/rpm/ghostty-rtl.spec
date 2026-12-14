# Packages the Ghostty RTL install tree that packaging/package.sh staged
# inside the Fedora builder container. The compile happens before this, in
# `./build.sh package`, from patches applied to a pinned upstream commit, so
# this spec only describes the package: no %%prep or %%build.
#
# Defined by package.sh: stagedir, pkg_version, upstream_commit.

# Zig's ReleaseFast binary has no separate debug info to split out.
%global debug_package %{nil}
%global _build_id_links none
# No %%changelog here (CHANGELOG.md is the history); keep rpm from looking.
%global source_date_epoch_from_changelog 0

Name:           ghostty-rtl
Version:        %{pkg_version}
Release:        1%{?dist}
Summary:        Ghostty terminal with right-to-left (BiDi) text support
# Ghostty is MIT; its embedded JetBrains Mono font is OFL-1.1.
License:        MIT AND OFL-1.1
URL:            https://github.com/sahartich/ghostty-rtl

# Library dependencies are generated automatically from the binary's ELF
# linkage. These are the ones rpm can't see.
Requires:       hicolor-icon-theme

%description
Ghostty built from ghostty-org/ghostty commit %{upstream_commit}
with the ghostty-rtl patches: Unicode BiDi (UAX #9) shaping and automatic
right alignment of RTL lines in interactive TUIs. Installs to /opt/ghostty-rtl
and runs as 'ghostty-rtl', next to the distribution's own ghostty package.

%install
cp -a %{stagedir}/. %{buildroot}/

%files
/opt/ghostty-rtl
%{_bindir}/ghostty-rtl
%{_datadir}/applications/com.sahartich.ghostty-rtl.desktop
%{_datadir}/icons/hicolor/*/apps/com.sahartich.ghostty-rtl.png
