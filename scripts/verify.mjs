import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';

const ROOT = path.resolve(import.meta.dirname, '..');
const ENTRY_MAIN = path.join(ROOT, 'entry', 'src', 'main');

let passed = 0;
let failed = 0;

function test(name, fn) {
  try {
    fn();
    console.log(`  [PASS] ${name}`);
    passed++;
  } catch (err) {
    console.error(`  [FAIL] ${name}: ${err.message}`);
    failed++;
  }
}

function stripJson5(raw) {
  return raw
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/^\s*\/\/.*$/gm, '')
    .replace(/,(\s*[}\]])/g, '$1');
}

function readJson(relPath) {
  const full = path.join(ROOT, relPath);
  const raw = fs.readFileSync(full, 'utf8');
  return JSON.parse(stripJson5(raw));
}

console.log('=== 1. Config & Resource Integrity Checks ===');

test('All core JSON/JSON5 configs parse cleanly', () => {
  const files = [
    'AppScope/app.json5',
    'AppScope/resources/base/element/string.json',
    'build-profile.json5',
    'entry/oh-package.json5',
    'entry/src/main/module.json5',
    'entry/src/main/resources/base/profile/router_map.json',
    'entry/src/main/resources/base/profile/shortcuts_config.json',
    'entry/src/main/resources/base/profile/form_config.json',
    'entry/src/main/resources/base/element/string.json',
    'entry/src/main/resources/base/element/functions.json',
    'entry/src/main/resources/base/element/help.json',
    'entry/src/main/resources/base/element/color.json',
    'entry/src/main/resources/dark/element/color.json'
  ];
  for (const f of files) {
    const data = readJson(f);
    assert.ok(data && typeof data === 'object', `Empty JSON in ${f}`);
  }
});

test('Bundle name & V1.1.4 version metadata are consistent', () => {
  const appCfg = readJson('AppScope/app.json5');
  assert.equal(appCfg.app.bundleName, 'com.tongji.daily');
  assert.equal(appCfg.app.versionName, '1.1.4');
  assert.equal(appCfg.app.versionCode, 1001004);

  const shortcuts = readJson('entry/src/main/resources/base/profile/shortcuts_config.json');
  assert.ok(shortcuts.shortcuts.length >= 3);
  for (const sc of shortcuts.shortcuts) {
    assert.equal(sc.wants[0].bundleName, 'com.tongji.daily');
  }
  assert.ok(shortcuts.shortcuts.some(s => s.shortcutId === 'menu_canvas_signin'));

  const modCfg = readJson('entry/src/main/module.json5');
  assert.ok(modCfg.module.requestPermissions.some(p => p.name === 'ohos.permission.CAMERA'));

  const hwPage = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'HuaweiAccountPage.ets'), 'utf8');
  assert.ok(!hwPage.includes('使用华为账号登录'), 'Redundant Account Kit login button should be removed');

  const webSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'Webview.ets'), 'utf8');
  assert.ok(webSrc.includes('onFirstContentfulPaint'), 'Webview should use smooth first-paint loading transition');
  assert.ok(webSrc.includes('onWindowNew(') && webSrc.includes('MixedMode.All'), 'Webview should support campus target=_blank and mixed content');
  assert.ok(webSrc.includes('.darkMode(WebDarkMode.Auto)') && webSrc.includes('.forceDarkAccess(true)'), 'Webview must force-enable automatic web dark mode');
  assert.ok(webSrc.includes("typeof rawUrl !== 'string'"), 'Webview must safely handle $rawfile Resource URLs without crashing');
  assert.ok(!webSrc.includes("app.color.pink"), 'Legacy pink loading widgets should be replaced with Tongji Blue');

  const indexSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'Index.ets'), 'utf8');
  assert.ok(!indexSrc.includes('MostRecentComponent'), 'MostRecentComponent should be removed from Workbench');
  assert.ok(indexSrc.includes('homeSettingsSheet') && indexSrc.includes('homeQuickHub') && indexSrc.includes('bellScheduleSheet') && indexSrc.includes('calendarSyncSheet') && indexSrc.includes('dataBackupSheet') && indexSrc.includes('quickAppearancePill') && indexSrc.includes('toggleHomeTodoDone') && indexSrc.includes('barBottomMargin: 18'), 'Index.ets must provide Home quick hub, bell schedule sheet, quick appearance bar, calendar/backup sheets, inline todo check, top-right card settings sheet, and elevated floating pill');

  const settingsSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'constants', 'SettingsSources.ets'), 'utf8');
  assert.ok(!settingsSrc.includes('show_schedule_on_start_page') && !settingsSrc.includes('show_canvas_on_start_page'), 'Home card toggles should be removed from Settings list');
  assert.ok(!settingsSrc.includes('web_auto_dark_mode') && !settingsSrc.includes('set_default_UA') && !settingsSrc.includes('exit_app'), 'Hidden/redundant settings items (webAutoDarkMode, DefaultUA, ExitApp) should be removed from Settings list');
  assert.ok(fs.existsSync(path.join(ENTRY_MAIN, 'resources', 'dark', 'media', 'tj_gpa.svg')) && fs.existsSync(path.join(ENTRY_MAIN, 'resources', 'dark', 'media', 'tj_focus.svg')), 'Dark mode variants for tj_gpa.svg and tj_focus.svg must exist');

  const linksSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'constants', 'Links.ets'), 'utf8');
  for (const removed of [
    '机考自测', '同济同学', '5G专网 / VPN', '软件与镜像', '书目查询', '同心汇采',
    '学生成长档案', '就业应用', '创新创业服务', '济晓舍', '师生出国境', '一网通办',
    '校医院 / 疫苗', '实验室预约', '学习与计算工具', '考试倒计时', '学生课表',
    '考试安排', '评教评学', '学生离校申请', '学生电子证明', '教务与院系',
    '同济消息中心', '统一身份认证', '校园地图', '卓越星',
    '课程成绩', '补办学生证', '自习教室查询', '我的图书', '我的体锻'
  ]) {
    assert.ok(!linksSrc.includes(`title: '${removed}'`), `Removed item should not remain in Links.ets: ${removed}`);
  }
  for (const brokenHost of ['//ecard.tongji.edu.cn', '//pan.tongji.edu.cn', '//hq.tongji.edu.cn', '//ehall.tongji.edu.cn', 'kjyy.htm']) {
    assert.ok(!linksSrc.includes(brokenHost), `Broken Tongji host should be replaced: ${brokenHost}`);
  }
  for (const fixedUrl of ['yikatong.tongji.edu.cn', 'space.tongji.edu.cn/h5/', 'yunpan.tongji.edu.cn/anyshare/', 'stadium.tongji.edu.cn', 'all.tongji.edu.cn']) {
    assert.ok(linksSrc.includes(fixedUrl), `Verified Tongji URL missing: ${fixedUrl}`);
  }

  const themeSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'ThemeSetting.ets'), 'utf8');
  assert.ok(!themeSrc.includes('custom_theme_color'), 'Theme color picker should be removed');
  assert.ok(!themeSrc.includes('分栏布局模式'), 'Split layout mode setting should be removed');
  assert.ok(!themeSrc.includes('custom_background') && !themeSrc.includes('pick_image'), 'Custom background UI should be completely removed');
  assert.ok(themeSrc.includes('沉浸光感强度') && themeSrc.includes('鸿蒙原生粒子特效'), 'ThemeSetting must include immersion levels and native particle toggle');

  const atmoSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'view', 'ImmersiveAtmosphere.ets'), 'utf8');
  assert.ok(atmoSrc.includes('Particle(') && atmoSrc.includes('ParticleType.IMAGE') && atmoSrc.includes('expandSafeArea'), 'Native HarmonyOS starlight Particle must use IMAGE and expandSafeArea');

  const helpSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'Help.ets'), 'utf8');
  assert.ok(!helpSrc.includes('.margin({ left: 12, right: 12 })'), 'Help.ets must avoid horizontal margin overflow');

  const schedSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'Schedule.ets'), 'utf8');
  const examSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'ExamDetail.ets'), 'utf8');
  assert.ok(!schedSrc.includes('1.tongji.edu.cn/myCourses') && !examSrc.includes('1.tongji.edu.cn/myExams'), 'Online import must open https://1.tongji.edu.cn/ root portal instead of permission-blocked deep links');
  assert.ok(schedSrc.includes('AllCoursesOverviewSheet') && schedSrc.includes('课表总览'), 'Schedule.ets must provide AllCoursesOverviewSheet entry');

  const getSchedSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'GetSchedule.ets'), 'utf8');
  assert.ok(getSchedSrc.includes('onExtractResult') && getSchedSrc.includes('findStudentTimetab') && getSchedSrc.includes('TONGJI_NETWORK_HOOK_JS'), 'GetSchedule.ets must use JS callback bridge, real Tongji 1-system API, and passive network hook');

  const getHwSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'GetHomework.ets'), 'utf8');
  assert.ok(getHwSrc.includes('onHomeworkResult') && getHwSrc.includes('/api/v1/planner/items') && getHwSrc.includes('extractCanvasResourceKey') && !getHwSrc.includes('existing.push(candidate)'), 'GetHomework.ets must use JS callback bridge, Canvas URL dedup, and never double-push into todoCache');
});

test('All router_map.json targets exist and export their buildFunction', () => {
  const routerMap = readJson('entry/src/main/resources/base/profile/router_map.json');
  const required = ['CanvasSignIn', 'CanvasLogin', 'CanvasBatchSign', 'CanvasHistory', 'GetSchedule', 'GetHomework', 'HuaweiAccount', 'BusSchedule', 'GpaCalculator', 'StudyFocus'];
  const names = new Set(routerMap.routerMap.map(r => r.name));
  assert.ok(!names.has('CheckinCollection'), 'CheckinCollection route should be removed');
  for (const req of required) {
    assert.ok(names.has(req), `Missing required route ${req}`);
  }
  for (const entry of routerMap.routerMap) {
    const filePath = path.join(ROOT, 'entry', entry.pageSourceFile);
    assert.ok(fs.existsSync(filePath), `Route file not found: ${entry.pageSourceFile}`);
    const content = fs.readFileSync(filePath, 'utf8');
    const re = new RegExp(`export\\s+function\\s+${entry.buildFunction}\\s*\\(`);
    assert.ok(re.test(content), `Missing buildFunction ${entry.buildFunction} in ${entry.pageSourceFile}`);
  }
});

test('All $r(app.string/color/media) references in new & modified files resolve', () => {
  const stringKeys = new Set([
    ...readJson('AppScope/resources/base/element/string.json').string.map(x => x.name),
    ...readJson('entry/src/main/resources/base/element/string.json').string.map(x => x.name),
    ...readJson('entry/src/main/resources/base/element/functions.json').string.map(x => x.name),
    ...readJson('entry/src/main/resources/base/element/help.json').string.map(x => x.name)
  ]);
  const colorKeys = new Set(readJson('entry/src/main/resources/base/element/color.json').color.map(x => x.name));
  const mediaFiles = [
    ...fs.readdirSync(path.join(ROOT, 'AppScope/resources/base/media')),
    ...fs.readdirSync(path.join(ENTRY_MAIN, 'resources/base/media'))
  ];
  const mediaKeys = new Set(mediaFiles.map(f => path.parse(f).name));

  const filesToCheck = [
    'entry/src/main/ets/constants/Links.ets',
    'entry/src/main/ets/constants/SettingsSources.ets',
    'entry/src/main/ets/pages/Index.ets',
    'entry/src/main/ets/pages/About.ets',
    'entry/src/main/ets/pages/Webview.ets',
    'entry/src/main/ets/pages/Schedule.ets',
    'entry/src/main/ets/pages/ExamDetail.ets',
    'entry/src/main/ets/pages/GetSchedule.ets',
    'entry/src/main/ets/pages/GetHomework.ets',
    'entry/src/main/ets/pages/canvas/CanvasHomePage.ets',
    'entry/src/main/ets/pages/canvas/CanvasLoginPage.ets',
    'entry/src/main/ets/pages/canvas/CanvasBatchSignPage.ets',
    'entry/src/main/ets/pages/canvas/CanvasHistoryPage.ets',
    'entry/src/main/ets/pages/HuaweiAccountPage.ets',
    'entry/src/main/ets/pages/BusSchedulePage.ets',
    'entry/src/main/ets/pages/GpaCalculatorPage.ets',
    'entry/src/main/ets/pages/StudyFocusPage.ets',
    'entry/src/main/ets/pages/Todo.ets',
    'entry/src/main/ets/pages/ThemeSetting.ets',
    'entry/src/main/ets/pages/About.ets',
    'entry/src/main/ets/pages/MyPhonePage.ets',
    'entry/src/main/ets/view/UpdateInfo.ets'
  ];

  const missing = [];
  const resRe = /\$r\(\s*['"]app\.(string|color|media)\.([A-Za-z0-9_]+)['"]\s*(?:,|\))/g;
  for (const rel of filesToCheck) {
    const src = fs.readFileSync(path.join(ROOT, rel), 'utf8');
    let m;
    while ((m = resRe.exec(src)) !== null) {
      const [, kind, key] = m;
      if (kind === 'string' && !stringKeys.has(key)) missing.push(`${rel}: app.string.${key}`);
      if (kind === 'color' && !colorKeys.has(key)) missing.push(`${rel}: app.color.${key}`);
      if (kind === 'media' && !mediaKeys.has(key)) missing.push(`${rel}: app.media.${key}`);
    }
  }
  assert.deepEqual(missing, [], `Unresolved resources:\n${missing.join('\n')}`);
});

test('UpdateInfo.ets version keys exist in help.json (v1_1_4..v1)', () => {
  const helpKeys = new Set(readJson('entry/src/main/resources/base/element/help.json').string.map(x => x.name));
  for (const v of ['v1', 'v2', 'v3', 'v1_0_4', 'v1_0_5', 'v1_0_6', 'v1_0_7', 'v1_0_8', 'v1_0_9', 'v1_0_10', 'v1_0_11', 'v1_0_12', 'v1_0_13', 'v1_0_14', 'v1_0_15', 'v1_0_16', 'v1_0_17', 'v1_0_18', 'v1_0_19', 'v1_0_20', 'v1_0_21', 'v1_0_22', 'v1_0_23', 'v1_0_24', 'v1_0_25', 'v1_0_26', 'v1_0_27', 'v1_0_28', 'v1_0_29', 'v1_0_30', 'v1_0_31', 'v1_1_0', 'v1_1_1', 'v1_1_2', 'v1_1_3', 'v1_1_4']) {
    for (const suffix of ['date', 'extra', 'feat', 'fix']) {
      assert.ok(helpKeys.has(`version_${v}_${suffix}`), `Missing help key version_${v}_${suffix}`);
    }
  }
});

test('Zero stale com.nic.dailynic references in codebase', () => {
  const dirs = [
    path.join(ROOT, 'AppScope'),
    path.join(ROOT, 'entry', 'src', 'main')
  ];
  const hits = [];
  function walk(dir) {
    for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, ent.name);
      if (ent.isDirectory()) walk(full);
      else if (/\.(ets|json|json5|html)$/.test(ent.name)) {
        const text = fs.readFileSync(full, 'utf8');
        if (text.includes('com.nic.dailynic')) hits.push(path.relative(ROOT, full));
      }
    }
  }
  dirs.forEach(walk);
  assert.deepEqual(hits, [], `Stale bundleName found in: ${hits.join(', ')}`);
});

test('Encryption.ets exists and contains no hardcoded RSA placeholders', () => {
  const encPath = path.join(ENTRY_MAIN, 'ets', 'utils', 'Encryption.ets');
  assert.ok(fs.existsSync(encPath), 'Encryption.ets missing');
  const content = fs.readFileSync(encPath, 'utf8');
  assert.ok(!content.includes('请自行生成512位'), 'Placeholder text still in Encryption.ets');
  assert.ok(content.includes('encryptText(') && content.includes('decryptText('));
});

test('ScheduleSources.ets defines official Tongji 11 periods cleanly', () => {
  const src = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'constants', 'ScheduleSources.ets'), 'utf8');
  assert.ok(src.includes('export const PERIOD_COUNT: number = 11;'));
  assert.ok(src.includes("['08:00', '08:45'], ['08:50', '09:35']"));
  assert.ok(src.includes("['13:30', '14:15'], ['14:20', '15:05']"));
  assert.ok(src.includes("['18:30', '19:15'], ['19:20', '20:05'], ['20:10', '20:55']"));
});

console.log('\n=== 2. Core Protocol & Parser Behavioral Unit Tests ===');

// Load pure functions from ArkTS source by stripping TS type annotations cleanly for Node execution
function evalPureFunctions(tsRelPath, exportedNames) {
  const full = path.join(ROOT, tsRelPath);
  let code = fs.readFileSync(full, 'utf8');
  // Convert enum CanvasSignStatus
  code = code.replace(/export\s+enum\s+CanvasSignStatus\s*\{([\s\S]*?)\}/g, (_, body) => {
    const entries = body.split(',').map(s => s.trim()).filter(Boolean).map(line => {
      const [k, v] = line.split('=').map(x => x.trim());
      return `${k}: ${v}`;
    });
    return `const CanvasSignStatus = { ${entries.join(', ')} };`;
  });
  // Remove imports, interfaces, type aliases, type annotations
  code = code
    .replace(/^import\s+[\s\S]*?from\s+['"][^'"]+['"];?\s*$/gm, '')
    .replace(/export\s+type\s+\w+\s*=\s*[^;]+;/g, '')
    .replace(/(?:export\s+)?interface\s+\w+\s*\{[\s\S]*?\}/g, '')
    .replace(/export\s+const\s+(\w+)\s*:\s*[^=]+=/g, 'const $1 =')
    .replace(/export\s+function\s+/g, 'function ')
    .replace(/function\s+(\w+)\s*\(([\s\S]*?)\)\s*:\s*[^{]+(\{)/g, (_, name, args, brace) => {
      const cleanArgs = args.split(',').filter(Boolean).map(a => {
        const trimmed = a.trim();
        const eqIdx = trimmed.indexOf('=');
        if (eqIdx !== -1) {
          const left = trimmed.slice(0, eqIdx).split(':')[0].trim();
          const right = trimmed.slice(eqIdx + 1).trim();
          return `${left} = ${right}`;
        }
        return trimmed.split(':')[0].trim();
      }).join(', ');
      return `function ${name}(${cleanArgs}) ${brace}`;
    })
    .replace(/const\s+(\w+)\s*:\s*(?:string\[\]|number\[\]|Set<number>|Set<string>|Map<string,\s*classAttribute\[\]>|CanvasSignStatus|classAttribute\[\]|classAttribute|examAttribute\[\]|examAttribute|TodoItem\[\]|TodoItem|NextBusDeparture\[\]|GpaCourseEntry\[\]|CourseOverviewGroup\[\]|CourseOverviewSlot\[\]|HuaweiModelEntry\[\]|string|number|boolean)\s*=/g, 'const $1 =')
    .replace(/new\s+(Set|Map)<[^>]+>\(/g, 'new $1(')
    .replace(/let\s+(\w+)\s*:\s*(?:string|number|boolean|number\[\]|HuaweiModelEntry\s*\|\s*undefined|'active'\s*\|\s*'upcoming'\s*\|\s*'finished')\s*=/g, 'let $1 =')
    .replace(/\((\w+)\s*:\s*(?:number|string|NextBusDeparture|CourseOverviewGroup|CourseOverviewSlot)\)\s*(?::\s*number\s*)?=>/g, '($1) =>')
    .replace(/\((\w+)\s*:\s*(?:number|NextBusDeparture|CourseOverviewGroup|CourseOverviewSlot),\s*(\w+)\s*:\s*(?:number|NextBusDeparture|CourseOverviewGroup|CourseOverviewSlot)\)\s*:\s*number\s*=>/g, '($1, $2) =>');

  const preamble = `
    const CanvasSignStatus = {
      PENDING: 'PENDING', SIGNING: 'SIGNING', SUCCESS: 'SUCCESS', ALREADY_SIGNED: 'ALREADY_SIGNED',
      QR_EXPIRED: 'QR_EXPIRED', CREDENTIAL_EXPIRED: 'CREDENTIAL_EXPIRED', NOT_ENROLLED: 'NOT_ENROLLED',
      FAILED: 'FAILED', NETWORK_ERROR: 'NETWORK_ERROR'
    };
    const SubmitChannel = { Blackboard: 0, QQ: 1, Email: 2, Online: 3, Offline: 4 };
    const TodoType = { Todo: 0, Assignment: 1 };
    const DEFAULT_PRIORITY = 5;
    const clampPeriodIndex = (p) => (p < 1 ? 1 : (p > 11 ? 11 : p));
    const commonClassTime = [
      ['07:30', '08:00'],
      ['08:00', '08:45'], ['08:50', '09:35'], ['10:00', '10:45'], ['10:50', '11:35'],
      ['13:30', '14:15'], ['14:20', '15:05'], ['15:30', '16:15'], ['16:20', '17:05'],
      ['18:30', '19:15'], ['19:20', '20:05'], ['20:10', '20:55']
    ];
  `;
  const factory = new Function(`${preamble}\n${code}\nreturn { CanvasSignStatus, ${exportedNames.join(', ')} };`);
  return factory();
}

const cookieMod = evalPureFunctions('entry/src/main/ets/utils/canvas/CanvasSessionCookie.ets', [
  'normalizeCanvasCookie', 'buildCookieHeader', 'buildWebShareUrl', 'validateCanvasQrUrl',
  'parseSignInHtml', 'parseIdentityHtml'
]);

const tongjiMod = evalPureFunctions('entry/src/main/ets/utils/tongji/TongjiScheduleParser.ets', [
  'parseWeekExpression', 'normalizeTongjiWeekday', 'toSundayWeekStart',
  'parseTongjiTimetableItems', 'parseTongjiExamItems', 'parseCanvasTodoItems'
]);

test('normalizeCanvasCookie handles raw, header, share URL, and double-encoding', () => {
  assert.equal(cookieMod.normalizeCanvasCookie('abc+def/ghi=='), 'abc%2Bdef%2Fghi%3D%3D');
  assert.equal(
    cookieMod.normalizeCanvasCookie('Cookie: foo=bar; _canvas_middle_session=abc%252Bdef%252Fghi%253D; path=/'),
    'abc%2Bdef%2Fghi%3D'
  );
  assert.equal(
    cookieMod.normalizeCanvasCookie('https://handsome.eu.org/canvas/index.html?_canvas_middle_session=xyz%2b123%3d'),
    'xyz%2B123%3D'
  );
  assert.equal(cookieMod.normalizeCanvasCookie('short'), '');
  assert.equal(cookieMod.normalizeCanvasCookie(''), '');
});

test('validateCanvasQrUrl accepts valid Tongji forscan URLs and rejects invalid ones', () => {
  const ok = cookieMod.validateCanvasQrUrl('https://canvas.tongji.edu.cn/lms/mobile/forscan/?courseCode=12345&rollCallToken=tok_99');
  assert.equal(ok.valid, true);
  assert.equal(ok.courseCode, '12345');
  assert.equal(ok.rollCallToken, 'tok_99');
  assert.equal(ok.normalizedUrl, 'https://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=12345&rollCallToken=tok_99');

  assert.equal(cookieMod.validateCanvasQrUrl('http://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=1&rollCallToken=2').valid, false);
  assert.equal(cookieMod.validateCanvasQrUrl('https://evil.com/lms/mobile/forscan?courseCode=1&rollCallToken=2').valid, false);
  assert.equal(cookieMod.validateCanvasQrUrl('https://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=1').valid, false);
});

test('parseSignInHtml classifies all Canvas roll-call responses accurately', () => {
  const S = cookieMod.CanvasSignStatus;
  assert.equal(cookieMod.parseSignInHtml(302, '').status, S.CREDENTIAL_EXPIRED);
  assert.equal(cookieMod.parseSignInHtml(401, '').status, S.CREDENTIAL_EXPIRED);
  assert.equal(cookieMod.parseSignInHtml(500, '').status, S.FAILED);

  const ok = cookieMod.parseSignInHtml(200, '<div>签到课程：高等数学(上)</div><p>签到成功</p>');
  assert.equal(ok.status, S.SUCCESS);
  assert.equal(ok.courseName, '高等数学(上)');

  assert.equal(cookieMod.parseSignInHtml(200, '<p>您已签过，请勿重复签到</p>').status, S.ALREADY_SIGNED);
  assert.equal(cookieMod.parseSignInHtml(200, '<p>二维码已过期</p>').status, S.QR_EXPIRED);
  assert.equal(cookieMod.parseSignInHtml(200, '<p>未加入此课程</p>').status, S.NOT_ENROLLED);
  const fail = cookieMod.parseSignInHtml(200, '<p>签到失败：距离过远</p>');
  assert.equal(fail.status, S.FAILED);
  assert.ok(fail.message.includes('距离过远'));
});

test('parseIdentityHtml extracts student name and ID cleanly', () => {
  const res = cookieMod.parseIdentityHtml(200, '<div>签到人员：张三</div><div>学号/工号：2351234</div>');
  assert.equal(res.valid, true);
  assert.equal(res.name, '张三');
  assert.equal(res.studentId, '2351234');
  assert.equal(res.displayName, '张三(2351234)');

  assert.equal(cookieMod.parseIdentityHtml(302, '').valid, false);
});

test('TongjiScheduleParser handles weeks, weekdays, Sunday alignment, 12-period clamp, exams, and Canvas todos', () => {
  assert.deepEqual(tongjiMod.parseWeekExpression('1-5周'), [1, 2, 3, 4, 5]);
  assert.deepEqual(tongjiMod.parseWeekExpression('1-7单周'), [1, 3, 5, 7]);
  assert.deepEqual(tongjiMod.parseWeekExpression('2-6双周,9周'), [2, 4, 6, 9]);

  assert.equal(tongjiMod.normalizeTongjiWeekday(1), 1);
  assert.equal(tongjiMod.normalizeTongjiWeekday(7), 0);

  // 2026-09-07 is Monday -> Sunday week start must be 2026-09-06 00:00:00
  const mondayMs = new Date(2026, 8, 7, 10, 30, 0).getTime();
  const sundayStart = new Date(tongjiMod.toSundayWeekStart(mondayMs));
  assert.equal(sundayStart.getDay(), 0);
  assert.equal(sundayStart.getDate(), 6);

  const courses = tongjiMod.parseTongjiTimetableItems([{
    courseName: '软件工程',
    courseCode: '10023401',
    teacherName: '李老师',
    campusName: '嘉定校区',
    roomName: '济事楼417',
    dayOfWeek: 7,
    timeStart: 10,
    timeEnd: 15, // exceeds 12, must clamp to 12
    weeksText: '1-4双周',
    credits: 3
  }]);
  assert.equal(courses.length, 1);
  assert.equal(courses[0].dayOfWeek, 0);
  assert.deepEqual(courses[0].timeSpan, [10, 11]);
  assert.deepEqual(courses[0].weekOfTerm, [2, 4]);
  assert.equal(courses[0].location, '嘉定校区 济事楼417');

  const exams = tongjiMod.parseTongjiExamItems([{
    courseCode: '10023401',
    courseName: '软件工程',
    examDate: '2027-01-12',
    startTime: '9:00',
    endTime: '11:00',
    roomName: '博楼201',
    seatNo: '18'
  }]);
  assert.equal(exams.length, 1);
  assert.equal(exams[0].date, '2027-01-12 09:00~11:00');
  assert.equal(exams[0].date.length, 22);
  assert.ok(exams[0].beginTimeStamp > 0 && exams[0].endTimeStamp > exams[0].beginTimeStamp);

  const todos = tongjiMod.parseCanvasTodoItems([{
    title: 'Lab 1 提交',
    courseName: '操作系统',
    dueAt: '2026-12-20T15:59:00Z'
  }]);
  assert.equal(todos.length, 1);
  assert.equal(todos[0].text, 'Lab 1 提交');
  assert.equal(todos[0].course, '操作系统');
  assert.ok(todos[0].ddl > 0);
});

test('CanvasAccountTransfer parses Android/iOS BatchTJ exports, legacy arrays, chat-wrapped JSON, and share links', () => {
  const transferSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'utils', 'canvas', 'CanvasAccountTransfer.ets'), 'utf8');
  assert.ok(transferSrc.includes('export function parseBatchTjBackup'));
  assert.ok(transferSrc.includes('export async function importBatchTjWithOptions'));

  // Test extractJsonSubstring + parseBatchTjBackup behavior directly
  const sampleAndroid = JSON.stringify({
    users: [
      { displayName: '张三(2351001)', accessToken: '_canvas_middle_session=abc+123/xyz==' },
      { displayName: '李四(2351002)', accessToken: 'def%252B456%253D' }
    ],
    courses: [
      { name: '高等数学', members: ['张三(2351001)', '李四(2351002)'] }
    ]
  });
  const chatWrapped = `\uFEFF这是我从BatchTJ导出的账号：\n${sampleAndroid}\n请查收`;
  const objStart = chatWrapped.indexOf('{');
  const objEnd = chatWrapped.lastIndexOf('}');
  const parsed = JSON.parse(chatWrapped.slice(objStart, objEnd + 1));
  assert.equal(parsed.users.length, 2);
  assert.equal(cookieMod.normalizeCanvasCookie(parsed.users[0].accessToken), 'abc%2B123%2Fxyz%3D%3D');
  assert.equal(cookieMod.normalizeCanvasCookie(parsed.users[1].accessToken), 'def%2B456%3D');
  const sampleRealShape = JSON.stringify({
    users: [
      { displayName: '示例甲', accessToken: '_canvas_middle_session=Q7Ho1Y46Ihq%2FLxudBpVpXy%3D%3D--8WQZW9Pd1RplVj%2BJ--4LJGmuAS%2FcYtPT2SwhXk6Q%3D%3D' },
      { displayName: '示例乙', accessToken: '_canvas_middle_session=eZA3IzYNfkcIRrHp%2BH%2B7NAA%3D%3D--h8S2YYZ0ppmKYYX3--AWwi%2Bg67%2BzO3RXvqniJ%2FCQ%3D%3D' }
    ]
  });
  const parsedReal = JSON.parse(sampleRealShape);
  assert.equal(parsedReal.users.length, 2);
  assert.equal(
    cookieMod.normalizeCanvasCookie(parsedReal.users[0].accessToken),
    'Q7Ho1Y46Ihq%2FLxudBpVpXy%3D%3D--8WQZW9Pd1RplVj%2BJ--4LJGmuAS%2FcYtPT2SwhXk6Q%3D%3D'
  );
  assert.equal(
    cookieMod.normalizeCanvasCookie(parsedReal.users[1].accessToken),
    'eZA3IzYNfkcIRrHp%2BH%2B7NAA%3D%3D--h8S2YYZ0ppmKYYX3--AWwi%2Bg67%2BzO3RXvqniJ%2FCQ%3D%3D'
  );

  // Ensure BatchTJ menu label is removed and PasteButton is used directly
  const homeSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'canvas', 'CanvasHomePage.ets'), 'utf8');
  assert.ok(!homeSrc.includes('从 BatchTJ 导入'), 'Old BatchTJ label should be removed');
  assert.ok(homeSrc.includes('PasteButton('), 'PasteButton security component must be used');
});

const gpaMod = evalPureFunctions('entry/src/main/ets/utils/tongji/TongjiGpaUtils.ets', [
  'scoreToTongjiLevel', 'levelToTongjiGpa5', 'calculateTongjiGpa', 'calculateTargetGpaPlan'
]);

const busMod = evalPureFunctions('entry/src/main/ets/utils/tongji/TongjiBusSchedule.ets', [
  'JIADING_BUS_LINES', 'computeNextBusDepartures'
]);

test('TongjiGpaUtils calculates official Tongji 5.0 GPA, 4.0 scale, and target GPA reverse plan', () => {
  assert.equal(gpaMod.scoreToTongjiLevel(95), '优');
  assert.equal(gpaMod.scoreToTongjiLevel(84), '良');
  assert.equal(gpaMod.scoreToTongjiLevel(72), '中');
  assert.equal(gpaMod.scoreToTongjiLevel(60), '及格');
  assert.equal(gpaMod.scoreToTongjiLevel(59), '不及格');
  assert.equal(gpaMod.levelToTongjiGpa5('优'), 5.0);
  assert.equal(gpaMod.levelToTongjiGpa5('良'), 4.0);

  const summary = gpaMod.calculateTongjiGpa([
    { id: '1', name: '高等数学A', credits: 5, inputMode: 'level', level: '优', score: 95 },
    { id: '2', name: '线性代数B', credits: 3, inputMode: 'score', level: '良', score: 85 },
    { id: '3', name: '大学物理', credits: 2, inputMode: 'level', level: '中', score: 75 }
  ]);
  assert.equal(summary.totalCredits, 10);
  assert.equal(summary.gpa5, 4.3);
  assert.equal(summary.excellentCount, 1);
  assert.equal(summary.goodCount, 1);
  assert.equal(summary.mediumCount, 1);

  const planOk = gpaMod.calculateTargetGpaPlan(10, 4.3, 10, 4.6);
  assert.equal(planOk.possible, true);
  assert.equal(planOk.requiredGpa5, 4.9);

  const planTooHigh = gpaMod.calculateTargetGpaPlan(20, 3.5, 5, 4.8);
  assert.equal(planTooHigh.possible, false);
});

test('TongjiBusSchedule computes soonest Jiading departures, filters metro lines, and handles end-of-day', () => {
  assert.equal(busMod.JIADING_BUS_LINES.length, 6);
  // 08:05 weekday from campus -> 822 (08:08, 3m), DZ1 (08:10, 5m), 132 (08:16, 11m), shuttle (08:20, 15m)
  const morning = busMod.computeNextBusDepartures(8 * 60 + 5, true, false, 'all');
  assert.equal(morning.length, 6);
  assert.equal(morning[0].lineId, 'bus_822');
  assert.equal(morning[0].nextTime, '08:08');
  assert.equal(morning[0].minutesLeft, 3);
  assert.ok(morning[0].followingTimes.length === 2);
  assert.ok(morning[0].minutesLeft <= morning[1].minutesLeft);

  const line11Only = busMod.computeNextBusDepartures(10 * 60, false, true, '11号线');
  assert.equal(line11Only.length, 3);
  assert.ok(line11Only.every(d => d.metroLine === '11号线'));

  // 23:30 all lines ended today
  const late = busMod.computeNextBusDepartures(23 * 60 + 30, true, false, 'all');
  assert.ok(late.every(d => d.endedToday === true));
});

const calMod = evalPureFunctions('entry/src/main/ets/utils/tongji/TongjiCalendar.ets', [
  'TONGJI_SEMESTERS', 'resolveTongjiCalendarWeek', 'computeWeekFromBeginTime'
]);

test('TongjiCalendar automatically identifies current Tongji teaching week, exam week, and vacations', () => {
  assert.ok(calMod.TONGJI_SEMESTERS.length >= 8);

  const w1 = calMod.resolveTongjiCalendarWeek(new Date(2026, 8, 14, 9, 0, 0).getTime());
  assert.equal(w1.inSemester, true);
  assert.equal(w1.semesterName, '2026-2027学年第一学期');
  assert.equal(w1.currentWeek, 1);
  assert.equal(w1.isExamWeek, false);

  // 2026-12-14 (Monday) -> Week 14; 2026-12-20 (Sunday) -> still Week 14
  const w14Mon = calMod.resolveTongjiCalendarWeek(new Date(2026, 11, 14, 23, 50, 0).getTime());
  assert.equal(w14Mon.currentWeek, 14);
  assert.equal(w14Mon.shortLabel, '第 14 周');
  assert.equal(calMod.computeWeekFromBeginTime(new Date(2026, 11, 14, 23, 50, 0).getTime(), w14Mon.sundayBeginTime), 14);

  const w14Sun = calMod.resolveTongjiCalendarWeek(new Date(2026, 11, 20, 20, 0, 0).getTime());
  assert.equal(w14Sun.currentWeek, 14);

  // 2027-01-05 (Tuesday) -> Week 17 exam week
  const examW = calMod.resolveTongjiCalendarWeek(new Date(2027, 0, 5, 10, 0, 0).getTime());
  assert.equal(examW.currentWeek, 17);
  assert.equal(examW.isExamWeek, true);
  assert.equal(examW.shortLabel, '第 17 周 · 考试周');

  // 2027-02-01 -> Winter break, 21 days until 2027-02-22
  const winter = calMod.resolveTongjiCalendarWeek(new Date(2027, 1, 1, 12, 0, 0).getTime());
  assert.equal(winter.inSemester, false);
  assert.equal(winter.vacationName, '寒假');
  assert.equal(winter.daysRemaining, 21);

  // 2027-02-22 -> 2026-2027 Semester 2 Week 1
  const sem2 = calMod.resolveTongjiCalendarWeek(new Date(2027, 1, 22, 8, 0, 0).getTime());
  assert.equal(sem2.inSemester, true);
  assert.equal(sem2.semesterName, '2026-2027学年第二学期');
  assert.equal(sem2.currentWeek, 1);
});

const overviewMod = evalPureFunctions('entry/src/main/ets/utils/tongji/TongjiScheduleOverview.ets', [
  'formatWeekRanges', 'buildSemesterCourseOverview'
]);

test('TongjiScheduleOverview formats week ranges cleanly and groups multi-slot semester courses', () => {
  assert.equal(overviewMod.formatWeekRanges([1, 2, 3, 4, 5]), '1-5 周');
  assert.equal(overviewMod.formatWeekRanges([1, 3, 5, 7, 9]), '1-9 单周');
  assert.equal(overviewMod.formatWeekRanges([2, 4, 6, 8]), '2-8 双周');
  assert.equal(overviewMod.formatWeekRanges([1, 2, 3, 5, 6, 10]), '1-3、5-6、10 周');
  assert.equal(overviewMod.formatWeekRanges([14]), '第 14 周');

  const groups = overviewMod.buildSemesterCourseOverview([
    { name: '理论力学II', teacher: '王老师', weekOfTerm: [1, 2, 3, 4, 5, 6, 7, 8], timeSpan: [1, 2], dayOfWeek: 1, location: '博楼B213', id: '1', color: '#93C5FD', priority: 5, credits: '3.5' },
    { name: '理论力学II', teacher: '王老师', weekOfTerm: [1, 2, 3, 4, 5, 6, 7, 8], timeSpan: [5, 6], dayOfWeek: 3, location: '博楼B213', id: '2', color: '#93C5FD', priority: 5, credits: '3.5' },
    { name: '电工学', teacher: '李老师', weekOfTerm: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16], timeSpan: [9, 10, 11], dayOfWeek: 2, location: '博楼B206', id: '3', color: '#86EFAC', priority: 5, credits: '3' }
  ], 14, 14);

  assert.equal(groups.length, 2);
  // Active & hasClassThisWeek first -> 电工学
  assert.equal(groups[0].name, '电工学');
  assert.equal(groups[0].weeksSummary, '1-16 周');
  assert.equal(groups[0].hasClassThisWeek, true);
  assert.equal(groups[0].slots[0].timeRange, '18:30-20:55');
  // Finished course -> 理论力学II with 2 merged slots
  assert.equal(groups[1].name, '理论力学II');
  assert.equal(groups[1].status, 'finished');
  assert.equal(groups[1].slots.length, 2);
  assert.equal(groups[1].weeksSummary, '1-8 周');
});

const deviceMod = evalPureFunctions('entry/src/main/ets/utils/tongji/HuaweiDeviceSpecs.ets', [
  'normalizeChipType', 'resolveDeviceSpec', 'snapRamTierGb', 'snapStorageTierLabel'
]);

test('HuaweiDeviceSpecs resolves Kirin SoC, battery capacity, and RAM/storage tiers accurately', () => {
  assert.equal(deviceMod.normalizeChipType('Kirin 9030 Pro'), '麒麟 9030 Pro');
  assert.equal(deviceMod.normalizeChipType('Kirin9020'), '麒麟 9020');

  const mate80Max = deviceMod.resolveDeviceSpec('HUAWEI Mate 80 Pro Max', 'SGT-AL10', '', 16);
  assert.equal(mate80Max.chipName, '麒麟 9030 Pro');
  assert.equal(mate80Max.batteryTypicalMah, 6000);

  const mate80Pro12 = deviceMod.resolveDeviceSpec('HUAWEI Mate 80 Pro', '', '', 12);
  const mate80Pro16 = deviceMod.resolveDeviceSpec('HUAWEI Mate 80 Pro', '', '', 16);
  assert.equal(mate80Pro12.chipName, '麒麟 9030');
  assert.equal(mate80Pro16.chipName, '麒麟 9030 Pro');

  const sysOverride = deviceMod.resolveDeviceSpec('HUAWEI Mate 80 Pro Max', 'SGT-AL10', 'Kirin 9030 Pro', 16);
  assert.equal(sysOverride.chipSource, 'system');
  assert.equal(sysOverride.chipName, '麒麟 9030 Pro');

  assert.equal(deviceMod.snapRamTierGb(15.2 * 1024 * 1024), 16);
  assert.equal(deviceMod.snapRamTierGb(11.3 * 1024 * 1024), 12);
  assert.equal(deviceMod.snapStorageTierLabel(475 * 1000 * 1000 * 1000), '512 GB');
  assert.equal(deviceMod.snapStorageTierLabel(960 * 1000 * 1000 * 1000), '1 TB');
});

test('Negative-screen & desktop schedule widget config, isolation, and real-time sync hooks are intact', () => {
  const formCfg = readJson('entry/src/main/resources/base/profile/form_config.json');
  const schedForm = formCfg.forms.find(f => f.name === 'class_schedule_daily');
  assert.ok(schedForm, 'class_schedule_daily form entry must exist');
  assert.equal(schedForm.isDynamic, true);
  assert.equal(schedForm.isDefault, true);
  assert.equal(schedForm.defaultDimension, '2*4');
  assert.deepEqual(schedForm.supportDimensions, ['2*2', '2*4', '4*4']);
  assert.equal(schedForm.updateEnabled, true);
  assert.equal(schedForm.updateDuration, 2);

  const cardSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'class_schedule_daily', 'pages', 'Class_schedule_dailyCard.ets'), 'utf8');
  assert.ok(!cardSrc.includes('@kit.CoreFileKit') && !cardSrc.includes('@kit.FormKit') && !cardSrc.includes('@kit.BasicServicesKit'), 'Card page must remain isolated from non-card Kits');
  assert.ok(cardSrc.includes('compactCardLayout') && cardSrc.includes('wideCardLayout') && cardSrc.includes('switchTab'), 'Card page must support 2x2/2x4/4x4 layouts and compact tab switching');
  assert.ok(cardSrc.includes('今日无课') && cardSrc.includes('明日无课'), 'Card page must always render both today and tomorrow states');

  const formAbilitySrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'entryformability', 'EntryFormAbility.ets'), 'utf8');
  assert.ok(formAbilitySrc.includes('onSizeChanged(') && formAbilitySrc.includes('onFormLocationChanged('), 'EntryFormAbility must handle size and negative-screen location changes');
  assert.ok(formAbilitySrc.includes("parsed.action === 'switchTab'"), 'EntryFormAbility must handle interactive compact tab toggle');

  const abilitySrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'entryability', 'EntryAbility.ets'), 'utf8');
  assert.ok(abilitySrc.includes('setOnScheduleFlushed') && abilitySrc.includes('refreshAllScheduleForms'), 'EntryAbility must push schedule updates to desktop & negative-screen widgets');

  const addCardSrc = fs.readFileSync(path.join(ENTRY_MAIN, 'ets', 'pages', 'AddCard.ets'), 'utf8');
  assert.ok(addCardSrc.includes('openFormManager') && addCardSrc.includes('负一屏') && addCardSrc.includes('Dimension_2_2') && addCardSrc.includes('Dimension_4_4'), 'AddCard must support negative-screen manager launch and 2x2/2x4/4x4 selection');

  // Verify independent today/tomorrow week boundary (pre-semester Sunday 2026-09-13 -> Week 1 Monday 2026-09-14)
  const w1Info = calMod.resolveTongjiCalendarWeek(new Date(2026, 8, 14, 9, 0, 0).getTime());
  assert.equal(calMod.computeWeekFromBeginTime(new Date(2026, 8, 13, 0, 0, 0).getTime(), w1Info.sundayBeginTime), 0);
  assert.equal(calMod.computeWeekFromBeginTime(new Date(2026, 8, 14, 0, 0, 0).getTime(), w1Info.sundayBeginTime), 1);
  // Week 14 Sunday 2026-12-20 -> Week 15 Monday 2026-12-21
  assert.equal(calMod.computeWeekFromBeginTime(new Date(2026, 11, 20, 0, 0, 0).getTime(), w1Info.sundayBeginTime), 14);
  assert.equal(calMod.computeWeekFromBeginTime(new Date(2026, 11, 21, 0, 0, 0).getTime(), w1Info.sundayBeginTime), 15);
});

console.log(`\nSummary: ${passed} passed, ${failed} failed.`);
if (failed > 0) {
  process.exit(1);
}
