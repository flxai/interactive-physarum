{
  description = "Nix package for Bleuje/interactive-physarum";

  inputs = {
    # Keep the Mesa/GL stack recent enough for current Intel GPUs.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # openFrameworks 0.12.x still requires FreeImage, which was removed from
    # newer nixpkgs channels due to vulnerabilities.
    nixpkgs-freeimage.url = "github:NixOS/nixpkgs/nixos-25.05";

    ofxGamepad = {
      url = "github:Bleuje/ofxGamepad/cc54aa5793c68fd01b70f4f4e3badcab58189e80";
      flake = false;
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      ...
    }:
    let
      lib = nixpkgs.lib;
      appSrc = self;
      ofxGamepadSrc = inputs.ofxGamepad;
      systems = [ "x86_64-linux" ];
      forAllSystems = lib.genAttrs systems;
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config = {
              allowUnfreePredicate = pkg: lib.getName pkg == "interactive-physarum";
            };
          };

          freeimagePkgs = import inputs."nixpkgs-freeimage" {
            inherit system;
            config = {
              permittedInsecurePackages = [
                "freeimage-3.18.0-unstable-2024-04-18"
              ];
            };
          };
          freeimage_3_18 = freeimagePkgs.freeimage;

          gstPlugins = with pkgs.gst_all_1; [
            gst-plugins-base
            gst-plugins-good
            gst-plugins-bad
            gst-libav
          ];

          openFrameworksRelease = pkgs.stdenvNoCC.mkDerivation {
            pname = "openFrameworks-linux64";
            version = "0.12.1";

            src = pkgs.fetchurl {
              url = "https://github.com/openframeworks/openFrameworks/releases/download/0.12.1/of_v0.12.1_linux64_gcc6_release.tar.gz";
              hash = "sha256-1sHcq3d2ZbKqY+Xj2RIswRbwlrNCHbNJP3laYhs5nGM=";
            };

            dontConfigure = true;
            dontBuild = true;

            installPhase = ''
              runHook preInstall
              mkdir -p "$out"
              tar -xzf "$src" --strip-components=1 -C "$out"
              runHook postInstall
            '';
          };

          runtimeLibraryPath = lib.makeLibraryPath (
            with pkgs;
            [
              alsa-lib
              cairo
              curl
              fontconfig
              freeglut
              freetype
              glew
              glfw
              gtk3
              libGL
              libGLU
              libsndfile
              mpg123
              openal
              openssl
              pugixml
              pulseaudio
              rtaudio
              systemd
              uriparser
              libx11
              libxcursor
              libxext
              libxi
              libxinerama
              libxmu
              libxrandr
              libxxf86vm
            ]
            ++ [ freeimage_3_18 ]
            ++ gstPlugins
          );
        in
        rec {
          default = interactive-physarum;

          interactive-physarum = pkgs.stdenv.mkDerivation {
            pname = "interactive-physarum";
            version = "0-unstable-2025-04-07";

            src = appSrc;

            nativeBuildInputs = with pkgs; [
              addDriverRunpath
              makeWrapper
              pkg-config
              which
            ];

            buildInputs =
              with pkgs;
              [
                alsa-lib
                brotli
                cairo
                curl
                fontconfig
                freeglut
                freetype
                glew
                glfw
                gtk3
                libGL
                libGLU
                libsndfile
                mpg123
                nlohmann_json
                openal
                openssl
                pugixml
                pulseaudio
                rtaudio
                systemd
                uriparser
                libx11
                libxcursor
                libxext
                libxi
                libxinerama
                libxmu
                libxrandr
                libxxf86vm
                zlib
              ]
              ++ [ freeimage_3_18 ]
              ++ (with pkgs.gst_all_1; [
                gstreamer
                gst-plugins-base
              ]);

            dontConfigure = true;
            hardeningDisable = [ "format" ];

            buildPhase = ''
              runHook preBuild

              export HOME="$TMPDIR"
              export OF_ROOT="$TMPDIR/openFrameworks"

              cp -R --no-preserve=mode ${openFrameworksRelease} "$OF_ROOT"
              mkdir -p "$OF_ROOT/addons"
              cp -R --no-preserve=mode ${ofxGamepadSrc} "$OF_ROOT/addons/ofxGamepad"

              # openFrameworks 0.12.1 requests GLFW_AUX_BUFFERS on Linux when it
              # wants double buffering. Mesa commonly has no GLXFBConfig with an
              # auxiliary buffer, causing GLFW window creation to fail.
              substituteInPlace "$OF_ROOT/libs/openFrameworks/app/ofAppGLFWWindow.cpp" \
                --replace-fail \
                  "glfwWindowHint(GLFW_AUX_BUFFERS, settings.doubleBuffering ? 1 : 0);" \
                  "glfwWindowHint(GLFW_DOUBLEBUFFER, settings.doubleBuffering ? 1 : 0);"

              # On Linux the addon uses the native /dev/input joystick backend.
              # Excluding OIS avoids linking the addon's old prebuilt C++ library.
              cat > "$OF_ROOT/addons/ofxGamepad/addon_config.mk" <<'EOF'
              common:
                  ADDON_SOURCES_EXCLUDE = src/ofxGamepadOIS.cpp
                  ADDON_LIBS =
              EOF

              make -j"$NIX_BUILD_CORES" Release \
                OF_ROOT="$OF_ROOT" \
                APPNAME=interactive-physarum \
                USE_FMOD=0 \
                PLATFORM_CXXVER=-std=c++17

              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall

              install -Dm755 bin/interactive-physarum \
                "$out/opt/interactive-physarum/bin/interactive-physarum"
              cp -R bin/data "$out/opt/interactive-physarum/bin/data"

              makeWrapper "$out/opt/interactive-physarum/bin/interactive-physarum" \
                "$out/bin/interactive-physarum" \
                --run "cd $out/opt/interactive-physarum/bin" \
                --run 'if [ -n "''${DISPLAY:-}" ]; then export XDG_SESSION_TYPE=x11; fi' \
                --prefix LD_LIBRARY_PATH : "${runtimeLibraryPath}" \
                --set-default LIBGL_DRIVERS_PATH "/run/opengl-driver/lib/dri" \
                --set GST_PLUGIN_SYSTEM_PATH_1_0 "${lib.makeSearchPath "lib/gstreamer-1.0" gstPlugins}"

              runHook postInstall
            '';

            postFixup = ''
              addDriverRunpath "$out/opt/interactive-physarum/bin/interactive-physarum"
            '';

            meta = {
              description = "Interactive openFrameworks physarum simulation";
              homepage = "https://github.com/Bleuje/interactive-physarum";
              license = lib.licenses."cc-by-nc-sa-30";
              mainProgram = "interactive-physarum";
              platforms = systems;
            };
          };
        }
      );

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.default}/bin/interactive-physarum";
          meta.description = "Run interactive-physarum";
        };
      });

      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          openFrameworksRelease = pkgs.stdenvNoCC.mkDerivation {
            pname = "openFrameworks-linux64";
            version = "0.12.1";
            src = pkgs.fetchurl {
              url = "https://github.com/openframeworks/openFrameworks/releases/download/0.12.1/of_v0.12.1_linux64_gcc6_release.tar.gz";
              hash = "sha256-1sHcq3d2ZbKqY+Xj2RIswRbwlrNCHbNJP3laYhs5nGM=";
            };
            dontConfigure = true;
            dontBuild = true;
            installPhase = ''
              mkdir -p "$out"
              tar -xzf "$src" --strip-components=1 -C "$out"
            '';
          };
        in
        {
          default = pkgs.mkShell {
            inputsFrom = [ self.packages.${system}.default ];
            OF_ROOT = "${openFrameworksRelease}";
          };
        }
      );
    };
}
