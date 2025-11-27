#!/bin/bash
# Wrapper for pkg-config to handle uavs3d and davs2

# Handle version comparison in --exists check (e.g., "davs2 >= 1.6.0")
if [[ "$1" == "--exists" ]]; then
    pkg_query="$2"
    # Extract package name (before any version operators)
    pkg_name=$(echo "$pkg_query" | sed 's/ .*//')
    
    if [[ "$pkg_name" == "uavs3d" ]]; then
        exit 0
    elif [[ "$pkg_name" == "davs2" ]]; then
        exit 0
    fi
elif [[ "$1" == "--modversion" ]] && [[ "$2" == "uavs3d" ]]; then
    echo "1.1.41"
    exit 0
elif [[ "$1" == "--modversion" ]] && [[ "$2" == "davs2" ]]; then
    echo "1.6.0"
    exit 0
elif [[ "$1" == "--atleast-version" ]]; then
    # Handle --atleast-version=X.Y.Z package or --atleast-version X.Y.Z package
    if [[ "$2" == *"="* ]]; then
        version=$(echo "$2" | cut -d'=' -f2)
        pkg_name="$3"
    else
        version="$2"
        pkg_name="$3"
    fi
    
    if [[ "$pkg_name" == "uavs3d" ]] || [[ "$pkg_name" == "davs2" ]]; then
        # For simplicity, always return success if version is reasonable
        exit 0
    fi
elif [[ "$1" == "--cflags" ]] && [[ "$2" == "uavs3d" ]]; then
    echo "-I/home2/fangxm/workspace/Apps/Codec_AVS/media/libraries/decoder_ffmpeg/src/main/jni/uavs3d/include"
    exit 0
elif [[ "$1" == "--cflags" ]] && [[ "$2" == "davs2" ]]; then
    echo "-I/home2/fangxm/workspace/Apps/Codec_AVS/media/libraries/decoder_ffmpeg/src/main/jni/davs2/include"
    exit 0
elif [[ "$1" == "--libs" ]] && [[ "$2" == "uavs3d" ]]; then
    # Return the library path for the current ABI being built
    echo "-L${UAVS3D_LIB_DIR} -luavs3d"
    exit 0
elif [[ "$1" == "--libs" ]] && [[ "$2" == "davs2" ]]; then
    # Return the library path for the current ABI being built
    echo "-L${DAVS2_LIB_DIR} -ldavs2"
    exit 0
else
    # Fall back to real pkg-config if available
    if command -v pkg-config >/dev/null 2>&1; then
        exec pkg-config "$@"
    else
        exit 1
    fi
fi
