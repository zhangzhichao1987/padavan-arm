<!DOCTYPE html>
<html>
<head>
<title><#Web_Title#> - socat 端口转发</title>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8">
<meta http-equiv="Pragma" content="no-cache">
<meta http-equiv="Expires" content="-1">

<link rel="shortcut icon" href="images/favicon.ico">
<link rel="icon" href="images/favicon.png">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/bootstrap.min.css">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/main.css">

<script type="text/javascript" src="/jquery.js"></script>
<script type="text/javascript" src="/bootstrap/js/bootstrap.min.js"></script>
<script type="text/javascript" src="/state.js"></script>
<script type="text/javascript" src="/general.js"></script>
<script type="text/javascript" src="/popup.js"></script>
<script>
<% socat_status(); %>
<% login_state_hook(); %>
var $j = jQuery.noConflict();

function initial(){
	show_banner(2);
	show_menu(5, 15, 1);
	show_footer();
	fill_status(socat_status());
	refresh_log();
}

function fill_status(code){
	var stext = "未知";
	if (code == 0) stext = "<#Stopped#>";
	else stext = "<#Running#>";
	document.getElementById("socat_state").innerHTML =
		'<span class="label label-' + (code != 0 ? 'success' : 'warning') + '">' + stext + '</span>';
}

function refresh_log(){
	$j.get("/SOCAT_log_raw.asp?ts=" + new Date().getTime(), function(d){
		document.getElementById("socat_log").innerHTML = d;
	});
}

function submit_action(act){
	document.form.connect_action.value = act;
	document.form.submit();
}
</script>
</head>
<body onload="initial();" onunLoad="return unload_body();">

<div class="wrapper">
  <div class="container-fluid">
    <div class="row-fluid">
      <div class="span3"><center><div id="logo"></div></center></div>
      <div class="span9"><div id="TopBanner"></div></div>
    </div>
  </div>

  <div class="container-fluid">
    <div class="row-fluid">
      <div class="span12">
        <div class="box well grad_colour_dark_blue">
          <h2 class="box_head round_top">socat 端口转发</h2>
          <div class="round_bottom">
            <div id="tabMenu" class="submenuBlock"></div>

            <div class="alert alert-info" style="margin:10px 0;">
              服务状态: <span id="socat_state">…</span>
              &nbsp;&nbsp;|&nbsp;&nbsp;
              <a href="javascript:void(0);" onclick="refresh_log();">刷新日志</a>
            </div>

            <form method="post" name="form" action="SOCAT_action.asp">
              <input type="hidden" name="connect_action" value="">

              <table class="table table-bordered" style="margin-bottom:6px;">
                <tr>
                  <th width="33%">转发规则配置</th>
                  <td>
                    <textarea name="config_text" style="width:96%;height:220px;font-family:Consolas,monospace;font-size:12px;"><% socat_config(); %></textarea>
                    <div class="help-block">
                      每行一条规则，字段用空格分隔：
                      <code>启用 协议 本地端口 目标地址 目标端口 备注</code><br>
                      启用: <code>1</code>=开 <code>0</code>=关；
                      协议: <code>tcp</code> / <code>udp</code>；备注不能含空格。<br>
                      示例: <code>1 tcp 8080 192.168.1.100 80 web_server</code>
                    </div>
                  </td>
                </tr>
              </table>

              <center style="margin:12px 0;">
                <input type="button" class="btn btn-primary" value="保存并重启服务" onclick="submit_action('SaveApply');">
                <input type="button" class="btn" value="仅保存" onclick="submit_action('Save');">
                <input type="button" class="btn" value="启动服务" onclick="submit_action('Start');">
                <input type="button" class="btn" value="停止服务" onclick="submit_action('Stop');">
              </center>
            </form>

            <h4>运行日志</h4>
            <pre id="socat_log" style="white-space:pre-wrap;font-size:12px;max-height:280px;overflow:auto;">(loading...)</pre>

          </div>
        </div>
      </div>
    </div>
  </div>
</div>

<div id="footer"></div>
</body>
</html>