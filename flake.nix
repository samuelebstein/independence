{
  description = "independence language tutor";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
      ...
    }@inputs:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        # Generate a user-friendly version number.
        version = builtins.substring 0 8 self.lastModifiedDate;
        src = ./.;

        pkgs = nixpkgs.legacyPackages.${system};

        # run-time dependencies
        buildInputs = with pkgs; [
          alsa-lib
          libclang
          libv4l
          curl
          bashInteractive
          pkg-config
          python3
          rust-analyzer
          rustfmt
        ];

        # build-time dependencies
        nativeBuildInputs = with pkgs; [
          alsa-lib.dev
          cargo
          clang
          clippy
          cmake
          libclang
          libv4l.dev
          linuxHeaders
          piper-tts
          pkg-config
          rustc
          rustfmt
          whisper-cpp
          python3
        ];

        fetchVoice = pkgs.writeScriptBin "fetch-voice" ''
          mkdir -p local-data/piper/hal local-data/whisper
          curl -fL -o local-data/piper/hal/hal.onnx \
            https://huggingface.co/campwill/HAL-9000-Piper-TTS/resolve/main/hal.onnx
          curl -fL -o local-data/piper/hal/hal.onnx.json \
            https://huggingface.co/campwill/HAL-9000-Piper-TTS/resolve/main/hal.onnx.json
          curl -fL -o local-data/whisper/ggml-base.en.bin \
            https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin
          			 '';

        fetchModels = pkgs.writeScriptBin "fetch-models" ''
          ollama pull qwen3:vl:4b-instruct
        '';

      in
      {
        devShells.default = pkgs.mkShell {
          inherit
            buildInputs
            nativeBuildInputs
            src
            system
            ;

          packages = [
            fetchVoice
            fetchModels
          ];
        };

        # Provide some binary packages for selected system types.
        packages = {
          default = pkgs.rustPlatform.buildRustPackage {
            pname = "independence";
            inherit
              src
              buildInputs
              nativeBuildInputs
              system
              version
              ;

            #cargoHash = "sha256-9Me/I/1y1uZMzJG6Fb4c4kL1yWBPbE7PzxQuLMHNC1U=";
            cargoLock = {
              lockFile = ./Cargo.lock;
            };
            LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath buildInputs;

            # https://github.com/rust-lang/rust-bindgen#environment-variables
            LIBCLANG_PATH = pkgs.lib.makeLibraryPath [ pkgs.llvmPackages_latest.libclang.lib ];

            # Add glibc, clang, glib, and other headers to bindgen search path
            BINDGEN_EXTRA_CLANG_ARGS =
              # Includes normal include path
              (builtins.map (a: ''-I"${a}/include"'') [
                # add dev libraries here (e.g. pkgs.libvmi.dev)
                pkgs.linuxHeaders
                pkgs.clang
              ])
              # Includes with special directory paths
              ++ [
                ''-I"${pkgs.llvmPackages_latest.libclang.lib}/lib/clang/${pkgs.llvmPackages_latest.libclang.version}/include"''
                ''-I"${pkgs.linuxHeaders}/include/"''
                ''-I"${pkgs.clang}/lib/clang/21/include/llvm_libc_wrappers/"''
              ];
          };
        };
      }
    )
    // {
      overlays.default = (
        final: prev: {
          independence = self.packages.${prev.system}.default;
        }
      );
    };
}
