#!/usr/bin/env bash
# Shamz patch build: Linux toolchain setup (counterpart of setup-toolchain.ps1, same pinned versions/hashes
# where the archive is shared; Linux archives for cmake/ninja/llvm/create-fself/PkgTool).
set -euo pipefail
export LC_ALL=C
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tc="$repo/toolchain"
mkdir -p "$tc/downloads" "$tc/host-bin" "$tc/pacbrew"
dl() { # url file sha256(optional)
  local url="$1" file="$2" sha="${3:-}"
  if [[ ! -f "$tc/downloads/$file" ]]; then
    curl -fsSL --retry 3 -o "$tc/downloads/$file.part" "$url"
    mv "$tc/downloads/$file.part" "$tc/downloads/$file"
  fi
  if [[ -n "$sha" ]]; then echo "$sha  $tc/downloads/$file" | sha256sum -c -; fi
}
# CMake + Ninja
dl https://github.com/Kitware/CMake/releases/download/v3.31.12/cmake-3.31.12-linux-x86_64.tar.gz cmake.tar.gz
mkdir -p "$tc/cmake"; tar xzf "$tc/downloads/cmake.tar.gz" -C "$tc/cmake" --strip-components 1
dl https://github.com/ninja-build/ninja/releases/download/v1.13.2/ninja-linux.zip ninja.zip
mkdir -p "$tc/ninja"; (cd "$tc/ninja" && unzip -oq "$tc/downloads/ninja.zip" && chmod +x ninja)
# LLVM 12.0.1
dl https://github.com/llvm/llvm-project/releases/download/llvmorg-12.0.1/clang+llvm-12.0.1-x86_64-linux-gnu-ubuntu-16.04.tar.xz llvm12.tar.xz
mkdir -p "$tc/llvm-12.0.1"; tar xJf "$tc/downloads/llvm12.tar.xz" -C "$tc/llvm-12.0.1" --strip-components 1
# create-fself (linux member of the pinned archive)
dl https://github.com/OpenOrbis/create-fself/releases/download/v1.2/binaries.tar.gz create-fself-1.2-binaries.tar.gz 2c0678bdf207ee4e5ec20791352b57c2d4a243a2651746b0bd669d10d5fab92f
tar xzf "$tc/downloads/create-fself-1.2-binaries.tar.gz" -C "$tc/host-bin" --strip-components 2 bin/linux/create-fself
chmod +x "$tc/host-bin/create-fself"
# PkgTool.Core (linux members of the pinned OpenOrbis toolchain archive)
dl https://github.com/OpenOrbis/OpenOrbis-PS4-Toolchain/releases/download/v0.5.3/toolchain-llvm-12.zip openorbis-toolchain-v0.5.3-llvm-12.zip 75d1267d1ec29300e9b578d620d7a55fe678a8c0faeaeeb416a67e6d692352d2
mkdir -p "$tc/_oo"; unzip -oq "$tc/downloads/openorbis-toolchain-v0.5.3-llvm-12.zip" -d "$tc/_oo"
tar tzf "$tc/_oo/toolchain-llvm-12.tar.gz" | grep -i pkgtool | head -20
members=$(tar tzf "$tc/_oo/toolchain-llvm-12.tar.gz" | grep -E 'bin/linux/(PkgTool\.Core|LibOrbisPkg)' || true)
echo "PkgTool members: $members"
for m in $members; do tar xzf "$tc/_oo/toolchain-llvm-12.tar.gz" -C "$tc/host-bin" --strip-components 4 "$m"; done
chmod +x "$tc/host-bin/PkgTool.Core" || true
ls -l "$tc/host-bin"
# create-gp4 from pinned source (system go)
dl https://github.com/OpenOrbis/create-gp4/archive/bf8e66e9e9bdd92e41e1697893bc8098a151fa24.zip create-gp4-bf8e66e.zip bf089a7c4c301fe93bc1908fd66d35367cd6ac4548dece60096ade3483a06bee
mkdir -p "$tc/_gp4"; unzip -oq "$tc/downloads/create-gp4-bf8e66e.zip" -d "$tc/_gp4"; mv "$tc/_gp4"/*/* "$tc/_gp4/" 2>/dev/null || true
(cd "$tc/_gp4/cmd/create-gp4" && GOTOOLCHAIN=local GOFLAGS=-mod=mod go build -trimpath -o "$tc/host-bin/create-gp4" .)
# OpenSSL 1.1.1 for PkgTool.Core
dl https://www.openssl.org/source/openssl-1.1.1w.tar.gz openssl-1.1.1w.tar.gz
mkdir -p "$tc/_ssl"; tar xzf "$tc/downloads/openssl-1.1.1w.tar.gz" -C "$tc/_ssl" --strip-components 1
(cd "$tc/_ssl" && ./config --prefix="$tc/openssl-1.1.1" --openssldir="$tc/openssl-1.1.1/ssl" shared no-tests >/dev/null && make -j"$(nproc)" >/dev/null && make install_sw >/dev/null)
ls "$tc/openssl-1.1.1/lib/libssl.so.1.1"
# PacBrew sysroot packages (same files/hashes as setup-toolchain.ps1)
while read -r file sha; do
  [[ -n "$file" ]] || continue
  dl "https://pacman.mydedibox.fr/pacbrew/packages/$file" "$file" "$sha"
  tar xJf "$tc/downloads/$file" -C "$tc/pacbrew" --exclude '.PKGINFO' --exclude '.BUILDINFO' --exclude '.MTREE'
done <<'PKGS'
ps4-openorbis-headers-0.5.2-4-any.pkg.tar.xz 056c7fe8b1874f144d3d67464e96a779ff82a230b3179ba4ec43cd5b392c38d7
ps4-openorbis-musl-1.5-2-any.pkg.tar.xz 9efb4e1c02b2004a79438b106e36bf0d311669cfcfdaa669d46caea462087f3f
ps4-openorbis-libcxx-12.0.1-1-any.pkg.tar.xz 26a230e2d53d1ed11732242e7c131d87719d187f5a6f3632c3c4786bf14d3416
ps4-openorbis-orbis-lib-gen-1.3-2-any.pkg.tar.xz 5ea71a7137a1a98eac09e33c4ed36806ecdf1412a4233e1eb0745e497899ec52
ps4-openorbis-vars-1.1-3-any.pkg.tar.xz ad2353896b1a63e72e52ce52ff490f90682a0e3c24f1a98229881f685ac3fbcf
ps4-openorbis-glm-0.9.9.8-2-any.pkg.tar.xz 63d797098ce710364067e7c0d1ab965fd578930fffd2a293bc545807e3a37e62
ps4-openorbis-zlib-1.3.1-2-any.pkg.tar.xz 2b082d25f34d923e2fd35e0b5f29b19e142e263da4380665bb0e80f0a6378700
ps4-openorbis-bzip2-1.0.6-3-any.pkg.tar.xz de5e4b3441326b47c9e57693d7e86bc837070c6af4581d60ccdbdb6230f3ffcb
ps4-openorbis-libpng-1.6.37-3-any.pkg.tar.xz abf49d48a24397c6a2f163fd60344458b662c9411eec215830c4b3d464d0cbb2
ps4-openorbis-freetype-2.10.1-3-any.pkg.tar.xz a084e5b84f3c39d5bd59ac53dbfdc97f7d74cdad9f439ec4454f8d57c134d6e3
ps4-openorbis-libfribidi-1.0.4-2-any.pkg.tar.xz e236677e157bb47d9263be2a309495c124dd0c332b53e01e97d643ba24ab9cc1
ps4-openorbis-libass-0.14.0-2-any.pkg.tar.xz 4dc0c2736be2970f961f781960ff3e80cdcfc4a88ac1d382b1a15f7d55c36ebf
ps4-openorbis-ffmpeg-5.0-5-any.pkg.tar.xz 84ac95ed3f66aead48b21ec8b2213a58c06c82e0168450fae9e0e49eba7aecfb
ps4-openorbis-libmpv-0.34.1-6-any.pkg.tar.xz 743d6ef7ef37d94e9aa04ce86d928f7d5fb65ead8ea901191879227f07946abd
ps4-openorbis-sdl2-2.0.18-16-any.pkg.tar.xz d447992bfe198bbe08230fbeb512e30d90aa3e03f0561e2041fe2c4d7da32bb2
ps4-openorbis-libsamplerate-0.1.9-2-any.pkg.tar.xz 2000952080e06210a6a2db891d84ada45e4a52b5063cecd626c82faa11ce2f79
ps4-openorbis-libopus-1.3-2-any.pkg.tar.xz 30294216af18d0ac759f3b59ccf5eb2538dab9acb02a93d0d458a36432debfce
ps4-openorbis-libconfig-1.7.3-3-any.pkg.tar.xz e5576042b5f52b8a98eae1f4a7aadde117d040fa7118b08823b49f410130c05a
ps4-openorbis-libcurl-7.80.0-3-any.pkg.tar.xz 249c987a8e41e1b7d320cd3129aa1752416dc19e830714d5a38be6c977f5db98
ps4-openorbis-libjson-c-0.15-2-any.pkg.tar.xz 4ea32ab597afdfded04a0bf873d55d116fa4fd1cf9c45bd6eaa1604e9fda7979
ps4-openorbis-mbedtls-2.16.6-3-any.pkg.tar.xz 7fe7ad512c2ccf7b53865433753b9ddcaf6385eed36b8160d93134fa64f0dc58
PKGS
# third-party source archives the build scripts expect in toolchain/downloads (pinned in third-party-sources.txt)
dl https://ffmpeg.org/releases/ffmpeg-5.0.tar.xz ffmpeg-5.0.tar.xz 51e919f7d205062c0fd4fae6243a84850391115104ccf1efc451733bc0ac7298
dl https://github.com/mpv-player/mpv/archive/v0.34.1.tar.gz libmpv-0.34.1.tar.gz 32ded8c13b6398310fa27767378193dc1db6d78b006b70dbcbd3123a1445e746
dl https://downloads.sourceforge.net/project/freetype/freetype2/2.10.1/freetype-2.10.1.tar.xz freetype-2.10.1.tar.xz 16dbfa488a21fe827dc27eaf708f42f7aa3bb997d745d31a19781628c36ba26f
dl https://github.com/fribidi/fribidi/releases/download/v1.0.4/fribidi-1.0.4.tar.bz2 fribidi-1.0.4.tar.bz2 94bdfe553e004d8bd095b109e182682311dd511740d5083326d1582f1df237be
dl https://github.com/libass/libass/releases/download/0.14.0/libass-0.14.0.tar.xz libass-0.14.0.tar.xz 881f2382af48aead75b7a0e02e65d88c5ebd369fe46bc77d9270a94aa8fd38a2
dl https://github.com/arvidn/libtorrent/releases/download/v2.0.16/libtorrent-rasterbar-2.0.16.tar.gz libtorrent-rasterbar-2.0.16.tar.gz 8463b8d786141c3923dbf54ab34e5c3312af9913b591239cb0e30f66ead34b9b
dl https://github.com/boostorg/boost/releases/download/boost-1.86.0/boost-1.86.0-b2-nodocs.tar.xz boost-1.86.0-b2-nodocs.tar.xz a4d99d032ab74c9c5e76eddcecc4489134282245fffa7e079c5804b92b45f51d
dl https://github.com/sahlberg/libsmb2/archive/refs/tags/libsmb2-6.3.tar.gz libsmb2-6.3.tar.gz 5011003fd091513f897e1ebbb8e1a40af634386df7199716348b7f77569a2790
# pPlay reference at the pinned commit
if [[ ! -d "$repo/external/pplay-reference/.git" ]]; then
  git clone --recursive https://github.com/Cpasjuste/pplay "$repo/external/pplay-reference"
  git -C "$repo/external/pplay-reference" checkout --recurse-submodules 039954636c1f2ef20b5ec188226e7ed245cbb763
fi
[[ -f "$repo/external/pplay-reference/pscrap/tmdb.key" ]] || printf 'NO_TMDB_KEY' > "$repo/external/pplay-reference/pscrap/tmdb.key"
echo TOOLCHAIN_OK
ls "$tc/pacbrew/opt/pacbrew/ps4/openorbis/link.x" "$tc/llvm-12.0.1/bin/clang" "$tc/host-bin/create-fself" "$tc/host-bin/create-gp4" "$tc/host-bin/PkgTool.Core"
