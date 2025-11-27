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
# Build script for uavs3d (AVS3 decoder) library for Android
#
set -eu

FFMPEG_MODULE_PATH="$1"
echo "FFMPEG_MODULE_PATH is ${FFMPEG_MODULE_PATH}"
NDK_PATH="$2"
echo "NDK path is ${NDK_PATH}"
ANDROID_ABI="$3"
echo "ANDROID_ABI is ${ANDROID_ABI}"

# uavs3d repository URL
UAVS3D_GIT="https://github.com/uavs3/uavs3d.git"
UAVS3D_VERSION="master"  # or specific tag/commit

# ABI list - can be extended to support more architectures
ABI_LIST="arm64-v8a"
echo "ABI List is ${ABI_LIST}"

ANDROID_ABI_64BIT="$ANDROID_ABI"
if [[ "$ANDROID_ABI_64BIT" -lt 21 ]]
then
    echo "Using ANDROID_ABI 21 for 64-bit architectures"
    ANDROID_ABI_64BIT=21
fi

# Navigate to jni directory
cd "${FFMPEG_MODULE_PATH}/jni"

# Clone uavs3d if not exists
if [[ ! -d "uavs3d" ]]; then
    echo "Cloning uavs3d repository..."
    git clone --depth=1 "$UAVS3D_GIT" uavs3d || {
        echo "Failed to clone uavs3d repository"
        exit 1
    }
fi

cd uavs3d

# Patch CMakeLists.txt to remove pthread dependency for Android
echo "Patching uavs3d CMakeLists.txt for Android..."

# Find and patch all CMakeLists.txt files that reference pthread
find . -name "CMakeLists.txt" -type f | while read cmake_file; do
    if grep -q "pthread" "$cmake_file"; then
        echo "Patching $cmake_file..."
        # Remove pthread from target_link_libraries
        sed -i.bak 's/pthread//g' "$cmake_file"
        # Remove find_package(Threads)
        sed -i.bak 's/find_package(Threads.*//g' "$cmake_file"
        # Remove CMAKE_THREAD_LIBS_INIT
        sed -i.bak 's/\${CMAKE_THREAD_LIBS_INIT}//g' "$cmake_file"
    fi
done

# Build for each ABI
for abi in ${ABI_LIST}; do
    echo "Building uavs3d for ${abi}..."

    rm -rf "build-${abi}"
    mkdir "build-${abi}"
    cd "build-${abi}"
    
    # Configure CMake for Android
    # Note: Android doesn't use pthread library (threading is built into Bionic C library)
    cmake .. \
        -G "Unix Makefiles" \
        -DCMAKE_TOOLCHAIN_FILE=$NDK_PATH/build/cmake/android.toolchain.cmake \
        -DANDROID_ABI=${abi} \
        -DCMAKE_ANDROID_ARCH_ABI=${abi} \
        -DANDROID_NDK=${NDK_PATH} \
        -DANDROID_PLATFORM=${ANDROID_ABI_64BIT} \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=ON \
        -DCMAKE_ANDROID_STL_TYPE=c++_shared \
        -DCMAKE_SYSTEM_NAME=Android \
        -DCOMPILE_10BIT=0 \
        -DCMAKE_THREAD_LIBS_INIT="" \
        -DCMAKE_HAVE_THREADS_LIBRARY=1 \
        -DCMAKE_USE_PTHREADS_INIT=1 \
        -DTHREADS_PREFER_PTHREAD_FLAG=OFF
    
    # Build
    cmake --build . --config Release
    
    cd ..
done

# Copy built libraries to android-libs directory
for abi in ${ABI_LIST}; do
    mkdir -p "./android-libs/${abi}"

    # uavs3d typically builds libuavs3d.so or libuavs3decoder.so
    if [[ -f "build-${abi}/source/libuavs3d.so" ]]; then
        cp -v "build-${abi}/source/libuavs3d.so" "./android-libs/${abi}/libuavs3d.so"
        echo "libuavs3d.so was successfully copied to ./android-libs/${abi}/libuavs3d.so!"
    elif [[ -f "build-${abi}/source/libuavs3decoder.so" ]]; then
        cp -v "build-${abi}/source/libuavs3decoder.so" "./android-libs/${abi}/libuavs3decoder.so"
        echo "libuavs3decoder.so was successfully copied to ./android-libs/${abi}/libuavs3decoder.so!"
    else
        echo "Warning: Could not find uavs3d shared library in build-${abi}/"
        echo "Searching for library files..."
        find "build-${abi}" -name "*.so" -type f
        echo "Also checking for static libraries:"
        find "build-${abi}" -name "*.a" -type f
        exit 1
    fi
done

echo "uavs3d build completed successfully!"

