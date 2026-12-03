# SPDX-FileCopyrightText: 2026 Phosphor Works Team
# SPDX-License-Identifier: GPL-3.0-or-later
#
# The Lambent package: the lambent binary, lambentctl, the bundled shell tree,
# the desktop integration, and the phosphor-libs and phosphor-shell-libs
# libraries it is built with, from the commits cmake/LambentDependencies.cmake
# pins. The package builds and runs the test suite (the libraries' included) in
# the sandbox, and the flake's `checks.<system>.tests` is the same derivation.
# `withTests = false` builds it with no tests.
{
  lib,
  stdenv,
  fetchurl,
  linkFarm,
  cmake,
  ninja,
  pkg-config,
  qt6,
  kdePackages,
  wayland,
  wayland-scanner,
  libxkbcommon,
  vulkan-headers,
  dbus,
  pipewire,
  pam,
  ddcutil,
  python3,
  glib,
  gobject-introspection,
  makeFontsConf,
  dejavu_fonts,
  src,
  version,
  withTests ? true,
}:

let
  # The phosphor-libs, phosphor-shell-libs and phosphor-shader-packs commits
  # and the branding release cmake/LambentDependencies.cmake pins, and the Luau
  # and jsoncons archives the phosphor-libs commit pins in its
  # cmake/PhosphorDependencies.cmake. The sandbox has no network, so they are
  # fetched here as fixed-output derivations and handed to CMake as one
  # directory (PHOSPHOR_DEPS_ARCHIVES), each under the FILE name its pin gives
  # it. CMake checks each against the pin's hash again before unpacking it.
  # fetchurl, not fetchFromGitHub: the pin hashes the archive file itself.
  depsArchives = linkFarm "lambent-deps-archives" [
    {
      name = "phosphor-libs-03f78403efbcaf210c7782fd89a7831817b472d4.tar.gz";
      path = fetchurl {
        url = "https://github.com/phosphor-works/phosphor-libs/archive/03f78403efbcaf210c7782fd89a7831817b472d4.tar.gz";
        # sha256 e4067066fa36cb65681f8d9c3d28da44ff8d6f4352c909b70d00c50a4d06fb07
        hash = "sha256-5AZwZvo2y2VoH42cPSjaRP+Nb0NSyQm3DQDFCk0G+wc=";
      };
    }
    {
      name = "phosphor-shell-libs-5986aa090673f508d8d720b710f154ab98d01240.tar.gz";
      path = fetchurl {
        url = "https://github.com/phosphor-works/phosphor-shell-libs/archive/5986aa090673f508d8d720b710f154ab98d01240.tar.gz";
        # sha256 b6b96f58092c5f3ccc3c427ee87e68b227346065060ec29dea315e9d4fc449f2
        hash = "sha256-trlvWAksXzzMPEJ+6H5osic0YGUGDsKd6jFenU/ESfI=";
      };
    }
    {
      name = "phosphor-shader-packs-45011e148981bfdb9ba6990786bbad9009c4bcc1.tar.gz";
      path = fetchurl {
        url = "https://github.com/phosphor-works/phosphor-shader-packs/archive/45011e148981bfdb9ba6990786bbad9009c4bcc1.tar.gz";
        # sha256 2f26ca8acb25fb64600909f95edccbbcf3c149c172a1ce35d37a850bf8c528a2
        hash = "sha256-LybKissl+2RgCQn5XtzLvPPBScFyoc4103qFC/jFKKI=";
      };
    }
    {
      name = "phosphor-branding-0.3.1.tar.gz";
      path = fetchurl {
        url = "https://github.com/phosphor-works/branding/releases/download/v0.3.1/phosphor-branding-0.3.1.tar.gz";
        # sha256 d6ec9261d4391148f5c21dfb02be410214d42ea675f1558a826042d63f495094
        hash = "sha256-1uySYdQ5EUj1wh37Ar5BAhTULqZ18VWKgmBC1j9JUJQ=";
      };
    }
    {
      name = "luau-0.745.tar.gz";
      path = fetchurl {
        url = "https://github.com/luau-lang/luau/archive/refs/tags/0.745.tar.gz";
        # sha256 53c22773bace6cabbabaead576fbc08d11a0317fce11a3dbf9d027dda6849248
        hash = "sha256-U8Inc7rObKu6uurVdvvAjRGgMX/OEaPb+dAn3aaEkkg=";
      };
    }
    {
      name = "jsoncons-1.10.0.tar.gz";
      path = fetchurl {
        url = "https://github.com/danielaparker/jsoncons/archive/refs/tags/v1.10.0.tar.gz";
        # sha256 c829350a2eece662beb378143e2ab1c1cbb07d703687bf168626665a8a7d8bc1
        hash = "sha256-yCk1Ci7s5mK+s3gUPiqxwcuwfXA2h78WhiZmWop9i8E=";
      };
    }
  ];
  trayFixturePython = python3.withPackages (ps: [
    ps.dbus-python
    ps.pygobject3
  ]);
in
stdenv.mkDerivation {
  pname = "lambent";
  inherit version src;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    kdePackages.extra-cmake-modules
    wayland-scanner
    # Wraps lambent and lambentctl so they find every Qt input's plugins and
    # QML modules (QtQuick, Controls, Kirigami, each in its own store path), and
    # collects those directories into qtWrapperArgs, which preCheck turns into
    # the test environment.
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtshadertools
    qt6.qtsvg
    qt6.qtwayland
    wayland
    # Qt declares QVulkanInstance only with the Vulkan headers present, and
    # phosphor-surfaces uses it when Qt has Vulkan, as nixpkgs' Qt does.
    vulkan-headers
    # The shell libraries draw their icons through Kirigami.
    kdePackages.kirigami
    # phosphor-shell-lock reads the keyboard layout and Caps Lock from the
    # seat's keymap.
    libxkbcommon
    # Lambent's own: KWindowSystem for the notification centre's activation
    # tokens.
    kdePackages.kwindowsystem
    # The service libraries' system interfaces: PipeWire, polkit-qt6, PAM, and
    # ddcutil for phosphor-service-brightness's optional external-monitor
    # backend.
    pipewire
    kdePackages.polkit-qt-1
    pam
    ddcutil
  ];

  # dbus-run-session gives each test a private session bus
  # (cmake/PhosphorTestIsolation.cmake). The tray tests run a fixture of real
  # StatusNotifierItem apps (libs/phosphor-shell-bar/tests/tray-fixture.py)
  # through a Python with dbus-python and PyGObject, which reaches GLib
  # through gobject-introspection.
  nativeCheckInputs = [
    dbus
    trayFixturePython
    gobject-introspection
  ];
  checkInputs = [ glib ];

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DBUILD_TESTING=${if withTests then "ON" else "OFF"}"
    "-DPHOSPHOR_DEPS_ARCHIVES=${depsArchives}"
  ]
  # The interpreter the tray tests launch their fixture with, named so CMake
  # cannot pick another Python on PATH that lacks the modules.
  ++ lib.optional withTests "-DPython3_EXECUTABLE=${trayFixturePython.interpreter}";

  doCheck = withTests;
  # The tests run uninstalled, from the build tree, so nothing wraps them.
  # nixpkgs' Qt finds QML modules through NIXPKGS_QT6_QML_IMPORT_PATH and
  # plugins through QT_PLUGIN_PATH, and wrapQtAppsHook puts both only into the
  # wrapper arguments of installed programs. Export the same entries here, so
  # the tests that load QtQuick, Controls or Kirigami find them. Then the
  # offscreen platform for the GUI tests, and a writable HOME for the ones the
  # XDG sandbox does not cover.
  preCheck = ''
    for ((i = 0; i + 3 < ''${#qtWrapperArgs[@]}; i++)); do
      if [[ "''${qtWrapperArgs[i]}" == --prefix ]]; then
        case "''${qtWrapperArgs[i + 1]}" in
          NIXPKGS_QT6_QML_IMPORT_PATH | QT_PLUGIN_PATH)
            addToSearchPath "''${qtWrapperArgs[i + 1]}" "''${qtWrapperArgs[i + 3]}"
            ;;
        esac
      fi
    done
    export NIXPKGS_QT6_QML_IMPORT_PATH QT_PLUGIN_PATH
    # GLib's typelibs, for the tray fixture's `from gi.repository import GLib`.
    addToSearchPath GI_TYPELIB_PATH "${glib.out}/lib/girepository-1.0"
    export GI_TYPELIB_PATH
    # One real font family, so the theme's font tests resolve an installed face.
    export FONTCONFIG_FILE=${makeFontsConf { fontDirectories = [ dejavu_fonts ]; }}
    export QT_QPA_PLATFORM=offscreen
    export HOME="$(mktemp -d)"
    export CTEST_OUTPUT_ON_FAILURE=1
  '';

  meta = {
    description = "A desktop shell with a bar that shows the live window layout";
    homepage = "https://github.com/phosphor-works/Lambent";
    mainProgram = "lambent";
    license = with lib.licenses; [
      gpl3Plus
      lgpl21Plus
      mit
      boost
      # The vendored wlr-gamma-control protocol of phosphor-service-nightlight.
      hpndSellVariant
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
