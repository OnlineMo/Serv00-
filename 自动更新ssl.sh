#!/bin/sh
# 利用官方面板申请证书
# SSL 自动续期脚本
# 每 6 小时检查一次证书，如果小于 30 天则自动续期
# 
# 需要先手动在面板申请一次证书（申请后请不要修改dns，否则续期失败）
# 

# 工作目录（日志存放位置）
WORKDIR="$HOME/ssl-check"
LOG_FILE="$WORKDIR/ssl_renew.log"

# 配置项
DOMAIN="a.org"        # 修改为你的域名
CUSTOM_IP=""          # 如果要固定 IP，填在这里，例如 "128.204.223.111"

mkdir -p "$WORKDIR"

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$LOG_FILE"
}

check_and_renew() {
    log "Checking SSL certificate for $DOMAIN..."

    CERT_INFO=$(devil ssl www list | grep "$DOMAIN")
    if [ -z "$CERT_INFO" ]; then
        log "No certificate found for $DOMAIN"
        return
    fi

    EXPIRE_DATE=$(echo "$CERT_INFO" | awk '{print $4}')
    LISTED_IP=$(echo "$CERT_INFO" | awk '{print $6}')

    # 如果设置了自定义 IP，就用自定义的，否则用 devil 列表里的
    if [ -n "$CUSTOM_IP" ]; then
        IP_ADDRESS="$CUSTOM_IP"
    else
        IP_ADDRESS="$LISTED_IP"
    fi

    # FreeBSD date 解析 YYYY.MM.DD
    EXPIRE_TIMESTAMP=$(date -j -f "%Y.%m.%d" "$EXPIRE_DATE" "+%s" 2>/dev/null)
    if [ -z "$EXPIRE_TIMESTAMP" ]; then
        log "Error parsing expire date: $EXPIRE_DATE"
        return
    fi

    NOW_TIMESTAMP=$(date "+%s")
    DAYS_LEFT=$(( (EXPIRE_TIMESTAMP - NOW_TIMESTAMP) / 86400 ))

    if [ "$DAYS_LEFT" -lt 30 ]; then
        log "Certificate expiring in $DAYS_LEFT days. Renewing..."
        devil ssl www del "$IP_ADDRESS" "$DOMAIN" >/dev/null 2>&1
        if devil ssl www add "$IP_ADDRESS" le le "$DOMAIN"; then
            log "Certificate for $DOMAIN renewed successfully."
        else
            log "Failed to renew certificate for $DOMAIN."
        fi
    else
        log "Certificate valid for $DAYS_LEFT more days."
    fi
}

# 主循环（每 6 小时检查一次）
while true; do
    check_and_renew
    sleep 21600
done
