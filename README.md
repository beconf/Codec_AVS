# AVS2/AVS3 解码器说明

# FFmpeg

[版本信息] (https://github.com/FFmpeg/FFmpeg.git)
分支：origin/release/6.1

采用--disable-everything，仅添加AVS2，AVS3格式的支持，
其他格式仍然使用Exoplayer的方式，可以使用硬解。

# media

[版本信息] (https://github.com/androidx/media.git)
分支tag: 1.8.0

ffmpeg video patch:
https://github.com/androidx/media/pull/1591

# uavs3d

[版本信息] (https://github.com/uavs3/uavs3d.git)
分支: master
```
commit 1fd04917cff50fac72ae23e45f82ca6fd9130bd8 (grafted, HEAD -> master, origin/master, origin/HEAD)
Author: Rainbaby <rainbaby@outlook.jp>
Date:   Wed Feb 1 22:06:52 2023 +0800

    build: fix build on macOS with Apple Silicon

    Signed-off-by: Rainbaby <rainbaby@outlook.jp>
```

# davs2

[版本信息] (https://github.com/pkuvcl/davs2.git)
分支: master

```
commit b41cf117452e2d73d827f02d3e30aa20f1c721ac (HEAD -> master, origin/master, origin/HEAD)
Author: luofl <falei.luo@gmail.com>
Date:   Sat Sep 3 21:31:10 2022 +0800

    Add checking for `frame_rate_code`.
    
    Signed-off-by: luofl <falei.luo@gmail.com>
```

# libyuv
[版本信息] (git clone https://chromium.googlesource.com/libyuv/libyuv)
分支: main

```
commit 068c9f2f643ce59eeb3001d61374bf44a2abd825 (HEAD -> main, origin/main, origin/HEAD)
Author: Victor Hugo Vianna Silva <victorvianna@google.com>
Date:   Sat Nov 8 16:44:24 2025 +0000

    Upgrade linux bots from ubuntu 22.04 to 24.04

    Bug: 459541007
    Change-Id: I0ff7ecb4400f82ef7cff93ec98fe16b47ded062b
    Reviewed-on: https://chromium-review.googlesource.com/c/libyuv/libyuv/+/7132084
    Reviewed-by: Frank Barchard <fbarchard@chromium.org>
    Commit-Queue: Victor Vianna <victorvianna@google.com>
```
