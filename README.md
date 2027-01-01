# 破三

只保留「破三」功能的独立 iOS App：运行内核利用、解除沙箱，并移除侧载应用的 3 个应用限制标记。

## 功能

- 一键运行内核利用并解除沙箱
- 扫描 `/private/var/containers/Bundle/Application` 下的侧载应用
- 移除 `com.apple.installd.validatedByFreeProfile` 扩展属性
- 只显示破三必需的界面与运行日志

## 依赖

- 签名偏移配置（Ed25519 校验，启动时读取或下载缓存）
- `libxpf.dylib`、`libgrabkernel2.dylib`
- 内核利用模板 `f2leak_tpl*.hwx`、`leak23*.hwx`、`terminus_templates/*.hwx`
- 原 lara 项目中的 `krw_bridge`、`libkrw`、`offsets`、`pe/vfs`、`TaskRop` 等内核利用模块

## 构建

工程由 XcodeGen 生成，GitHub Actions 在 macOS 上构建并签名 IPA。

```bash
xcodegen generate
./scripts/build_ipa.sh
```

## 许可证

内核利用与模板部分沿用原 lara / Terminus 项目，相关许可证见 `Sources/KExploit/`。
