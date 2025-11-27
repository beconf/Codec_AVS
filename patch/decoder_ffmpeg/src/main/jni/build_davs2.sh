#!/bin/bash
#
# Copyright (C) 2024 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# Build script for davs2 (AVS2 decoder) library for Android
#
set -eu

FFMPEG_MODULE_PATH="$1"
echo "FFMPEG_MODULE_PATH is ${FFMPEG_MODULE_PATH}"
NDK_PATH="$2"
echo "NDK path is ${NDK_PATH}"
ANDROID_ABI="$3"
echo "ANDROID_ABI is ${ANDROID_ABI}"

# Validate inputs
if [[ -z "$FFMPEG_MODULE_PATH" || -z "$NDK_PATH" || -z "$ANDROID_ABI" ]]; then
    echo "Error: Missing required parameters"
    echo "Usage: $0 <ffmpeg_module_path> <ndk_path> <android_abi>"
    exit 1
fi

# DAVS2 source path
DAVS2_SRC_PATH="${FFMPEG_MODULE_PATH}/jni/davs2"
echo "DAVS2 source path is ${DAVS2_SRC_PATH}"

# ABI list - can be extended to support more architectures
ABI_LIST="arm64-v8a"
echo "ABI List is ${ABI_LIST}"

# Minimum API level for 64-bit architectures
MIN_API_64BIT=21

ANDROID_ABI_64BIT="$ANDROID_ABI"
if [[ "$ANDROID_ABI_64BIT" -lt $MIN_API_64BIT ]]
then
    echo "Using ANDROID_ABI $MIN_API_64BIT for 64-bit architectures"
    ANDROID_ABI_64BIT=$MIN_API_64BIT
fi

# Navigate to jni directory
cd "${FFMPEG_MODULE_PATH}/jni"

# Check if davs2 source exists
if [[ ! -d "${DAVS2_SRC_PATH}" ]]; then
    echo "Error: DAVS2 source directory not found at ${DAVS2_SRC_PATH}"
    echo "Please make sure DAVS2 source is available at the expected location"
    exit 1
fi

# Go to DAVS2 source directory
cd davs2

# Clean up any previous builds
make clean 2>/dev/null || true

# Build for each ABI
for abi in ${ABI_LIST}; do
    echo "Building davs2 for ${abi}..."
    
    # Set cross-compilation parameters based on ABI
    if [[ "$abi" == "arm64-v8a" ]]; then
        CROSS_PREFIX="${NDK_PATH}/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android${ANDROID_ABI_64BIT}-"
        HOST=aarch64-linux-android
        ARCH=arm64
    elif [[ "$abi" == "armeabi-v7a" ]]; then
        CROSS_PREFIX="${NDK_PATH}/toolchains/llvm/prebuilt/linux-x86_64/bin/armv7a-linux-androideabi${ANDROID_ABI}-"
        HOST=arm-linux-androideabi
        ARCH=arm
    else
        echo "Unsupported ABI: ${abi}"
        exit 1
    fi
    
    # Verify that the cross-compiler exists
    if [[ ! -x "${CROSS_PREFIX}clang" ]]; then
        echo "Error: Cross-compiler not found at ${CROSS_PREFIX}clang"
        echo "Please check your NDK installation"
        exit 1
    fi
    
    # Set environment variables for cross-compilation
    export CC="${CROSS_PREFIX}clang"
    export CXX="${CROSS_PREFIX}clang++"
    export AR="${NDK_PATH}/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ar"
    export RANLIB="${NDK_PATH}/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ranlib"
    export STRIP="${NDK_PATH}/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
    
    # Verify that required tools exist
    if [[ ! -x "$AR" || ! -x "$RANLIB" || ! -x "$STRIP" ]]; then
        echo "Error: Required build tools not found in NDK"
        echo "Please check your NDK installation"
        exit 1
    fi
    
    # Configure DAVS2 for Android
    echo "Running configure script..."
    # Change to the build directory to run configure
    cd build/linux
    # Run configure with STRINGS variable
    # Disable asm for Android as aarch64 assembly code is not available in davs2 source
    ./configure \
        --prefix="${DAVS2_SRC_PATH}/build-${abi}" \
        --cross-prefix="${CROSS_PREFIX}" \
        --sysroot="${NDK_PATH}/toolchains/llvm/prebuilt/linux-x86_64/sysroot" \
        --host="${HOST}" \
        --enable-shared \
        --disable-static \
        --disable-cli \
        --disable-asm \
        --extra-cflags="-fPIC -DANDROID" \
        --extra-ldflags="-fPIC"
    
    # Check if configure succeeded
    if [[ $? -ne 0 ]]; then
        echo "Error: Configure failed for ${abi}"
        exit 1
    fi
    
    # Build and install
    echo "Building with make..."
    make -j$(nproc 2> /dev/null || sysctl -n hw.ncpu 2> /dev/null || echo 4)
    
    # Check if build succeeded
    if [[ $? -ne 0 ]]; then
        echo "Error: Build failed for ${abi}"
        exit 1
    fi
    
    make install
    
    # Check if install succeeded
    if [[ $? -ne 0 ]]; then
        echo "Error: Install failed for ${abi}"
        exit 1
    fi
    
    # Clean up for next build
    make clean
    
    # Change back to the source directory
    cd ../..
    
    # Create output directory in davs2 source tree (similar to uavs3d)
    OUTPUT_DIR="./android-libs/${abi}"
    mkdir -p "${OUTPUT_DIR}"
    
    # Copy the built library
    # First try to find the versioned library file
    LIB_FILE=""
    echo "Searching for davs2 library files in build-${abi}/..."
    find "build-${abi}" -name "libdavs2.so*" -type f -o -type l
    
    # Find the actual library file (not symlink)
    if [[ -f "build-${abi}/lib/libdavs2.so" ]]; then
        LIB_FILE="build-${abi}/lib/libdavs2.so"
    elif [[ -f "build-${abi}/libdavs2.so" ]]; then
        LIB_FILE="build-${abi}/libdavs2.so"
    else
        # Try to find any versioned library file (actual file, not symlink)
        LIB_FILE=$(find "build-${abi}" -name "libdavs2.so*" -type f | head -n 1)
    fi
    
    if [[ -n "$LIB_FILE" && -f "$LIB_FILE" ]]; then
        # Get the base name to check if it has version suffix
        LIB_BASENAME=$(basename "$LIB_FILE")
        echo "Found library: $LIB_FILE (basename: $LIB_BASENAME)"
        
        # Copy the library file and rename to libdavs2.so (without version)
        cp -v "$LIB_FILE" "${OUTPUT_DIR}/libdavs2.so"
        echo "libdavs2.so was successfully copied to ${OUTPUT_DIR}/libdavs2.so!"
        
        # If the original file had a version suffix, also copy it with the suffix
        # This ensures compatibility if FFmpeg links against the versioned name
        if [[ "$LIB_BASENAME" != "libdavs2.so" ]]; then
            cp -v "$LIB_FILE" "${OUTPUT_DIR}/${LIB_BASENAME}"
            echo "Also copied versioned library: ${OUTPUT_DIR}/${LIB_BASENAME}"
            # Create symlink from versioned to non-versioned
            cd "${OUTPUT_DIR}"
            ln -sf "${LIB_BASENAME}" "libdavs2.so"
            cd - > /dev/null
        fi
    else
        echo "Warning: Could not find davs2 shared library in build-${abi}/"
        echo "Searching for library files..."
        find "build-${abi}" -name "*.so" -type f
        echo "Also checking for static libraries:"
        find "build-${abi}" -name "*.a" -type f
        exit 1
    fi
    
    # Copy headers
    HEADER_DIR="${OUTPUT_DIR}/include"
    mkdir -p "${HEADER_DIR}"
    if [[ -d "source" ]]; then
        # Copy header files from source directory
        cp -v source/*.h "${HEADER_DIR}/" 2>/dev/null || true
        # Also copy headers from subdirectories that are needed
        if [[ -f "build-${abi}/davs2_config.h" ]]; then
            cp -v "build-${abi}/davs2_config.h" "${HEADER_DIR}/"
        fi
    fi
    
    # Create pkg-config file
    PKG_CONFIG_DIR="${OUTPUT_DIR}/pkgconfig"
    mkdir -p "${PKG_CONFIG_DIR}"
    # Extract version from davs2_config.h if available, otherwise use default
    VERSION="1.6"
    if [[ -f "build-${abi}/davs2_config.h" ]]; then
        VERSION=$(grep "POINTVER" "build-${abi}/davs2_config.h" | sed -e 's/.* "//; s/".*//')
        if [[ -z "$VERSION" ]]; then
            VERSION="1.6"
        fi
    fi
    cat > "${PKG_CONFIG_DIR}/davs2.pc" <<EOF
prefix=\${pcfiledir}/../..
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib
includedir=\${prefix}/include

Name: davs2
Description: davs2 - AVS2 Decoder
Version: ${VERSION}
Libs: -L\${libdir} -ldavs2
Cflags: -I\${includedir}
EOF

    echo "Build for ${abi} completed successfully!"
done

echo "davs2 build completed successfully!"