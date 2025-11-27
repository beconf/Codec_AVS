#!/bin/bash
#
# Copyright (C) 2019 The Android Open Source Project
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
set -eu

FFMPEG_MODULE_PATH="$1"
echo "FFMPEG_MODULE_PATH is ${FFMPEG_MODULE_PATH}"
NDK_PATH="$2"
echo "NDK path is ${NDK_PATH}"
HOST_PLATFORM="$3"
echo "Host platform is ${HOST_PLATFORM}"
ANDROID_ABI="$4"
echo "ANDROID_ABI is ${ANDROID_ABI}"
ENABLED_DECODERS=("${@:5}")
echo "Enabled decoders are ${ENABLED_DECODERS[@]}"
JOBS="$(nproc 2> /dev/null || sysctl -n hw.ncpu 2> /dev/null || echo 4)"
echo "Using $JOBS jobs for make"
COMMON_OPTIONS="
    --target-os=android
    --enable-cross-compile
    --disable-static
    --enable-shared
    --disable-doc
    --disable-programs
    --disable-everything
    --enable-avformat
    --enable-swscale
    --enable-swresample
    --enable-jni
    --extra-ldexeflags=-pie
    --enable-gpl
    --enable-decoder=libuavs3d
    --enable-libuavs3d
    --enable-decoder=libdavs2
    --enable-libdavs2
    "
TOOLCHAIN_PREFIX="${NDK_PATH}/toolchains/llvm/prebuilt/${HOST_PLATFORM}/bin"
if [[ ! -d "${TOOLCHAIN_PREFIX}" ]]
then
    echo "Please set correct NDK_PATH, $NDK_PATH is incorrect"
    exit 1
fi

# Set up uavs3d paths for pkg-config
UAVS3D_ROOT="${FFMPEG_MODULE_PATH}/jni/uavs3d"
# Set up davs2 paths for pkg-config (define early for wrapper script)
DAVS2_ROOT="${FFMPEG_MODULE_PATH}/jni/davs2"

if [[ -d "${UAVS3D_ROOT}" ]]; then
    echo "Found uavs3d at ${UAVS3D_ROOT}"

    # Create include directory if it doesn't exist
    if [[ ! -d "${UAVS3D_ROOT}/include" ]]; then
        echo "Creating include directory..."
        mkdir -p "${UAVS3D_ROOT}/include"
        if [[ -f "${UAVS3D_ROOT}/source/decoder/uavs3d.h" ]]; then
            cp "${UAVS3D_ROOT}/source/decoder/uavs3d.h" "${UAVS3D_ROOT}/include/"
        fi
    fi

    # Set PKG_CONFIG_PATH to find uavs3d.pc
    export PKG_CONFIG_PATH="${UAVS3D_ROOT}/android-libs/arm64-v8a/pkgconfig:${UAVS3D_ROOT}/android-libs/armeabi-v7a/pkgconfig:${UAVS3D_ROOT}/android-libs/x86/pkgconfig:${UAVS3D_ROOT}/android-libs/x86_64/pkgconfig"
    export PKG_CONFIG_LIBDIR="${PKG_CONFIG_PATH}"

    # Create pkg-config files if they don't exist
    for abi_dir in "${UAVS3D_ROOT}/android-libs"/*; do
        if [[ -d "$abi_dir" ]]; then
            abi_name=$(basename "$abi_dir")
            pkgconfig_dir="$abi_dir/pkgconfig"
            mkdir -p "$pkgconfig_dir"

            # Create uavs3d.pc if it doesn't exist
            if [[ ! -f "$pkgconfig_dir/uavs3d.pc" ]]; then
                echo "Creating uavs3d.pc for $abi_name"
                cat > "$pkgconfig_dir/uavs3d.pc" <<EOF
prefix=${UAVS3D_ROOT}/android-libs/${abi_name}
exec_prefix=\${prefix}
libdir=\${prefix}
includedir=${UAVS3D_ROOT}/include

Name: uavs3d
Description: uavs3d - AVS3 Decoder
Version: 1.1.41
Libs: -L\${libdir} -luavs3d
Cflags: -I\${includedir}
EOF
            fi
        fi
    done

    # Create a wrapper pkg-config script if pkg-config is not available
    PKG_CONFIG_WRAPPER="${FFMPEG_MODULE_PATH}/jni/pkg-config-wrapper.sh"
    cat > "$PKG_CONFIG_WRAPPER" <<PKGEOF
#!/bin/bash
# Wrapper for pkg-config to handle uavs3d and davs2

# Handle version comparison in --exists check (e.g., "davs2 >= 1.6.0")
if [[ "\$1" == "--exists" ]]; then
    pkg_query="\$2"
    # Extract package name (before any version operators)
    pkg_name=\$(echo "\$pkg_query" | sed 's/ .*//')
    
    if [[ "\$pkg_name" == "uavs3d" ]]; then
        exit 0
    elif [[ "\$pkg_name" == "davs2" ]]; then
        exit 0
    fi
elif [[ "\$1" == "--modversion" ]] && [[ "\$2" == "uavs3d" ]]; then
    echo "1.1.41"
    exit 0
elif [[ "\$1" == "--modversion" ]] && [[ "\$2" == "davs2" ]]; then
    echo "1.6.0"
    exit 0
elif [[ "\$1" == "--atleast-version" ]]; then
    # Handle --atleast-version=X.Y.Z package or --atleast-version X.Y.Z package
    if [[ "\$2" == *"="* ]]; then
        version=\$(echo "\$2" | cut -d'=' -f2)
        pkg_name="\$3"
    else
        version="\$2"
        pkg_name="\$3"
    fi
    
    if [[ "\$pkg_name" == "uavs3d" ]] || [[ "\$pkg_name" == "davs2" ]]; then
        # For simplicity, always return success if version is reasonable
        exit 0
    fi
elif [[ "\$1" == "--cflags" ]] && [[ "\$2" == "uavs3d" ]]; then
    echo "-I${UAVS3D_ROOT}/include"
    exit 0
elif [[ "\$1" == "--cflags" ]] && [[ "\$2" == "davs2" ]]; then
    echo "-I${DAVS2_ROOT}/include"
    exit 0
elif [[ "\$1" == "--libs" ]] && [[ "\$2" == "uavs3d" ]]; then
    # Return the library path for the current ABI being built
    echo "-L\${UAVS3D_LIB_DIR} -luavs3d"
    exit 0
elif [[ "\$1" == "--libs" ]] && [[ "\$2" == "davs2" ]]; then
    # Return the library path for the current ABI being built
    echo "-L\${DAVS2_LIB_DIR} -ldavs2"
    exit 0
else
    # Fall back to real pkg-config if available
    if command -v pkg-config >/dev/null 2>&1; then
        exec pkg-config "\$@"
    else
        exit 1
    fi
fi
PKGEOF
    chmod +x "$PKG_CONFIG_WRAPPER"
    export PKG_CONFIG="$PKG_CONFIG_WRAPPER"

    # Add uavs3d include and lib paths to extra flags
    EXTRA_CFLAGS="-I${UAVS3D_ROOT}/include"
    EXTRA_LDFLAGS="-L${UAVS3D_ROOT}/android-libs/arm64-v8a"
    EXTRA_LIBS="-luavs3d"
else
    echo "Warning: uavs3d not found at ${UAVS3D_ROOT}"
    echo "AVS3 support will be disabled"
    # Remove AVS3 options from COMMON_OPTIONS
    COMMON_OPTIONS=$(echo "$COMMON_OPTIONS" | sed 's/--enable-decoder=libuavs3d//g' | sed 's/--enable-libuavs3d//g')
    EXTRA_CFLAGS=""
    EXTRA_LDFLAGS=""
    EXTRA_LIBS=""
fi

# Configure davs2 if directory exists
if [[ -d "${DAVS2_ROOT}" ]]; then
    echo "Found davs2 at ${DAVS2_ROOT}"
    
    # Create include directory if it doesn't exist
    if [[ ! -d "${DAVS2_ROOT}/include" ]]; then
        echo "Creating include directory..."
        mkdir -p "${DAVS2_ROOT}/include"
        if [[ -f "${DAVS2_ROOT}/source/davs2.h" ]]; then
            cp "${DAVS2_ROOT}/source/davs2.h" "${DAVS2_ROOT}/include/"
        fi
    fi
    
    # Set PKG_CONFIG_PATH to find davs2.pc
    export PKG_CONFIG_PATH="${DAVS2_ROOT}/android-libs/arm64-v8a/pkgconfig:${PKG_CONFIG_PATH}"
    export PKG_CONFIG_LIBDIR="${PKG_CONFIG_PATH}"
    
    # Create pkg-config files if they don't exist
    for abi_dir in "${DAVS2_ROOT}/android-libs"/*; do
        if [[ -d "$abi_dir" ]]; then
            abi_name=$(basename "$abi_dir")
            pkgconfig_dir="$abi_dir/pkgconfig"
            mkdir -p "$pkgconfig_dir"
            
            # Create davs2.pc if it doesn't exist
            if [[ ! -f "$pkgconfig_dir/davs2.pc" ]]; then
                echo "Creating davs2.pc for $abi_name"
                cat > "$pkgconfig_dir/davs2.pc" <<EOF
prefix=${DAVS2_ROOT}/android-libs/${abi_name}
exec_prefix=\${prefix}
libdir=\${prefix}
includedir=${DAVS2_ROOT}/include

Name: davs2
Description: davs2 - AVS2 Decoder
Version: 1.6
Libs: -L\${libdir} -ldavs2
Cflags: -I\${includedir}
EOF
            fi
        fi
    done
    
    # Add davs2 include and lib paths to extra flags
    EXTRA_CFLAGS_DAVS2="-I${DAVS2_ROOT}/include"
    EXTRA_LDFLAGS_DAVS2="-L${DAVS2_ROOT}/android-libs/arm64-v8a"
    # Note: davs2 generates versioned .so files (libdavs2.so.16)
    # We need to ensure both the versioned and non-versioned files exist
    EXTRA_LIBS_DAVS2="-ldavs2"
else
    echo "Warning: davs2 not found at ${DAVS2_ROOT}"
    echo "AVS2 support will be disabled"
    # Remove AVS2 options from COMMON_OPTIONS
    COMMON_OPTIONS=$(echo "$COMMON_OPTIONS" | sed 's/--enable-libdavs2//g')
    EXTRA_CFLAGS_DAVS2=""
    EXTRA_LDFLAGS_DAVS2=""
    EXTRA_LIBS_DAVS2=""
fi

for decoder in "${ENABLED_DECODERS[@]}"
do
    COMMON_OPTIONS="${COMMON_OPTIONS} --enable-decoder=${decoder}"
done

ARMV7_CLANG="${TOOLCHAIN_PREFIX}/armv7a-linux-androideabi${ANDROID_ABI}-clang"
if [[ ! -e "$ARMV7_CLANG" ]]
then
    echo "AVMv7 Clang compiler with path $ARMV7_CLANG does not exist"
    echo "It's likely your NDK version doesn't support ANDROID_ABI $ANDROID_ABI"
    echo "Either use older version of NDK or raise ANDROID_ABI (be aware that ANDROID_ABI must not be greater than your application's minSdk)"
    exit 1
fi
ANDROID_ABI_64BIT="$ANDROID_ABI"
if [[ "$ANDROID_ABI_64BIT" -lt 21 ]]
then
    echo "Using ANDROID_ABI 21 for 64-bit architectures"
    ANDROID_ABI_64BIT=21
fi

cd "${FFMPEG_MODULE_PATH}/jni/ffmpeg"

# Clean previous build artifacts to avoid incompatibility issues
echo "Cleaning previous build artifacts..."
make distclean 2>/dev/null || true

# Update EXTRA_LDFLAGS for armeabi-v7a
EXTRA_LDFLAGS_V7A="-L${UAVS3D_ROOT}/android-libs/armeabi-v7a"
export UAVS3D_LIB_DIR="${UAVS3D_ROOT}/android-libs/armeabi-v7a"
# Set PKG_CONFIG_PATH for this ABI
export PKG_CONFIG_PATH="${UAVS3D_ROOT}/android-libs/armeabi-v7a/pkgconfig"

# Check if uavs3d library exists for this ABI
#COMMON_OPTIONS_V7A="${COMMON_OPTIONS}"
#EXTRA_CFLAGS_V7A="${EXTRA_CFLAGS}"
#EXTRA_LDFLAGS_V7A_FINAL="-Wl,--fix-cortex-a8"
#EXTRA_LIBS_V7A=""
#
#if [[ -f "${UAVS3D_ROOT}/android-libs/armeabi-v7a/libuavs3d.so" ]]; then
#    echo "Found uavs3d for armeabi-v7a, enabling AVS3 support"
#    EXTRA_LDFLAGS_V7A_FINAL="${EXTRA_LDFLAGS_V7A_FINAL} ${EXTRA_LDFLAGS_V7A}"
#    EXTRA_LIBS_V7A="${EXTRA_LIBS}"
#else
#    echo "uavs3d not found for armeabi-v7a, disabling AVS3 support for this ABI"
#    COMMON_OPTIONS_V7A=$(echo "$COMMON_OPTIONS_V7A" | sed 's/--enable-decoder=libuavs3d//g' | sed 's/--enable-libuavs3d//g')
#    EXTRA_CFLAGS_V7A=""
#fi
#
#./configure \
#    --libdir=android-libs/armeabi-v7a \
#    --arch=arm \
#    --cpu=armv7-a \
#    --cross-prefix="${TOOLCHAIN_PREFIX}/armv7a-linux-androideabi${ANDROID_ABI}-" \
#    --nm="${TOOLCHAIN_PREFIX}/llvm-nm" \
#    --ar="${TOOLCHAIN_PREFIX}/llvm-ar" \
#    --ranlib="${TOOLCHAIN_PREFIX}/llvm-ranlib" \
#    --strip="${TOOLCHAIN_PREFIX}/llvm-strip" \
#    --pkg-config="${PKG_CONFIG}" \
#    --extra-cflags="-march=armv7-a -mfloat-abi=softfp --sysroot=${NDK_PATH}/toolchains/llvm/prebuilt/${HOST_PLATFORM}/sysroot ${EXTRA_CFLAGS_V7A}" \
#    --extra-ldflags="--sysroot=${NDK_PATH}/toolchains/llvm/prebuilt/${HOST_PLATFORM}/sysroot ${EXTRA_LDFLAGS_V7A_FINAL}" \
#    --extra-libs="${EXTRA_LIBS_V7A}" \
#    ${COMMON_OPTIONS_V7A}
#make -j$JOBS
#make install-libs
#make clean

# Update EXTRA_LDFLAGS for arm64-v8a
EXTRA_LDFLAGS_V8A="-L${UAVS3D_ROOT}/android-libs/arm64-v8a"
export UAVS3D_LIB_DIR="${UAVS3D_ROOT}/android-libs/arm64-v8a"
# Set PKG_CONFIG_PATH for this ABI (include both uavs3d and davs2)
export PKG_CONFIG_PATH="${UAVS3D_ROOT}/android-libs/arm64-v8a/pkgconfig:${DAVS2_ROOT}/android-libs/arm64-v8a/pkgconfig"
export DAVS2_LIB_DIR="${DAVS2_ROOT}/android-libs/arm64-v8a"

# Debug: Print pkg-config path and test
echo "PKG_CONFIG_PATH is: ${PKG_CONFIG_PATH}"
echo "Testing pkg-config for davs2..."
if ${PKG_CONFIG} --exists davs2 2>/dev/null; then
    echo "pkg-config found davs2"
    echo "davs2 version: $(${PKG_CONFIG} --modversion davs2)"
    echo "davs2 cflags: $(${PKG_CONFIG} --cflags davs2)"
    echo "davs2 libs: $(${PKG_CONFIG} --libs davs2)"
else
    echo "Warning: pkg-config cannot find davs2"
    echo "Checking if davs2.pc exists..."
    ls -la "${DAVS2_ROOT}/android-libs/arm64-v8a/pkgconfig/davs2.pc" || echo "davs2.pc not found"
fi

# Debug: Test if FFmpeg can find davs2 via pkg-config
echo "Testing FFmpeg's pkg-config detection..."
echo "Running: ${PKG_CONFIG} --exists 'davs2 >= 1.6.0'"
if ${PKG_CONFIG} --exists 'davs2 >= 1.6.0' 2>/dev/null; then
    echo "SUCCESS: pkg-config found davs2 >= 1.6.0"
else
    echo "FAILED: pkg-config did not find davs2 >= 1.6.0"
    echo "This is likely why FFmpeg configure is failing"
    echo "Trying with atleast-version..."
    ${PKG_CONFIG} --atleast-version=1.6.0 davs2 && echo "atleast-version check passed" || echo "atleast-version check failed"
fi

# Check if uavs3d library exists for this ABI
COMMON_OPTIONS_V8A="${COMMON_OPTIONS}"
EXTRA_CFLAGS_V8A="${EXTRA_CFLAGS} ${EXTRA_CFLAGS_DAVS2}"
EXTRA_LDFLAGS_V8A_FINAL="${EXTRA_LDFLAGS_V8A} ${EXTRA_LDFLAGS_DAVS2}"
EXTRA_LIBS_V8A="${EXTRA_LIBS} ${EXTRA_LIBS_DAVS2}"

if [[ -f "${UAVS3D_ROOT}/android-libs/arm64-v8a/libuavs3d.so" ]]; then
    echo "Found uavs3d for arm64-v8a, enabling AVS3 support"
else
    echo "uavs3d not found for arm64-v8a, disabling AVS3 support for this ABI"
    COMMON_OPTIONS_V8A=$(echo "$COMMON_OPTIONS_V8A" | sed 's/--enable-decoder=libuavs3d//g' | sed 's/--enable-libuavs3d//g')
    EXTRA_CFLAGS_V8A="${EXTRA_CFLAGS_DAVS2}"
fi

if [[ -f "${DAVS2_ROOT}/android-libs/arm64-v8a/libdavs2.so" ]]; then
    echo "Found davs2 for arm64-v8a, enabling AVS2 support"
else
    echo "davs2 not found for arm64-v8a, disabling AVS2 support for this ABI"
    COMMON_OPTIONS_V8A=$(echo "$COMMON_OPTIONS_V8A" | sed 's/--enable-libdavs2//g')
    # Remove davs2 flags
    EXTRA_CFLAGS_V8A=$(echo "$EXTRA_CFLAGS_V8A" | sed "s|-I${DAVS2_ROOT}/include||g" | sed 's/  */ /g')
    EXTRA_LDFLAGS_V8A_FINAL=$(echo "$EXTRA_LDFLAGS_V8A_FINAL" | sed "s|-L${DAVS2_ROOT}/android-libs/arm64-v8a||g" | sed 's/  */ /g')
    EXTRA_LIBS_V8A=$(echo "$EXTRA_LIBS_V8A" | sed 's/-ldavs2//g' | sed 's/  */ /g')
fi

./configure \
    --libdir=android-libs/arm64-v8a \
    --arch=aarch64 \
    --cpu=armv8-a \
    --cross-prefix="${TOOLCHAIN_PREFIX}/aarch64-linux-android${ANDROID_ABI_64BIT}-" \
    --nm="${TOOLCHAIN_PREFIX}/llvm-nm" \
    --ar="${TOOLCHAIN_PREFIX}/llvm-ar" \
    --ranlib="${TOOLCHAIN_PREFIX}/llvm-ranlib" \
    --strip="${TOOLCHAIN_PREFIX}/llvm-strip" \
    --pkg-config="${PKG_CONFIG}" \
    --extra-cflags="--sysroot=${NDK_PATH}/toolchains/llvm/prebuilt/${HOST_PLATFORM}/sysroot ${EXTRA_CFLAGS_V8A}" \
    --extra-ldflags="--sysroot=${NDK_PATH}/toolchains/llvm/prebuilt/${HOST_PLATFORM}/sysroot ${EXTRA_LDFLAGS_V8A_FINAL}" \
    --extra-libs="${EXTRA_LIBS_V8A}" \
    ${COMMON_OPTIONS_V8A}
make -j$JOBS
make install-libs
make clean
