# OASX

OASX 是面向 OAS（OnmyojiAutoScript）的 Flutter 跨平台图形客户端，提供脚本工作台、任务参数编辑、日志与资源统计查看、本地服务部署以及外观主题定制等能力。

本仓库仅包含客户端界面代码，不包含 OAS 服务端本体。

## 主要能力

- **脚本工作台**：管理多个 OAS 配置实例、按名称或状态筛选配置、启停实例、快捷勾选与调度任务
- **任务参数与自动切号表单**：统一选择框、分组预设与账号槽位下拉快选（含实时摘要计数、密文密码输入、未保存变更提示与桌面端 `Ctrl+S` 保存）
- **日志、统计与资源面板**：宽屏右侧分栏、窄屏标签切换，支持查看运行日志、报错详情、统计数据与每日资源快照
- **外观与个性化**：支持跟随系统 / 浅色 / 深色三态外观、6 套现代配色方案、舒适 / 紧凑行密度切换与中英文界面
- **桌面端本地部署**：读取与编辑 `deploy.yaml`，调用本地 OAS 工具链执行部署、启动与自动连接

## 开发环境

| 组件 | 最低要求 | 推荐版本 | 说明 |
| --- | --- | --- | --- |
| Flutter | `>= 3.35.0` | `3.35.1` | 与当前 CI 配置保持一致 |
| Dart SDK | `>= 3.9.0 < 4.0.0` | `3.9.0` | 由 `pubspec.yaml` 与 CI 共同约束 |
| Java | 可选 | `17` | Android APK 构建需要 |
| Python | 可选 | `3.12` | 发布流水线提取变更日志使用 |

仓库保留全平台 Flutter 目录，当前 GitHub Actions 自动构建与发布覆盖 **Windows** 和 **Android**。

## 常用命令

```powershell
# 安装依赖
flutter pub get

# 本地调试
flutter run -d windows
flutter run -d android

# 静态分析与回归测试
dart analyze --fatal-infos
flutter test --concurrency=1

# 构建发布包
flutter build windows --release
flutter build apk --release
```

## 目录结构

```text
.
├─ lib/
│  ├─ main.dart          # 应用入口与服务初始化
│  ├─ routes.dart        # /home、/settings、/server 路由定义
│  ├─ api/               # HTTP / WebSocket 接口客户端与模型
│  ├─ config/            # 主题配色与全局配置
│  ├─ modules/           # home、args、log、settings、server、common 功能模块
│  ├─ service/           # 主题、语言、脚本、窗口、托盘、更新等长生命周期服务
│  ├─ translation/       # 中英文国际化文案
│  └─ utils/             # 平台与通用工具
├─ assets/               # 应用图标、字体与资源图标
├─ script/               # 发布辅助脚本（extract_changelog.py）
├─ test/                 # 单元与界面回归测试
├─ .github/workflows/    # validate.yml 与 release.yml 自动化流水线
└─ pubspec.yaml
```

## 自动发布流程

推送形如 `vYYYY.MM.DD` 的版本标签即可触发 `.github/workflows/release.yml` 自动完成发布：

1. 运行 `script/extract_changelog.py` 从 `CHANGELOG.md` 顶部提取当前版本说明并创建草稿 Release
2. 并行执行静态检查、回归测试、Windows 发布包构建（含官方 UPX 压缩）与 Android 通用 APK 签名构建
3. 双端产物上传完成后自动将 Release 公开为 Latest

## License & Changelog

- 许可证：[GNU General Public License v3.0](LICENSE)
- 变更记录：[CHANGELOG.md](CHANGELOG.md)
