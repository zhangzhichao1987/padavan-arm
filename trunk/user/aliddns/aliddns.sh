#!/bin/sh
# ============================================================
# 阿里云 DDNS (Alibaba Cloud DNS / alidns) 更新脚本
#
# 配置: /etc/storage/aliddns/aliddns.conf
# 日志: /tmp/aliddns.log
# 依赖: /usr/bin/openssl (HMAC-SHA1)  /usr/bin/curl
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

# ---------- URL 编码（阿里云要求 RFC 3986，空格=%20，*=%2A，~ 保留） ----------
uri_encode() {
	printf '%s' "$1" | sed -e 's/%/%25/g' \
		-e 's/ /%20/g' -e 's/+/%2B/g' -e 's/\*/%2A/g' \
		-e 's/,/%2C/g' -e 's/:/%3A/g' -e 's/;/%3B/g' \
		-e 's/@/%40/g' -e 's/&/%26/g' -e 's/=/%3D/g' \
		-e 's/\$/%24/g' -e 's/?/%3F/g' -e 's/#/%23/g' \
		-e 's/(/%28/g' -e 's/)/%29/g' -e "s/'/%27/g" \
		-e 's/!/%21/g' -e 's/\[/%5B/g' -e 's/\]/%5D/g'
}

# ---------- HMAC-SHA1 (base64) ----------
hmac_sha1() {
	if [ -x /usr/bin/openssl ]; then
		printf '%s' "$1" | /usr/bin/openssl dgst -sha1 -hmac "$2" -binary | /usr/bin/openssl base64 -A
	else
		echo ""
	fi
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

# ---------- 阿里云 API 请求 ----------
# $1 = Action, $2 = 附加参数串（形如 "K=V&K2=V2"，值需已 uri_encode）
ali_request() {
	local action="$1"
	local extra="$2"

	local akid aksec
	akid=$(conf_get access_key_id)
	aksec=$(conf_get access_key_secret)

	local ts nonce
	ts=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
	nonce="$(date +%s)$$"

	# 公共参数
	local params="AccessKeyId=${akid}&Action=${action}&Format=JSON&SignatureMethod=HMAC-SHA1&SignatureNonce=${nonce}&SignatureVersion=1.0&Timestamp=$(uri_encode "$ts")&Version=2015-01-09"
	if [ -n "$extra" ]; then
		params="${params}&${extra}"
	fi

	# 按参数名排序后拼接规范串
	local canonical
	canonical=$(printf '%s' "$params" | tr '&' '\n' | sort -t= -k1,1 | while IFS= read -r kv; do
		k="${kv%%=*}"
		v="${kv#*=}"
		# 值已在传入时编码，这里保证 key 也编码
		printf '%s=%s\n' "$(uri_encode "$k")" "$v"
	done | paste -sd'&' -)

	local string_to_sign="GET&%2F&$(uri_encode "$canonical")"
	local sig
	sig=$(hmac_sha1 "$string_to_sign" "${aksec}&")

	local final="${canonical}&Signature=$(uri_encode "$sig")"
	if [ -x /usr/bin/curl ]; then
		curl -s --connect-timeout 8 --max-time 20 "https://alidns.aliyuncs.com/?${final}"
	else
		echo ""
	fi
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
		log "ERROR: access_key_id/access_key_secret/domain not set"
		return 1
	fi

	local ip
	autoip=$(conf_get auto_ip)
	if [ "$autoip" = "1" ]; then
		ip=$(get_public_ip)
	else
		ip=$(conf_get fixed_ip)
	fi
	if [ -z "$ip" ]; then
		log "ERROR: cannot get IP"
		return 1
	fi
	echo "[$(date '+%F %T')] IP=$ip ${subdomain}.${domain} $rtype" > /tmp/aliddns_last
	log "current IP: $ip, domain: ${subdomain}.${domain} ($rtype)"

	# 1. 查询记录
	local resp
	resp=$(ali_request "DescribeDomainRecords" "DomainName=$(uri_encode "$domain")&RRKeyWord=$(uri_encode "$subdomain")&Type=$(uri_encode "$rtype")")
	if [ -z "$resp" ]; then
		log "ERROR: DescribeDomainRecords empty response"
		return 1
	fi

	local rid rval
	rid=$(printf '%s' "$resp" | grep -o '"RecordId":"[^"]*"' | head -1 | sed 's/.*"RecordId":"\([^"]*\)"/\1/')
	rval=$(printf '%s' "$resp" | grep -o '"Value":"[^"]*"' | head -1 | sed 's/.*"Value":"\([^"]*\)"/\1/')

	if [ -z "$rid" ]; then
		log "no existing record found: $(echo "$resp" | head -c 300)"
		return 1
	fi

	log "found record: id=$rid current=$rval"

	if [ "$rval" = "$ip" ]; then
		log "IP unchanged, skip update"
		return 0
	fi

	# 2. 更新记录
	local resp2
	resp2=$(ali_request "UpdateDomainRecord" "RecordId=$(uri_encode "$rid")&RR=$(uri_encode "$subdomain")&Type=$(uri_encode "$rtype")&Value=$(uri_encode "$ip")")
	if [ -z "$resp2" ]; then
		log "ERROR: UpdateDomainRecord empty response"
		return 1
	fi
	if printf '%s' "$resp2" | grep -q '"Code"'; then
		log "ERROR update: $(echo "$resp2" | head -c 300)"
		return 1
	fi
	log "update OK -> $ip"
}

case "$1" in
update)
	update_ddns
	;;
force)
	rm -f /tmp/aliddns_last
	update_ddns
	;;
status)
	enable=$(conf_get enable)
	domain=$(conf_get domain)
	sub=$(conf_get sub_domain)
	rtype=$(conf_get record_type)
	echo "enable=${enable:-0}"
	echo "domain=${sub}.${domain}"
	echo "type=${rtype:-A}"
	;;
log)
	tail -n 200 $ALI_LOG 2>/dev/null || echo "(no log yet)"
	;;
*)
	echo "usage: $0 {update|force|status|log}"
	exit 1
	;;
esac