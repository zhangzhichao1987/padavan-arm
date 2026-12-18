<!DOCTYPE html>
<html>
<head>
<title><#Web_Title#> - 阿里云 DDNS</title>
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
<% aliddns_status(); %>
<% login_state_hook(); %>
var $j = jQuery.noConflict();

function initial(){
	show_banner(2);
	show_menu(5, 17, 1);
	show_footer();
	fill_status(aliddns_status());
	refresh_log();
}

function fill_status(code){
	var stext = "未启用";
	if (code == 1) stext = "已启用";
	document.getElementById("ali_state").innerHTML =
		'<span class="label label-' + (code == 1 ? 'success' : 'warning') + '">' + stext + '</span>';
}

function refresh_log(){
	$j.get("/ALIDDNS_log_raw.asp?ts=" + new Date().getTime(), function(d){
		document.getElementById("ali_log").innerHTML = d;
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
          <h2 class="box_head round_top">阿里云 DDNS</h2>
          <div class="round_bottom">
            <div id="tabMenu" class="submenuBlock"></div>

            <div class="alert alert-info" style="margin:10px 0;">
              服务状态: <span id="ali_state">…</span>
              &nbsp;&nbsp;|&nbsp;&nbsp;
              <a href="javascript:void(0);" onclick="refresh_log();">刷新日志</a>
            </div>

            <form method="post" name="form" action="ALIDDNS_action.asp">
              <input type="hidden" name="connect_action" value="">

              <table class="table table-bordered" style="margin-bottom:6px;">
                <tr>
                  <th width="25%">配置 (aliddns.conf)</th>
                  <td>
                    <textarea name="ali_conf" style="width:96%;height:260px;font-family:Consolas,monospace;font-size:12px;"><% aliddns_config(); %></textarea>
                    <div class="help-block">
                      每行 <code>key=value</code>。<code>enable=1</code> 启用；<br>
                      必填：<code>access_key_id</code> / <code>access_key_secret</code> /
                      <code>domain</code>（根域名）/ <code>sub_domain</code>（子域名，<code>@</code> 表示根）/ <code>record_type</code>（A 或 AAAA）；<br>
                      <code>auto_ip=1</code> 时自动探测公网 IP，<code>auto_ip=0</code> 时使用 <code>fixed_ip</code>。
                    </div>
                  </td>
                </tr>
              </table>

              <center style="margin:12px 0;">
                <input type="button" class="btn btn-primary" value="保存并立即更新" onclick="submit_action('SaveApply');">
                <input type="button" class="btn" value="仅保存" onclick="submit_action('Save');">
                <input type="button" class="btn" value="立即更新一次" onclick="submit_action('Update');">
              </center>
            </form>

            <h4>运行日志</h4>
            <pre id="ali_log" style="white-space:pre-wrap;font-size:12px;max-height:280px;overflow:auto;">(loading...)</pre>

          </div>
        </div>
      </div>
    </div>
  </div>
</div>

<div id="footer"></div>
</body>
</html>