#
# Copyright 2021 The Android Open Source Project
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

# LINT.IfChange
cmake_minimum_required(VERSION 3.21.0 FATAL_ERROR)
# LINT.ThenChange(../../../build.gradle)

# Enable C++11 features.
set(CMAKE_CXX_STANDARD 11)

project(libffmpegJNI C CXX)

set(ffmpeg_location "${CMAKE_CURRENT_SOURCE_DIR}/ffmpeg")
set(ffmpeg_binaries "${ffmpeg_location}/android-libs/${ANDROID_ABI}")

foreach(ffmpeg_lib avutil swresample avcodec swscale)
    set(ffmpeg_lib_filename lib${ffmpeg_lib}.so)
    set(ffmpeg_lib_file_path ${ffmpeg_binaries}/${ffmpeg_lib_filename})
    add_library(
            ${ffmpeg_lib}
            SHARED
            IMPORTED)
    set_target_properties(
            ${ffmpeg_lib} PROPERTIES
            IMPORTED_LOCATION
            ${ffmpeg_lib_file_path})
endforeach()


set(yuv_location "${CMAKE_CURRENT_SOURCE_DIR}/libyuv")
set(yuv_binaries "${yuv_location}/android-libs/${ANDROID_ABI}")

foreach(yuv_lib yuv)
    set(yuv_lib_filename lib${yuv_lib}.so)
    set(yuv_lib_file_path ${yuv_binaries}/${yuv_lib_filename})
    add_library(
            ${yuv_lib}
            SHARED
            IMPORTED)
    set_target_properties(
            ${yuv_lib} PROPERTIES
            IMPORTED_LOCATION
            ${yuv_lib_file_path})
endforeach()

set(uavs3d_location "${CMAKE_CURRENT_SOURCE_DIR}/uavs3d")
set(uavs3d_binaries "${uavs3d_location}/android-libs/${ANDROID_ABI}")

foreach(uavs3d_lib uavs3d)
    set(uavs3d_lib_filename lib${uavs3d_lib}.so)
    set(uavs3d_lib_file_path ${uavs3d_binaries}/${uavs3d_lib_filename})
    add_library(
            ${uavs3d_lib}
            SHARED
            IMPORTED)
    set_target_properties(
            ${uavs3d_lib} PROPERTIES
            IMPORTED_LOCATION
            ${uavs3d_lib_file_path})
endforeach()

set(davs2_location "${CMAKE_CURRENT_SOURCE_DIR}/davs2")
set(davs2_binaries "${davs2_location}/android-libs/${ANDROID_ABI}")

foreach(davs2_lib davs2)
    set(davs2_lib_filename lib${davs2_lib}.so)
    set(davs2_lib_file_path ${davs2_binaries}/${davs2_lib_filename})
    add_library(
            ${davs2_lib}
            SHARED
            IMPORTED)
    set_target_properties(
            ${davs2_lib} PROPERTIES
            IMPORTED_LOCATION
            ${davs2_lib_file_path})
endforeach()


include_directories(${ffmpeg_location})
include_directories("${yuv_location}/include")
include_directories("${uavs3d_location}/include")
include_directories("${davs2_location}/include")


find_library(android_log_lib log)

add_library(ffmpegJNI
            SHARED
            ffmpeg_jni.cc)

target_link_libraries(ffmpegJNI
                      PRIVATE android
                      PRIVATE swresample
                      PRIVATE avcodec
                      PRIVATE avutil
                      PRIVATE swscale
                      PRIVATE uavs3d
                      PRIVATE davs2
                      PRIVATE yuv
                      PRIVATE ${android_log_lib})

# Additional flags needed for "arm64-v8a" from NDK 23.1.7779620 and above.
# See https://github.com/google/ExoPlayer/issues/9933#issuecomment-1029775358.
if(ANDROID_ABI STREQUAL "arm64-v8a")
    target_link_options(ffmpegJNI PRIVATE "-Wl,-Bsymbolic")
endif()

# Enable 16 KB ELF alignment.
target_link_options(ffmpegJNI
                    PRIVATE "-Wl,-z,max-page-size=16384")
