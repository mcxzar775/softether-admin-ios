# SE 管理

iPhone / iPad 上的 **SoftEther VPN Server** 管理工具。通过官方 JSON-RPC（`https://主机:端口/api/`）管理服务器，不是 VPN 客户端。

## 能做什么

- 保存多台服务器，密码进 iOS 钥匙串
- 服务器管理员或单个 Hub 管理员登录
- 概览：版本、会话、用户、流量、运行时间
- 虚拟 Hub：创建、上线/离线、删除
- 用户：创建密码用户、改密、禁止接入、删除
- 会话：查看并强制断开
- TCP 监听器：启用/停用/添加
- SecureNAT：开关、NAT 会话、DHCP 租约
- L2TP/IPsec、OpenVPN/SSTP 开关
- 写入配置（Flush）、重启服务

## 服务器要求

- SoftEther VPN Server **2019 年 6 月之后**（才有 JSON-RPC）
- JSON-RPC 未关闭：`vpn_server.config` 里不要把 `DisableJsonRpcWebApi` 设为 `true`
- 管理端口一般是 **443 / 992 / 5555**
- 默认是自签名证书，App 里请打开「允许自签名证书」

用 `vpncmd` 确认能管理即可：

```
vpncmd 服务器IP /SERVER /PASSWORD:你的管理员密码
```

## 下载 IPA

每次推送到 `main` 会自动打一份**未签名 IPA**：

- [最新 Release](https://github.com/mcxzar775/softether-admin-ios/releases/tag/unsigned)
- GitHub Actions 的 Artifact：`SE-Admin-unsigned-ipa`

用 Sideloadly、爱思助手、全能签或 AltStore 装到 iPhone。装完后到「设置 → 通用 → VPN 与设备管理」信任证书。

在 Mac 上本地打包：

```bash
bash scripts/package-ipa.sh dist
```

## 在 Mac 上编译

需要 **Xcode 15+**、**iOS 16+**。

```bash
open SoftEtherAdmin.xcodeproj
```

1. 选自己的 Development Team（Signing & Capabilities）
2. 选 iPhone 真机或模拟器
3. Run

如果以后增删了 Swift 文件：

```bash
python3 generate_xcodeproj.py
```

或安装 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 后执行 `xcodegen generate`。

真机安装用免费 Apple ID 即可，证书有效期 7 天。

## 第一次连接

1. 打开 App → 右上角添加服务器
2. 填主机、端口（默认 5555；云服务器不要用 443）、管理员密码
3. Hub 名称留空 = 整台服务器管理员；填 Hub 名 = 该 Hub 的管理员
4. 打开「允许自签名证书」
5. 保存后点列表项连接

## 项目结构

```
SoftEtherAdmin/
  Networking/     JSON-RPC 客户端、自签名 TLS
  Models/         SoftEther 返回值
  Storage/        钥匙串 + 服务器列表
  Views/          SwiftUI 界面
Tests/            JSON 解析与 URL 构造
```

## 安全说明

- 管理员密码只存在本机钥匙串
- 流量直接从手机打到 VPN Server，不经过第三方
- 允许自签名证书时，请确认你连的是自己的服务器
