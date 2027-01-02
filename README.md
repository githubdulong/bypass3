# Unlimit3

<p align="center">
  <img src="assets/icon.png" width="128" alt="Unlimit3" />
</p>

<p align="center"><a href="README.md">简体中文</a> · <a href="README.en.md">English</a></p>

独立 iOS App：解除免费 ID 侧载的 3 个应用限制。

## 功能

- 一键运行内核利用并建立根目录读取权限
- 扫描 `/private/var/containers/Bundle/Application` 下的侧载应用
- 仅对需要处理的应用临时切换到根目录写入权限
- 移除 `com.apple.installd.validatedByFreeProfile` 扩展属性
- 处理完成后恢复读取权限，可在同一进程内重复执行
- 只保留解除限制必需的界面与运行日志
- 图标与界面自动适配亮暗模式，主页内置实时运行日志
- 界面与日志双语（跟随系统语言，中文/英文）
- 自动检测内核崩溃（panic）日志并显示主因与归因

## 使用

1. 安装并打开 Unlimit3。
2. 点击「一键解除限制」，等待内核利用和侧载应用扫描完成。
3. 侧载新应用后，再点一次即可。
4. 解除完成后建议重启一次设备：内核利用会留下内核残留，不重启可能崩溃重启，主动重启更稳。

## 依赖

- 签名偏移配置（Ed25519 校验，启动时读取或下载缓存）
- `libxpf.dylib`、`libgrabkernel2.dylib`
- 内核利用模板 `f2leak_tpl*.hwx`、`leak23*.hwx`、`terminus_templates/*.hwx`
- 内核利用模块 `krw_bridge`、`libkrw`、`offsets`、`pe/vfs`、`TaskRop` 等

## 引用的漏洞与上游项目

- [rooootdev/lara](https://github.com/rooootdev/lara)：上游项目，提供 3 App Bypass 思路、沙盒扩展与大量内核利用基础设施。
- [Ping-2o/lara-f2](https://github.com/Ping-2o/lara-f2)：lara 的 F2 分支，本项目使用其 ANE F2 内核读写链、签名偏移配置流程与相关后利用模块。
- [Ping-2o/ios-offsets-db](https://github.com/Ping-2o/ios-offsets-db)：提供设备与系统版本对应的签名偏移配置。
- Terminus / Revealer team：ANE 利用、编译器克隆传输、KASLR 解析与内核读写相关研究。派生代码遵循 GPL-3.0，许可与声明见 `Sources/KExploit/LICENSE_Terminus.txt`、`Sources/KExploit/LICENSE_Terminus_GPL-3.0.txt`、`Sources/KExploit/NOTICE_Terminus.txt`。
- [CVE-2026-132412](https://willenborg.dev/blog/missed-a-spot/)：decmpfs 未初始化页泄漏写文，用作 KASLR slide oracle（由签名配置启用）。
- [opa334/ChOma](https://github.com/opa334/ChOma)、XPF：内核镜像解析与相关基础组件（MIT）。
- [AlfieCG/libgrabkernel2](https://github.com/AlfieCG/libgrabkernel2)：内核缓存获取组件（MIT）。
- Siguza/libkrw：libkrw 内核读写接口约定。

更详细的来源与许可说明见 [NOTICE.md](NOTICE.md)。

## 构建

工程由 XcodeGen 生成，GitHub Actions 在 macOS 上构建并签名 IPA。

```bash
xcodegen generate
./scripts/build_ipa.sh
```

## 许可证

内核利用与模板部分沿用 Terminus 项目（GPL-3.0），相关许可证与声明见 `Sources/KExploit/`。
