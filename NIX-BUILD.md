# Building secp256k1 with Nix Flakes

This repository includes a Nix flake for building and testing the secp256k1 library on NixOS.

## Quick Start

```bash
# Build the library and run all tests
nix build

# Build with verbose logging
nix build -L

# Run tests explicitly
nix flake check

# Enter development shell
nix develop
```

## Build Results

After a successful build, the `result` symlink contains:

- **Library**: `result/lib/libsecp256k1.so` (1.3MB)
- **Headers**: `result/include/secp256k1*.h`
- **Pkg-config**: `result/lib/pkgconfig/libsecp256k1.pc`
- **CMake config**: `result/lib/cmake/libsecp256k1/`

## Enabled Modules

All optional modules are enabled by default:

- **ECDH** - Elliptic Curve Diffie-Hellman key exchange
- **Recovery** - ECDSA public key recovery
- **ExtraKeys** - Extra key operations
- **SchnorrSig** - Schnorr signatures (BIP-340)
- **MuSig2** - Multi-signatures (BIP-327)
- **ElligatorSwift** - ElligatorSwift key exchange (BIP-324)

## Test Results

The build automatically runs **207 tests**:
- 103 main test suite tests
- 103 no-verify tests
- 1 exhaustive test

All tests must pass for the build to succeed.

## Development Shell

The development shell includes:
- CMake 4.1.2
- pkg-config
- Valgrind (for memory testing)
- GDB (for debugging)
- ccache (for faster rebuilds)

### Manual Build in Dev Shell

```bash
nix develop

# Configure with CMake
cmake -B build \
  -DSECP256K1_ENABLE_MODULE_RECOVERY=ON \
  -DSECP256K1_ENABLE_MODULE_SCHNORRSIG=ON

# Build
cmake --build build

# Run tests
ctest --test-dir build --output-on-failure

# Run benchmarks (if enabled)
./build/bench
```

## Integration with Other Projects

### Using as a Flake Input

Add to your `flake.nix`:

```nix
{
  inputs = {
    secp256k1.url = "path:/home/casatta/git/secp256k1";
    # Or from git:
    # secp256k1.url = "github:bitcoin-core/secp256k1";
  };

  outputs = { self, nixpkgs, secp256k1 }: {
    # Use secp256k1.packages.${system}.default in your build
  };
}
```

### Using with pkg-config

```bash
nix develop
pkg-config --modversion libsecp256k1  # Shows 0.7.2
pkg-config --cflags libsecp256k1
pkg-config --libs libsecp256k1
```

## Troubleshooting

### "Path 'flake.nix' is not tracked by Git"

Nix flakes require files to be tracked by Git:
```bash
git add flake.nix
```

### Clean Build

```bash
rm -rf result build
nix build --rebuild
```

### Debug Build Issues

```bash
nix build -L --show-trace
```

## Performance

Build time: ~12 seconds (including all tests)
- Compile time: ~1 second
- Test time: ~11 seconds
