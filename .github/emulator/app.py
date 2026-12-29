"""DocVault: update test (build 8 -> the newest build), the phone walk, then turned, killed, offline, a very large backup and a real reminder."""
import copy, datetime as dt, hashlib, json, site, subprocess, uuid, zipfile
subprocess.run(['python3', '-m', 'pip', 'install', '-q', '--break-system-packages', 'pillow', 'pillow-heif'], check=True)
site.addsitedir(site.getusersitepackages())
import pillow_heif
from PIL import Image, ImageDraw
from lib import *

pillow_heif.register_heif_opener()
PKG = 'com.smitv.docvault'
ROOT = '/sdcard/DocVault'
DAD = "Dad O'Neil, Sr"
TODAY = dt.date.fromisoformat(sh('date +%Y-%m-%d').strip())
MADE = OUT.parent / 'made-files'
MADE.mkdir(exist_ok=True)

# ---------------------------------------------------------------- test papers, each in its own colour
COLORS = {}
AUTH = 'Authentication required|Verify identity|Enter your'


def paper(name, rgb, pages=1, size=(1000, 1400)):
    ims = []
    for i in range(pages):
        im = Image.new('RGB', size, rgb if i == 0 else (240, 240, 240))
        ImageDraw.Draw(im).text((60, 60), f'TEST {name} page {i + 1}', fill='white', font_size=60)
        ims.append(im)
    f = MADE / name
    ims[0].save(f, **(dict(save_all=True, append_images=ims[1:]) if name.endswith('.pdf') else {}))
    COLORS[name] = rgb


paper('passport.pdf', (30, 60, 150), 2)
paper('aadhaar.jpg', (200, 90, 30))
paper('insurance.pdf', (20, 130, 90))
paper('blood.png', (170, 30, 60))
paper('fridge.pdf', (90, 90, 20))
paper('fridge2.pdf', (20, 120, 150))
paper('tax1.jpg', (120, 60, 20))
paper('tax2.jpg', (60, 20, 120))
paper('sem1.jpg', (10, 110, 40))
paper('sem2.png', (110, 10, 110))
paper('sem3.pdf', (10, 60, 60), 3)
paper('undo.pdf', (150, 110, 10))
paper('lost.pdf', (10, 110, 170))
paper('photo.jpg', (190, 30, 30))
paper('iphone.heic', (20, 150, 40), size=(1200, 1600))
for n, rgb in enumerate([(130, 0, 200), (0, 90, 200), (200, 0, 120), (0, 140, 120), (150, 70, 0)], 1):
    paper(f'Tpaper{n}.{"pdf" if n % 2 else "jpg"}', rgb)


# ---------------------------------------------------------------- helpers
def hide_keyboard():
    """The keyboard can come up late, and a swipe over it types words."""
    time.sleep(1.2)
    for _ in range(2):
        if 'mInputShown=true' not in sh('dumpsys input_method'):
            return
        back(1.2)


def index(root=ROOT):
    return json.loads(adb('exec-out', 'cat ' + shlex.quote(root + '/docvault.json'), binary=True))


def doc(name, root=ROOT):
    d = [d for d in index(root)['documents'] if d['name'] == name and not d['archivedAt']]
    check(len(d) == 1, f'{len(d)} documents called {name!r} in docvault.json')
    return d[0]


def wait_doc(name, root=ROOT, timeout=25):
    end = time.time() + timeout
    while True:
        try:
            return doc(name, root)
        except Fail:
            if time.time() > end:
                raise
            time.sleep(1)


def papers(root=ROOT):
    return {k: v for k, v in files(root).items() if not k.startswith('docvault')}


def prefs():
    return adb('exec-out', f'cat /data/data/{PKG}/shared_prefs/FlutterSharedPreferences.xml', binary=True).decode()


def all_there(root=ROOT):
    """Every entry in the index has its file, and no file is left without an entry."""
    want, have = {d['path'] for d in index(root)['documents']}, set(papers(root))
    check(want == have, f'missing files: {sorted(want - have)[:5]}, files without an entry: {sorted(have - want)[:5]}')
    return len(have)


def pixel(x, y):
    f = OUT / 'now.png'
    f.write_bytes(adb('exec-out', 'screencap', '-p', binary=True))
    return Image.open(f).convert('RGB').getpixel((x, y))


def is_color(x, y, rgb, what, tolerance=26):
    for _ in range(6):
        got = pixel(x, y)
        if all(abs(a - b) <= tolerance for a, b in zip(got, rgb)):
            return
        time.sleep(1)
    raise Fail(f'{what}: colour {got} on the screen, expected {rgb}')


def count_color(rgb, tolerance=26):
    im = Image.open(shot('app switcher')).convert('RGB').resize((270, 600))
    return sum(all(abs(a - b) <= tolerance for a, b in zip(p, rgb)) for p in im.get_flattened_data())


def home(start_again=False):
    """Back to the Home tab, whatever is open."""
    for _ in range(9):
        if 'mInputShown=true' in sh('dumpsys input_method'):  # it can cover the bar at the bottom
            back()
            continue
        ns = nodes()
        mine = any(n['pkg'] == PKG for n in ns)
        labels = {l for n in ns for l in n['label'].split('\n')}
        if mine and {'Library', 'Reminders', 'More', 'Home'} <= labels:
            return tab('Home')
        if 'Unlock DocVault' in labels:
            pin()
            continue
        if 'DocVault is locked' in labels:
            tap('Unlock', exact=True, wait=2)
            continue
        if not mine and any('launcher' in n['pkg'] for n in ns):
            break
        if 'Throw away' in labels:
            tap('Throw away', exact=True)
        else:
            back()
    stop(PKG)
    start(PKG, 7)
    if find('Unlock DocVault', timeout=1, required=False):
        pin()
    tab('Home')


def tab(name):
    tap(name, exact=True, timeout=20)


def pick(*names):
    """In Android's file picker: only these files are in Downloads, so they are always in sight."""
    if not find(re.escape(names[0]), timeout=6, required=False):
        tap('Show roots')
        tap('Downloads', exact=True)
    if len(names) == 1:
        return tap(re.escape(names[0]), wait=2.5)
    long_press(re.escape(names[0]))
    for n in names[1:]:
        tap(re.escape(n))
    tap('select|open', exact=True, wait=2.5)


def downloads(*names):
    sh('mkdir -p /sdcard/Download; rm -rf /sdcard/Download/*')
    for n in names:
        adb('push', MADE / n, f'/sdcard/Download/{n}')
    sh('content call --uri content://media --method scan_volume --arg external_primary >/dev/null 2>&1', check=False)


def expiry(day):
    hide_keyboard()  # it comes back when a sheet closes
    tap('Expiry date', exact=True, scroll=True)
    tap('Switch to input')
    type_in(0, day.strftime('%m/%d/%Y'))
    tap('OK', exact=True)


def add(names, name=None, category=None, who=None, group=None, expires=None, combine=False, save=True):
    downloads(*names)
    home()
    tap('Add document', exact=True)
    tap('Choose file', exact=True, wait=2)
    pick(*names)
    if combine:
        tap('Combine into one PDF')
    if name:
        type_in(0, name)
        hide_keyboard()
    if category:
        if find(category, exact=True, timeout=1, required=False):
            tap(category, exact=True)
        else:
            tap(r'\+ New', exact=True, scroll=True)
            type_in(0, category)
            tap('Add', exact=True)
    if who:
        tap('Me', exact=True, scroll=True)
        tap(re.escape(who), exact=True)
        hide_keyboard()
    if group:
        tap('None', exact=True, scroll=True)
        tap('New group', exact=True)
        type_in(0, group)
        tap('Create', exact=True)
        hide_keyboard()
    if expires:
        expiry(expires)
    if save:
        tap('Save document|Save \\d+ documents', exact=True, wait=2)
        gone('Save document|Save \\d+ documents', timeout=40)


def open_search():
    """adb does not see the words in the search bar, so it is found by the button in it."""
    tap_xy(400, middle(find('Filter and sort'))[1], wait=1.5)


def open_doc(name):
    home()
    open_search()
    type_in(0, name)
    hide_keyboard()
    tap(re.escape(name) + r'\n[^\n]* · ', wait=2)
    find('Open document', exact=True)


def preview_is(file, what):
    is_color(540, 620, COLORS[file], f'{what}: small picture')


def pin():
    """Types the phone's own PIN when Android asks for it."""
    find(AUTH, timeout=15)
    type_text('1234')
    key('KEYCODE_ENTER', 2.5)


def storage_save(timeout=60):
    """'Back up now' and Android's save screen. Gives the zip as a file here."""
    sh('rm -rf /sdcard/Download/*')
    home()
    tab('More')
    tap('Storage & folders')
    tap('Back up now', exact=True)
    tap('save', exact=True, timeout=timeout)
    last = -1
    while True:
        z = sh('ls -l /sdcard/Download/*.zip 2>/dev/null', check=False).split()
        n = int(z[4]) if len(z) > 4 else 0
        if n and n == last:
            break
        check(timeout > 0, f'no finished zip in Downloads: {z}')
        last, timeout = n, timeout - 3
        time.sleep(3)
    name = sh('ls /sdcard/Download').strip()
    adb('pull', f'/sdcard/Download/{name}', MADE / 'backup.zip', timeout=300)
    return name


def zip_has_all(want):
    have = {}
    with zipfile.ZipFile(MADE / 'backup.zip') as z:
        for i in z.infolist():
            if not i.is_dir():
                h = hashlib.md5()
                with z.open(i) as f:
                    while part := f.read(1 << 20):
                        h.update(part)
                have[i.filename.split('/', 1)[1]] = h.hexdigest()
    bad = [k for k, v in want.items() if have.get(k) != v]
    check(not bad, f'{len(bad)} of {len(want)} papers missing or different in the zip: {bad[:5]}')
    check('docvault.json' in have, 'no docvault.json in the zip')
    print(f'zip: {len(want)} papers with the same content, {(MADE / "backup.zip").stat().st_size >> 20} MB')


def alarms():
    out = []
    for block in sh('dumpsys alarm').split('Alarm{')[1:]:
        if PKG in block.split('\n')[0] and (m := re.search(r'origWhen=(\d+-\d+-\d+ \d+:\d+)', block)):
            out.append(m[1])
    return sorted(set(out))


# ---------------------------------------------------------------- the old app
with step('old app: install and make a vault'):
    install('apk/old.apk')
    print(version(PKG))
    grant(PKG, 'POST_NOTIFICATIONS')
    sh(f'appops set {PKG} MANAGE_EXTERNAL_STORAGE allow')
    start(PKG, 10)
    type_in(0, "Ravi D'Souza")
    hide_keyboard()
    tap('Create my vault', exact=True, wait=3)
    find('Library', exact=True)
    check(index()['profiles'][0]['name'] == "Ravi D'Souza", 'the name is not in docvault.json')

with step('old app: family member'):
    home()
    tab('More')
    tap('Family\n')
    tap('Add family member', exact=True)
    type_in(0, DAD)
    hide_keyboard()
    tap('Parent', exact=True)
    tap('2 weeks', exact=True)
    tap('Save profile', exact=True, wait=2)
    p = index()['profiles'][1]
    check((p['name'], p['remindDays'], p['relation']) == (DAD, 14, 'Parent'), str(p))

for args, kw in [
    ((['passport.pdf'], 'Passport', 'ID'), dict(expires=dt.date(2031, 8, 15))),
    ((['aadhaar.jpg'], "Aadhaar card, Ravi's copy", 'ID'), {}),
    ((['insurance.pdf'], 'Car insurance Rs 1234.56', 'Vehicle'), dict(expires=TODAY + dt.timedelta(20))),
    ((['blood.png'], 'Blood test', 'Medical', DAD), dict(expires=TODAY - dt.timedelta(10))),
    ((['fridge.pdf'], 'Fridge bill', 'Receipts'), {}),
    ((['tax1.jpg', 'tax2.jpg'], 'House tax 2026', 'Property'), dict(combine=True)),
    ((['sem1.jpg', 'sem2.png', 'sem3.pdf'], None, 'Education'), dict(group='Semester results, 2026')),
]:
    with step(f'old app: add {args[1] or "a group of three"}'):
        add(*args, **kw)
        wait_doc(args[1] or 'sem3')

with step('old app: pins, snooze, renewed copy, keep locked'):
    open_doc('Passport')
    preview_is('passport.pdf', 'Passport')
    tap('Pin document')
    open_doc('House tax 2026')
    tap('Keep locked', scroll=True)
    open_doc('Fridge bill')
    tap('Replace', exact=True)
    downloads('fridge2.pdf')
    tap('Choose file', exact=True, wait=2)
    pick('fridge2.pdf')
    tap('Save renewed copy', exact=True, wait=3)
    home()
    tab('Reminders')
    tap('Snooze', exact=True)
    tab('Library')
    tap(r'Groups · 1')
    tap('Semester results, 2026')
    tap('Pin group')
    home()
    j = index()
    ds = {d['name']: d for d in j['documents'] if not d['archivedAt']}
    check(ds['Passport']['pinnedAt'] and ds['House tax 2026']['locked'] and ds['Blood test']['snoozedUntil'] and j['groups'][0]['pinnedAt']
          and sum(1 for d in j['documents'] if d['archivedAt']) == 1, 'pin, lock, snooze, history or group pin is not saved')

with step('old app: 300 more papers'):
    stop(PKG)
    j = index()
    like = next(d for d in j['documents'] if d['name'] == 'Fridge bill' and not d['archivedAt'])
    dad = j['profiles'][1]
    bulk = MADE / 'bulk'
    bulk.mkdir(exist_ok=True)
    for i in range(1, 301):
        f = bulk / f'Bill {i:03}, Rs {i * 7.35:.2f}.pdf'
        f.write_bytes((MADE / 'fridge.pdf').read_bytes() + b'\n%% ' + str(i).encode())
        j['documents'].append({**copy.deepcopy(like), 'id': str(uuid.uuid4()), 'name': f.name[:-4], 'category': 'Finance',
                               'profileId': dad['id'], 'path': f'{dad["name"]}/Finance/{f.name}', 'sizeBytes': f.stat().st_size,
                               'expiry': (TODAY + dt.timedelta(400 + i)).isoformat() + 'T00:00:00.000' if i % 10 == 0 else None})
    (MADE / 'docvault.json').write_text(json.dumps(j, indent=2))
    folder = f'{ROOT}/{dad["name"]}/Finance'
    sh('mkdir -p ' + shlex.quote(folder))
    adb('push', *sorted(bulk.glob('*.pdf')), folder, timeout=200)
    adb('push', MADE / 'docvault.json', f'{ROOT}/docvault.json')
    start(PKG, 9)
    tab('Library')
    n = sum(1 for d in j['documents'] if not d['archivedAt'])
    find(f'Documents · {n}')
    print(all_there(), 'papers in the folder')

with step('walk 1: backup zip in the old app'):
    before_files = papers()
    print(storage_save())
    zip_has_all(before_files)

with step('copy before the update'):
    home()
    tap('Viewing documents for', wait=1)
    back()
    before, before_files, before_prefs, before_alarms = index(), papers(), prefs(), alarms()
    print(len(before['documents']), 'entries,', len(before_files), 'files; reminders set:', before_alarms[:6], len(before_alarms))

# ---------------------------------------------------------------- the update
with step('walk 2: install the new app over it'):
    stop(PKG)
    install('apk/new.apk', update=True)
    print(version(PKG))
    start(PKG, 10)
    find('Library', exact=True)
    time.sleep(3)
    after, after_files, after_prefs = index(), papers(), prefs()
    tables = ('profiles', 'groups', 'documents')
    bad = lost_rows({t: before[t] for t in tables}, {t: after[t] for t in tables})
    check(not bad, f'{len(bad)} entries lost or changed: {bad[:3]}')
    check(all(len(before[t]) == len(after[t]) for t in tables), 'another number of entries')
    check((before['categories'], before['settings']) == (after['categories'], after['settings']), 'categories or settings changed')
    check(before_files == after_files, f'files changed: {sorted(set(before_files.items()) ^ set(after_files.items()))[:4]}')
    old = dict(re.findall(r'name="([^"]+)"(?: value="|>)([^"<]*)', before_prefs))
    new = dict(re.findall(r'name="([^"]+)"(?: value="|>)([^"<]*)', after_prefs))
    check(all(new.get(k) == v for k, v in old.items()), f'app settings changed: {old} -> {new}')
    print('same:', {t: len(after[t]) for t in tables}, len(after_files), 'files, settings', old)
    print('reminders before', before_alarms[:4], 'after', alarms()[:4], len(alarms()))

with step('walk 2: the papers show in the new app'):
    see(r"Hello, Ravi D'Souza")
    for name, f in [('Passport', 'passport.pdf'), ("Aadhaar card, Ravi's copy", 'aadhaar.jpg'), ('Car insurance Rs 1234.56', 'insurance.pdf'),
                    ('Blood test', 'blood.png'), ('Fridge bill', 'fridge2.pdf'), ('House tax 2026', 'tax1.jpg'), ('sem2', 'sem2.png')]:
        open_doc(name)
        preview_is(f, name)
    open_doc('Passport')
    see('Unpin document', '15 Aug 2031', 'PDF · 2 pages')
    tap('Open document', exact=True, wait=3)
    is_color(540, 1200, COLORS['passport.pdf'], 'Passport opened big')
    home()
    tab('Library')
    find(f'Documents · {sum(1 for d in before["documents"] if not d["archivedAt"])}')
    tap('Groups · 1')
    tap('Semester results, 2026')
    see('Unpin group', 'sem1', 'sem2', 'sem3')
    home()
    tab('Reminders')
    see('Car insurance Rs 1234.56', 'History · 1')

# ---------------------------------------------------------------- the walk
with step('walk 3: back up in the new app, restore from the zip'):
    name = storage_save()
    zip_has_all(before_files)
    home()
    tab('More')
    tap('Restore on a new phone')
    tap('Import backup', wait=2)
    pick(name)
    n = sum(1 for d in before['documents'] if not d['archivedAt'])
    see('Vault found', 'DocVault restore', timeout=60)
    not_see('missing from this copy')
    shot('vault found')
    tap(f'Restore {n} documents', exact=True)
    tap('Switch', exact=True, wait=5)
    new_root = re.search(r'name="flutter.vault_path">([^<]*)', prefs())[1]
    print(new_root)
    check('DocVault restore' in new_root, 'the app did not go to the restored folder')
    check(papers(new_root) == before_files, 'the restored files are not the same')
    bad = lost_rows({t: before[t] for t in ('profiles', 'groups', 'documents')}, index(new_root))
    check(not bad, f'restored entries differ: {bad[:3]}')
    check(papers() == before_files, 'the old folder changed')
    for name, f in [('Passport', 'passport.pdf'), ('Blood test', 'blood.png'), ('sem2', 'sem2.png')]:
        open_doc(name)
        preview_is(f, 'restored ' + name)

with step('walk 3b: go back to the first folder'):
    home()
    tab('More')
    tap('Restore on a new phone')
    see('Vault found', 'Internal storage / DocVault', timeout=30)
    tap('Restore \\d+ documents', exact=True)
    tap('Switch', exact=True, wait=5)
    check(re.search(r'name="flutter.vault_path">([^<]*)', prefs())[1].endswith('/0/DocVault'), 'not back in the first folder')
    check(papers() == before_files, 'files changed')
    sh('rm -rf "/sdcard/DocVault restore"*')

with step('walk 4: delete, undo, delete'):
    add(['undo.pdf'], 'Test undo', 'Other')
    path = wait_doc('Test undo')['path']
    have = papers()
    for again in (False, True):
        open_doc('Test undo')
        tap('Delete', exact=True, scroll=True)
        tap('Delete', exact=True, wait=0.3)
        if not again:
            tap('Undo', exact=True, timeout=5)
            time.sleep(10)
            check(papers() == have, 'after Undo the folder is not the same')
            doc('Test undo')
    see('Test undo deleted', timeout=5)
    time.sleep(10)
    check({k for k in have if k not in papers()} == {path}, 'another file than the deleted one is gone')
    check(set(papers()) < set(have), 'extra files')
    check(not any(d['name'] == 'Test undo' for d in index()['documents']), 'still in docvault.json')
    all_there()

with step('walk 5: a family member with five papers gets another name'):
    home()
    tab('More')
    tap('Family\n')
    tap('Add family member', exact=True)
    type_in(0, 'Test person')
    hide_keyboard()
    tap('Save profile', exact=True, wait=2)
    five = [n for n in COLORS if n.startswith('Tpaper')]
    add(five, None, 'Medical', 'Test person')
    wait_doc('Tpaper5')
    was = {k: v for k, v in papers().items() if 'Test person' in k}
    check(len(was) == 5, f'{len(was)} papers in the folder of Test person')
    home()
    tab('More')
    tap('Family\n')
    tap('Test person\n')
    type_in(0, "Test person O'Two, new")
    hide_keyboard()
    tap('Save profile', exact=True, wait=4)
    now = {k: v for k, v in papers().items() if 'Test person' in k}
    check(sorted(was.values()) == sorted(now.values()) and all(k.startswith("Test person O'Two, new/") for k in now), f'after the rename: {now}')
    all_there()
    for f in five:
        open_doc(f.split('.')[0])
        preview_is(f, f)

with step('walk 6: the app is closed behind the camera'):
    sh('settings put global always_finish_activities 1')
    grant('com.android.camera2', 'CAMERA', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'RECORD_AUDIO')
    home()
    tap('Add document', exact=True)
    type_in(0, "Ration card, Mum's")
    hide_keyboard()
    tap('Take photo', exact=True, wait=6)
    print('app processes:', sh(f'pidof {PKG}', check=False).strip())
    sh(f'kill -9 $(pidof {PKG})')  # what 'Don't keep activities' does, and harder: the whole app is gone
    time.sleep(1)
    check(not sh(f'pidof {PKG}', check=False).strip(), 'the app is still running')
    print(screen()[:600])
    if n := find('next|allow|while using|ok|got it', exact=True, timeout=2, required=False):
        tap(n)
    tap('Shutter.*', timeout=10, wait=5)
    shot('camera')
    tap('Done', wait=9)
    see('Finish adding your document', timeout=25)
    tap('Continue', exact=True, wait=2)
    see('1 photo captured')
    check(fields()[0]['text'] == "Ration card, Mum's", f"the name is {fields()[0]['text']!r}")
    tap('Save document', exact=True, wait=3)
    d = wait_doc("Ration card, Mum's")
    check(d['sizeBytes'] > 5000 and d['path'] in papers(), str(d))
    sh('settings put global always_finish_activities 0')

with step('walk 7: control: without a lock the switcher shows the paper'):
    open_doc('Tpaper1')
    key('KEYCODE_HOME', 2)
    key('KEYCODE_APP_SWITCH', 3)
    if find('Clear all', timeout=1, required=False):
        sh('input swipe 200 1200 900 1200 300')  # it opened one card too far
        time.sleep(2)
    check(count_color(COLORS['Tpaper1.pdf']) > 200, 'the paper does not show, so this check proves nothing')
    key('KEYCODE_HOME', 2)

with step('walk 7: app lock and a locked person'):
    sh('locksettings set-pin 1234')
    stop(PKG)
    start(PKG, 7)
    tab('More')
    tap('App lock', scroll=True, wait=2)
    pin()
    check('app_lock" value="true"' in prefs(), 'App lock is not on')
    swipe_down()
    tap('Family\n')
    tap('Test person')
    tap('Lock this profile', scroll=True, wait=2)
    pin()
    tap('Save profile', exact=True, wait=2)
    check(index()['profiles'][2]['locked'], 'Test person is not locked')

with step('walk 7: locked: switcher, and after a minute'):
    home()
    tab('Library')
    if not find('Tpaper1', timeout=3, required=False):
        tab('Home')
        tap('Viewing documents for')
        tap("Test person O'Two, new", wait=2)
        if find(AUTH, timeout=3, required=False):
            pin()
    open_doc('Tpaper1')
    preview_is('Tpaper1.pdf', 'Tpaper1')
    key('KEYCODE_HOME', 2)
    key('KEYCODE_APP_SWITCH', 3)
    n = count_color(COLORS['Tpaper1.pdf'])
    key('KEYCODE_HOME', 65)
    check(n == 0, f'the paper shows in the app switcher ({n} points)')
    start(PKG, 5)
    see('DocVault is locked')
    not_see('Tpaper')
    tap('Unlock', exact=True, wait=2)
    pin()
    home()
    not_see('Tpaper')
    open_search()
    type_in(0, 'Tpaper')
    hide_keyboard()
    time.sleep(1)
    check(not re.search(r'Tpaper\d', screen()), 'search shows the papers of the locked person')
    home()
    tab('Library')
    not_see(r'Tpaper\d')

with step('walk 7: Back on the lock screen (was wrong in build 26)'):
    open_doc('Passport')
    key('KEYCODE_HOME', 35)
    start(PKG, 4)
    see('DocVault is locked')
    back(2)
    shot('Back on the lock screen')
    check('mInputShown=true' not in sh('dumpsys input_method'), 'the keyboard opens over the lock screen, with the last search in it')
    tap('Unlock', exact=True, wait=2)
    pin()
    see('Open document')

with step('app lock off again'):
    home()
    if not find('Everyone', exact=True, timeout=1, required=False):
        tap('Viewing documents for')
        tap('Everyone', exact=True)
    tab('More')
    tap('App lock', scroll=True, wait=2)  # off needs no PIN: the app is open already
    check('app_lock" value="false"' in prefs(), 'App lock is still on')

with step('walk 8: a date in 8 days gives a reminder tomorrow at 9:00'):
    open_doc('Fridge bill')
    tap('Edit details', scroll=True)
    expiry(TODAY + dt.timedelta(8))
    tap('Save changes', exact=True, wait=5)
    check(doc('Fridge bill')['expiry'].startswith(str(TODAY + dt.timedelta(8))), 'another date is saved')
    want = f'{TODAY + dt.timedelta(1)} 09:00'
    print('alarms:', alarms())
    check(want in alarms(), f'no reminder at {want}: {alarms()[:8]}')
    check(all(a.endswith('09:00') for a in alarms()), 'a reminder is not at 9:00')

with step('walk 9: a HEIC photo replaces a photo'):
    add(['photo.jpg'], 'Test photo', 'Other')
    wait_doc('Test photo')
    open_doc('Test photo')
    preview_is('photo.jpg', 'first photo')
    downloads('iphone.heic')
    tap('Replace', exact=True)
    tap('Choose file', exact=True, wait=2)
    pick('iphone.heic')
    shot('heic chosen')
    tap('Save renewed copy', exact=True, wait=4)
    preview_is('iphone.heic', 'new photo')
    tap('Open document', exact=True, wait=3)
    is_color(540, 1200, COLORS['iphone.heic'], 'new photo opened big')
    check(doc('Test photo')['path'].endswith('.heic'), doc('Test photo')['path'])
    all_there()

with step('walk 10: dark'):
    home()
    tab('More')
    tap('Dark', exact=True, scroll=True, wait=2)
    shot('dark more')
    check(sum(pixel(12, 1500)) < 150, 'the page is not dark')
    tab('Library')
    shot('dark library')
    tab('Home')
    swipe_down(0.5)
    time.sleep(3)
    shot('dark home')
    not_see('Could not', 'damaged', 'not there')
    tap('Add document', exact=True, wait=2)
    see('Take photo')

with step('walk 10: pull down shows a change made outside the app'):
    home()
    j = index()
    next(d for d in j['documents'] if d['name'] == 'Test photo' and not d['archivedAt'])['name'] = 'Changed on the laptop'
    (MADE / 'docvault.json').write_text(json.dumps(j, indent=2))
    adb('push', MADE / 'docvault.json', f'{ROOT}/docvault.json')
    swipe_down(0.5)
    find('Changed on the laptop', timeout=20)

# ---------------------------------------------------------------- beyond the walk
with step('turned screen'):
    home()
    rotate()
    shot('turned home')
    tap('Add document', exact=True, wait=2)
    type_in(0, 'Turned, half way')
    hide_keyboard()
    shot('turned add')
    rotate(False)
    check(fields()[0]['text'] == 'Turned, half way', 'the name is gone after turning')

with step('killed in the middle of an entry'):
    add(['lost.pdf'], "Half done, Ravi's", 'Finance', save=False)
    key('KEYCODE_HOME', 2)
    stop(PKG)
    start(PKG, 8)
    see('Finish adding your document')
    tap('Continue', exact=True, wait=2)
    check(fields()[0]['text'] == "Half done, Ravi's", fields()[0]['text'])
    tap('Save document', exact=True, wait=3)
    d = wait_doc("Half done, Ravi's")
    check(d['category'] == 'Finance' and papers()[d['path']] == hashlib.md5((MADE / 'lost.pdf').read_bytes()).hexdigest(), str(d))

with step('no internet'):
    internet(False)
    stop(PKG)
    start(PKG, 7)
    open_doc('Passport')
    preview_is('passport.pdf', 'Passport')
    internet(True)

with step('a 600 MB backup: make, check, restore (DM-15)'):
    stop(PKG)
    j = index()
    like = next(d for d in j['documents'] if d['name'] == 'Fridge bill' and not d['archivedAt'])
    me = j['profiles'][0]['name']
    sh('mkdir -p ' + shlex.quote(f'{ROOT}/{me}/Other'))
    for i in range(1, 4):
        path = f'{me}/Other/Large scan {i}.pdf'
        sh(f'dd if=/dev/urandom of={shlex.quote(ROOT + "/" + path)} bs=1048576 count=200 2>/dev/null', timeout=200)
        j['documents'].append({**like, 'id': str(uuid.uuid4()), 'name': f'Large scan {i}', 'category': 'Other', 'path': path,
                               'sizeBytes': 200 << 20, 'expiry': None})
    (MADE / 'docvault.json').write_text(json.dumps(j, indent=2))
    adb('push', MADE / 'docvault.json', f'{ROOT}/docvault.json')
    start(PKG, 9)
    all_there()
    have = papers()
    t = time.time()
    name = storage_save(timeout=300)
    print(f'backup took {time.time() - t:.0f} s')
    zip_has_all(have)
    home()
    tab('More')
    tap('Restore on a new phone')
    tap('Import backup', wait=2)
    t = time.time()
    pick(name)
    see('DocVault restore', timeout=300)
    print(f'unpacking took {time.time() - t:.0f} s')
    not_see('missing from this copy')
    tap('Restore \\d+ documents', exact=True)
    tap('Switch', exact=True, wait=4)
    if find(AUTH, timeout=4, required=False):
        pin()
    time.sleep(4)
    new_root = re.search(r'name="flutter.vault_path">([^<]*)', prefs())[1]
    check('DocVault restore' in new_root, 'the app did not go to the restored folder')
    check(papers(new_root) == have, 'the restored files are not the same')
    print(sh(f'dumpsys meminfo {PKG} | grep -m1 "TOTAL PSS"', check=False).strip())

with step('walk 8: the reminder itself, with the clock at tomorrow 10:05'):
    home()
    sh('settings put global auto_time 0; cmd notification cancel_all >/dev/null 2>&1; am broadcast -a none.none >/dev/null', check=False)
    check(f'{TODAY + dt.timedelta(1)} 09:00' in alarms(), f'the reminder is not set any more: {alarms()[:5]}')
    key('KEYCODE_HOME')
    stopped = sh(f'pidof {PKG}', check=False)
    sh((TODAY + dt.timedelta(1)).strftime('date %m%d1005%Y.00'))
    text = ''
    for _ in range(20):
        time.sleep(3)
        text = sh('dumpsys notification --noredact')
        if 'Your Fridge bill' in text:
            break
    print(re.findall(r'android\.(?:title|text)=.*', text)[:8])
    check('Your Fridge bill' in text and 'Expires in 7 days' in text, 'no notification came')
    sh('cmd statusbar expand-notifications')
    time.sleep(2)

done(PKG)
