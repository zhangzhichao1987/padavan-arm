<!DOCTYPE html>
<html>
<head>
<title><#Web_Title#> - PassWall 透明代理</title>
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
<% passwall_status(); %>
<% login_state_hook(); %>
var $j = jQuery.noConflict();

function initial(){
	show_banner(2);
	show_menu(5, 16, 1);
	show_footer();
	fill_status(passwall_status());
	refresh_log();
}

function fill_status(code){
	var stext = "<#Stopped#>";
	if (code != 0) stext = "<#Running#>";
	document.getElementById("pw_state").innerHTML =
		'<span class="label label-' + (code != 0 ? 'success' : 'warning') + '">' + stext + '</span>';
}

function refresh_log(){
	$j.get("/PASSWALL_log_raw.asp?ts=" + new Date().getTime(), function(d){
		document.getElementById("pw_log").innerHTML = d;
	});
}

function submit_action(act){
	document.form.connect_action.value = act;
	document.form.submit();
}
</script>
</head>
<body onload="initial();" onUnLoad="return unload_body();">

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
          <h2 class="box_head round_top">PassWall 透明代理</h2>
          <div class="round_bottom">
            <div id="tabMenu" class="submenuBlock"></div>

            <div class="alert alert-info" style="margin:10px 0;">
              服务状态: <span id="pw_state">…</span>
              &nbsp;&nbsp;|&nbsp;&nbsp;
              <a href="javascript:void(0);" onclick="refresh_log();">刷新日志</a>
            </div>

            <form method="post" name="form" action="PASSWALL_action.asp">
              <input type="hidden" name="connect_action" value="">

              <table class="table table-bordered" style="margin-bottom:6px;">
                <tr>
                  <th width="25%">主配置 (passwall.conf)</th>
                  <td>
                    <textarea name="pw_conf" style="width:96%;height:110px;font-family:Consolas,monospace;font-size:12px;"><% passwall_config(); %></textarea>
                    <div class="help-block">
                      <code>enable</code>: 1=启用 0=停用；
                      <code>node_id</code>: 当前节点序号；
                      <code>mode</code>: global / chnroute / gfwlist
                    </div>
                  </td>
                </tr>
                <tr>
                  <th>节点列表 (nodes.txt)</th>
                  <td>
                    <textarea name="pw_nodes" style="width:96%;height:200px;font-family:Consolas,monospace;font-size:12px;"><% passwall_nodes(); %></textarea>
                    <div class="help-block">
                      每行一条，字段用 <code>|</code> 分隔：
                      <code>类型|名称|服务器|端口|密码|加密方法|协议|混淆|备注</code><br>
                      类型支持 <code>ss</code> / <code>ssr</code> / <code>trojan</code>。
                      <code>#</code> 开头为注释。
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
            <pre id="pw_log" style="white-space:pre-wrap;font-size:12px;max-height:280px;overflow:auto;">(loading...)</pre>

          </div>
        </div>
      </div>
    </div>
  </div>
</div>

<div id="footer"></div>
</body>
</html>