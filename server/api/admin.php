<?php
	// Berik POS программасы: Админнің (Басқарушы) екі негізгі жұмысы (user 2026-12-23: «Смен қою, отчет қабылдау») — тек 3-рөлге.
	// Смена: админдегі Смена бетінің ережесі (team/zp_get.php a=shift): кімді белгілей алатынын zpay::shift_can шешеді, болашақ күн жоқ.
	// Отчет: Касса бетіндегі курьер есебі (kassa/cday_lib.php). Қабылданған есепті Админ аша алмайды, вебтегідей (kassa/cday_get.php undo).
	// Жалақы сомасы программаға жіберілмейді. api/index.php ішінен қосылады.
	if (!isset($user_id, $company)) exit;
	if (!api_admin()) fail('no_access', 403);
	mysqli_report(MYSQLI_REPORT_OFF);

	$ad_today = date('Y-m-d', time() - 6 * 3600); // жұмыс күні 06:00-ден
	$ad_day = function ($d) use ($ad_today) { return preg_match('/^20\d{2}-\d{2}-\d{2}$/', (string)$d) && date('Y-m-d', strtotime($d)) === $d && $d <= $ad_today ? $d : ''; };
	if (in_array($a, ['duty_set', 'report_save'], true) && $_SERVER['REQUEST_METHOD'] !== 'POST') fail('method', 405);

	// ---------- Смена ----------
	if ($a == 'duty' || $a == 'duty_set') {
		require_once __DIR__.'/../opiu/lib.php';
		require_once __DIR__.'/../team/lib.php';
		require_once __DIR__.'/../team/att_lib.php';
		rnp_table(); zpay::table(); zpay::tpl_table(); zpay::shift_table(); att::tables();
		$can = zpay::shift_can($company, $user_id, $user_right['positions_id']);
		$grp = []; // маман → тобы: тек осы адам белгілей алатындары
		foreach (zpay::shift_groups($company) as $k => $g) if ($can === true || in_array($k, (array)$can, true)) $grp[$k] = ['name' => w_role($g[0], 0), 'people' => []];
		$staff = array_filter(zpay::tpl_get($company), function ($w) use ($grp) { return isset($grp[$w['pos']]) && (zpay::pos_rk($w['pos']) === '' || !isset($w['zp']) || (int)$w['zp']); });

		if ($a == 'duty_set') {
			$d = $ad_day(in_s('day')); if ($d === '') fail('day');
			$w = null; foreach ($staff as $x) if ((int)$x['id'] === in_i('id')) $w = $x;
			if (!$w) fail('no_access', 403);
			zpay::shift_set($company, rnp_col_ok('company_pnl', 'branch_id'), $w['name'], $w['pos'], $d, !empty($api_in['on']), $user_id);
			out(['ok' => true]);
		}

		$d = $ad_day(@$_GET['day']) ?: $ad_today;
		$on = []; $q = db::query("select name, hours from company_staff_shift where company_id = '$company' and day = '$d'");
		while ($q && $r = mysqli_fetch_assoc($q)) $on[mb_strtolower($r['name'])] = $r['hours'] === null ? 0 : (float)$r['hours'];
		// программадан «Келдім» басқандар: келген, кеткен уақыты
		$att = []; $q = db::query("select user_id, min(in_dt) i, max(out_dt) o, sum(out_dt is null) op from company_staff_att where company_id = '$company' and day = '$d' group by user_id");
		while ($q && $r = mysqli_fetch_assoc($q)) $att[(int)$r['user_id']] = [strtotime($r['i']), (int)$r['op'] ? 0 : (int)strtotime((string)$r['o'])];
		$n = 0;
		foreach ($staff as $w) {
			$k = mb_strtolower($w['name']); $t = $att[(int)@$w['user_id']] ?? [0, 0]; $s = isset($on[$k]); if ($s) $n++;
			$grp[$w['pos']]['people'][] = ['id' => (int)$w['id'], 'name' => $w['name'], 'on' => $s, 'hours' => $s ? $on[$k] : 0, 'in' => $t[0], 'out' => $t[1]];
		}
		out(['ok' => true, 'day' => $d, 'today' => $ad_today, 'n' => $n, 'groups' => array_values(array_filter($grp, function ($g) { return $g['people']; }))]);
	}

	// ---------- Отчет: курьерлердің күндік есебі ----------
	require_once __DIR__.'/../kassa/cday_lib.php';
	if (!cday::ready()) fail('server', 500);
	// ашық касса (kassa/index.php ережесі); курьер тапсырған қолма-қол осыған жазылады
	$ad_box = function ($make = false) use ($company, $user_id) {
		$r = mysqli_fetch_assoc(db::query("select id from report_1 where paid = 0 and company_id = '$company' order by id desc limit 1"));
		if ($r || !$make) return $r ? (int)$r['id'] : 0;
		$id = (int)@mysqli_fetch_row(db::query("select max(id) from report_1"))[0] + 1;
		return db::query("insert into report_1 (id, user_id, company_id) values ('$id', '$user_id', '$company')") ? $id : 0;
	};

	if ($a == 'report_save') {
		$d = $ad_day(in_s('day')); $uid = in_i('id'); $cash = in_i('cash');
		if ($d !== $ad_today) fail('day'); // өткен күн 06:00-де өзі жабылады (ksnap::close)
		if (!isset(cday::couriers($company)[$uid])) fail('not_found', 404);
		$box = $ad_box(true); if (!$box) fail('server', 500);
		$r = cday::calc($company, $uid, $d, $box);
		if ((int)$r['to_cashbox'] !== in_i('box') || (int)$r['orders'] !== in_i('n')) fail('changed', 409); // Админ көрген сан ескіріп қалса, қабылданбайды
		if (!cday::get($company, $uid, $d)) {
			if ($cash < 0 || $cash > max(0, (int)$r['to_cashbox'])) fail('cash');
			if (mysqli_num_rows(db::query("select id from report_сourier where report_id = '$box' and сourier_id = '$uid' limit 1"))) db::query("update report_сourier set cash = '$cash' where report_id = '$box' and сourier_id = '$uid'");
			else db::query("insert into report_сourier (сourier_id, report_id, cash) values ('$uid', '$box', '$cash')");
		}
		if (!cday::save($company, $uid, $d, $box, $user_id)) fail('empty');
		out(['ok' => true]);
	}

	$d = $ad_day(@$_GET['day']) ?: $ad_today; $box = $ad_box();
	list($f, $t) = cday::range($d);
	$saved = cday::day_map($company, $d); $live = [];
	$q = db::query("select `сourier_id` uid, sum(order_status in (1, 8, 2, 11, 3)) op from retail_orders where ins_dt between '$f' and '$t' and company_id = '$company' and `сourier_id` > 0 and number is not null and order_status in (1, 8, 2, 11, 3, 4, 6) group by uid");
	while ($q && $r = mysqli_fetch_assoc($q)) $live[(int)$r['uid']] = (int)$r['op'];
	$cs = cday::couriers($company); $l = []; $sum = ['n' => 0, 'box' => 0, 'cash' => 0, 'kaspi' => 0, 'wait' => 0];
	foreach (array_unique(array_merge(array_keys($live), array_keys($saved))) as $uid) {
		$now = cday::calc($company, $uid, $d, $box); $s = $saved[$uid] ?? null; $r = $s ?: $now;
		$x = ['id' => (int)$uid, 'name' => trim((string)($cs[$uid] ?? user_name($uid))), 'open' => $live[$uid] ?? 0];
		foreach (['orders' => 'n', 'total' => 'total', 'pay_qr' => 'pre', 'pay_cash' => 'got', 'c_cash' => 'c_cash', 'c_kaspi' => 'c_kaspi', 'salary' => 'salary', 'to_cashbox' => 'box', 'cash' => 'cash', 'kaspi' => 'kaspi'] as $k => $o) $x[$o] = (int)$r[$k];
		$x['saved'] = (bool)$s; $x['by'] = $s && $s['accepted_by'] ? user_name($s['accepted_by']) : ''; $x['at'] = $s ? strtotime($s['upd_dt'] ?: $s['ins_dt']) : 0;
		// қабылдағаннан кейін тапсырыс өзгерсе: қайта қабылдауға болады, қолма-қолы бұрынғысы қалады
		$x['now'] = $s && ((int)$now['orders'] !== $x['n'] || (int)$now['to_cashbox'] !== $x['box']) ? ['n' => (int)$now['orders'], 'box' => (int)$now['to_cashbox']] : null;
		$x['can'] = $d === $ad_today && isset($cs[$uid]) && ($s ? (bool)$x['now'] : $x['n'] > 0);
		foreach (['n', 'box'] as $k) $sum[$k] += $x[$k];
		if ($s) { $sum['cash'] += $x['cash']; $sum['kaspi'] += $x['kaspi']; } elseif ($x['n'] > 0) $sum['wait']++;
		$l[] = $x;
	}
	usort($l, function ($a, $b) { return [$a['saved'], $a['name']] <=> [$b['saved'], $b['name']]; });
	out(['ok' => true, 'day' => $d, 'today' => $ad_today, 'sum' => $sum, 'couriers' => $l]);
