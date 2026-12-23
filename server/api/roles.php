<?php
	// Berik POS программасы: рөл бөлімдерінің әрекеттері — Тапсырыстар, Кухня, Курьер, Команда. Рұқсат api/index.php-та тексеріліп қойған (roles_map.php).
	if (!isset($user_id, $company, $api_secs)) exit;

	$rl_day = "ins_dt BETWEEN '$start_cdate' and '$end_cdate' and company_id = '$company'";

	// Курьердің өз тапсырысы
	function my_order($id) {
		global $user_id;
		$o = own_order($id);
		if (!$o || (int)$o['order_type'] != 1 || (int)$o['сourier_id'] != $user_id) fail('not_found', 404);
		return $o;
	}

	switch ($a) {
		// ---------- Тапсырыстар: бүгінгі бәрі, тек қарау (толығы a=order) ----------
		case 'all':
			// 1.4.0: вебтегі Тапсырыстар беті. Күні, түрі, ашық / жабық, іздеу; карточкалар 30-дан келеді
			if (isset($_GET['full'])) {
				$dy = (string)@$_GET['day']; if (!preg_match('/^20\d{2}-\d{2}-\d{2}$/', $dy) || !strtotime($dy)) $dy = substr($start_cdate, 0, 10);
				$w = "company_id = '$company' and number is not null and ins_dt >= '$dy 06:00:00' and ins_dt < '".date('Y-m-d', strtotime("$dy +1 day"))." 06:00:00'";
				$tp = (int)@$_GET['type']; if (in_array($tp, [1, 2, 3, 4], true)) $w .= " and order_type = '$tp'";
				$s = null;
				if (api_boss()) { // ақша жиыны тек директорға; «Отказ» (5) кірмейді, 6 мен 10 — тек бізде қалған ақша (orders/index.php сияқты)
					$f = function ($c, $n) { return sch::col('retail_orders', $c) ? "COALESCE(SUM(IF(order_status in (5, 6, 10), 0, `$c`)), 0) `$n`" : "0 `$n`"; };
					$s = array_map('intval', mysqli_fetch_assoc(db::query("select SUM(order_status not in (5, 6, 10)) n, COALESCE(SUM(IF(order_status in (6, 10), kept_sum, IF(order_status = 5, 0, total))), 0) total, ".$f('pay_qr', 'qr').", ".$f('pay_cash', 'cash').", ".$f('pay_transfer', 'transfer').", ".$f('pay_delivery', 'delivery').", ".$f('pay_red', 'red').", ".$f('promo_discount', 'promo').", ".$f('pay_prepay', 'prepay')." from retail_orders where $w")) ?: []);
				}
				$cl = "order_status in (4, 5, 6, 10)";
				$c = array_map('intval', mysqli_fetch_assoc(db::query("select COUNT(*) `all`, SUM($cl) closed from retail_orders where $w")) ?: []);
				$q = mb_strtolower(trim((string)@$_GET['q'])); $st = (string)@$_GET['st'];
				if ($q !== '') {
					$lk = "'%".esc(addcslashes($q, '%_\\'))."%'"; $ph = preg_replace('/\D/', '', $q); $wn = ["number like $lk", "address like $lk"];
					if (strlen($ph) >= 3) $wn[] = "phone like '%".esc($ph)."%'";
					$w .= ' and ('.implode(' or ', $wn).')';
				} elseif ($st == 'open') $w .= " and not $cl"; elseif ($st == 'closed') $w .= " and $cl";
				$from = max(0, (int)@$_GET['from']); $l = [];
				$oq = db::query("select * from retail_orders where $w order by number desc, id desc limit $from, 31");
				while ($oq && $o = mysqli_fetch_assoc($oq)) $l[] = $o;
				$tn = type_names(); $tl = []; foreach ([1 => 'delivery', 2 => 'yourself', 4 => 'coffee', 3 => 'service'] as $i => $k) if (!empty($company_d[$k])) $tl[] = ['id' => $i, 'name' => $tn[$i]];
				out(['ok' => true, 'day' => $dy, 'today' => substr($start_cdate, 0, 10), 'sum' => $s, 'open' => $c['all'] - $c['closed'], 'closed' => $c['closed'], 'types' => $tl, 'more' => count($l) > 30, 'orders' => array_map('order_json', array_slice($l, 0, 30))]);
			}
			$q = db::query("select * from retail_orders where $rl_day and `paid` = 1 order by ins_dt desc, id desc limit 1000");
			$l = []; $tn = type_names(); $sn = st_names(); $sc = st_colors(); $sum = 0; $open = 0;
			while ($o = mysqli_fetch_assoc($q)) {
				$st = (int)$o['order_status']; $b = branch_row($o['branch_id']); $ph = substr(preg_replace('/\D/', '', (string)$o['phone']), -10);
				if (!in_array($st, [4, 5, 6, 10])) $open++;
				$l[] = ['id' => (int)$o['id'], 'number' => (string)@$b['code'].$o['number'], 'type' => (int)$o['order_type'], 'type_name' => (string)@$tn[(int)$o['order_type']], 'status' => $st,
					'status_name' => (string)@$sn[$st], 'status_color' => @$sc[$st] ?: '#10a96a', 'closed' => in_array($st, [4, 5, 6, 10]), 'time' => date('H:i', strtotime($o['ins_dt'])), 'preorder' => (string)$o['preorder_dt'],
					'total' => (int)$o['total'], 'phone' => strlen($ph) == 10 ? $ph : '', 'address' => (string)$o['address'], 'courier_name' => user_name($o['сourier_id'])];
			}
			out(['ok' => true, 'orders' => $l, 'open' => $open]);

		// ---------- Кухня (orders/kitchen/ сайтындағы кезек). Бағасы мен клиенттің нөмірі жіберілмейді ----------
		case 'kitchen':
			$ready = @$_GET['sort'] == 'ready';
			if ($ready) $q = db::query("select o.*, l.dt rdy from retail_orders o join (select x.order_id, max(x.ins_dt) dt from retail_orders_log x join retail_orders y on y.id = x.order_id
					where y.company_id = '$company' and y.ins_dt BETWEEN '$start_cdate' and '$end_cdate' and x.field = 'status' and x.new_value = '2' group by x.order_id) l on l.order_id = o.id
				where o.company_id = '$company' and o.ins_dt BETWEEN '$start_cdate' and '$end_cdate' and o.`paid` = 1 and o.order_type in (1, 2, 4) and o.order_status not in (1, 8, 5, 6, 10) order by l.dt desc limit 60");
			else $q = db::query("select * from retail_orders where $rl_day and `paid` = 1 and order_type in (1, 2, 4) and order_status in (1, 8) order by ins_dt asc, number asc");
			$l = []; $tn = type_names(); $sn = st_names(); $sc = st_colors();
			while ($o = mysqli_fetch_assoc($q)) {
				$st = (int)$o['order_status']; $b = branch_row($o['branch_id']); $it = [];
				$pq = db::query("select product_id, quantity from retail_orders_products where order_id = '".(int)$o['id']."' order by ins_dt asc");
				while ($p = mysqli_fetch_assoc($pq)) { $pd = product::product($p['product_id']); $it[] = ['name' => trim(strip_tags((string)@$pd['name_ru'])), 'qty' => (float)$p['quantity']]; }
				$l[] = ['id' => (int)$o['id'], 'number' => (string)@$b['code'].$o['number'], 'type' => (int)$o['order_type'], 'type_name' => (string)@$tn[(int)$o['order_type']], 'status' => $st, 'status_name' => (string)@$sn[$st],
					'status_color' => @$sc[$st] ?: '#10a96a', 'at' => strtotime($o['ins_dt']), 'ready_at' => $ready ? strtotime($o['rdy']) : 0, 'preorder' => (string)$o['preorder_dt'], 'table' => trim((string)@$o['table_name']), 'items' => $it,
					'note' => trim(implode(' · ', array_filter([trim(strip_tags((string)$o['additional'])), trim(strip_tags((string)$o['comment']))])))];
			}
			out(['ok' => true, 'now' => time(), 'orders' => $l]);

		// Жаңа (1) → Дайындалуда (8) → Дайын (2); қате басылса Дайын → Дайындалуда
		case 'kitchen_st':
			$o = own_order(in_i('id')); $to = in_i('st');
			if (!$o || !in_array((int)$o['order_type'], [1, 2, 4])) fail('not_found', 404);
			$cur = (int)$o['order_status'];
			if (!(($to == 8 && in_array($cur, [1, 2])) || ($to == 2 && in_array($cur, [1, 8])))) fail('locked', 409);
			move_status($o, $to);
			out(['ok' => true]);

		// ---------- Курьер (dlv сайтындағы orders/index.php мен get.php логикасы) ----------
		case 'my':
			$hist = @$_GET['sort'] == 'history'; $d = (string)@$_GET['day'];
			$f = $start_cdate; $t = $end_cdate;
			if ($hist && preg_match('/^20\d{2}-\d{2}-\d{2}$/', $d) && strtotime($d)) { $f = "$d 06:00:00"; $t = date('Y-m-d 06:00:00', strtotime("$d +1 day")); }
			$q = db::query("select * from retail_orders where ins_dt BETWEEN '$f' and '$t' and company_id = '$company' and order_type = 1 and `сourier_id` = '$user_id' and order_status in (".($hist ? '4, 6' : '1, 8, 2, 11, 3').") order by number ".($hist ? 'desc' : 'asc'));
			$l = []; $s = ['n' => 0, 'delivery' => 0, 'prepay' => 0, 'cash' => 0]; $dp = [];
			while ($o = mysqli_fetch_assoc($q)) {
				[$pre, $rest] = prepay_of($o); $st = (int)$o['order_status']; $s['n']++;
				$j = order_json($o); $j['rest'] = $rest; $j['can_take'] = in_array($st, [1, 8, 2, 11]); $j['can_done'] = $st == 3;
				$b = branch_row($o['branch_id']); $j['branch'] = (string)@$b['name'];
				if ($st == 6) { $k = min($pre, (int)$o['kept_sum']); $s['prepay'] += $k; $s['cash'] += (int)$o['kept_sum'] - $k; } // отказ: тек бізде қалған ақша
				else {
					$bk = (int)$o['branch_id'];
					if (!isset($dp[$bk])) $dp[$bk] = class_exists('bt') ? (int)bt::ot($company, $bk, $company_d)['delivery_price'] : (int)$company_d['delivery_price'];
					$pd = (int)$o['pay_delivery'] + $dp[$bk];
					$s['prepay'] += $pre; $s['delivery'] += $pd; $s['cash'] += $rest - $pd;
				}
				$l[] = $j;
			}
			$qu = null;
			if ($api_queue && !$hist) {
				$ql = cq::all($company, $start_cdate, $end_cdate); $qu = ['total' => count(array_filter($ql, function ($x) { return $x['st'] == 'queue'; }))];
				foreach ($ql as $x) if ($x['id'] == $user_id) $qu += ['on' => $x['on'], 'st' => $x['st'], 'pos' => $x['pos'], 'since' => $x['since']];
				// «Кезек» беті: кім нешінші тұр, кім жолда
				$qu['list'] = array_map(function ($x) use ($user_id) { return ['name' => $x['name'], 'st' => $x['st'], 'pos' => $x['pos'], 'since' => $x['since'], 'me' => $x['id'] == $user_id]; }, array_values(array_filter($ql, function ($x) { return $x['st'] != 'none'; })));
			}
			out(['ok' => true, 'day' => substr($f, 0, 10), 'orders' => $l, 'sum' => $s, 'queue' => $qu]);

		// Алдым → Жолда (3). ids берілсе — көрінгендердің бәрі
		case 'my_take':
			$ids = is_array(@$api_in['ids']) ? array_slice(array_map('intval', $api_in['ids']), 0, 100) : [in_i('id')]; $n = 0;
			foreach ($ids as $id) {
				$o = own_order($id);
				if (!$o || (int)$o['order_type'] != 1 || (int)$o['сourier_id'] != $user_id || !in_array((int)$o['order_status'], [1, 8, 2, 11])) continue;
				db::query("UPDATE `retail_orders` SET order_status = 3, upd_dt = '$datetime' WHERE id = '$id' and `сourier_id` = '$user_id' and order_status = '".(int)$o['order_status']."'");
				if (mysqli_affected_rows(db::$connect) > 0) { log_status($id, $o['order_status'], 3); $n++; }
			}
			if (!$n) fail('locked', 409);
			if ($api_queue) cq::leave($company, $user_id);
			out(['ok' => true, 'n' => $n]);

		// Тапсырдым → Аяқталды (4): қалған соманы немен алды (cash / kaspi / mix)
		case 'my_done':
			$o = my_order(in_i('id')); if ((int)$o['order_status'] != 3) fail('locked', 409);
			$rest = prepay_of($o)[1]; $m = in_s('method'); $c = $k = 0;
			if ($rest > 0) {
				if ($m == 'cash') $c = $rest;
				elseif ($m == 'kaspi') $k = $rest;
				elseif ($m == 'mix') { $c = max(0, min($rest, in_i('cash'))); $k = $rest - $c; }
				else fail('method');
			} else $m = '';
			move_status($o, 4, ", courier_method = ".($m !== '' ? "'$m'" : 'NULL').", courier_cash = '$c', courier_kaspi = '$k'");
			if ($m !== '') log_field($o['id'], 'courier_pay', null, "$m:$c:$k");
			out(['ok' => true]);

		// Алғанда бас тартты (6): себебі міндетті, бізде қалған сома
		case 'my_refuse':
			$o = my_order(in_i('id')); if ((int)$o['order_status'] != 3) fail('locked', 409);
			$rs = mb_substr(trim(strip_tags(in_s('reason'))), 0, 255); $kept = max(0, in_i('kept'));
			if ($rs === '') fail('need_reason');
			move_status($o, 6, ", kept_sum = '$kept', refuse_reason = '".esc($rs)."'");
			log_field($o['id'], 'kept_sum', (int)$o['kept_sum'], $kept); log_field($o['id'], 'refuse_reason', null, $rs);
			out(['ok' => true]);

		// Маршрут: өз тапсырыстарының мекенжайлары ретімен (курьер сайтындағы orders/route.php). Нүктелер 2GIS-тен табылса — 2GIS, әйтпесе Яндекс мәтінмен
		case 'my_route':
			$ad = [];
			foreach (array_slice(array_map('intval', (array)@$api_in['ids']), 0, 10) as $id) { $o = own_order($id); if ($o && (int)$o['сourier_id'] == $user_id && trim((string)$o['address']) !== '') $ad[] = trim((string)$o['address']); }
			if (!$ad) fail('not_found', 404);
			$key = (string)sys_set('map_2gis_key'); $ct = trim((string)@$company_d['city']); $pt = [];
			if ($key !== '' && function_exists('curl_init')) foreach ($ad as $x) {
				$ch = curl_init('https://catalog.api.2gis.com/3.0/items/geocode?'.http_build_query(['q' => ($ct !== '' ? $ct.', ' : '').$x, 'fields' => 'items.point', 'key' => $key]));
				curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 4, CURLOPT_CONNECTTIMEOUT => 3]);
				$j = json_decode((string)curl_exec($ch), true); curl_close($ch); $p = @$j['result']['items'][0]['point'];
				if (isset($p['lat'], $p['lon'])) $pt[] = round($p['lon'], 6).','.round($p['lat'], 6); else break;
			}
			$u = count($pt) == count($ad) ? 'https://2gis.kz/'.rawurlencode($ct ?: 'shymkent').'/directions/points/|'.implode('|', $pt)
				: 'https://yandex.kz/maps/?rtext='.rawurlencode('~'.implode('~', array_map(function ($x) use ($ct) { return ($ct !== '' ? $ct.', ' : '').str_replace('~', ' ', $x); }, $ad))).'&rtt=auto';
			out(['ok' => true, 'url' => $u]);

		// ---------- Статистика (Директор): stats/index.php-тағы негізгі сандар, формуласы сол ----------
		case 'stat':
			$m = in_array(@$_GET['mode'], ['d', 'w', 'm', 'y'], true) ? $_GET['mode'] : 'd';
			$dy = preg_match('/^20\d{2}-\d{2}-\d{2}$/', (string)@$_GET['day']) && strtotime($_GET['day']) ? $_GET['day'] : '';
			$_GET = ['mode' => $m, 'branch' => (int)@$_GET['branch']] + ($dy === '' ? [] : [$m => substr($dy, 0, ['d' => 10, 'w' => 10, 'm' => 7, 'y' => 4][$m])]);
			include __DIR__.'/../stats/calc.php'; // вебтегі Статистикамен бір есеп
			$tn = type_names(); $pn = [t::w('Cash', 'Қолма-қол'), t::w('Transfer', 'Аударым')];
			$ps = []; foreach ($pays as $i => $p) $ps[] = ['name' => $i == 1 ? $pn[0] : ($i == 2 ? $pn[1] : $p['name']), 's' => $p['val'], 'c' => $p['clr']];
			$ts = []; foreach ($types as $i => $x) $ts[] = ['id' => $i, 'name' => $tn[$i], 'n' => (int)$x['cnt'], 's' => (int)$x['total']];
			$sr = []; foreach ($series as $k => $x) $sr[] = ['k' => (string)$k, 'n' => (int)$x['cnt'], 's' => (int)$x['total'], 'o' => (int)@$x['otk'], 'on' => (bool)$x['today'], 'wk' => (bool)$x['wk']];
			$tl = []; foreach ($top as $x) $tl[] = ['name' => trim(strip_tags(html_entity_decode((string)(((t::lang() == 'ru' ? $x['name_ru'] : $x['name_kz']) ?: $x['name_kz']) ?: ($x['name_ru'] ?: '#'.$x['product_id']))))).pbr::lbl('', @$x['br'], $f_branch), 'n' => (float)$x['qty'], 's' => (int)$x['total']];
			out(['ok' => true, 'mode' => $m, 'from' => $p_start_d, 'to' => date('Y-m-d', strtotime("$p_end_d -1 day")), 'cur' => $is_current, 'n' => $cnt, 'sum' => $total, 'avg' => $avg,
				'prev' => ['n' => (int)@$prv['cnt'], 'sum' => (int)@$prv['total'], 'avg' => $prv_avg, 'off' => (int)@$otk_prv['cnt']], 'per_day' => $per_day,
				'off' => (int)@$otk['cnt'], 'off_sum' => (int)@$otk['total'], 'kept' => (int)@$otk['kept'], 'delivery' => (int)@$cur['pay_delivery'],
				'types' => array_values(array_filter($ts, function ($x) { return $x['n'] > 0; })), 'pays' => array_values(array_filter($ps, function ($x) { return $x['s'] > 0; })),
				'net' => $pnl ? ['sales' => $pnl['sales'], 'cost' => $pnl['cost'], 'net' => $pnl['net'], 'pct' => $pnl['net_p'], 'filled' => $pnl['filled'], 'cost_p' => (int)@$pnl['cost_p'], 'prev_sales' => (int)@$pnl_prv['sales'], 'prev_net' => (int)@$pnl_prv['net']] : null,
				// 1.4.0: вебтегі беттің қалған бөлігі
				'full' => ['pays' => $ps, 'types' => $ts, 'series' => $sr, 'trend' => $trend ? ['y1' => round($trend['y1'], 2), 'y2' => round($trend['y2'], 2), 'pct' => $trend['pct']] : null, 'top' => $tl,
					'wd' => $m == 'd' ? [] : array_values(array_map(function ($x) { return (int)$x['avg']; }, $wdays)), 'future' => ['n' => (int)@$future['cnt'], 's' => (int)@$future['total']],
					'branch' => $f_branch, 'branches' => count($branches) > 1 ? array_map(function ($i) use ($branches, $by_branch) { return ['id' => $i, 'name' => (string)$branches[$i], 'n' => (int)@$by_branch[$i]['cnt'], 's' => (int)@$by_branch[$i]['total']]; }, array_keys($branches)) : []]]);

		// ---------- Команда: кім жұмыста (team/att.php «Күн» көрінісі) және тапсырма беру ----------
		case 'team': case 'team_task': case 'team_task_del':
			require_once __DIR__.'/../team/lib.php';
			require_once __DIR__.'/../team/att_lib.php';
			mysqli_report(MYSQLI_REPORT_OFF);
			zpay::tpl_table(); zpay::shift_table(); zpay::roles($company); att::tables();
			$can = zpay::shift_can($company, $user_id, $user_right['positions_id']);
			if ($can !== true && !$can) fail('no_access', 403);
			if ($a == 'team_task') { $e = att::task_add($company, $user_id, $can, $api_in); $e === '' ? out(['ok' => true]) : out(['ok' => false, 'error' => 'text', 'text' => $e], 400); }
			if ($a == 'team_task_del') { $e = att::task_del($company, $user_id, $can, in_i('id')); $e === '' ? out(['ok' => true]) : out(['ok' => false, 'error' => 'text', 'text' => $e], 400); }

			$see = function ($p) use ($can) { return $can === true || in_array($p, $can, true); };
			$day = att::bday(); $rs = zpay::roles($company); $rows = []; $ids = [];
			$q = db::query("select * from company_staff_att where company_id = '$company' and (day = '$day' or (out_dt is null and in_dt > '".date('Y-m-d H:i:s', time() - att::OPEN_H * 3600)."')) order by in_dt asc");
			while ($q && $r = mysqli_fetch_assoc($q)) { $rows[(int)$r['user_id']][] = $r; $ids[] = (int)$r['id']; }
			$evs = att::evs($ids); $l = []; $n = ['on' => 0, 'away' => 0, 'late' => 0, 'none' => 0];
			$people = att::people($company);
			foreach ($people as $uid => $p) {
				if (!$see($p['pos'])) continue;
				$x = ['id' => $uid, 'name' => $p['name'], 'role' => w_role(@$rs[$p['pos']]['name'], $p['sys']), 'st' => 'none', 'in' => 0, 'out' => 0, 'min' => 0, 'late' => 0, 'away' => 0, 'away_n' => 0, 'why' => [], 'outs' => []];
				foreach ($rows[$uid] ?? [] as $i => $r) {
					$w = att::away($r, $evs[(int)$r['id']] ?? []);
					if (!$i) { $x['in'] = strtotime($r['in_dt']); $x['late'] = att::late($company, $r); }
					$x['out'] = $r['out_dt'] ? strtotime($r['out_dt']) : 0; $x['min'] += att::mins($r); $x['away'] += $w['min']; $x['away_n'] += $w['n'];
					foreach ($w['outs'] as $o) $x['outs'][] = ['from' => $o['from'], 'to' => $o['to']];
					foreach ($w['why'] as $k => $v) $x['why'][$k] = ($x['why'][$k] ?? 0) + $v[0];
					$x['st'] = $r['out_dt'] ? 'out' : (att::miss($r) ? 'miss' : ($w['now'] ? 'away' : 'on'));
				}
				$x['why'] = (object)$x['why'];
				if ($x['late']) $n['late']++;
				if ($x['st'] == 'none') $n['none']++;
				if ($x['st'] == 'on' || $x['st'] == 'away') $n['on']++;
				if ($x['st'] == 'away') $n['away']++;
				$l[] = $x;
			}
			$ts = [];
			foreach (att::tasks($company, $day) as $t) {
				$pk = $t['user_id'] ? ($people[(int)$t['user_id']]['pos'] ?? '') : (string)$t['pos'];
				if ($can !== true && !in_array($pk, $can, true) && (int)$t['ins_by'] != $user_id) continue;
				$ts[] = ['id' => (int)$t['id'], 'title' => $t['title'], 'who' => $t['user_id'] ? (string)@$people[(int)$t['user_id']]['name'] : ($t['pos'] ? (string)@$rs[$t['pos']]['name'] : ''), 'till' => $t['till'], 'rep' => $t['rep'],
					'late' => att::task_late($t, $day), 'done' => (bool)$t['d_uid'], 'done_by' => $t['d_uid'] ? user_name($t['d_uid']) : '', 'done_at' => $t['d_dt'] ? strtotime($t['d_dt']) : 0, 'done_note' => (string)$t['d_note']];
			}
			$gr = []; foreach (zpay::w_pos_on($company) as $k => $r) if ($see($k)) $gr[] = ['k' => $k, 'name' => w_role($r[0], 0)];
			out(['ok' => true, 'now' => time(), 'day' => $day, 'cnt' => $n, 'people' => $l, 'tasks' => $ts, 'groups' => $gr, 'all' => $can === true]);
	}
