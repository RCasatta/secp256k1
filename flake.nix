{
  description = "Optimized C library for ECDSA signatures and secret/public key operations on curve secp256k1";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      {
        packages = {
          default = self.packages.${system}.secp256k1;

          secp256k1 = pkgs.stdenv.mkDerivation {
            pname = "libsecp256k1";
            version = "0.7.2-dev";

            src = ./.;

            nativeBuildInputs = with pkgs; [
              cmake
              pkg-config
            ];

            cmakeFlags = [
              "-DSECP256K1_ENABLE_MODULE_ECDH=ON"
              "-DSECP256K1_ENABLE_MODULE_RECOVERY=ON"
              "-DSECP256K1_ENABLE_MODULE_EXTRAKEYS=ON"
              "-DSECP256K1_ENABLE_MODULE_SCHNORRSIG=ON"
              "-DSECP256K1_ENABLE_MODULE_MUSIG=ON"
              "-DSECP256K1_ENABLE_MODULE_ELLSWIFT=ON"
              "-DSECP256K1_BUILD_TESTS=ON"
              "-DSECP256K1_BUILD_EXHAUSTIVE_TESTS=ON"
              "-DSECP256K1_BUILD_EXAMPLES=OFF"
              "-DSECP256K1_BUILD_BENCHMARK=ON"
            ];

            # Fix pkg-config file path issues
            postFixup = ''
              # Fix double slashes in pkg-config file
              sed -i 's|//nix|/nix|g' $out/lib/pkgconfig/libsecp256k1.pc
            '';

            # Run tests as part of the build
            doCheck = true;
            checkPhase = ''
              runHook preCheck
              ctest --test-dir . --output-on-failure
              runHook postCheck
            '';

            meta = with pkgs.lib; {
              description = "Optimized C library for ECDSA signatures and secret/public key operations on curve secp256k1";
              homepage = "https://github.com/bitcoin-core/secp256k1";
              license = licenses.mit;
              maintainers = with maintainers; [ ];
              platforms = platforms.all;
            };
          };
        };

        # Development shell with all necessary tools
        devShells.default = pkgs.mkShell {
          inputsFrom = [ self.packages.${system}.secp256k1 ];

          buildInputs = with pkgs; [
            cmake
            pkg-config
            valgrind
            gdb
            ccache
          ];

          shellHook = ''
            echo "secp256k1 development environment"
            echo ""
            echo "Available commands:"
            echo "  nix build           - Build the library"
            echo "  nix build -L        - Build with logs"
            echo "  nix flake check     - Run tests"
            echo ""
            echo "Manual build:"
            echo "  cmake -B build -DSECP256K1_ENABLE_MODULE_RECOVERY=ON"
            echo "  cmake --build build"
            echo "  ctest --test-dir build --output-on-failure"
            echo ""
            echo "CMake build directory: ./build"
          '';
        };

        # Checks run with 'nix flake check'
        checks = {
          build = self.packages.${system}.secp256k1;
        };
      }
    );
}
