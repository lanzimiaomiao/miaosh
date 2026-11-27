# Xray Reality + Hysteria2 一键部署脚本

适用于 **Alpine Linux**、**Debian** 和 **Ubuntu** 的一键安装脚本（基于 Gemini 生成），自动从 Xray 官方仓库拉取核心组件，集成 **VLESS-TCP-REALITY 防偷配置** 与 **Hysteria2 自签证书 + `pinSHA256` 校验**，部署完成后直接输出 **v2Ray** 与 **Clash** 格式节点链接，方便快速导入客户端。

---

## 核心特性

* **多系统兼容**：支持 Alpine Linux、Debian、Ubuntu。
* **官方源拉取**：核心文件均从 Xray 官方仓库获取，安全可靠。
* **防偷安全加固**：内置 Xray 官方防偷配置方案（参考 [XTLS/Xray-examples: VLESS-TCP-REALITY (without being stolen)](https://github.com/XTLS/Xray-examples/tree/main/VLESS-TCP-REALITY%20(without%20being%20stolen))）。
* **Hy2 证书与指纹**：自动生成 Hysteria2 自签证书并配置 `pinSHA256`。
* **多格式输出**：一键生成 v2Ray / Clash 节点配置，便于直接导入。

---

## 环境准备

### Alpine Linux

```bash
apk update
apk add curl bash wget
```

### Debian / Ubuntu

```bash
apt update
apt install curl bash wget
```

---

## 快速安装

```bash
wget -O xray.sh [https://github.com/lanzimiaomiao-prog/miaosh/raw/main/xray.sh](https://github.com/lanzimiaomiao-prog/miaosh/raw/main/xray.sh)
bash xray.sh
```

---

## 运行效果预览

![运行效果预览](https://github.com/lanzimiaomiao/miaosh/blob/main/image_2026-11-28_04-46-55.png)
