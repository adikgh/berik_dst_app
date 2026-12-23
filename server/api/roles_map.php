<?php
	// Berik POS программасы: рөлге қарай бөлімдер (user 2026-12-22: «вход болған кезде өзіне керек заты ғана шығатын етіп»).
	// api/index.php ішінен қосылады. Кім нені көретінін ТЕК осы кесте шешеді: программа a=me-ден sections тізімін алып, соны ғана көрсетеді,
	// ал сервер әр әрекетті осы тізіммен тексереді.
	// Программада мәзір 5 батырма, соңғысы «Аккаунт» (user 2026-12-23): алғашқы 4 бөлім мәзірге шығады, бос орынға Жалақы мен Тапсырма өзі толады,
	// сыймағаны «Аккаунт» ішінде. Кезек пен Жалақы бұл тізімге кірмейді, `me` ішінде бөлек жалауша: ескі программа белгісіз бөлімнен құламасын.
	if (!isset($user_id, $company)) exit;

	// company_staff_positions.id → бөлімдер
	const API_SECS = [
		1 => ['stat', 'team', 'orders', 'dist', 'kitchen'], // Создатель
		2 => ['stat', 'team', 'orders', 'dist', 'kitchen'], // Директор: бет пен локация сұралмайды (api_boss), телефондағы шағын админка
		3 => ['dist', 'team', 'orders', 'kitchen', 'tasks'], // Админ (Басқарушы): негізгісі Раздача (user 2026-12-23), Смена мен Отчет — me.admin жалаушасы, admin.php
		4 => ['orders', 'dist', 'kitchen', 'tasks'],       // Менеджер
		5 => ['orders', 'tasks'],                       // Оператор (Кассир)
		6 => ['courier', 'tasks'],                      // Курьер: тек өз жеткізулері
		8 => ['dist', 'tasks'],                         // Раздача
		9 => ['kitchen', 'tasks'],                      // Повар
	];
	// әрекет → керек бөлімдердің бірі
	const API_NEED = [
		'orders' => ['dist'], 'assign' => ['dist'], 'give' => ['dist'], 'table' => ['dist'],
		'couriers' => ['dist'], 'courier_add' => ['dist'], 'courier_edit' => ['dist'], 'courier_del' => ['dist'],
		'order' => ['dist', 'orders', 'courier'], 'poll' => ['dist', 'orders', 'kitchen', 'courier', 'tasks', 'team'],
		'all' => ['orders'], 'stat' => ['stat'],
		'kitchen' => ['kitchen'], 'kitchen_st' => ['kitchen'],
		'my' => ['courier'], 'my_take' => ['courier'], 'my_done' => ['courier'], 'my_refuse' => ['courier'], 'my_route' => ['courier'], 'my_queue' => ['courier'],
		'team' => ['team'], 'team_task' => ['team'], 'team_task_del' => ['team'],
	];

	// Адамның осы компаниядағы барлық рөлі (біреуінде екі рөл болуы мүмкін)
	function api_roles($uid, $cmp) {
		$o = [];
		$q = db::query("select distinct positions_id p from company_staff where user_id = '".(int)$uid."' and company_id = '".(int)$cmp."' and positions_id is not null and IFNULL(archive, 0) = 0 order by p");
		while ($q && $r = mysqli_fetch_assoc($q)) $o[] = (int)$r['p'];
		return $o;
	}
	function api_secs($roles, $uid, $cmp) {
		// Тех персоналдың жүйедегі рөлі де Кассир (5), бірақ оған тапсырыстар керек емес
		if ($roles === [5]) {
			require_once __DIR__.'/../team/lib.php';
			$t = @mysqli_fetch_row(db::query("select pos from company_staff_pay_tpl where company_id = '".(int)$cmp."' and user_id = '".(int)$uid."' and arh = 0 limit 1"));
			$r = $t && $t[0] ? (zpay::roles($cmp)[$t[0]] ?? null) : null;
			if ($r && $r['rk'] == 'st_tech') return ['tasks'];
		}
		$o = [];
		foreach ($roles as $p) foreach (API_SECS[$p] ?? [] as $s) if (!in_array($s, $o, true)) $o[] = $s;
		// Маркетолог сияқты жүйеде бөлімі жоқ лауазымдар: тек тапсырмалары
		if (!$o) $o = ['tasks'];
		return $o;
	}
	function pos_name($p) {
		static $n = null;
		if ($n === null) { require_once __DIR__.'/../team/lib.php'; $n = [1 => 'Создатель', 2 => 'Директор', 3 => 'Админ', 8 => 'Раздача'] + zpay::$sys_names; }
		return (string)@$n[(int)$p];
	}
	// Маманның программада көрінетін аты: «Курьер (факт)» → «Курьер»; тізімде жоқ болса — жүйедегі рөлі
	function w_role($name, $sys) { return trim(str_replace('(факт)', '', (string)$name)) ?: pos_name($sys); }
	// Создатель мен Директор: келу-кетуі жоқ, Жұмыс пен Тапсырма беттері көрінбейді
	function api_boss() { global $api_roles; return (bool)array_intersect([1, 2], $api_roles); }
	// Басқарушы Админ: смена қояды, курьер есебін қабылдайды
	function api_admin() { global $api_roles; return in_array(3, $api_roles, true) && !api_boss(); }
	function has_sec(...$s) { global $api_secs; return (bool)array_intersect($s, $api_secs); }

	// Статус ауыстыру: тек $from күйінен (екі адам қатар басса, біреуі ғана өтеді), журналға жазылады
	function move_status($o, $to, $set = '') {
		global $datetime;
		$id = (int)$o['id']; $cur = (int)$o['order_status'];
		db::query("UPDATE `retail_orders` SET order_status = '".(int)$to."', upd_dt = '$datetime'$set WHERE id = '$id' and order_status = '$cur'");
		if (mysqli_affected_rows(db::$connect) < 1) fail('locked', 409);
		log_status($id, $cur, $to);
	}
	function log_field($oid, $f, $old, $new) {
		global $user_id, $datetime;
		db::query("INSERT INTO `retail_orders_log` (order_id, field, old_value, new_value, user_id, ins_dt) VALUES ('".(int)$oid."', '".esc($f)."', ".($old === null ? 'NULL' : "'".esc($old)."'").", '".esc($new)."', '".(int)$user_id."', '$datetime')");
	}
	// Алдын ала төлем мен қалғаны (Курьер сайтындағы fun::prepay)
	function prepay_of($o) {
		$new = (string)@$o['prepay_method'] !== '';
		$pre = $new ? (int)$o['pay_prepay'] : (int)$o['pay_qr'];
		return [$pre, $new ? max(0, (int)$o['total'] - $pre) : (int)$o['pay_cash']];
	}
