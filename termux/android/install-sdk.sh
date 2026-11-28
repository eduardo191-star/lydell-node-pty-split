#!/usr/bin/env bash
# Installs the Android SDK, NDK and CMake with sdkmanager.
#
# Everything comes from sdkmanager: cmdline-tools is the only piece downloaded
# by hand, because it is the thing that provides sdkmanager itself.
#
# Environment:
#   ANDROID_SDK_ROOT          where the SDK is installed (default ~/.android-sdk)
#   ANDROID_API_LEVEL         platform + NDK target API (default 24)
#   ANDROID_NDK_VERSION       NDK package version (default 27.2.12479018)
#   ANDROID_CMAKE_VERSION     cmake package version (default 3.22.1)
set -euo pipefail

SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/.android-sdk}"
API_LEVEL="${ANDROID_API_LEVEL:-24}"
NDK_VERSION="${ANDROID_NDK_VERSION:-27.2.12479018}"
CMAKE_VERSION="${ANDROID_CMAKE_VERSION:-3.22.1}"
CMDLINE_TOOLS_VERSION="13114758"

mkdir -p "$SDK_ROOT"

if ! command -v java >/dev/null; then
  echo "::error::sdkmanager needs a JDK on PATH (Java 17 or newer)"
  exit 1
fi

# sdkmanager ships only as part of cmdline-tools. The zip is architecture
# independent: it is Java plus a shell wrapper.
if [ ! -x "$SDK_ROOT/cmdline-tools/latest/bin/sdkmanager" ]; then
  archive="commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip"
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 --connect-timeout 15 --max-time 600 \
    -o "$tmp/$archive" "https://dl.google.com/android/repository/$archive"
  unzip -q "$tmp/$archive" -d "$tmp/unpacked"
  mkdir -p "$SDK_ROOT/cmdline-tools"
  rm -rf "$SDK_ROOT/cmdline-tools/latest"
  mv "$tmp/unpacked/cmdline-tools" "$SDK_ROOT/cmdline-tools/latest"
  rm -rf "$tmp"
fi

SDKMANAGER="$SDK_ROOT/cmdline-tools/latest/bin/sdkmanager"
export ANDROID_SDK_ROOT="$SDK_ROOT"
export ANDROID_HOME="$SDK_ROOT"

# Licenses are accepted from a file. Piping `yes` into sdkmanager trips
# `pipefail`, because sdkmanager exits before `yes` finishes writing (SIGPIPE).
license_dir="$SDK_ROOT/licenses"
mkdir -p "$license_dir"
for name in android-sdk-license android-sdk-preview-license android-googletv-license; do
  printf '\nd56f5187479451eabf01fb78af6dfcb131a6481e\n24333f8a63b6825ea9c5514f83c2829b004d1fee\n8933bad161af4178b1185d1a37fbf41ea5269c55\n' > "$license_dir/$name"
done
"$SDKMANAGER" --licenses --sdk_root="$SDK_ROOT" < /dev/null >/dev/null || true

# cmake and the platform tools packages are x86_64 host builds. This workflow
# runs on ubuntu-24.04 x86_64, so all of them can be installed natively.
packages=(
  "platform-tools"
  "platforms;android-$API_LEVEL"
  "ndk;$NDK_VERSION"
  "cmake;$CMAKE_VERSION"
)
"$SDKMANAGER" --sdk_root="$SDK_ROOT" --install "${packages[@]}"

{
  echo "ANDROID_SDK_ROOT=$SDK_ROOT"
  echo "ANDROID_HOME=$SDK_ROOT"
  echo "ANDROID_API_LEVEL=$API_LEVEL"
  echo "ANDROID_NDK_VERSION=$NDK_VERSION"
  echo "ANDROID_CMAKE_VERSION=$CMAKE_VERSION"
  echo "PATH=$SDK_ROOT/platform-tools:$SDK_ROOT/cmdline-tools/latest/bin:$PATH"
} >> "${GITHUB_ENV:?GITHUB_ENV is not set}"

echo "SDK installed in $SDK_ROOT (API $API_LEVEL, NDK $NDK_VERSION, CMake $CMAKE_VERSION)"
