<?php
	// Минуттық жұмыс (Plesk ▸ Scheduled Tasks ▸ Run a PHP script, * * * * *): программа жабық тұрғанда да хабарлама барсын деп
	// жаңа тапсырыс, кешігу, мерзім қаралады (config/push.php). Браузерден ашылмайды.
	if (!empty($_SERVER['REQUEST_METHOD'])) { http_response_code(404); exit; }
	chdir(__DIR__); $_SERVER['DOCUMENT_ROOT'] = dirname(__DIR__);
	$_SERVER['HTTP_HOST'] = $_SERVER['HTTP_HOST'] ?? 'cron'; $_SERVER['REQUEST_URI'] = $_SERVER['REQUEST_URI'] ?? '/api/';
	ini_set('session.use_cookies', '0'); set_time_limit(70);
	ob_start(); include __DIR__.'/../config/core.php'; ob_end_clean();
	require_once __DIR__.'/../config/push.php';
	mysqli_report(MYSQLI_REPORT_OFF);
	if (session_status() === PHP_SESSION_ACTIVE) session_destroy();
	push::tables();
	$end = time() + 45; // минут ішінде 4 рет, 15 секундтан: тапсырыс кешікпей барады
	do {
		$t = time(); $q = db::query('select distinct company_id c from company_staff_push_dev'); $l = [];
		while ($q && $r = mysqli_fetch_row($q)) $l[] = (int)$r[0];
		foreach ($l as $c) push::tick($c);
		push::flush();
		if (!$l || !push::conf() || time() + 15 > $end) break;
		sleep(max(1, 15 - (time() - $t)));
	} while (true);
