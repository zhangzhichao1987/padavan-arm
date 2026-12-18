<!DOCTYPE html>
<html>
<head><title><#Web_Title#> - PassWall 日志</title>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8">
<meta http-equiv="refresh" content="10">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/bootstrap.min.css">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/main.css">
<script type="text/javascript" src="/jquery.js"></script>
<script type="text/javascript" src="/bootstrap/js/bootstrap.min.js"></script>
<script type="text/javascript" src="/state.js"></script>
<script type="text/javascript" src="/general.js"></script>
<script>var $j=jQuery.noConflict();function initial(){show_banner(2);show_menu(5, 16, 2);show_footer();}</script>
</head>
<body onload="initial();" onUnLoad="return unload_body();">
<div class="wrapper"><div class="container-fluid"><div class="row-fluid"><div class="span3"><center><div id="logo"></div></center></div><div class="span9"><div id="TopBanner"></div></div></div></div>
<div class="container-fluid"><div class="row-fluid"><div class="span12"><div class="box well grad_colour_dark_blue"><h2 class="box_head round_top">PassWall 运行日志</h2><div class="round_bottom"><div id="tabMenu" class="submenuBlock"></div><pre style="white-space: pre-wrap; font-size: 12px;"><% passwall_log(); %></pre></div></div></div></div></div></div></div>
<div id="footer"></div>
</body>
</html>