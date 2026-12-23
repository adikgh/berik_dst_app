"""Android-тағы бет тануды (YuNet + SFace, OpenCV) нақты LFW суреттерімен тексереді және iPhone-мен салыстырады.
Android OpenCV-дің дәл осы функцияларын шақырады, сондықтан мұндағы сандар телефондағымен бірдей.

python android.py half <sface.onnx> <шығатын.onnx>                             салмағын 16 битке қысу (37 МБ → 19 МБ)
python android.py test <yunet> <sface> <lfw> <pairs.txt> <жұп> <iphone.txt>
python android.py faces <yunet> <lfw> <pairs.txt> <папка>                       эмуляторға үш сурет: тік, солға, оңға қараған
"""
import os
import sys

import numpy as np

LIMIT = 0.363  # сервердегі шек: berik_adm team/att_lib.php att::COS


def half(src, dst):
    """Тек үлкен салмақтар 16 битпен сақталады, жүктелгенде Cast арқылы 32 битке қайтады: есептің өзі 32 битте қалады.
    Бәрін 16 битке айналдыруға болмайды, OpenCV ондай BatchNormalization-ды оқымайды"""
    import onnx
    from onnx import TensorProto, helper, numpy_helper

    m = onnx.load(src)
    casts = []
    for t in list(m.graph.initializer):
        if t.data_type != TensorProto.FLOAT or np.prod(t.dims) < 4096:
            continue
        name = t.name
        small = numpy_helper.from_array(numpy_helper.to_array(t).astype(np.float16), name + "_16")
        m.graph.initializer.remove(t)
        m.graph.initializer.append(small)
        casts.append(helper.make_node("Cast", [name + "_16"], [name], to=TensorProto.FLOAT, name=name + "_cast"))
        for i in [i for i in m.graph.input if i.name == name]:
            m.graph.input.remove(i)
    nodes = casts + list(m.graph.node)
    del m.graph.node[:]
    m.graph.node.extend(nodes)
    onnx.save(m, dst)
    print("салмақ", len(casts), "көлемі", os.path.getsize(src), "→", os.path.getsize(dst))


def test(yunet, sface, root, pairs, limit, iphone):
    import cv2

    det = cv2.FaceDetectorYN.create(yunet, "", (250, 250), 0.8, 0.3, 50)
    rec = cv2.FaceRecognizerSF.create(sface, "")
    limit = int(limit)
    cache, turn, width, missed = {}, {}, {}, 0

    def vec(name, n):
        nonlocal missed
        key = f"{name} {n}"
        if key in cache:
            return cache[key]
        img = cv2.imread(f"{root}/{name}/{name}_{int(n):04d}.jpg")
        h, w = img.shape[:2]
        det.setInputSize((w, h))
        _, l = det.detect(img)
        r = None
        if l is None:
            missed += 1
        else:
            f = min(l, key=lambda f: np.hypot(f[0] + f[2] / 2 - w / 2, f[1] + f[3] / 2 - h / 2))
            r = rec.feature(rec.alignCrop(img, f)).reshape(-1).copy()
            r /= np.linalg.norm(r)
            a, b, nose = f[4:6], f[6:8], f[8:10]
            d = b - a
            turn[key] = float((nose - (a + b) / 2) @ d / (d @ d))
            width[key] = float(f[2])
        cache[key] = r
        return r

    lines = [l.rstrip("\n").split("\t") for l in open(pairs, encoding="utf8")]
    step = lambda l: l[:: max(1, len(l) // limit)]
    same = [((l[0], l[1]), (l[0], l[2])) for l in step([l for l in lines if len(l) == 3])]
    diff = [((l[0], l[1]), (l[2], l[3])) for l in step([l for l in lines if len(l) == 4])]
    cos = lambda ps, f, g: np.sort([float(x @ y) for p, q in ps if (x := f(*p)) is not None and (y := g(*q)) is not None])
    phone = {}
    for l in open(iphone, encoding="utf8"):
        p = l.split()
        phone[f"{p[0]} {p[1]}"] = (float(p[2]), float(p[3]), np.array(p[4:], np.float32))
    ios = lambda name, n: phone.get(f"{name} {n}", (0, 0, None))[2]
    bad = False
    for title, f, g in (("Android / Android", vec, vec), ("iPhone / iPhone", ios, ios), ("iPhone-да тіркелген / Android-та тексерілген", ios, vec)):
        s, d = cos(same, f, g), cos(diff, f, g)
        miss, wrong = (s < LIMIT).mean() * 100, (d >= LIMIT).mean() * 100
        print(f"{title}: өз адамын танымады {miss:.2f}% ({len(s)}), бөтенді қабылдады {wrong:.2f}% ({len(d)}), медиана {np.median(s):.3f} / {np.median(d):.3f}")
        bad |= miss > 5 or wrong > 1
    print("суреттер", len(cache), "бет табылмады", missed)
    both = [k for k in turn if k in phone]
    one = np.array([phone[k][2] @ cache[k] for k in both])
    print(f"бір сурет, екі телефон: cos медиана {np.median(one):.3f}, 5% {np.percentile(one, 5):.3f}")
    a, b = np.array([turn[k] for k in both]), np.array([phone[k][0] for k in both])
    k = np.polyfit(b, a, 1)
    print(f"бұрылу: Android = {k[0]:.2f} * iPhone + {k[1]:.3f}, корреляция {np.corrcoef(a, b)[0, 1]:.3f}")
    print(f"iPhone «тік» дегендердің {(abs(a[abs(b) < .14]) < .14).mean() * 100:.0f}%-ы Android-та да тік; iPhone 0.22-ден асқандардың {(abs(a[abs(b) > .22]) > .22).mean() * 100:.0f}%-ы Android-та да асады")
    print(f"беттің ені Android / iPhone: {np.median([width[k] / phone[k][1] for k in both]):.2f}")
    if bad:
        sys.exit("ТЕКСЕРУДЕН ӨТПЕДІ")
    print("OK")


def faces(yunet, root, pairs, out):
    import cv2

    det = cv2.FaceDetectorYN.create(yunet, "", (250, 250), 0.8, 0.3, 50)
    ok = {}
    for l in open(pairs, encoding="utf8"):
        p = l.rstrip("\n").split("\t")
        if len(p) != 3:
            continue
        path = f"{root}/{p[0]}/{p[0]}_{int(p[1]):04d}.jpg"
        _, l = det.detect(cv2.imread(path))
        # Кадрда жалғыз, ортада, жеткілікті үлкен бет
        if l is None or len(l) > 1 or not 80 < l[0][2] < 190 or abs(l[0][0] + l[0][2] / 2 - 125) > 30 or abs(l[0][1] + l[0][3] / 2 - 125) > 30:
            continue
        f = l[0]
        a, b, nose = f[4:6], f[6:8], f[8:10]
        d = b - a
        ok[path] = (float((nose - (a + b) / 2) @ d / (d @ d)), abs(np.degrees(np.arctan2(d[1], d[0]))))
    os.makedirs(out, exist_ok=True)
    front = min(ok, key=lambda k: abs(ok[k][0]) + ok[k][1] / 50)
    for name, k in (("front", front), ("left", max(ok, key=lambda k: ok[k][0])), ("right", min(ok, key=lambda k: ok[k][0]))):
        cv2.imwrite(f"{out}/{name}.png", cv2.imread(k))
        print(name, [round(x, 2) for x in ok[k]])


{"half": half, "test": test, "faces": faces}[sys.argv[1]](*sys.argv[2:])
