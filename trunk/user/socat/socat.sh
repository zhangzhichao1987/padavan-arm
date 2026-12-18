#!/bin/sh
# ============================================================
# socat 服务管理脚本 (Padavan)
# 配置文件: /etc/storage/socat/socat.conf
# 日志:     /tmp/socat.log
# ============================================================

SOCAT_BIN=/usr/bin/socat
CONF_DIR=/etc/storage/socat
CONF=$CONF_DIR/socat.conf
LOG=/tmp/socat.log
PIDFILE=/var/run/socat.pid
RULE_DIR=/tmp/socat_rules
RULES_PID=/var/run/socat_rules.pid

mkdir -p $CONF_DIR

# ---------- 默认配置 ----------
write_default_conf() {
	cat > $CONF <<'EOF'
# ============================================================
# socat 转发规则配置
# 一行一条规则，格式（字段用空格或 | 分隔）：
#   启用 协议 本地端口 目标地址 目标端口 说明
#
#   启用     : 1=启用  0=禁用
#   协议     : tcp | udp
#   本地端口 : 路由器监听的端口
#   目标地址 : 要转发到的 IP 或域名
#   目标端口 : 目标端口
#   说明     : 任意备注（不能带空格，用下划线代替）
#
# 示例：把路由器的 8080 端口转发到 192.168.1.100 的 80
#   1 tcp 8080 192.168.1.100 80 web_server
# ============================================================

# 1 tcp 8080 192.168.1.100 80 web_server
EOF
}

[ -f $CONF ] || write_default_conf

# ---------- 工具 ----------
log() {
	echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> $LOG
}

# 杀掉旧进程
stop_all() {
	if [ -f $PIDFILE ]; then
		while read pid; do
			[ -n "$pid" ] && kill $pid 2>/dev/null
		done < $PIDFILE
		rm -f $PIDFILE
	fi
	# 兜底：杀掉所有由本脚本拉起的 socat
	for p in $(ps | grep "$SOCAT_BIN" | grep -v grep | awk '{print $1}'); do
		kill $p 2>/dev/null
	done
	log "all socat processes stopped"
}

# 拼接 socat 参数
build_args() {
	proto=$1; lport=$2; daddr=$3; dport=$4
	if [ "$proto" = "udp" ]; then
		echo "UDP4-LISTEN:$lport,reuseaddr,fork UDP4:$daddr:$dport"
	else
		echo "TCP4-LISTEN:$lport,reuseaddr,fork TCP4:$daddr:$dport"
	fi
}

start_all() {
	mkdir -p $RULE_DIR
	: > $PIDFILE
	n=0
	while read en proto lport daddr dport desc; do
		# 跳过注释与空行
		case "$en" in ''|\#*) continue ;; esac
		[ "$en" = "1" ] || continue
		[ -n "$lport" ] && [ -n "$daddr" ] && [ -n "$dport" ] || continue

		args=$(build_args $proto $lport $daddr $dport)
		$SOCAT_BIN -d -d $args >> $LOG 2>&1 &
		pid=$!
		echo $pid >> $PIDFILE
		n=$((n + 1))
		log "started [$proto] :$lport -> $daddr:$dport (pid=$pid) $desc"
	done < $CONF

	log "socat started, $n rule(s) active"
}

case "$1" in
	start)
		stop_all
		start_all
		;;
	stop)
		stop_all
		;;
	restart)
		stop_all
		sleep 1
		start_all
		;;
	status)
		cnt=0
		if [ -f $PIDFILE ]; then
			while read pid; do
				[ -n "$pid" ] || continue
				if kill -0 $pid 2>/dev/null; then
					cnt=$((cnt + 1))
				fi
			done < $PIDFILE
		fi
		echo "running=$cnt"
		;;
	log)
		tail -n 200 $LOG 2>/dev/null || echo "(no log yet)"
		;;
	test)
		# 校验配置语法
		err=0
		while read en proto lport daddr dport desc; do
			case "$en" in ''|\#*) continue ;; esac
			case "$proto" in
				tcp|udp) ;;
				*) echo "line: bad proto '$proto'"; err=1 ;;
			esac
			case "$lport" in
				''|*[!0-9]*) echo "line: bad local port '$lport'"; err=1 ;;
			esac
			[ -n "$daddr" ] || { echo "line: empty target"; err=1; }
			case "$dport" in
				''|*[!0-9]*) echo "line: bad target port '$dport'"; err=1 ;;
			esac
		done < $CONF
		[ $err -eq 0 ] && echo "config OK"
		exit $err
		;;
	*)
		echo "usage: $0 {start|stop|restart|status|log|test}"
		exit 1
		;;
esac