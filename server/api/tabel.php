<?php
	// Berik POS программасы: табель-календарь, жұмысшы беті, компания денсаулығы, өтініштер (user 2026-12-23). Логикасы: team/tabel_lib.php.
	//   tabel&m=YYYY-MM[&u=ID]  айдың календары; u берілмесе — өзінікі, берілсе жұмысшы беті (өз мамандарын көретінге)
	//   tabel_set, tabel_fix    демалыс кестесі, күн түрі, уақытын түзету — тек Директор
	//   health&gm=w|m&d=        денсаулық, ТОП, мамандарды салыстыру
	//   reqs, req_add, req_del  жұмысшының өз өтініштері; Директорға reqs бәрін береді, req_set — жауабы
	if (!isset($user_id, $company)) exit;
	require_once __DIR__.'/../team/lib.php';
	require_once __DIR__.'/../team/att_lib.php';
	require_once __DIR__.'/../team/tabel_lib.php';
	mysqli_report(MYSQLI_REPORT_OFF);
	zpay::tpl_table(); zpay::shift_table(); zpay::roles($company); att::tables(); tabel::tables();

	$t_can = has_sec('team') ? zpay::shift_can($company, $user_id, $user_right['positions_id']) : [];
	$t_boss = api_boss(); $t_see = function ($p) use ($t_can) { return $t_can === true || in_array($p, (array)$t_can, true); };
	$t_role = function ($p) use ($company) { return w_role(@zpay::roles($company)[$p['pos']]['name'], $p['sys']); };
	$t_out = function ($e) { $e === '' ? out(['ok' => true]) : out(['ok' => false, 'error' => 'text', 'text' => $e], 400); };
	if (in_array($a, ['tabel_set', 'tabel_fix', 'req_add', 'req_del', 'req_set'], true) && $_SERVER['REQUEST_METHOD'] !== 'POST') fail('method', 405);
	if (in_array($a, ['tabel_set', 'tabel_fix', 'req_set'], true) && !$t_boss) fail('no_access', 403);
	$people = att::people($company);

	switch ($a) {
		case 'tabel':
			$u = (int)@$_GET['u']; $own = !$u || $u === $user_id; if ($own) $u = $user_id;
			$p = $people[$u] ?? null; if (!$p) fail('not_found', 404);
			if (!$own && !$t_see($p['pos'])) fail('no_access', 403);
			$today = att::bday(); $m = preg_match('/^20\d{2}-(0[1-9]|1[0-2])$/', (string)@$_GET['m']) ? $_GET['m'] : substr($today, 0, 7);
			$r = tabel::month($company, [$u => $p], $m)[$u]; $rl = zpay::roles($company)[$p['pos']] ?? null; $me = null;
			if (!$own) {
				$usr = mysqli_fetch_assoc(db::query("select phone, img from user where id = '$u'"));
				$fd = mysqli_fetch_row(db::query("select min(day) from company_staff_att where company_id = '$company' and user_id = '$u'"));
				$end = date('Y-m-d', strtotime("$m-01 +1 month"));
				$tk = mysqli_fetch_row(db::query("select count(*) from company_staff_task_done d inner join company_staff_task t on t.id = d.task_id where t.company_id = '$company' and d.user_id = '$u' and d.dt >= '$m-01 06:00:00' and d.dt < '$end 06:00:00'"));
				$me = ['id' => $u, 'name' => $p['name'], 'role' => $t_role($p), 'phone' => (string)@$usr['phone'], 'img' => @$usr['img'] ? '/assets/uploads/users/'.$usr['img'] : '', 'since' => (string)@$fd[0], 'tasks' => (int)$tk[0], 'courier' => (int)$p['sys'] === 6, 'pay' => null];
				if ($t_boss) {
					zpay::table(); zpay::payout_table(); zpay::adj_table();
					$b = zpay::balances($company, "$m-01", $end, $today)[mb_strtolower($p['name'])] ?? ['acc' => 0, 'bal' => 0];
					if ((int)$p['sys'] === 6) { $f = 0; foreach (zpay::courier_fact($company, $company_d['delivery_price'], $u, "$m-01", $end)[$u] ?? [] as $x) $f += $x[0]; $me['pay'] = ['acc' => $f, 'bal' => null]; }
					else $me['pay'] = ['acc' => (int)$b['acc'], 'bal' => (int)$b['bal']];
				}
			}
			$sc = tabel::score(['ok' => $r['sum']['work'] - $r['sum']['late'], 'late' => $r['sum']['late'], 'miss' => $r['sum']['miss']]);
			out(['ok' => true, 'm' => $m, 'day' => $today, 'now' => time(), 'edit' => $t_boss, 'start' => $rl ? att::hm(@$rl['start_t']) : '', 'score' => $sc, 'who' => $me] + $r);

		case 'tabel_set':
			$u = in_i('u'); if (!isset($people[$u])) fail('not_found', 404);
			$t_out(isset($api_in['rule']) ? tabel::set_rule($company, $user_id, $u, in_s('rule')) : tabel::set_days($company, $user_id, $u, in_s('day'), in_s('till'), in_s('v')));

		case 'tabel_fix':
			$t_out(tabel::fix($company, $user_id, in_i('id'), in_i('u'), in_s('day'), in_s('in'), in_s('out')));

		case 'health':
			if ($t_can !== true && !$t_can) fail('no_access', 403);
			$people = array_filter($people, function ($p) use ($t_see) { return $t_see($p['pos']); });
			$today = att::bday(); $gm = @$_GET['gm'] === 'w' ? 'w' : 'm';
			$d = preg_match('/^20\d{2}-\d{2}-\d{2}$/', (string)@$_GET['d']) && strtotime($_GET['d']) && $_GET['d'] <= $today ? $_GET['d'] : $today;
			$r = tabel::health($company, $people, $gm, $d);
			foreach ($r['people'] as $i => $x) $r['people'][$i]['role'] = $t_role($people[$x['id']]);
			foreach ($r['groups'] as $i => $x) $r['groups'][$i]['name'] = w_role(zpay::pos_name($x['pos']), 0);
			foreach ($r['no_start'] as $i => $x) $r['no_start'][$i] = w_role($x, 0);
			out(['ok' => true, 'gm' => $gm, 'day' => $today] + $r);

		case 'reqs':
			$all = $t_boss; $l = tabel::req_list($company, $all ? '1' : "user_id = '$user_id'");
			foreach ($l as $i => $x) { $l[$i]['name'] = $all ? (string)($people[$x['u']]['name'] ?? user_name($x['u'])) : ''; $l[$i]['role'] = $all && isset($people[$x['u']]) ? $t_role($people[$x['u']]) : ''; $l[$i]['by'] = $x['by'] ? user_name($x['by']) : ''; }
			out(['ok' => true, 'day' => att::bday(), 'boss' => $all, 'list' => $l]);

		case 'req_add':
			if ($t_boss || !isset($people[$user_id])) fail('no_access', 403);
			$t_out(tabel::req_add($company, $user_id, $api_in));

		case 'req_del': // жауап берілмей тұрып қайтып алу
			db::query("delete from company_staff_req where id = '".in_i('id')."' and company_id = '$company' and user_id = '$user_id' and st = 0");
			if (mysqli_affected_rows(db::$connect) < 1) fail('locked', 409);
			out(['ok' => true]);

		case 'req_set':
			$t_out(tabel::req_set($company, $user_id, in_i('id'), !empty($api_in['yes']), in_s('note')));
	}
