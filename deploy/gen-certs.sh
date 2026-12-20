#!/bin/bash

# 设置证书目录
CERT_DIR="$(dirname "$0")/certs"
mkdir -p "$CERT_DIR"

# 生成自签名证书
# 有效期 10 年: nginx 开启 HSTS, 证书过期后浏览器硬性拒绝且无法绕过;
# 配合 testnet.sh check_certs 的到期前 30 天自愈重签, 避免整站突然不可达。
echo "Generating self-signed certificate in $CERT_DIR..."
openssl req -x509 -nodes -days 3650 -newkey rsa:2048 \
  -keyout "$CERT_DIR/server.key" \
  -out "$CERT_DIR/server.crt" \
  -subj "/C=CN/ST=Beijing/L=Beijing/O=TestNet/OU=Dev/CN=localhost"

# 私钥权限收紧: openssl 默认按 umask 落盘 (通常 0644), 收敛为仅属主可读
chmod 600 "$CERT_DIR/server.key" 2>/dev/null || true

echo "Certificate generation complete:"
ls -l "$CERT_DIR"
