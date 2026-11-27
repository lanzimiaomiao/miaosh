#!/bin/sh

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

CONF_PATH="/etc/xray/config.json"
XRAY_BIN="/usr/local/bin/xray"
LOG_PATH="/var/log/xray.log"
CERT_FILE="/etc/xray/server.crt"
KEY_FILE="/etc/xray/server.key"
INFO_FILE="/etc/xray/nodes.txt"
SYSTEMD_SERVICE="/etc/systemd/system/xray.service"

if [ "$(id -u)" -ne 0 ]; then
    echo -e "${RED}Error: Please run as root!${NC}"
    exit 1
fi

# 获取架构
ARCH=$(uname -m)
case ${ARCH} in
    x86_64)  X_ARCH="64" ;;
    aarch64) X_ARCH="arm64-v8a" ;;
    *) echo "不支持的架构"; exit 1 ;;
esac

# 服务管理适配辅助函数（保留原有 Alpine rc-service/rc-update，补充 Debian/Ubuntu systemd）
is_systemd() {
    command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]
}

ensure_systemd_unit() {
    cat << 'SYSTEMD_UNIT' > "${SYSTEMD_SERVICE}"
[Unit]
Description=Xray Reality Service
After=network.target nss-lookup.target

[Service]
Type=simple
ExecStart=/usr/local/bin/xray run -c /etc/xray/config.json
Restart=on-failure
RestartSec=3s
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
SYSTEMD_UNIT
    systemctl daemon-reload >/dev/null 2>&1
}

svc_start() {
    if is_systemd; then
        [ -f "${SYSTEMD_SERVICE}" ] || ensure_systemd_unit
        systemctl start xray >/dev/null 2>&1
    elif [ -f /etc/init.d/xray ]; then
        rc-service xray start 2>/dev/null
    fi
}

svc_stop() {
    if is_systemd; then
        systemctl stop xray >/dev/null 2>&1
    elif [ -f /etc/init.d/xray ]; then
        rc-service xray stop 2>/dev/null
    fi
}

svc_restart() {
    if is_systemd; then
        [ -f "${SYSTEMD_SERVICE}" ] || ensure_systemd_unit
        systemctl restart xray >/dev/null 2>&1
    elif [ -f /etc/init.d/xray ]; then
        rc-service xray restart
    fi
}

svc_enable() {
    if is_systemd; then
        ensure_systemd_unit
        systemctl enable xray >/dev/null 2>&1
    elif [ -f /etc/init.d/xray ]; then
        rc-update add xray default
    fi
}

svc_disable_remove() {
    if is_systemd; then
        systemctl stop xray >/dev/null 2>&1
        systemctl disable xray >/dev/null 2>&1
        rm -f "${SYSTEMD_SERVICE}" /etc/systemd/system/multi-user.target.wants/xray.service
        systemctl daemon-reload >/dev/null 2>&1
    fi
    if [ -f /etc/init.d/xray ]; then
        rc-service xray stop 2>/dev/null && rc-update del xray default 2>/dev/null
    fi
}

install_pkg_deps() {
    if command -v apk >/dev/null 2>&1; then
        apk update && apk add curl unzip openssl ca-certificates uuidgen tar gcompat libc6-compat > /dev/null 2>&1
    elif command -v apt-get >/dev/null 2>&1; then
        DEBIAN_FRONTEND=noninteractive apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl unzip openssl ca-certificates uuid-runtime tar > /dev/null 2>&1
    fi
}

install_update_pkg_deps() {
    if command -v apk >/dev/null 2>&1; then
        apk add --no-cache curl unzip ca-certificates gcompat libc6-compat > /dev/null 2>&1
    elif command -v apt-get >/dev/null 2>&1; then
        DEBIAN_FRONTEND=noninteractive apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl unzip ca-certificates > /dev/null 2>&1
    fi
}

# 格式化输出双栈节点信息（统一写入 INFO_FILE，便于复制）
write_nodes_info() {
    CUR_UUID="$1"
    CUR_PBK="$2"
    CUR_SID="$3"
    CUR_SNI="$4"
    CUR_PIN="$5"
    CUR_IP4="$6"
    CUR_IP6="$7"

    {
        echo ""
        echo -e "${GREEN}==================== 节点信息 (Reality 防刷版) ====================${NC}"
        echo -e "配置文件: ${BLUE}${CONF_PATH}${NC}"
        echo -e "节点文件: ${BLUE}${INFO_FILE}${NC}"

        if [ -n "$CUR_IP4" ]; then
            echo ""
            echo -e "${GREEN}-------------------- [ IPv4 节点 ] --------------------${NC}"
            echo -e "${BLUE}● Reality (v2RayN / 通用链接):${NC}"
            echo "vless://${CUR_UUID}@${CUR_IP4}:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=${CUR_SNI}&fp=random&pbk=${CUR_PBK}&sid=${CUR_SID}&type=tcp&headerType=none#Reality_V4"
            echo -e "${BLUE}● Reality (Clash):${NC}"
            echo "- {name: Reality_V4, type: vless, server: '${CUR_IP4}', port: 443, uuid: ${CUR_UUID}, udp: true, tls: true, flow: xtls-rprx-vision, servername: ${CUR_SNI}, network: tcp, reality-opts: {public-key: ${CUR_PBK}, short-id: ${CUR_SID}}, client-fingerprint: random}"
            echo ""
            echo -e "${BLUE}● Hysteria2 (通用链接):${NC}"
            echo "hysteria2://${CUR_UUID}@${CUR_IP4}:443?sni=${CUR_SNI}&insecure=0&allowInsecure=0&pinSHA256=${CUR_PIN}#Hysteria_V4"
            echo -e "${BLUE}● Hysteria2 (Clash):${NC}"
            echo "- {name: \"Hysteria_V4\", type: hysteria2, server: ${CUR_IP4}, port: 443, password: ${CUR_UUID}, up: \"100 Mbps\", down: \"200 Mbps\", sni: ${CUR_SNI}, skip-cert-verify: false, fingerprint: \"${CUR_PIN}\", alpn: [h3]}"
        fi

        if [ -n "$CUR_IP6" ]; then
            echo ""
            echo -e "${GREEN}-------------------- [ IPv6 节点 ] --------------------${NC}"
            echo -e "${BLUE}● Reality (v2RayN / 通用链接):${NC}"
            echo "vless://${CUR_UUID}@[${CUR_IP6}]:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=${CUR_SNI}&fp=random&pbk=${CUR_PBK}&sid=${CUR_SID}&type=tcp&headerType=none#Reality_V6"
            echo -e "${BLUE}● Reality (Clash):${NC}"
            echo "- {name: Reality_V6, type: vless, server: '${CUR_IP6}', port: 443, uuid: ${CUR_UUID}, udp: true, tls: true, flow: xtls-rprx-vision, servername: ${CUR_SNI}, network: tcp, reality-opts: {public-key: ${CUR_PBK}, short-id: ${CUR_SID}}, client-fingerprint: random}"
            echo ""
            echo -e "${BLUE}● Hysteria2 (通用链接):${NC}"
            echo "hysteria2://${CUR_UUID}@[${CUR_IP6}]:443?sni=${CUR_SNI}&insecure=0&allowInsecure=0&pinSHA256=${CUR_PIN}#Hysteria_V6"
            echo -e "${BLUE}● Hysteria2 (Clash):${NC}"
            echo "- {name: \"Hysteria_V6\", type: hysteria2, server: [${CUR_IP6}], port: 443, password: ${CUR_UUID}, up: \"100 Mbps\", down: \"200 Mbps\", sni: ${CUR_SNI}, skip-cert-verify: false, fingerprint: \"${CUR_PIN}\", alpn: [h3]}"
        fi

        echo -e "${GREEN}=================================================================${NC}"
        echo ""
    } > "${INFO_FILE}"
}

# 1. 清理函数
do_cleanup() {
    echo -e "${BLUE}正在清理旧环境...${NC}"
    svc_disable_remove
    killall xray 2>/dev/null || pkill -f "${XRAY_BIN}" 2>/dev/null
    rm -rf /etc/xray /usr/local/share/xray ${XRAY_BIN} ${LOG_PATH} /etc/init.d/xray /run/xray.pid
    rm -rf /tmp/xray.zip /tmp/xray_tmp /tmp/xray_update.zip /tmp/xray_update_tmp
}

# 2. 安装依赖并下载
download_xray() {
    echo -e "${BLUE}安装依赖 (含 libc6-compat 兼容库)...${NC}"
    install_pkg_deps

    echo -e "${BLUE}获取最新版本...${NC}"
# 尝试从官方 release 页面抓取
NEW_VER=$(curl -s https://github.com/XTLS/Xray-core/releases/latest | grep -oP 'v[0-9]+\.[0-9]+\.[0-9]+' | head -n 1)

# 如果抓取失败，至少给一个 2026 年的版本作为兜底
[ -z "$NEW_VER" ] && NEW_VER="v26.3.27"

    echo -e "${GREEN}下载版本: ${NEW_VER}${NC}"
    curl -L -o /tmp/xray.zip "https://github.com/XTLS/Xray-core/releases/download/${NEW_VER}/Xray-linux-${X_ARCH}.zip"

    mkdir -p /etc/xray /usr/local/share/xray /tmp/xray_tmp
    unzip -o /tmp/xray.zip -d /tmp/xray_tmp
    mv -f /tmp/xray_tmp/xray ${XRAY_BIN}
    mv -f /tmp/xray_tmp/*.dat /usr/local/share/xray/
    chmod +x ${XRAY_BIN}
    rm -rf /tmp/xray.zip /tmp/xray_tmp
}

# 3. 更新功能（仅更新官方 Xray 核心与数据文件，保留现有配置、UUID、密钥与节点信息）
do_update() {
    if [ ! -f "${XRAY_BIN}" ]; then
        echo -e "${RED}未安装 Xray，请先执行 1. 安装realtiy hy2节点${NC}"
        return 1
    fi
    if [ ! -f "${CONF_PATH}" ]; then
        echo -e "${RED}未找到配置文件 (${CONF_PATH})，已取消更新以防破坏现有节点${NC}"
        return 1
    fi

    echo -e "${BLUE}正在检查官方 Xray-core 最新版本...${NC}"
    install_update_pkg_deps

    NEW_VER=$(curl -s https://github.com/XTLS/Xray-core/releases/latest | grep -oP 'v[0-9]+\.[0-9]+\.[0-9]+' | head -n 1)
    [ -z "$NEW_VER" ] && NEW_VER="v26.3.27"

    echo -e "${BLUE}停止 Xray 服务并下载官方核心 ${NEW_VER}（保留原有 UUID / 密钥 / 配置）...${NC}"
    svc_stop

    rm -rf /tmp/xray_update.zip /tmp/xray_update_tmp
    if ! curl -L -o /tmp/xray_update.zip "https://github.com/XTLS/Xray-core/releases/download/${NEW_VER}/Xray-linux-${X_ARCH}.zip"; then
        echo -e "${RED}下载官方 Xray 核心失败，正在恢复启动原服务...${NC}"
        rm -rf /tmp/xray_update.zip
        svc_start
        return 1
    fi

    mkdir -p /usr/local/share/xray /tmp/xray_update_tmp
    if ! unzip -o /tmp/xray_update.zip -d /tmp/xray_update_tmp > /dev/null 2>&1 || [ ! -f /tmp/xray_update_tmp/xray ]; then
        echo -e "${RED}解压官方 Xray 核心失败，正在恢复启动原服务...${NC}"
        rm -rf /tmp/xray_update.zip /tmp/xray_update_tmp
        svc_start
        return 1
    fi

    mv -f /tmp/xray_update_tmp/xray "${XRAY_BIN}"
    [ -n "$(ls -A /tmp/xray_update_tmp/*.dat 2>/dev/null)" ] && mv -f /tmp/xray_update_tmp/*.dat /usr/local/share/xray/
    chmod +x "${XRAY_BIN}"
    rm -rf /tmp/xray_update.zip /tmp/xray_update_tmp

    if is_systemd || [ -f /etc/init.d/xray ]; then
        svc_restart
    else
        "${XRAY_BIN}" run -c "${CONF_PATH}" > "${LOG_PATH}" 2>&1 &
    fi

    sleep 1
    echo -e "${GREEN}官方 Xray 核心更新完成（当前版本: ${NEW_VER}，原有节点与密码未变更）！${NC}"
    "${XRAY_BIN}" version | head -n 2
}

# 只修改节点密码（仅更新 UUID，保留 Reality 密钥、shortId、证书与配置结构，覆盖输出最新节点）
do_change_password() {
    if [ ! -f "${XRAY_BIN}" ] || [ ! -f "${CONF_PATH}" ]; then
        echo -e "${RED}未检测到已安装的 Xray 或配置文件 (${CONF_PATH})，请先执行 1. 安装realtiy hy2节点${NC}"
        return 1
    fi

    NEW_UUID=$(${XRAY_BIN} uuid 2>/dev/null)
    if [ -z "$NEW_UUID" ]; then
        echo -e "${RED}生成新密码 (UUID) 失败${NC}"
        return 1
    fi

    OLD_UUID=""
    if [ -f "${INFO_FILE}" ]; then
        OLD_UUID=$(grep -oE '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}' "${INFO_FILE}" | head -n 1)
    fi
    if [ -z "$OLD_UUID" ]; then
        OLD_UUID=$(grep -oE '"id"[[:space:]]*:[[:space:]]*"[^"]+"' "${CONF_PATH}" | head -n 1 | sed -E 's/.*"id"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
    fi
    if [ -z "$OLD_UUID" ]; then
        echo -e "${RED}无法读取原节点密码 (UUID)，已取消修改${NC}"
        return 1
    fi

    sed -i "s/${OLD_UUID}/${NEW_UUID}/g" "${CONF_PATH}"

    if is_systemd || [ -f /etc/init.d/xray ]; then
        svc_restart
    else
        killall xray 2>/dev/null || pkill -f "${XRAY_BIN}" 2>/dev/null
        "${XRAY_BIN}" run -c "${CONF_PATH}" > "${LOG_PATH}" 2>&1 &
    fi
    sleep 2

    PUBLIC_KEY=""
    SHORT_ID=""
    DEST_DOMAIN="www.cloudflare.com"
    if [ -f "${INFO_FILE}" ]; then
        PUBLIC_KEY=$(grep -oE 'pbk=[^&]+' "${INFO_FILE}" | head -n 1 | cut -d'=' -f2)
        SHORT_ID=$(grep -oE 'sid=[^&]+' "${INFO_FILE}" | head -n 1 | cut -d'=' -f2)
        SNI_VAL=$(grep -oE 'sni=[^&]+' "${INFO_FILE}" | head -n 1 | cut -d'=' -f2)
        [ -n "$SNI_VAL" ] && DEST_DOMAIN="$SNI_VAL"
    fi

    if [ -z "$PUBLIC_KEY" ] || [ -z "$SHORT_ID" ]; then
        echo -e "${RED}配置密码已更新为: ${NEW_UUID}，但缺少原节点信息文件 (${INFO_FILE})，无法完整生成节点链接，请重新执行安装。${NC}"
        return 1
    fi

    CERT_PIN=""
    if [ -f "${CERT_FILE}" ]; then
        CERT_PIN=$(openssl x509 -noout -fingerprint -sha256 -in "${CERT_FILE}" | cut -d'=' -f2 | tr -d '[:space:]' | sed 's/:/%3A/g')
    fi

    IP4=$(curl -s4 ifconfig.me)
    IP6=$(curl -s6 ifconfig.me)

    write_nodes_info "${NEW_UUID}" "${PUBLIC_KEY}" "${SHORT_ID}" "${DEST_DOMAIN}" "${CERT_PIN}" "${IP4}" "${IP6}"

    echo -e "${GREEN}节点密码修改完成（新密码/UUID: ${NEW_UUID}）！${NC}"
    cat "${INFO_FILE}"
}

# 检测目标域名是否满足 Reality 回落基本条件（TCP 443 可达 + TLS 1.3 + X25519）
check_reality_support() {
    TARGET_HOST="$1"
    command -v openssl >/dev/null 2>&1 || return 1
    TLS_OUT=$(printf "Q\n" | openssl s_client -connect "${TARGET_HOST}:443" -servername "${TARGET_HOST}" -tls1_3 -groups X25519 2>/dev/null)
    RC=$?
    [ "$RC" -ne 0 ] && return 1
    echo "$TLS_OUT" | grep -qE "Protocol[[:space:]]*:[[:space:]]*TLSv1\.3|TLSv1\.3" || return 1
    echo "$TLS_OUT" | grep -qiE "X25519|x25519" || return 1
    return 0
}

# 修改节点 SNI
do_change_sni() {
    if [ ! -f "${XRAY_BIN}" ] || [ ! -f "${CONF_PATH}" ]; then
        echo -e "${RED}未检测到已安装的 Xray 或配置文件 (${CONF_PATH})，请先执行 1. 安装realtiy hy2节点${NC}"
        return 1
    fi

    OLD_SNI=""
    if [ -f "${INFO_FILE}" ]; then
        OLD_SNI=$(grep -oE 'sni=[^&]+' "${INFO_FILE}" | head -n 1 | cut -d'=' -f2)
    fi
    if [ -z "$OLD_SNI" ]; then
        OLD_SNI=$(grep -oE '"address"[[:space:]]*:[[:space:]]*"[^"]+"' "${CONF_PATH}" | head -n 1 | sed -E 's/.*"address"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
    fi
    [ -z "$OLD_SNI" ] && OLD_SNI="www.cloudflare.com"

    while true; do
        echo ""
        echo -e "${BLUE}当前节点 SNI: ${OLD_SNI}${NC}"
        printf "请输入新的 SNI 域名 (输入 b 取消返回主菜单): "
        read NEW_SNI
        NEW_SNI=$(echo "$NEW_SNI" | tr -d '[:space:]')

        if [ "$NEW_SNI" = "b" ] || [ "$NEW_SNI" = "B" ]; then
            echo -e "${BLUE}已取消修改 SNI${NC}"
            return 0
        fi

        if [ -z "$NEW_SNI" ]; then
            echo -e "${RED}SNI 不能为空，请重新输入${NC}"
            continue
        fi

        echo -e "${BLUE}正在检测 ${NEW_SNI} 是否支持 Reality (TLS 1.3 + X25519)...${NC}"
        if check_reality_support "${NEW_SNI}"; then
            echo -e "${GREEN}检测通过：${NEW_SNI} 支持 Reality 握手条件。${NC}"
            break
        else
            echo -e "${RED}警告：${NEW_SNI} 未检测到 Reality 支持（可能不支持 TLS 1.3、X25519 或 443 端口不可达）。${NC}"
            printf "是否无视风险强制修改？[y/N] (默认 n 返回重新输入 SNI): "
            read FORCE_ANS
            case "$FORCE_ANS" in
                y|Y)
                    echo -e "${BLUE}已选择无视风险强制修改为 ${NEW_SNI}${NC}"
                    break
                    ;;
                *)
                    echo -e "${BLUE}已按默认 (n) 返回修改 SNI 界面，请重新输入。${NC}"
                    continue
                    ;;
            esac
        fi
    done

    sed -i "s/${OLD_SNI}/${NEW_SNI}/g" "${CONF_PATH}"

    if is_systemd || [ -f /etc/init.d/xray ]; then
        svc_restart
    else
        killall xray 2>/dev/null || pkill -f "${XRAY_BIN}" 2>/dev/null
        "${XRAY_BIN}" run -c "${CONF_PATH}" > "${LOG_PATH}" 2>&1 &
    fi
    sleep 2

    UUID=""
    if [ -f "${INFO_FILE}" ]; then
        UUID=$(grep -oE '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}' "${INFO_FILE}" | head -n 1)
    fi
    if [ -z "$UUID" ]; then
        UUID=$(grep -oE '"id"[[:space:]]*:[[:space:]]*"[^"]+"' "${CONF_PATH}" | head -n 1 | sed -E 's/.*"id"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
    fi

    PUBLIC_KEY=""
    SHORT_ID=""
    if [ -f "${INFO_FILE}" ]; then
        PUBLIC_KEY=$(grep -oE 'pbk=[^&]+' "${INFO_FILE}" | head -n 1 | cut -d'=' -f2)
        SHORT_ID=$(grep -oE 'sid=[^&]+' "${INFO_FILE}" | head -n 1 | cut -d'=' -f2)
    fi

    CERT_PIN=""
    if [ -f "${CERT_FILE}" ]; then
        CERT_PIN=$(openssl x509 -noout -fingerprint -sha256 -in "${CERT_FILE}" | cut -d'=' -f2 | tr -d '[:space:]' | sed 's/:/%3A/g')
    fi

    IP4=$(curl -s4 ifconfig.me)
    IP6=$(curl -s6 ifconfig.me)

    if [ -n "$UUID" ] && [ -n "$PUBLIC_KEY" ] && [ -n "$SHORT_ID" ]; then
        write_nodes_info "${UUID}" "${PUBLIC_KEY}" "${SHORT_ID}" "${NEW_SNI}" "${CERT_PIN}" "${IP4}" "${IP6}"
        echo -e "${GREEN}节点 SNI 已更新为: ${NEW_SNI}！${NC}"
        cat "${INFO_FILE}"
    else
        echo -e "${GREEN}配置文件 SNI 已更新为: ${NEW_SNI}（未检测到完整节点缓存，请执行 5. 查看已安装的节点 核对）。${NC}"
    fi
}

# 完整安装流程（保留原逻辑）
do_install() {
    do_cleanup
    download_xray

    # 4. 密钥生成 (兼容新版 xray x25519 输出格式)
    echo -e "${BLUE}生成 Reality 密钥对...${NC}"
    X_KEYS_ALL=$(${XRAY_BIN} x25519 2>/dev/null)
    UUID=$(${XRAY_BIN} uuid 2>/dev/null)

    # 兼容 PrivateKey: 与 Password (PublicKey): 格式，按冒号取后半段并去空白
    PRIVATE_KEY=$(echo "${X_KEYS_ALL}" | grep -iE "PrivateKey|Private" | awk -F':' '{print $NF}' | tr -d '[:space:]')
    PUBLIC_KEY=$(echo "${X_KEYS_ALL}" | grep -iE "Password|PublicKey|Public" | awk -F':' '{print $NF}' | tr -d '[:space:]')

    SHORT_ID=$(openssl rand -hex 4)
    DEST_DOMAIN="www.cloudflare.com"

    if [ -z "$PRIVATE_KEY" ] || [ -z "$PUBLIC_KEY" ]; then
        echo -e "${RED}密钥提取失败！Xray 输出内容如下：${NC}"
        echo "${X_KEYS_ALL}"
        return 1
    fi

    # 生成自签名证书
    openssl req -x509 -nodes -newkey rsa:2048 -keyout ${KEY_FILE} -out ${CERT_FILE} -days 3650 -subj "/CN=${DEST_DOMAIN}" > /dev/null 2>&1

    # 提取 SHA256 Fingerprint 并进行 URL 编码替换 (冒号转 %3A)
    CERT_PIN=$(openssl x509 -noout -fingerprint -sha256 -in ${CERT_FILE} | cut -d'=' -f2 | tr -d '[:space:]' | sed 's/:/%3A/g')

    # 5. 写入防刷流量配置
    cat << CONF > ${CONF_PATH}
{
    "log": { "access": "${LOG_PATH}", "loglevel": "info" },
    "inbounds": [
        {
            "tag": "dokodemo-in",
            "port": 4431,
            "protocol": "dokodemo-door",
            "settings": { "address": "${DEST_DOMAIN}", "port": 443, "network": "tcp" },
            "sniffing": { "enabled": true, "destOverride": ["tls"], "routeOnly": true }
        },
        {
            "listen": "0.0.0.0",
            "port": 443,
            "protocol": "vless",
            "settings": {
                "clients": [{ "id": "${UUID}", "flow": "xtls-rprx-vision" }],
                "decryption": "none"
            },
            "streamSettings": {
                "network": "tcp",
                "security": "reality",
                "realitySettings": {
                    "dest": "127.0.0.1:4431",
                    "serverNames": ["${DEST_DOMAIN}"],
                    "privateKey": "${PRIVATE_KEY}",
                    "shortIds": ["${SHORT_ID}"],
                    "fingerprint": "random"
                }
            },

            "sniffing": { "enabled": true, "destOverride": ["http", "tls", "quic"], "routeOnly": true }
        },
        {
            "listen": "0.0.0.0",
            "port": 443,
            "protocol": "hysteria",
            "settings": {
                "version": 2,
                "clients": [{ "auth": "${UUID}" }]
            },
            "streamSettings": {
                "network": "hysteria",
                "hysteriaSettings": { "version": 2 },
                "security": "tls",
                "tlsSettings": {
                    "alpn": ["h3"],
                    "certificates": [{
                        "certificateFile": "${CERT_FILE}",
                        "keyFile": "${KEY_FILE}"
                    }]
                }
            }
        }
    ],
    "outbounds": [
        { "protocol": "freedom", "settings": { "domainStrategy": "UseIP" }, "tag": "direct" },
        { "protocol": "blackhole", "tag": "block" }
    ],
    "routing": {
        "rules": [
            {
                "type": "field",
                "inboundTag": ["dokodemo-in"],
                "domain": ["${DEST_DOMAIN}"],
                "outboundTag": "direct"
            },
            {
                "type": "field",
                "inboundTag": ["dokodemo-in"],
                "outboundTag": "block"
            }
        ]
    }
}
CONF

    # 6. 服务配置
    if is_systemd; then
        svc_enable
        svc_restart
    else
        cat << 'SERVICE' > /etc/init.d/xray
#!/sbin/openrc-run
description="Xray Reality"
command="/usr/local/bin/xray"
command_args="run -c /etc/xray/config.json"
command_background="yes"
pidfile="/run/${RC_SVCNAME}.pid"
depend() { need net; after firewall; }
SERVICE
        chmod +x /etc/init.d/xray
        rc-update add xray default
        rc-service xray restart
    fi

    # 7. 分离双栈输出并保存节点信息
    sleep 2
    PID=$(pidof xray)
    IP4=$(curl -s4 ifconfig.me)
    IP6=$(curl -s6 ifconfig.me)

    write_nodes_info "${UUID}" "${PUBLIC_KEY}" "${SHORT_ID}" "${DEST_DOMAIN}" "${CERT_PIN}" "${IP4}" "${IP6}"

    echo ""
    echo -e "${GREEN}================ 安装完成 (Reality 防刷版) ===================${NC}"
    [ -n "$PID" ] && echo -e "运行状态: ${GREEN}运行中 (PID: $PID)${NC}" || echo -e "运行状态: ${RED}启动失败${NC}"
    cat "${INFO_FILE}"
}

# 4. 查看已安装的节点
show_nodes() {
    if [ -f "${INFO_FILE}" ]; then
        cat "${INFO_FILE}"
    else
        echo -e "${RED}未找到已保存的节点信息 (${INFO_FILE})，请先执行安装。${NC}"
    fi
}

# 5. 修改 BBR（源自 sysctl_bbr.sh）
do_bbr() {
    echo "请输入 TCP 最大发送缓存 (MB, 支持小数):"
    read MB_INPUT

    MAX_WMEM=$(echo "$MB_INPUT" | awk '{printf "%.0f", $1 * 1048576}')

    if [ -z "$MAX_WMEM" ] || [ "$MAX_WMEM" -le 0 ]; then
        echo -e "${RED}错误: 输入数值无效${NC}"
        return 1
    fi

    sed -i '/net.ipv4.tcp_congestion_control/d' /etc/sysctl.conf
    sed -i '/net.core.default_qdisc/d' /etc/sysctl.conf
    sed -i '/net.ipv4.tcp_wmem/d' /etc/sysctl.conf
    sed -i '/net.ipv4.tcp_slow_start_after_idle/d' /etc/sysctl.conf
    sed -i '/net.ipv4.tcp_notsent_lowat/d' /etc/sysctl.conf
    sed -i '/net.ipv4.tcp_fastopen/d' /etc/sysctl.conf

    cat << EOF >> /etc/sysctl.conf
net.ipv4.tcp_congestion_control=bbr
net.core.default_qdisc=fq
net.ipv4.tcp_wmem = 4096 131072 $MAX_WMEM
net.ipv4.tcp_slow_start_after_idle=0
net.ipv4.tcp_notsent_lowat=131072
net.ipv4.tcp_fastopen=0
net.ipv4.tcp_keepalive_time = 600
net.ipv4.tcp_keepalive_intvl = 30
net.ipv4.tcp_keepalive_probes = 3
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_max_tw_buckets = 20000
net.ipv4.tcp_fin_timeout = 15
net.ipv4.tcp_retries2 = 5
net.ipv4.tcp_orphan_retries = 1
EOF

    sysctl -p > /dev/null
    echo "---------------------------------------"
    echo -e "${GREEN}优化完成！${NC}"
    echo "已设置 tcp_wmem 为: $MAX_WMEM 字节"
    sysctl net.ipv4.tcp_congestion_control net.core.default_qdisc net.ipv4.tcp_wmem
}

# 7. 查看实时日志
view_log() {
    if [ ! -f "${LOG_PATH}" ]; then
        echo -e "${RED}日志文件不存在 (${LOG_PATH})，请先安装并启动 Xray。${NC}"
        return 1
    fi
    echo -e "${BLUE}正在查看实时日志 (${LOG_PATH})，按 Ctrl+C 退出日志返回菜单...${NC}"
    trap 'echo ""; trap - INT; return 0' INT
    tail -f "${LOG_PATH}"
    trap - INT
}

pause_menu() {
    echo ""
    printf "按回车键返回菜单..."
    read _dummy
}

show_menu() {
    echo ""
    echo -e "${GREEN}================ Xray Reality 管理菜单 ================${NC}"
    echo "1. 安装realtiy hy2节点"
    echo "2. 更新xray内核版本"
    echo "3. 只修改节点密码"
    echo "4. 卸载所有内容"
    echo "5. 查看已安装的节点"
    echo "6. 修改 BBR"
    echo "7. 退出菜单"
    echo "8. 查看实时日志"
    echo "9. 修改节点 SNI"
    echo -e "${GREEN}=======================================================${NC}"
    printf "请输入选项 [1-9]: "
}

while true; do
    show_menu
    read CHOICE
    case "$CHOICE" in
        1)
            do_install
            pause_menu
            ;;
        2)
            do_update
            pause_menu
            ;;
        3)
            do_change_password
            pause_menu
            ;;
        4)
            do_cleanup
            echo -e "${GREEN}卸载完成${NC}"
            pause_menu
            ;;
        5)
            show_nodes
            pause_menu
            ;;
        6)
            do_bbr
            pause_menu
            ;;
        7)
            echo -e "${GREEN}已退出菜单${NC}"
            exit 0
            ;;
        8)
            view_log
            pause_menu
            ;;
        9)
            do_change_sni
            pause_menu
            ;;
        *)
            echo -e "${RED}无效选项，请输入 1-9${NC}"
            pause_menu
            ;;
    esac
done
