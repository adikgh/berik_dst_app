<?php
	// Berik POS программасы: келу-кету (бет + локация) және тапсырмалар. api/index.php ішінен қосылады ($a, $company, $user_id дайын).
	// Барлық жұмысшыға ашық (Раздача бөлімінен бөлек). Логика мен кестелер: team/att_lib.php.
	if (!isset($user_id, $company)) exit;
	require_once __DIR__.'/../team/lib.php';
	require_once __DIR__.'/../team/att_lib.php';
	mysqli_report(MYSQLI_REPORT_OFF);
	zpay::tpl_table(); zpay::shift_table(); zpay::roles($company); att::tables();

	$me_w = att::worker($company, $user_id, $user_right['positions_id']);
	$me_boss = in_array((int)$user_right['positions_id'], [1, 2], true);

	// Локацияны тексеру: [орын, метр, ішінде ме]. $need = true — аймақтан тыс болса тоқтатады
	function att_where($need) {
		global $api_in, $company, $user_id;
		$pl = att::places($company);
		if (!$pl) fail('no_place', 409);
		$lat = @$api_in['lat']; $lon = @$api_in['lon']; $acc = (int)@$api_in['acc'];
		if (!is_numeric($lat) || !is_numeric($lon) || abs($lat) > 90 || abs($lon) > 180) fail('no_gps');
		if (!empty($api_in['mock'])) { att::ev($company, $user_id, 'bad_gps'); fail('mock', 403); }
		if ($acc < 0 || $acc > 200) fail('gps_weak', 409);
		$n = att::near($pl, (float)$lat, (float)$lon, $acc);
		if ($need && !$n[2]) {
			att::ev($company, $user_id, 'bad_place', ['place' => $n[0]['id'], 'dist' => $n[1]]);
			out(['ok' => false, 'error' => 'far', 'place' => $n[0]['name'], 'dist' => $n[1], 'radius' => $n[0]['radius']], 409);
		}
		return $n;
	}
	// Бетті салыстыру: ұқсастығы (cos). Сәйкес келмесе тоқтатады, әрекет журналға түседі
	function att_face_check() {
		global $api_in, $company, $user_id;
		$f = att::face($company, $user_id);
		if (!$f) fail('no_face', 409);
		$bad = (int)mysqli_fetch_row(db::query("select count(*) from company_staff_att_ev where user_id = '$user_id' and company_id = '$company' and kind = 'bad_face' and dt > '".date('Y-m-d H:i:s', time() - 600)."'"))[0];
		if ($bad >= 10) fail('face_wait', 429);
		$v = att::vec(@$api_in['vec']);
		if (!$v) fail('face_bad');
		$c = att::cos($v, json_decode($f['vec'], true));
		// дәл бірдей үлгі камерадан екі рет шықпайды: қайта жіберілген сұрау
		if ($c > 0.99999) { att::ev($company, $user_id, 'bad_face', ['cos' => round($c, 3)]); fail('face_bad'); }
		if ($c < att::COS) { att::ev($company, $user_id, 'bad_face', ['cos' => round($c, 3)]); fail($c >= att::COS_MIN ? 'face_retry' : 'face_other', 403); }
		return round($c, 3);
	}
	function att_shift_json($s, $evs) {
		if (!$s) return null;
		$w = att::away($s, $evs);
		return ['id' => (int)$s['id'], 'in' => strtotime($s['in_dt']), 'out' => $s['out_dt'] ? strtotime($s['out_dt']) : 0, 'min' => att::mins($s), 'miss' => att::miss($s),
			'away' => $w['min'], 'away_n' => $w['n'], 'away_now' => $w['now'], 'day' => $s['day'],
			'outs' => $w['outs'], 'why' => (object)array_map(function ($x) { return $x[0]; }, $w['why'])];
	}
	function att_task_json($t, $day) {
		global $user_id;
		return ['id' => (int)$t['id'], 'title' => $t['title'], 'note' => $t['note'], 'till' => $t['till'], 'rep' => $t['rep'], 'late' => att::task_late($t, $day),
			'done' => (bool)$t['d_uid'], 'done_me' => (int)$t['d_uid'] == $user_id, 'done_by' => $t['d_uid'] ? user_name($t['d_uid']) : '', 'done_at' => $t['d_dt'] ? strtotime($t['d_dt']) : 0,
			'done_note' => (string)$t['d_note'], 'all' => !$t['user_id']];
	}

	// Алдағы 14 күннің тапсырмалары (күн сайынғысы онсыз да «Бүгін» ішінде)
	function att_tasks_next($day) {
		global $company, $user_id, $me_w; $o = [];
		for ($i = 1; $i <= 14; $i++) {
			$d = date('Y-m-d', strtotime("$day +$i day"));
			foreach (att::tasks($company, $d, $user_id, $me_w['pos']) as $t) if ($t['rep'] !== 'd' && !$t['d_uid']) $o[] = ['day' => $d] + att_task_json($t, $d);
		}
		return $o;
	}
	// Соңғы 14 күнде өзі орындағандары (бүгінгіден басқасы)
	function att_tasks_past($day) {
		global $company, $user_id;
		$q = db::query("select t.*, d.user_id d_uid, d.note d_note, d.dt d_dt, date(d.dt - interval 6 hour) d_day from company_staff_task_done d inner join company_staff_task t on t.id = d.task_id
			where t.company_id = '$company' and d.user_id = '$user_id' and d.dt > '".date('Y-m-d H:i:s', strtotime("$day -14 day"))."' and d.dt < '$day 06:00:00' order by d.dt desc limit 100");
		$o = []; while ($q && $r = mysqli_fetch_assoc($q)) $o[] = ['day' => $r['d_day']] + att_task_json($r, $r['d_day']);
		return $o;
	}

	switch ($a) {
		// Бәрі бір сұрауда: орындар, бет күйі, ашық смена, соңғы 31 күн, бүгінгі тапсырма саны
		case 'att':
			$s = att::open($company, $user_id);
			$rows = [];
			$q = db::query("select * from company_staff_att where company_id = '$company' and user_id = '$user_id' and day > '".date('Y-m-d', time() - 31 * 86400)."' order by in_dt desc limit 100");
			while ($r = mysqli_fetch_assoc($q)) $rows[] = $r;
			$ids = array_column($rows, 'id'); if ($s && !in_array($s['id'], $ids)) $ids[] = $s['id'];
			$evs = att::evs($ids);
			$f = att::face($company, $user_id);
			$today = att::bday(); $left = 0;
			foreach (att::tasks($company, $today, $user_id, $me_w['pos']) as $t) if (!$t['d_uid']) $left++;
			$rl = zpay::roles($company)[$me_w['pos']] ?? null;
			out(['ok' => true, 'now' => time(), 'name' => $me_w['name'], 'role' => w_role($rl ? $rl['name'] : '', $user_right['positions_id']), 'start' => $rl ? att::hm(@$rl['start_t']) : '',
				'places' => array_values(att::places($company)), 'face' => !$f ? 'none' : ((int)$f['st'] ? 'ok' : 'wait'),
				'shift' => att_shift_json($s, $s ? ($evs[(int)$s['id']] ?? []) : []),
				'days' => array_map(function ($r) use ($evs) { return att_shift_json($r, $evs[(int)$r['id']] ?? []); }, $rows),
				'tasks_left' => $left, 'track' => $api_track, 'queue' => $api_queue && !$api_track]);

		// Бетін тіркеу: үлгі + кішкентай сурет (Бастық растағанша). Расталған бетті тек Бастық босатады
		case 'att_face':
			$f = att::face($company, $user_id);
			if ($f && (int)$f['st'] && !$me_boss) fail('face_set', 409);
			$v = att::vec(@$api_in['vec']);
			if (!$v) fail('face_bad');
			$ph = base64_decode((string)@$api_in['photo'], true);
			$inf = $ph !== false && strlen($ph) > 500 && strlen($ph) < 200000 ? @getimagesizefromstring($ph) : null;
			if (!$inf || $inf[2] != IMAGETYPE_JPEG) fail('face_bad');
			// бір бет екі адамға тіркелмейді (біреу досының орнына белгілей алмасын)
			$q = db::query("select user_id, vec from company_staff_face where company_id = '$company' and user_id != '$user_id'");
			while ($r = mysqli_fetch_assoc($q)) if (att::cos($v, json_decode($r['vec'], true)) >= 0.5) fail('face_busy', 409);
			$st = $me_boss ? 1 : 0; $now = date('Y-m-d H:i:s');
			$ps = $st ? 'NULL' : "'".att::esc($ph)."'"; $by = $st ? "'$user_id'" : 'NULL'; $js = json_encode($v);
			db::query("insert into company_staff_face (company_id, user_id, vec, photo, st, ok_by, ins_dt, upd_dt) values ('$company', '$user_id', '$js', $ps, '$st', $by, '$now', '$now')
				on duplicate key update vec = values(vec), photo = values(photo), st = values(st), ok_by = values(ok_by), upd_dt = values(upd_dt)");
			out(['ok' => true, 'face' => $st ? 'ok' : 'wait']);

		// Келдім: аймақ ішінде + беті сәйкес
		case 'att_in':
			if (att::open($company, $user_id)) fail('already', 409);
			$n = att_where(true); $c = att_face_check();
			$now = date('Y-m-d H:i:s'); $day = att::bday();
			db::query("insert into company_staff_att (company_id, user_id, name, pos, day, in_dt, in_place, in_dist, in_cos)
				values ('$company', '$user_id', '".att::esc($me_w['name'])."', '".att::esc($me_w['pos'])."', '$day', '$now', '{$n[0]['id']}', '{$n[1]}', '$c')");
			$id = (int)mysqli_insert_id(db::$connect);
			if (!$id) fail('error', 500);
			if ($api_queue && !$api_track) cq::join($company, $user_id, $start_cdate, $end_cdate); // курьер бірден кезекке тұрады
			att::ev($company, $user_id, 'in', ['att' => $id, 'place' => $n[0]['id'], 'dist' => $n[1], 'cos' => $c, 'dt' => $now]);
			// Смена бетінде өзі белгілену — тек Бастық «Баптауда» қосқан болса
			$cf = mysqli_fetch_row(db::query("select att_shift from company_staff_cfg where company_id = '$company'"));
			if ($cf && (int)$cf[0] && $me_w['name'] !== '' && isset(zpay::w_pos($company)[$me_w['pos']])) {
				require_once __DIR__.'/../opiu/lib.php';
				rnp_table(); zpay::table();
				zpay::shift_set($company, rnp_col_ok('company_pnl', 'branch_id'), $me_w['name'], $me_w['pos'], $day, true, $user_id);
			}
			out(['ok' => true, 'at' => strtotime($now)]);

		// Курьер жұмыс орнына қайтты: кезектің соңына (телефон өзі байқамай қалса, батырмамен)
		case 'my_queue':
			if (!$api_queue) fail('action', 404);
			att_where(true);
			$e = cq::join($company, $user_id, $start_cdate, $end_cdate);
			if ($e !== '') fail($e, 409);
			out(['ok' => true]);

		// Кеттім: беті сәйкес; аймақтан тыс болса да болады, бірақ админкада «сыртта белгіледі» деп көрінеді
		case 'att_out':
			$s = att::open($company, $user_id);
			if (!$s) fail('no_shift', 409);
			$n = att_where(false); $c = att_face_check();
			$now = date('Y-m-d H:i:s'); $pl = $n[2] ? "'{$n[0]['id']}'" : 'NULL';
			db::query("update company_staff_att set out_dt = '$now', out_place = $pl, out_dist = '{$n[1]}', out_cos = '$c' where id = '".(int)$s['id']."' and out_dt is null");
			att::ev($company, $user_id, 'out', ['att' => $s['id'], 'dist' => $n[1], 'cos' => $c, 'dt' => $now] + ($n[2] ? ['place' => $n[0]['id']] : []));
			require_once __DIR__.'/../team/tabel_lib.php';
			try { tabel::hourly($company, $user_id, $s['day'], $user_id); } catch (Throwable $e) { error_log('hourly: '.$e->getMessage()); } // жалақысы жазылмаса да, кеткені сақталады
			out(['ok' => true, 'at' => strtotime($now)]);

		// Шығып бара жатыр: себебін белгілейді. Сыртта тұрғаны белгілі болса — сол шығуға жазылады. id берілсе — бұрынғы шығудың себебі
		case 'att_brk':
			$s = att::open($company, $user_id);
			if (!$s) fail('no_shift', 409);
			if (!$api_track) fail('action', 404);
			$why = in_s('why'); if (!isset(att::WHY[$why])) fail('why');
			$id = in_i('id'); $l = att::outs($s, att::evs([$s['id']])[(int)$s['id']] ?? []); $hit = 0;
			foreach ($l as $x) if ($id ? $x['id'] == $id : !$x['to']) $hit = $x['id'];
			if ($id && !$hit) fail('not_found', 404);
			if ($hit) db::query("update company_staff_att_ev set why = '$why' where id = '$hit'");
			else att::ev($company, $user_id, 'brk', ['att' => $s['id'], 'why' => $why]);
			out(['ok' => true]);

		// Қайттым: жұмыс орнында тұрғаны тексеріледі, әйтпесе сыртта тұрып та баса берер еді
		case 'att_back':
			$s = att::open($company, $user_id);
			if (!$s) fail('no_shift', 409);
			$n = att_where(true);
			att::ev($company, $user_id, 'brk_end', ['att' => $s['id'], 'place' => $n[0]['id'], 'dist' => $n[1]]);
			out(['ok' => true]);

		// Телефоннан оқиғалар (аймақтан шықты / кірді, локация өшті / қосылды). Тек ашық смена ішіндегісі сақталады
		case 'att_ev':
			$l = is_array(@$api_in['events']) ? array_slice($api_in['events'], 0, 200) : [];
			if (!$api_track) { // курьердің жүрген-тұрғаны жазылмайды: тек жұмыс орнына қайтқаны кезекке тұрғызады
				$back = 0;
				foreach ($l as $e) if (@$e['k'] == 'enter' && (int)@$e['t'] <= time() + 120 && (int)@$e['t'] > time() - 4 * 3600) $back = max($back, (int)$e['t']);
				foreach ($l as $e) if (@$e['k'] == 'exit' && (int)@$e['t'] > $back) $back = 0; // қайта шығып кетіпті
				if ($back && $api_queue) cq::join($company, $user_id, $start_cdate, $end_cdate, $back);
				out(['ok' => true, 'saved' => 0]);
			}
			$pl = att::places($company); $n = 0;
			usort($l, function ($x, $y) { return (int)@$x['t'] <=> (int)@$y['t']; });
			foreach ($l as $e) {
				$k = (string)@$e['k']; $t = (int)@$e['t'];
				if (!in_array($k, ['enter', 'exit', 'geo_off', 'geo_on', 'why'], true) || $t > time() + 120 || $t < time() - 3 * 86400) continue;
				$dt = date('Y-m-d H:i:s', min($t, time()));
				$s = mysqli_fetch_assoc(db::query("select id from company_staff_att where company_id = '$company' and user_id = '$user_id' and in_dt <= '$dt' and in_dt > '".date('Y-m-d H:i:s', $t - att::OPEN_H * 3600)."' and (out_dt is null or out_dt >= '$dt') order by in_dt desc limit 1"));
				if (!$s) continue;
				if ($k == 'why') { // «Неге шықтыңыз?» ескертуінен таңдаған себебі: соның алдындағы шығуға
					if (isset(att::WHY[(string)@$e['why']])) db::query("update company_staff_att_ev set why = '".(string)$e['why']."' where att_id = '".(int)$s['id']."' and kind in ('exit', 'brk') and dt <= '$dt' order by dt desc, id desc limit 1");
					$n++; continue;
				}
				// қатарынан екі рет «шықты» не «кірді» жазылмайды
				$grp = $k == 'enter' || $k == 'exit' ? "'enter', 'exit', 'brk_end'" : "'geo_off', 'geo_on'";
				$prev = mysqli_fetch_row(db::query("select kind from company_staff_att_ev where att_id = '".(int)$s['id']."' and kind in ($grp) and dt <= '$dt' order by dt desc, id desc limit 1"));
				if ($prev && $prev[0] == 'brk_end') $prev[0] = 'enter'; // «Қайттым» — орнында тұрғаны тексерілген
				if (($prev ? $prev[0] : ($k == 'geo_on' || $k == 'enter' ? $k : '')) === $k) continue;
				$p = (int)@$e['place'];
				att::ev($company, $user_id, $k, ['att' => $s['id'], 'dt' => $dt] + (isset($pl[$p]) ? ['place' => $p] : []));
				$n++;
			}
			out(['ok' => true, 'saved' => $n]);

		// Тапсырмалар
		case 'tasks':
			$day = att::bday();
			out(['ok' => true, 'day' => $day, 'tasks' => array_map(function ($t) use ($day) { return att_task_json($t, $day); }, att::tasks($company, $day, $user_id, $me_w['pos'])),
				'next' => att_tasks_next($day), 'past' => att_tasks_past($day)]);

		case 'task_done':
			$id = in_i('id'); $day = att::bday(); $hit = null;
			foreach (att::tasks($company, $day, $user_id, $me_w['pos']) as $t) if ((int)$t['id'] == $id) $hit = $t;
			if (!$hit) fail('not_found', 404);
			$d = $hit['rep'] === '' ? $hit['day'] : $day;
			if (!empty($api_in['undo'])) {
				if ((int)$hit['d_uid'] != $user_id) fail('task_other', 409);
				db::query("delete from company_staff_task_done where task_id = '$id' and day = '$d' and user_id = '$user_id'");
			} else {
				if ($hit['d_uid']) fail('task_other', 409);
				$nt = att::esc(mb_substr(trim(strip_tags(in_s('note'))), 0, 300));
				db::query("insert ignore into company_staff_task_done (task_id, day, user_id, note, dt) values ('$id', '$d', '$user_id', '$nt', '".date('Y-m-d H:i:s')."')");
				if (mysqli_affected_rows(db::$connect) > 0) { require_once __DIR__.'/../config/push.php'; push::task_done($company, $user_id, $me_w['name'], $hit, mb_substr(trim(strip_tags(in_s('note'))), 0, 300)); }
			}
			out(['ok' => true]);
	}
