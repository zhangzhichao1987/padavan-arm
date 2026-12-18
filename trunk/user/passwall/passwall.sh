#!/bin/sh
# ============================================================
# PassWall 风格透明代理插件（Padavan）
#
# 配置目录: /etc/storage/passwall
#   passwall.conf   主配置（当前节点、模式、全局开关）
#   nodes.txt       节点列表，一行一条（| 分隔）
# 日志: /tmp/passwall.log
#
# 支持节点类型: ss / ssr / trojan
# 分流模式:     global(全局) / chnroute(绕过大陆) / gfwlist(GFW列表)
# 依赖二进制:   ss-orig-redir / ssr-redir / trojan  + ss-rules
# ============================================================

PW_DIR=/etc/storage/passwall
PW_CONF=$PW_DIR/passwall.conf
PW_NODES=$PW_DIR/nodes.txt
PW_LOG=/tmp/passwall.log
PW_INFO=/var/run/passwall.info

SS_BIN=/usr/bin/ss-orig-redir
SSR_BIN=/usr/bin/ssr-redir
TROJAN_BIN=/usr/bin/trojan
RULES=/usr/bin/ss-rules

mkdir -p $PW_DIR

log() {
	echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> $PW_LOG
}

# ---------- 默认配置 ----------
write_default() {
	[ -f $PW_CONF ] || cat > $PW_CONF <<'EOF'
# PassWall 主配置
# enable  : 1=启用 0=停用
# node_id : 当前使用节点的序号（从 1 开始，对应 nodes.txt 中非注释非空行的行号）
# mode    : global=全局代理  chnroute=绕过大陆  gfwlist=GFW列表
enable=0
node_id=1
mode=chnroute
EOF

	[ -f $PW_NODES ] || cat > $PW_NODES <<'EOF'
# PassWall 节点列表
# 每行一条，字段用 | 分隔（密码可含特殊字符）：
#   类型|名称|服务器|端口|密码|加密方法|协议|混淆|备注

# ss 示例:
#ss|HK01|1.2.3.4|8388|yourpassword|aes-256-gcm|origin|plain|香港节点1

# ssr 示例:
#ssr|JP01|5.6.7.8|8388|yourpassword|aes-256-cfb|auth_aes128_md5|plain|日本节点1

# trojan 示例:
#trojan|SG01|9.9.9.9|443|yourpassword|||新加坡节点1
EOF
}

write_default

# ---------- 读取配置 ----------
conf_get() {
	awk -F= -v k="$1" '$1==k { $1=""; sub(/^=/, ""); print; exit }' $PW_CONF 2>/dev/null
}

# 取第 n 条节点（跳过注释和空行）
get_node() {
	awk -v n="$1" '
		/^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
		{ c++; if (c==n) { print; exit } }
	' $PW_NODES 2>/dev/null
}

# 取节点字段（| 分隔，1-based）
get_field() {
	printf '%s' "$1" | awk -F'|' -v i="$2" '{ gsub(/^[ \t]+|[ \t]+$/, "", $i); print $i }'
}

# 节点总数
count_nodes() {
	awk '
		/^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
		{ c++ }
		END { print c+0 }
	' $PW_NODES 2>/dev/null
}

# ---------- 停止 ----------
stop_pw() {
	log "stopping passwall"
	[ -x $RULES ] && $RULES -f >/dev/null 2>&1

	for p in ss-orig-redir ssr-redir ss-orig-local ssr-local ss-tunnel trojan; do
		killall -q "$p" 2>/dev/null
	done
	rm -f $PW_INFO
	log "stopped"
}

# ---------- 生成 ss/ssr 配置 ----------
gen_ss_json() {
	# $1=path $2=server $3=port $4=password $5=method $6=protocol $7=obfs $8=local_port
	cat > "$1" <<EOF
{
    "server": "$2",
    "server_port": $3,
    "password": "$4",
    "method": "$5",
    "timeout": 60,
    "protocol": "$6",
    "obfs": "$7",
    "local_address": "0.0.0.0",
    "local_port": $8,
    "mtu": 1500
}
EOF
}

# ---------- 生成 trojan 配置 ----------
# 透明代理需 run_type=nat：trojan 监听 local_port，配合 iptables REDIRECT
gen_trojan_json() {
	# $1=path $2=server $3=port $4=password $5=local_port
	cat > "$1" <<EOF
{
    "run_type": "nat",
    "local_addr": "0.0.0.0",
    "local_port": $5,
    "remote_addr": "$2",
    "remote_port": $3,
    "password": ["$4"],
    "log_level": 1
}
EOF
}

# ---------- 启动 ----------
start_pw() {
	stop_pw

	local enable mode node_id
	enable=$(conf_get enable)
	mode=$(conf_get mode)
	node_id=$(conf_get node_id)
	[ -z "$node_id" ] && node_id=1

	if [ "$enable" != "1" ]; then
		log "enable=0, skip start"
		return 0
	fi

	local node
	node=$(get_node "$node_id")
	if [ -z "$node" ]; then
		log "ERROR: node #$node_id not found (total=$(count_nodes))"
		return 1
	fi

	local ntype nname nserver nport npass nmethod nproto nobfs
	ntype=$(get_field "$node" 1)
	nname=$(get_field "$node" 2)
	nserver=$(get_field "$node" 3)
	nport=$(get_field "$node" 4)
	npass=$(get_field "$node" 5)
	nmethod=$(get_field "$node" 6)
	nproto=$(get_field "$node" 7)
	nobfs=$(get_field "$node" 8)

	if [ -z "$nserver" ] || [ -z "$nport" ]; then
		log "ERROR: node #$node_id has no server/port"
		return 1
	fi

	log "starting passwall: type=$ntype name=$nname server=$nserver:$nport mode=$mode"

	local local_port=1080
	local started=0

	case "$ntype" in
	ss)
		gen_ss_json /tmp/pw-redir.json "$nserver" "$nport" "$npass" "$nmethod" "origin" "plain" $local_port
		if [ -x "$SS_BIN" ]; then
			$SS_BIN -c /tmp/pw-redir.json >> $PW_LOG 2>&1 &
			started=1
		else
			log "ERROR: $SS_BIN not found"
			return 1
		fi
		;;
	ssr)
		[ -z "$nproto" ] && nproto="origin"
		[ -z "$nobfs" ] && nobfs="plain"
		gen_ss_json /tmp/pw-redir.json "$nserver" "$nport" "$npass" "$nmethod" "$nproto" "$nobfs" $local_port
		if [ -x "$SSR_BIN" ]; then
			$SSR_BIN -c /tmp/pw-redir.json >> $PW_LOG 2>&1 &
			started=1
		else
			log "ERROR: $SSR_BIN not found"
			return 1
		fi
		;;
	trojan)
		gen_trojan_json /tmp/pw-trojan.json "$nserver" "$nport" "$npass" $local_port
		if [ -x "$TROJAN_BIN" ]; then
			$TROJAN_BIN -c /tmp/pw-trojan.json >> $PW_LOG 2>&1 &
			started=1
		else
			log "ERROR: $TROJAN_BIN not found"
			return 1
		fi
		;;
	*)
		log "ERROR: unknown node type '$ntype'"
		return 1
		;;
	esac

	[ "$started" = "1" ] || return 1

	sleep 1

	# 确认进程还活着
	if ! (ps | grep -E "ss-orig-redir|ssr-redir|trojan" | grep -v grep >/dev/null 2>&1); then
		log "ERROR: proxy process died immediately, see $PW_LOG"
		return 1
	fi

	# ---------- 透明代理规则 (iptables REDIRECT + ipset) ----------
	if [ -x "$RULES" ]; then
		$RULES -f >/dev/null 2>&1

		local extra=""
		if [ "$mode" = "chnroute" ]; then
			local chnfile=/etc/storage/chinadns/chnroute.txt
			# 首次使用时从固件内置的 /etc_ro/chnroute.bz2 解压
			if [ ! -f "$chnfile" ] && [ -f /etc_ro/chnroute.bz2 ]; then
				mkdir -p /etc/storage/chinadns
				tar xjf /etc_ro/chnroute.bz2 -C /etc/storage/chinadns 2>/dev/null \
					&& log "chnroute extracted from /etc_ro/chnroute.bz2"
			fi
			if [ -f "$chnfile" ]; then
				extra="-B $chnfile"
			else
				log "WARN: $chnfile not found, fallback to global mode"
			fi
		fi

		$RULES -s "$nserver" -l "$local_port" -d SS_SPEC_WAN_AC $extra -o >/dev/null 2>&1
		if [ $? -ne 0 ]; then
			log "WARN: ss-rules returned non-zero"
		else
			log "ss-rules applied (mode=$mode)"
		fi
	else
		log "WARN: $RULES not found, transparent proxy rules NOT applied"
	fi

	# 记录运行信息
	cat > $PW_INFO <<EOF
node=$nname
type=$ntype
server=$nserver:$nport
mode=$mode
local_port=$local_port
started=$(date '+%Y-%m-%d %H:%M:%S')
EOF

	log "passwall started OK (node=$nname)"
	return 0
}

# ---------- 状态 ----------
status_pw() {
	local pid
	pid=$(ps | grep -E "ss-orig-redir|ssr-redir|trojan" | grep -v grep | awk '{print $1}' | head -1)
	if [ -n "$pid" ]; then
		echo "running=1"
		echo "pid=$pid"
		[ -f $PW_INFO ] && cat $PW_INFO
	else
		echo "running=0"
	fi
}

case "$1" in
start)   start_pw ;;
stop)    stop_pw ;;
restart) stop_pw; sleep 1; start_pw ;;
status)  status_pw ;;
nodes)   count_nodes ;;
log)     tail -n 200 $PW_LOG 2>/dev/null || echo "(no log yet)" ;;
*)
	echo "usage: $0 {start|stop|restart|status|nodes|log}"
	exit 1
	;;
esac