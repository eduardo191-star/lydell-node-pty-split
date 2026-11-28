# Android/Bionic build of node-pty's Unix backend.
#
# Desktop builds keep using `node-gyp rebuild` (binding.gyp). Android has no
# node-gyp toolchain, so the addon is cross-compiled with the NDK's clang
# through its CMake toolchain file, the same way Android apps build JNI code.
#
#   cmake -S . -B build-android \
#     -DCMAKE_TOOLCHAIN_FILE=$NDK/build/cmake/android.toolchain.cmake \
#     -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-24 \
#     -DANDROID_ALLOW_UNDEFINED_SYMBOLS=ON \
#     -DNODE_ADDON_INCLUDE_DIR=... -DNODE_API_INCLUDE_DIR=...
#
# Bionic details, all real differences from glibc:
#   - openpty()/forkpty() are declared in <pty.h> and live in libc (API 23+),
#     so there is no -lutil to link.
#   - pthread is part of libc, so no -pthread is needed either.
#   - the macOS spawn-helper is absent; Android uses forkpty(3) directly.

cmake_minimum_required(VERSION 3.20)
project(node_pty_addon CXX)

if(NOT ANDROID)
  message(FATAL_ERROR "CMakeLists.txt is the Android build. Use `node-gyp rebuild` for desktop targets.")
endif()

if(NOT NODE_ADDON_INCLUDE_DIR OR NOT NODE_API_INCLUDE_DIR)
  message(
    FATAL_ERROR
      "Set NODE_ADDON_INCLUDE_DIR (node-addon-api) and NODE_API_INCLUDE_DIR (node-api-headers/include).")
endif()

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

# The Unix backend only; src/win/* is ConPTY and has no meaning on Android.
add_library(pty MODULE src/unix/pty.cc)

target_include_directories(pty PRIVATE
    ${NODE_ADDON_INCLUDE_DIR}
    ${NODE_API_INCLUDE_DIR})

target_compile_definitions(pty PRIVATE NAPI_DISABLE_CPP_EXCEPTIONS)
target_compile_options(pty PRIVATE -O2 -fstack-protector-strong -Wall)

# An N-API addon must keep napi_* undefined: the host runtime exports them.
# The NDK toolchain links with -z defs by default, so the build passes
# ANDROID_ALLOW_UNDEFINED_SYMBOLS=ON, the variable the toolchain file honours.
if(NOT ANDROID_ALLOW_UNDEFINED_SYMBOLS)
  message(
    FATAL_ERROR
      "Configure with -DANDROID_ALLOW_UNDEFINED_SYMBOLS=ON: an N-API addon must keep napi_* undefined.")
endif()

set_target_properties(pty PROPERTIES
    PREFIX ""
    OUTPUT_NAME "pty"
    SUFFIX ".node")
