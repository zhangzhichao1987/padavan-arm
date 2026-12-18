#!/bin/sh
# ============================================================
# 阿里云 DDNS (Alibaba Cloud DNS / alidns) 更新脚本
#
# 配置: /etc/storage/aliddns/aliddns.conf
# 日志: /tmp/aliddns.log
# 依赖: /usr/bin/openssl (HMAC-SHA1)  curl 或 wget
#
# 说明：阿里云 RPC 签名流程
#   1. 收集参数 k=v（value 必须 RFC3986 编码）
#   2. 按 key 的 ASCII 序排序
#   3. 拼成 k=v&k=v... 得到 canonicalized query string
#   4. StringToSign = "GET" + "&" + "%2F" + "&" + 编码(canonicalized)
#   5. Signature = base64(HMAC-SHA1(StringToSign, AccessKeySecret + "&"))
#   6. 请求时带上 &Signature=编码(Signature)
# ============================================================

ALI_DIR=/etc/storage/aliddns
ALI_CONF=$ALI_DIR/aliddns.conf
ALI_LOG=/tmp/aliddns.log

mkdir -p $ALI_DIR

log() {
	echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> $ALI_LOG
}

# ---------- 默认配置 ----------
if [ ! -f $ALI_CONF ]; then
	cat > $ALI_CONF <<'EOF'
# ============================================================
# 阿里云 DDNS 配置
# ============================================================
# 是否启用: 1=启用 0=禁用
enable=0
# AccessKey ID
access_key_id=
# AccessKey Secret
access_key_secret=
# 根域名（如 example.com）
domain=
# 子域名记录（www 或 @ 表示根）
sub_domain=www
# 记录类型: A / AAAA
record_type=A
# 自动探测公网 IP: 1=自动 0=用 fixed_ip
auto_ip=1
# auto_ip=0 时使用的固定 IP
fixed_ip=
EOF
fi

conf_get() {
	awk -F= -v k="$1" '$1==k { $1=""; sub(/^=/, ""); print; exit }' $ALI_CONF 2>/dev/null | tr -d '\r'
}

# ---------- RFC3986 编码（阿里云要求） ----------
uri_encode() {
	printf '%s' "$1" | sed \
		-e 's/%/%25/g' \
		-e 's/ /%20/g' \
		-e 's/+/%2B/g' \
		-e 's/\*/%2A/g' \
		-e 's/,/%2C/g' \
		-e 's/:/%3A/g' \
		-e 's/;/%3B/g' \
		-e 's/@/%40/g' \
		-e 's/&/%26/g' \
		-e 's/=/%3D/g' \
		-e 's/\$/%24/g' \
		-e 's/?/%3F/g' \
		-e 's/#/%23/g' \
		-e 's/(/%28/g' \
		-e 's/)/%29/g' \
		-e "s/'/%27/g" \
		-e 's/!/%21/g' \
		-e 's/\[/%5B/g' \
		-e 's/\]/%5D/g'
}

# ---------- HMAC-SHA1 → base64 ----------
hmac_sha1_b64() {
	if [ ! -x /usr/bin/openssl ]; then
		echo ""
		return
	fi
	printf '%s' "$1" | /usr/bin/openssl dgst -sha1 -hmac "$2" -binary | /usr/bin/openssl base64 -A
}

# ---------- 公网 IP ----------
get_public_ip() {
	local ip=""
	ip=$(curl -s --connect-timeout 5 --max-time 10 http://members.3322.org/dyndns/getip 2>/dev/null | tr -d '\r\n ')
	if [ -z "$ip" ]; then
		ip=$(curl -s --connect-timeout 5 --max-time 10 http://ip.3322.net 2>/dev/null | tr -d '\r\n ')
	fi
	if [ -z "$ip" ]; then
		ip=$(curl -s --connect-timeout 5 --max-time 10 https://ifconfig.me/ip 2>/dev/null | tr -d '\r\n ')
	fi
	echo "$ip"
}

http_get() {
	# $1 = full url
	if [ -x /usr/bin/curl ]; then
		curl -s --connect-timeout 8 --max-time 25 "$1"
	elif which wget >/dev/null 2>&1; then
		wget -q -O - --timeout=25 "$1" 2>/dev/null
	fi
}

# ---------- 阿里云 API 调用 ----------
# $1 = Action, $2 = 附加参数串 "K=V&K2=V2"（V 必须已编码）
ali_request() {
	local action="$1"
	local extra="$2"

	local akid aksec ip_ts nonce
	akid=$(conf_get access_key_id)
	aksec=$(conf_get access_key_secret)
	ip_ts=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
	nonce="$(date +%s)$$"

	# 公共参数（value 中的特殊字符先编码）
	local params
	params="AccessKeyId=$(uri_encode "$akid")"
	params="$params&Action=$(uri_encode "$action")"
	params="$params&Format=JSON"
	params="$params&SignatureMethod=HMAC-SHA1"
	params="$params&SignatureNonce=$(uri_encode "$nonce")"
	params="$params&SignatureVersion=1.0"
	params="$params&Timestamp=$(uri_encode "$ip_ts")"
	params="$params&Version=2015-01-09"
	if [ -n "$extra" ]; then
		params="$params&$extra"
	fi

	# 按 key 排序（key 都是纯 ASCII 字母，直接用 sort；value 已编码不会含 & ）
	local canonical
	canonical=$(printf '%s' "$params" | tr '&' '\n' | LC_ALL=C sort | tr '\n' '&')
	canonical=${canonical%&}

	# 待签名串
	local string_to_sign sig
	string_to_sign="GET&%2F&$(uri_encode "$canonical")"
	sig=$(hmac_sha1_b64 "$string_to_sign" "${aksec}&")

	if [ -z "$sig" ]; then
		log "ERROR: openssl missing, cannot sign"
		return 1
	fi

	local url="https://alidns.aliyuncs.com/?${canonical}&Signature=$(uri_encode "$sig")"
	http_get "$url"
}

# ---------- 主流程 ----------
update_ddns() {
	local enable
	enable=$(conf_get enable)
	if [ "$enable" != "1" ]; then
		log "disabled, skip"
		return 0
	fi

	local akid aksec domain subdomain rtype
	akid=$(conf_get access_key_id)
	aksec=$(conf_get access_key_secret)
	domain=$(conf_get domain)
	subdomain=$(conf_get sub_domain)
	rtype=$(conf_get record_type)
	[ -z "$rtype" ] && rtype="A"

	if [ -z "$akid" ] || [ -z "$aksec" ] || [ -z "$domain" ]; then
		log "ERROR: access_key_id / access_key_secret / domain 未填写"
		return 1
	fi

	local ip autoip
	autoip=$(conf_get auto_ip)
	if [ "$autoip" = "1" ]; then
		ip=$(get_public_ip)
	else
		ip=$(conf_get fixed_ip)
	fi
	if [ -z "$ip" ]; then
		log "ERROR: 无法获取 IP"
		return 1
	fi
	echo "[$(date '+%F %T')] IP=$ip ${subdomain}.${domain} $rtype" > /tmp/aliddns_last
	log "当前 IP=$ip, 目标记录=${subdomain}.${domain} ($rtype)"

	# 1. 查询已有记录
	local resp
	resp=$(ali_request "DescribeDomainRecords" \
		"DomainName=$(uri_encode "$domain")&RRKeyWord=$(uri_encode "$subdomain")&Type=$(uri_encode "$rtype")")
	if [ -z "$resp" ]; then
		log "ERROR: DescribeDomainRecords 无响应"
		return 1
	fi

	local rid rval
	rid=$(printf '%s' "$resp" | grep -o '"RecordId":"[^"]*"' | head -1 | sed 's/.*"RecordId":"\([^"]*\)"/\1/')
	rval=$(printf '%s' "$resp" | grep -o '"Value":"[^"]*"' | head -1 | sed 's/.*"Value":"\([^"]*\)"/\1/')

	if [ -z "$rid" ]; then
		log "未找到记录: $(printf '%s' "$resp" | head -c 300)"
		return 1
	fi

	log "找到记录 RecordId=$rid 当前值=$rval"

	if [ "$rval" = "$ip" ]; then
		log "IP 未变化，无需更新"
		return 0
	fi

	# 2. 更新记录
	local resp2
	resp2=$(ali_request "UpdateDomainRecord" \
		"RecordId=$(uri_encode "$rid")&RR=$(uri_encode "$subdomain")&Type=$(uri_encode "$rtype")&Value=$(uri_encode "$ip")")
	if [ -z "$resp2" ]; then
		log "ERROR: UpdateDomainRecord 无响应"
		return 1
	fi
	if printf '%s' "$resp2" | grep -q '"Code"'; then
		log "ERROR 更新失败: $(printf '%s' "$resp2" | head -c 300)"
		return 1
	fi
	log "更新成功 -> $ip"
}

case "$1" in
update)  update_ddns ;;
force)   rm -f /tmp/aliddns_last; update_ddns ;;
status)
	echo "enable=$(conf_get enable)"
	echo "domain=$(conf_get sub_domain).$(conf_get domain)"
	echo "type=$(conf_get record_type)"
	;;
log)  tail -n 200 $ALI_LOG 2>/dev/null || echo "(无日志)" ;;
*)
	echo "usage: $0 {update|force|status|log}"
	exit 1
	;;
esac