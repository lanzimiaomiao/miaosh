**前言**



```
这是一个适配alpine/debian/ubuntu 基于xray内核安装reality+hy2协议的一键脚本
该脚本是gemini搓的
安装的文件都是从xray官方仓库获取
默认配置xray官方防偷配置+增加了hy2自签+pinSHA256配置
https://github.com/XTLS/Xray-examples/tree/main/VLESS-TCP-REALITY%20(without%20being%20stolen)
输出节点v2ray和clash格式方便导入
```

**alpine安装环境**

```
apk  update
apk add curl bash wget
```

**debian/ubuntu安装环境**
```
apt  update
apt install  curl bash wget
```

**安装脚本**
```
wget https://github.com/lanzimiaomiao-prog/miaosh/raw/main/xray.sh
bash xray.sh
```
![image](https://github.com/lanzimiaomiao/miaosh/blob/main/image_2026-11-28_04-46-55.png)

