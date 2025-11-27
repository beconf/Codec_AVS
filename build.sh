#!/bin/bash

### 编译脚本
### 直接运行即可，注意修改以下相关环境配置

############# 设置环境变量 ############# 

## NDK路径
NDK_PATH="$ANDROID_HOME/ndk/26.2.11394342"

## 支持的解码格式(https://developer.android.com/media/media3/exoplayer/supported-formats?hl=zh-cn#ffmpeg-library)
ENABLED_DECODERS=(ac3 eac3 dca mlp truehd)

## 编译平台架构
HOST_PLATFORM="linux-x86_64"

## 最小支持的Android版本
ANDROID_ABI=29

#########################################
#!/bin/bash

## 工程根目录
PROJECT_PATH="$(pwd)"

## ffmpeg模块路径
FFMPEG_MODULE_PATH="$(pwd)/media/libraries/decoder_ffmpeg/src/main"

## ffmpeg源码路径
FFMPEG_PATH="$(pwd)/FFmpeg"

## libyuv源码路径
LIBYUV_PATH="$(pwd)/libyuv"

## uavs3d源码路径
UAVS3D_PATH="$(pwd)/uavs3d"

## davs2源码路径
DAVS2_PATH="$(pwd)/davs2"

### 编译 libyuv
function build_libyuv()
{
    echo "###build module libyuv###"
    cd "${FFMPEG_MODULE_PATH}/jni"
    rm -rf "${FFMPEG_MODULE_PATH}/jni/libyuv"
    ln -s "$LIBYUV_PATH" libyuv
    ./build_yuv.sh "${FFMPEG_MODULE_PATH}" "${NDK_PATH}" "${ANDROID_ABI}"
    #cp ${FFMPEG_MODULE_PATH}/jni/libyuv/android-libs/arm64-v8a/*.so ${PROJECT_PATH}/out/arm64-v8a/
}

### 编译 uavs3d (AVS3解码库)
function build_uavs3d()
{
    echo "###build module uavs3d###"
    cd "${FFMPEG_MODULE_PATH}/jni"
    rm -rf "${FFMPEG_MODULE_PATH}/jni/uavs3d"
    ln -s "$UAVS3D_PATH" uavs3d
    ./build_uavs3d.sh "${FFMPEG_MODULE_PATH}" "${NDK_PATH}" "${ANDROID_ABI}"
    #cp ${FFMPEG_MODULE_PATH}/jni/uavs3d/android-libs/arm64-v8a/*.so ${PROJECT_PATH}/out/arm64-v8a/
}

### 编译 davs2 (AVS2解码库)
function build_davs2()
{
    echo "###build module davs2###"
    cd "${FFMPEG_MODULE_PATH}/jni"
    rm -rf "${FFMPEG_MODULE_PATH}/jni/davs2"
    ln -s "$DAVS2_PATH" davs2
    ./build_davs2.sh "${FFMPEG_MODULE_PATH}" "${NDK_PATH}" "${ANDROID_ABI}"
    #cp ${FFMPEG_MODULE_PATH}/jni/davs2/android-libs/arm64-v8a/*.so ${PROJECT_PATH}/out/arm64-v8a/
}

### 编译 ffmpeg
function build_ffmpeg()
{
    echo "###build module ffmpeg###"
    cd "${FFMPEG_MODULE_PATH}/jni"
    rm -rf "${FFMPEG_MODULE_PATH}/jni/ffmpeg"
    ln -s "$FFMPEG_PATH" ffmpeg
    ./build_ffmpeg_avs.sh "${FFMPEG_MODULE_PATH}" "${NDK_PATH}" "${HOST_PLATFORM}" "${ANDROID_ABI}" "${ENABLED_DECODERS[@]}"
    #cp ${FFMPEG_MODULE_PATH}/jni/ffmpeg/android-libs/arm64-v8a/*.so ${PROJECT_PATH}/out/arm64-v8a/
}

### 编译 lib-decoder-ffmpeg
function build_aar()
{
    echo "build module aar"
    cd "${PROJECT_PATH}/media"
    ./gradlew lib-common:assembleRelease
    cp "${PROJECT_PATH}/media/libraries/common/buildout/outputs/aar/lib-common-release.aar" "${PROJECT_PATH}/out"
    ./gradlew lib-container:assembleRelease
    cp "${PROJECT_PATH}/media/libraries/container/buildout/outputs/aar/lib-container-release.aar" "${PROJECT_PATH}/out"
    ./gradlew lib-datasource:assembleRelease
    cp "${PROJECT_PATH}/media/libraries/datasource/buildout/outputs/aar/lib-datasource-release.aar" "${PROJECT_PATH}/out"
    ./gradlew lib-decoder:assembleRelease
    cp "${PROJECT_PATH}/media/libraries/decoder/buildout/outputs/aar/lib-decoder-release.aar" "${PROJECT_PATH}/out"
    ./gradlew lib-exoplayer:assembleRelease
    cp "${PROJECT_PATH}/media/libraries/exoplayer/buildout/outputs/aar/lib-exoplayer-release.aar" "${PROJECT_PATH}/out"
    ./gradlew lib-extractor:assembleRelease
    cp "${PROJECT_PATH}/media/libraries/extractor/buildout/outputs/aar/lib-extractor-release.aar" "${PROJECT_PATH}/out"
    ./gradlew lib-ui:assembleRelease
    cp "${PROJECT_PATH}/media/libraries/ui/buildout/outputs/aar/lib-ui-release.aar" "${PROJECT_PATH}/out"

    ./gradlew lib-decoder-ffmpeg:assembleRelease
    cp "${PROJECT_PATH}/media/libraries/decoder_ffmpeg/buildout/outputs/aar/lib-decoder-ffmpeg-release.aar" "${PROJECT_PATH}/out"
}

### 编译 sdk
function build_sdk()
{
    echo "build module sdk"
    cp "${PROJECT_PATH}/media/libraries/decoder_ffmpeg/buildout/outputs/aar/lib-decoder-ffmpeg-release.aar" ${PROJECT_PATH}/MediaPlayerSDK/decoder_ffmpeg
    cd ${PROJECT_PATH}/MediaPlayerSDK
    ./gradlew clean  playersdk:assembleRelease -x test
    cp "${PROJECT_PATH}/MediaPlayerSDK/playersdk/build/outputs/aar/playersdk-release.aar" "${PROJECT_PATH}/out"
}

function clean()
{
    rm -rf "${FFMPEG_MODULE_PATH}/jni/ffmpeg"
    rm -rf "${PROJECT_PATH}/out"
}

if [ "$1" != "clean" ]; then
    #mkdir -p out/arm64-v8a
    mkdir -p out
fi

if [ "$1" = "clean" ]; then
    clean
elif [ "$1" = "libyuv" ]; then
    build_libyuv
elif [ "$1" = "uavs3d" ]; then
    build_uavs3d
elif [ "$1" = "davs2" ]; then
    build_davs2
elif [ "$1" = "ffmpeg" ]; then
    build_ffmpeg
elif [ "$1" = "aar" ]; then
    build_aar
elif [ "$1" = "sdk" ]; then
    build_sdk
else
    echo "build all modules"
    build_libyuv
    build_uavs3d
    build_davs2
    build_ffmpeg
    build_aar
    build_sdk
fi

