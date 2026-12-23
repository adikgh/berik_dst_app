<?php
	// Berik POS программасы: хабарламалар (config/push.php). Барлық жұмысшыға, әркім тек өзінікін көреді.
	//   push_reg {token, mute}  телефонның Firebase белгісі; os мен тілі де жазылады
	//   push_del {token}        шыққанда: бұл телефонға енді келмейді
	//   notes[&before=ID]       тізім (оқылды деп белгіленеді) және қай түрі қосулы
	//   push_set {kind, on}     түрін қосу / өшіру
	if (!isset($user_id, $company)) exit;
	require_once __DIR__.'/../config/push.php';
	mysqli_report(MYSQLI_REPORT_OFF);
	push::tables();
	$p_now = date('Y-m-d H:i:s'); $p_l = in_array($api_lang, ['kz', 'ru', 'en', 'uz', 'ky'], true) ? $api_lang : 'kz';
	if ($a != 'notes' && $_SERVER['REQUEST_METHOD'] !== 'POST') fail('method', 405);

	switch ($a) {
		case 'push_reg':
			db::query("insert into company_staff_push_set (company_id, user_id, lang, upd_dt) values ('$company', '$user_id', '$p_l', '2000-01-01') on duplicate key update lang = values(lang)");
			$t = in_s('token');
			if ($t !== '') {
				if (!preg_match('/^[\x21-\x7e]{20,255}$/', $t)) fail('token');
				$os = in_s('os') === 'ios' ? 'ios' : 'android'; $mu = empty($api_in['mute']) ? 0 : 1;
				db::query("insert into company_staff_push_dev (company_id, user_id, token, os, lang, mute, upd_dt) values ('$company', '$user_id', '".esc($t)."', '$os', '$p_l', '$mu', '$p_now')
					on duplicate key update company_id = values(company_id), user_id = values(user_id), os = values(os), lang = values(lang), mute = values(mute), upd_dt = values(upd_dt)");
			}
			out(['ok' => true]);

		case 'push_del':
			db::query("delete from company_staff_push_dev where token = '".esc(in_s('token'))."' and user_id = '$user_id'");
			out(['ok' => true]);

		case 'push_set':
			$k = in_s('kind'); if (!isset(push::KINDS[$k])) fail('kind');
			$of = array_values(array_diff(push::off($company, $user_id), [$k])); if (empty($api_in['on'])) $of[] = $k;
			db::query("insert into company_staff_push_set (company_id, user_id, `off`, lang, upd_dt) values ('$company', '$user_id', '".esc(implode(',', $of))."', '$p_l', '$p_now') on duplicate key update `off` = values(`off`), upd_dt = values(upd_dt)");
			out(['ok' => true]);

		case 'notes':
			$b = (int)@$_GET['before']; $l = [];
			$q = db::query("select * from company_staff_push where user_id = '$user_id' and company_id = '$company'".($b ? " and id < '$b'" : '')." order by id desc limit 50");
			while ($q && $r = mysqli_fetch_assoc($q)) $l[] = ['id' => (int)$r['id'], 'kind' => $r['kind'], 'title' => $r['title'], 'body' => $r['body'], 'go' => $r['go'], 'new' => !(int)$r['seen'], 'at' => strtotime($r['ins_dt'])];
			if (!$b) db::query("update company_staff_push set seen = 1 where user_id = '$user_id' and company_id = '$company' and seen = 0".($l ? " and id <= '{$l[0]['id']}'" : ''));
			out(['ok' => true, 'list' => $l, 'more' => count($l) == 50, 'kinds' => push::kinds($company, $user_id), 'off' => push::off($company, $user_id), 'live' => (bool)push::conf()]);
	}
