<?php
	// Berik POS программасы: «Жалақы» беті (user 2026-12-23). Әр адам ТЕК өз жалақысын көреді: кім екені токеннен алынады, сұраудан ат та, id де оқылмайды.
	// Сандар админдегі Жалақы бетімен бірдей (team/lib.php zpay: company_staff_pay, _adj, _payout). Курьер — факт бойынша: сақталған күндік есеп
	// (courier_day_report), болмаса тапсырыстардан, ОПиУ-дағы формула (opiu/lib.php rnp_net). Тек оқу.
	// GET a=pay&m=YYYY-MM. api/index.php ішінен қосылады.
	if (!isset($user_id, $company)) exit;
	if (api_boss()) fail('no_access', 403); // Директордың жалақысы бұл тізімде жүргізілмейді
	require_once __DIR__.'/../team/lib.php';
	require_once __DIR__.'/../team/att_lib.php';
	mysqli_report(MYSQLI_REPORT_OFF);
	zpay::table(); zpay::tpl_table(); zpay::payout_table(); zpay::shift_table(); zpay::adj_table();

	const PAY_MONTHS = 6;
	$today = date('Y-m-d', time() - 6 * 3600); $cur = substr($today, 0, 7);
	$m = preg_match('/^20\d{2}-(0[1-9]|1[0-2])$/', (string)@$_GET['m']) && $_GET['m'] <= $cur ? $_GET['m'] : $cur;
	$m_start = "$m-01"; $m_end = date('Y-m-d', strtotime("$m_start +1 month"));
	$from = date('Y-m-d', strtotime("$m_start -".(PAY_MONTHS - 1)." month")); // динамика: таңдалған ай және алдыңғы 5 ай

	// Жалақы тізіміндегі жазуы. Байланбаған болса жүйедегі аты алынады («Келдім» сменаны сол атпен жазады),
	// бірақ тізімде сол атты басқа жазба тұрса, ол бөтен адам болуы мүмкін: көрсетілмейді
	$tpl = mysqli_fetch_assoc(db::query("select * from company_staff_pay_tpl where company_id = '$company' and user_id = '$user_id' and arh = 0 limit 1")) ?: null;
	$name = $tpl ? (string)$tpl['name'] : (string)att::worker($company, $user_id)['name'];
	$low = mb_strtolower($name); $n = esc($name);
	if (!$tpl && mysqli_num_rows(db::query("select id from company_staff_pay_tpl where company_id = '$company' and name = '$n' limit 1"))) $name = '';
	// салыстыру балансқа ұқсап кіші әріппен: базаның салыстыруы кейбір әріпті бірдей деп санайды
	$rows = function ($sql) use ($low, $name) { $o = []; if ($name === '') return $o; $q = db::query($sql); while ($q && $r = mysqli_fetch_assoc($q)) if (mb_strtolower($r['name']) === $low) $o[] = $r; return $o; };

	$courier = in_array(6, $api_roles, true);
	$days = []; $months = [];
	for ($i = 0; $i < PAY_MONTHS; $i++) $months[date('Y-m', strtotime("$from +$i month"))] = 0;
	$day = function ($d) use (&$days) { if (!isset($days[$d])) $days[$d] = ['d' => $d, 'v' => 0, 'h' => null, 'n' => 0, 'b' => 0, 'f' => 0, 'p' => 0]; };
	$sum = ['acc' => 0, 'bonus' => 0, 'fine' => 0, 'paid' => 0];
	$put = function ($d, $v) use (&$days, &$months, &$sum, $day, $m_start, $m_end, $today) {
		if (isset($months[substr($d, 0, 7)])) $months[substr($d, 0, 7)] += $v;
		if ($d < $m_start || $d >= $m_end) return;
		$sum['acc'] += $v;
		if ($d <= $today) { $day($d); $days[$d]['v'] += $v; }
	};

	// смена бойынша (күндік, апталық, айлық төлем)
	$has = false; $now_v = null;
	foreach ($rows("select name, d_from, d_to, amount from company_staff_pay where company_id = '$company' and name = '$n' and d_from <= '$today' and d_from < '$m_end' and d_to >= '$from'") as $r) {
		$has = true;
		foreach (zpay::split($r['d_from'], $r['d_to'], $r['amount']) as $d => $v) { if ($d == $today) $now_v = (int)$now_v + $v; if ($d >= $from && $d < $m_end) $put($d, $v); }
	}
	foreach ($rows("select name, day, hours from company_staff_shift where company_id = '$company' and name = '$n' and day >= '$m_start' and day < '$m_end'") as $r)
		if (isset($days[$r['day']]) && $days[$r['day']]['v'] > 0) $days[$r['day']]['h'] = $r['hours'] !== null ? (float)$r['hours'] : zpay::shift_h($company);

	// курьер: факт
	if ($courier) {
		$fact = []; $fn = [];
		$bd = 'DATE(DATE_SUB(ins_dt, INTERVAL 6 HOUR))';
		$dp = (int)$company_d['delivery_price'];
		$q = db::query("select $bd as dd, count(*) as n, sum(pay_delivery) as pd from retail_orders where company_id = '$company' and number is not null and `сourier_id` = '$user_id'
			and order_status in (1, 8, 2, 11, 3, 4) and ins_dt >= '$from 06:00:00' and ins_dt < '$m_end 06:00:00' group by dd");
		while ($q && $r = mysqli_fetch_assoc($q)) { $fact[$r['dd']] = (int)$r['pd'] + (int)$r['n'] * $dp; $fn[$r['dd']] = (int)$r['n']; }
		if (mysqli_num_rows(sch::q("SHOW TABLES LIKE 'courier_day_report'"))) {
			$q = db::query("select `day`, salary, orders from courier_day_report where company_id = '$company' and courier_id = '$user_id' and `day` >= '$from' and `day` < '$m_end'");
			while ($q && $r = mysqli_fetch_assoc($q)) { $fact[$r['day']] = (int)$r['salary']; $fn[$r['day']] = (int)$r['orders']; }
		}
		foreach ($fact as $d => $v) { $put($d, $v); if (isset($days[$d])) $days[$d]['n'] = $fn[$d]; if ($d == $today) $now_v = (int)$now_v + $v; }
	}

	// бонус, штраф, берілгені
	$notes = [];
	foreach ($rows("select id, name, kind, day, amount, reason from company_staff_adj where company_id = '$company' and name = '$n' and day <= '$today' and day >= '$m_start' and day < '$m_end' order by day, id") as $r) {
		$b = $r['kind'] == 'b'; $a = (int)$r['amount']; $day($r['day']); $days[$r['day']][$b ? 'b' : 'f'] += $a; $sum[$b ? 'bonus' : 'fine'] += $a;
		$notes[] = ['k' => $b ? 'b' : 'f', 'd' => $r['day'], 'v' => $a, 'why' => (string)$r['reason']];
	}
	foreach ($rows("select id, name, day, amount from company_staff_payout where company_id = '$company' and name = '$n' and day <= '$today' and day >= '$m_start' and day < '$m_end' order by day, id") as $r) {
		$a = (int)$r['amount']; $day($r['day']); $days[$r['day']]['p'] += $a; $sum['paid'] += $a;
		$notes[] = ['k' => 'p', 'd' => $r['day'], 'v' => $a, 'why' => ''];
	}
	// Қалдық (барлық уақыттағы) — админдегі баған. Курьер ақысын кассамен есептескенде алады, сондықтан оған қалдық шықпайды
	$bal = null;
	if ($name !== '' && (!$courier || $has)) $bal = (int)(zpay::balances($company, $m_start, $m_end, $today)[$low]['bal'] ?? 0);

	usort($notes, function ($a, $b) { return $b['d'] <=> $a['d']; });
	ksort($days); $mo = []; foreach ($months as $k => $v) $mo[] = ['m' => $k, 'v' => $v];
	$rate = $tpl && (int)$tpl['zp'] ? (int)$tpl['amount'] : 0;
	out(['ok' => true, 'm' => $m, 'cur' => $m == $cur, 'day' => $today, 'fact' => $courier, 'linked' => $courier || $tpl || $has,
		'rate' => $rate, 'fmt' => $tpl && in_array(@$tpl['fmt'], ['w', 'm'], true) ? $tpl['fmt'] : 'd', 'today' => $now_v,
		'sum' => $sum + ['bal' => $bal], 'days' => array_values(array_reverse($days)), 'notes' => $notes, 'months' => $mo]);
