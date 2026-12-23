/// Аватар мен фон тізімі: вебтегі assets/js/ava/ava.js пен acc/ava_lib.php-мен бірдей болуы керек.
/// Суреттері: assets/ava/icons.webp (12 баған, осы ретпен), bg_<кілт>.webp. Лицензиялары assets/ava/LICENSE.txt
const avaGroups = [
  ['lion', 'fox', 'panda', 'dog_a', 'rabbit', 'tiger', 'owl', 'chick', 'monkey', 'horse', 'unicorn', 'mysyq'],
  ['moto', 'race', 'jeep', 'taxi', 'truck', 'tractor', 'train', 'heli', 'plane', 'ship', 'rocket', 'ufo'],
  ['burger', 'pizza', 'doner', 'hotdog', 'sushi', 'fries', 'samsa', 'manty', 'baursak', 'ice', 'coffee', 'lemon'],
  ['snow', 'star', 'cloud', 'flame', 'comet', 'planet'],
  ['g_aq', 'g_cat', 'g_chef', 'g_cour', 'g_king', 'g_dj', 'g_ninja', 'g_astro', 'g_pirate', 'g_batyr', 'g_wizard', 'g_boss'],
  ['aq', 'berik', 'kok', 'kulgin', 'alqyzyl', 'shabdaly', 'sary', 'tun', 'chef', 'courier', 'bai', 'batyr', 'king', 'ninja', 'goal', 'dj', 'cool', 'bee'],
];
final avaAll = [for (final g in avaGroups) ...g];

const avaBgs = ['lake', 'ridge', 'field', 'city', 'yurt', 'bloom', 'sea', 'cmoon', 'snow', 'space', 'earth', 'lamp'];

const _film = {'lion', 'fox', 'panda', 'rabbit', 'chick', 'horse', 'unicorn'};
const _look = {'tiger', 'owl', 'monkey', 'dog_a'};
String avaKind(String id) => _film.contains(id)
    ? 'film'
    : _look.contains(id)
        ? 'look'
        : 'live';

/// Әр кейіпкерге тек жарасатын бас киім
const _all = 'chef cap takiya crown beanie bow glasses phones';
const _hats = {
  'burger': _all, 'baursak': _all, 'ice': _all, 'cloud': _all, 'planet': _all, 'g_aq': _all, 'aq': _all, 'berik': _all, 'kok': _all,
  'kulgin': _all, 'alqyzyl': _all, 'shabdaly': _all, 'sary': _all,
  'comet': 'chef cap takiya crown beanie glasses phones', 'tun': 'chef cap takiya crown beanie bow phones', 'sushi': 'chef cap takiya crown beanie bow glasses',
  'star': 'chef cap takiya crown beanie bow glasses', 'samsa': 'chef cap takiya crown beanie bow glasses', 'manty': 'chef takiya crown beanie bow glasses',
  'mysyq': 'crown beanie bow', 'g_cat': 'crown bow glasses', 'pizza': 'bow glasses', //
  'hotdog': 'glasses', 'doner': 'glasses', 'fries': 'glasses', 'coffee': 'glasses', 'lemon': 'glasses', 'snow': 'glasses', 'flame': 'glasses',
  'g_astro': 'glasses', 'g_wizard': 'glasses', 'bee': 'glasses', 'goal': 'glasses',
};
List<String> avaHats(String id) => _hats[id] == null ? const [] : ['none', ..._hats[id]!.split(' ')];

/// Көлік пен дайын жануарда көңіл күйі жоқ; көзілдірік көзді жабады, сондықтан онда бесеуі ғана
List<String> avaMoods(String id, String hat) => avaKind(id) != 'live' || avaGroups[1].contains(id)
    ? const []
    : ['idle', ...(hat == 'glasses' ? 'happy think ask done dance' : 'happy love star wow think ask done dance dizzy sleep').split(' ')];
