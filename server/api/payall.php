<?php
	// Berik POS программасы: барлық жұмысшының жалақысы (user 2026-12-23: «бәрінің жалақысы, жалпы сомасы, іздеу») — тек Директорға.
	// Сандар админдегі Жалақы бетімен бірдей (team/zp.php ?t=zp, zpay::balances), курьер — факт (zpay::courier_fact).
	//   pay_all&m=YYYY-MM   тізім мен қосындысы
	//   pay_add (POST)      kind: p берілді, a аванс, b бонус, f штраф; t не n — кімге; day, amount, why
	//   pay_del (POST)      kind: p, b, f; id
	if (!isset($user_id, $company)) exit;
	if (!api_boss()) fail('no_access', 403);
	require_once __DIR__.'/../opiu/lib.php';
	require_once __DIR__.'/../team/lib.php';
	require_once __DIR__.'/../team/att_lib.php';
	mysqli_report(MYSQLI_REPORT_OFF);
	rnp_table(); zpay::table(); zpay::tpl_table(); zpay::payout_table(); zpay::shift_table(); zpay::adj_table();
	$today = att::bday(); $has_b = rnp_col_ok('company_pnl', 'branch_id');

	if ($a == 'pay_add' || $a == 'pay_del') {
		if ($_SERVER['REQUEST_METHOD'] !== 'POST') fail('method', 405);
		$k = in_s('kind');
		if ($a == 'pay_del') {
			if ($k == 'p') zpay::payout_del($company, in_i('id')); elseif ($k == 'b' || $k == 'f') zpay::adj_del($company, $has_b, in_i('id'), $user_id); else fail('kind');
			out(['ok' => true]);
		}
		if (!in_array($k, ['p', 'a', 'b', 'f'], true)) fail('kind');
		$s = in_i('amount'); if ($s <= 0 || $s > 100000000) fail('amount');
		$d = in_s('day') ?: $today; if (!preg_match('/^20\d{2}-\d{2}-\d{2}$/', $d) || date('Y-m-d', strtotime($d)) !== $d || $d > $today) fail('day');
		if (in_i('t')) $nm = (string)@mysqli_fetch_row(db::query("select name from company_staff_pay_tpl where company_id = '$company' and id = '".in_i('t')."'"))[0];
		else { $nm = zpay::clean_name(in_s('n')); if (!isset(zpay::balances($company, $today, $today, $today)[mb_strtolower($nm)])) $nm = ''; }
		if ($nm === '') fail('not_found', 404);
		$ok = $k == 'p' || $k == 'a' ? zpay::payout_add($company, $nm, $d, $s, $k == 'a', $user_id)
			: zpay::adj_add($company, $has_b, $k, $nm, $d, $s, mb_substr(trim(strip_tags(in_s('why'))), 0, 200), $user_id);
		if (!$ok) fail('error', 500);
		out(['ok' => true]);
	}

	$cur = substr($today, 0, 7);
	$m = preg_match('/^20\d{2}-(0[1-9]|1[0-2])$/', (string)@$_GET['m']) && $_GET['m'] <= $cur ? $_GET['m'] : $cur;
	$from = "$m-01"; $end = date('Y-m-d', strtotime("$from +1 month"));
	$bal = zpay::balances($company, $from, $end, $today); $l = [];
	// жұмыс күндері мен сағаты
	$dn = []; $q = db::query("select name, count(distinct d_from) n from company_staff_pay where company_id = '$company' and fmt = 'd' and amount > 0 and name is not null and d_from >= '$from' and d_from < '$end' group by name");
	while ($q && $r = mysqli_fetch_assoc($q)) $dn[mb_strtolower($r['name'])] = (int)$r['n'];
	$hs = []; $sh = zpay::shift_h($company); $q = db::query("select name, sum(IFNULL(hours, '$sh')) h from company_staff_shift where company_id = '$company' and day >= '$from' and day < '$end' group by name");
	while ($q && $r = mysqli_fetch_assoc($q)) $hs[mb_strtolower($r['name'])] = round((float)$r['h'], 1);
	$put = function ($t, $u, $name, $role, $fmt, $rate, $arh) use (&$l, $bal, $dn, $hs) {
		$k = mb_strtolower($name); $b = $bal[$k] ?? ['acc' => 0, 'bonus' => 0, 'fine' => 0, 'paid' => 0, 'bal' => 0];
		$l[$k] = ['t' => $t, 'u' => $u, 'name' => $name, 'role' => $role, 'fmt' => $fmt, 'rate' => $rate, 'days' => $dn[$k] ?? 0, 'hours' => $fmt == 'h' ? ($hs[$k] ?? 0) : 0, 'n' => 0, 'fact' => false, 'arh' => $arh] + $b;
	};
	$fact = zpay::courier_fact($company, $company_d['delivery_price'], 0, $from, $end); $c_in = [];
	foreach (zpay::tpl_get($company, true) as $w) {
		$k = mb_strtolower($w['name']); $arh = (int)@$w['arh'] === 1; $u = (int)@$w['user_id']; $zp = zpay::pos_rk($w['pos']) !== '' && (int)$w['zp'];
		$b = $bal[$k] ?? null; $mv = $b && ($b['bal'] || $b['acc'] || $b['paid'] || $b['bonus'] || $b['fine']);
		if ($u && isset($fact[$u]) && !$zp) $c_in[$u] = $k; elseif (($arh || !$zp) && !$mv) continue;
		if (isset($l[$k]) && $arh) continue;
		$put((int)$w['id'], $u, $w['name'], w_role(zpay::pos_name($w['pos']), 0), $zp ? (@$w['fmt'] ?: 'd') : '', $zp ? (int)$w['amount'] : 0, $arh);
	}
	foreach ($bal as $k => $b) if (!isset($l[$k]) && ($b['bal'] || $b['acc'] || $b['paid'] || $b['bonus'] || $b['fine'])) $put(0, 0, $k, '', '', 0, true); // тізімде жоқ адамдар
	foreach ($fact as $u => $ds) {
		$v = 0; $n = 0; $dd = 0; foreach ($ds as $x) { $v += $x[0]; $n += $x[1]; if ($x[0] > 0) $dd++; }
		if (!$v && !$n) continue;
		$k = $c_in[$u] ?? '';
		if ($k === '') { $nm = trim((string)att::worker($company, $u)['name']) ?: '#'.$u; $k = "c$u"; $l[$k] = ['t' => 0, 'u' => $u, 'name' => $nm, 'role' => w_role('', 6), 'fmt' => '', 'rate' => 0, 'hours' => 0, 'arh' => false, 'bonus' => 0, 'fine' => 0, 'paid' => 0]; }
		// курьер ақысын кассамен есептескенде алады: қалдық жүргізілмейді
		$l[$k] = ['fact' => true, 'acc' => $v, 'n' => $n, 'days' => $dd, 'bal' => null] + $l[$k];
	}
	$sum = ['acc' => 0, 'fact' => 0, 'bonus' => 0, 'fine' => 0, 'paid' => 0, 'bal' => 0];
	foreach ($l as $x) { $sum[$x['fact'] ? 'fact' : 'acc'] += $x['acc']; foreach (['bonus', 'fine', 'paid'] as $k) $sum[$k] += $x[$k]; $sum['bal'] += (int)$x['bal']; }
	$l = array_values($l);
	out(['ok' => true, 'm' => $m, 'cur' => $m == $cur, 'day' => $today, 'sum' => $sum, 'people' => $l]);
