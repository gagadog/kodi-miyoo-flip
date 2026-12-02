# 硬件解码（RKMPP + DRM PRIME）实现说明

## 结论

Kodi 19.4 不用升级到 21/22 也能硬解：把包里的 FFmpeg 4.4 换成带 RKMPP 的
分支，Kodi 自带的 DRM PRIME 解码器就会自动选 `h264_rkmpp` / `hevc_rkmpp`。

实测日志：

```
VideoPlayer::OpenFile: /mnt/SDCARD/Video/xxx.mp4
CDVDVideoCodecDRMPRIME::Open - using decoder h264 (rkmpp)
CDVDVideoCodecDRMPRIME::Open - using decoder hevc (rkmpp)
```

1080p H.264 / HEVC 都能放，Kodi 进程 CPU 约 20%（软解同片源基本吃满核）。

## 链路

```
MP4/MKV -> ffmpeg h264_rkmpp/hevc_rkmpp -> AV_PIX_FMT_DRM_PRIME
        -> Kodi DVDVideoCodecDRMPRIME
        -> RendererDRMPRIMEGLES（EGL dmabuf import 到 Mali）
        -> /dev/dri/card0
```

设备上对应节点/库（原版固件自带）：

```
/dev/mpp_service
/dev/rga
/usr/lib/librockchip_mpp.so.1
/usr/lib/librga.so.2
```

## 为什么是 ffmpeg 4.4

- Kodi 19.4 链接的是 FFmpeg 4.4（libavcodec.so.58）
- 上游 `nyanmisaka/ffmpeg-rockchip` 只有 6.x/7.x/8.x，ABI 对不上
- `jjm2473/ffmpeg-rk` 的 **4.4 分支**同样 ABI 58，但带 `rkmppdec`
  （`hw_configs = { HW_CONFIG_INTERNAL(DRM_PRIME), HW_CONFIG_INTERNAL(YUV420P) }`），
  正好满足 Kodi `CDVDVideoCodecDRMPRIME::FindDecoder()` 的筛选条件

所以只需要替换 `App/Kodi/lib/libav*`，Kodi 本体不用重编。

## 构建

```bash
# 1) 下载源码（4.4 分支）
curl -L -o /home/wang/ffmpeg-rk-4.4.tar.gz \
  https://codeload.github.com/jjm2473/ffmpeg-rk/tar.gz/refs/heads/4.4

# 2) 交叉编译（脚本里已带 sysroot / pkg-config 处理）
bash scripts/build-ffmpeg-rkmpp.sh

# 3) 打包时自动替换 libav*
bash scripts/package.sh
```

`package.sh` 会从 `/home/wang/ffmpeg-rk-build/out/lib` 拷贝
`libavcodec/avformat/avutil/avfilter/avdevice/swscale/swresample/postproc`。

## Kodi 设置

`app/guisettings.xml` 预置：

```xml
<setting id="videoplayer.useprimedecoder">true</setting>
<setting id="videoplayer.useprimedecoderforhw" default="true">true</setting>
<setting id="videoplayer.useprimerenderer" default="true">1</setting>
```

`useprimerenderer=1` 是 GLES（Mali dmabuf 导入）；改成 `0` 是 DRM 直出。

## 踩过的坑

- **96kHz 音轨**：RK817/I2S 在 96k 下 TX FIFO underrun，表现为切视频转圈、爆音。
  `app/.asoundrc` 把 Kodi 的默认 PCM 固定重采样到 48kHz 解决。
- FFmpeg 4.4 起没有 `--enable-gnutls`，`https://` 的 HLS 分片取不到；
  本地/HTTP 播放不受影响。
- RKMPP 会注册 h263/mpeg1/mpeg2/mpeg4/vp8/vp9 解码器；实测 H.264/HEVC 稳定，
  其他格式视 MPP 支持情况可能失败（失败时可在设置里关掉 DRM PRIME 回软解）。
