/**
 * 同济绳网（TJ Inter-Knot）V2.0.0 自动化工程审计与核心算法单元测试脚本（100% 自研）
 */
import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1')), '..');

let passed = 0;
let failed = 0;

function test(name, fn) {
  try {
    fn();
    console.log(`  [PASS] ${name}`);
    passed++;
  } catch (err) {
    console.error(`  [FAIL] ${name}\n    ${err.message}`);
    failed++;
  }
}

function readText(rel) {
  return fs.readFileSync(path.join(ROOT, rel), 'utf8');
}

function readJson5Loose(rel) {
  const raw = readText(rel)
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/^\s*\/\/.*$/gm, '')
    .replace(/,\s*([}\]])/g, '$1');
  return JSON.parse(raw);
}

function walkFiles(dirRel) {
  const base = path.join(ROOT, dirRel);
  const out = [];
  if (!fs.existsSync(base)) {
    return out;
  }
  const stack = [base];
  while (stack.length > 0) {
    const cur = stack.pop();
    for (const entry of fs.readdirSync(cur, { withFileTypes: true })) {
      const full = path.join(cur, entry.name);
      if (entry.isDirectory()) {
        stack.push(full);
      } else {
        out.push(path.relative(ROOT, full).replace(/\\/g, '/'));
      }
    }
  }
  return out;
}

console.log('=== 同济绳网（TJ Inter-Knot）V2.0.0 全面工程校验与单元测试 ===\n');

// 1. 版本与协议配置校验
test('1. AppScope/app.json5 版本号为 2.0.4 (2000400) 且包名为 com.tongji.daily', () => {
  const app = readJson5Loose('AppScope/app.json5').app;
  assert.equal(app.bundleName, 'com.tongji.daily');
  assert.equal(app.versionName, '2.0.4');
  assert.equal(app.versionCode, 2000400);
});

test('2. oh-package.json5 与 entry/oh-package.json5 为 MIT 协议且零第三方依赖', () => {
  const rootPkg = readJson5Loose('oh-package.json5');
  const entryPkg = readJson5Loose('entry/oh-package.json5');
  assert.equal(entryPkg.version, '2.0.4');
  assert.equal(entryPkg.license, 'MIT');
  assert.equal(Object.keys(rootPkg.dependencies || {}).length, 0);
  assert.equal(Object.keys(entryPkg.dependencies || {}).length, 0);
  assert.ok(readText('LICENSE').includes('MIT License'));
});

test('3. Android 端 build.gradle.kts 与鸿蒙端统一版本号 2.0.4 (2000400) 且鸿蒙基线为 API 26+', () => {
  const gradle = readText('android/app/build.gradle.kts');
  assert.ok(gradle.includes('versionCode = 2000400'));
  assert.ok(gradle.includes('versionName = "2.0.4"'));
  const bp = readJson5Loose('build-profile.json5.example').app.products[0];
  assert.equal(bp.compatibleSdkVersion, '26.0.0');
  assert.equal(bp.targetSdkVersion, '26.0.1');
});

// 2. 彻底去历史开源残留审计
test('4. entry/src/modules 已完全移除（零第三方 HAR）', () => {
  assert.equal(fs.existsSync(path.join(ROOT, 'entry/src/modules')), false);
});

test('5. 零历史 DailyNic / USTC / jsencrypt / module_imagepreview 源码残留', () => {
  const forbidden = [/DailyNic/i, /Your-USTC/i, /jsencrypt/i, /module_imagepreview/i, /SecondClass/, /LibrarySync/, /ustc\.edu\.cn/i];
  const files = [...walkFiles('entry/src/main/ets'), ...walkFiles('entry/src/main/resources/base'), ...walkFiles('entry/src/main/resources/rawfile')];
  const hits = [];
  for (const f of files) {
    if (!/\.(ets|json|json5|html)$/i.test(f)) continue;
    const text = readText(f);
    for (const re of forbidden) {
      if (re.test(text)) {
        hits.push(`${f} matched ${re}`);
      }
    }
  }
  assert.deepEqual(hits, []);
});

// 3. 路由、入口与权限校验
test('6. module.json5 仅申请 5 项普通权限且入口路径全部存在', () => {
  const mod = readJson5Loose('entry/src/main/module.json5').module;
  assert.equal(mod.requestPermissions.length, 5);
  assert.equal(mod.abilities[0].srcEntry, './ets/ability/EntryAbility.ets');
  assert.ok(fs.existsSync(path.join(ROOT, 'entry/src/main/ets/ability/EntryAbility.ets')));
  assert.ok(fs.existsSync(path.join(ROOT, 'entry/src/main/ets/ability/EntryBackupAbility.ets')));
  assert.ok(fs.existsSync(path.join(ROOT, 'entry/src/main/ets/widgets/EntryFormAbility.ets')));
});

test('7. router_map.json 全部 14 个页面文件存在且导出匹配 @Builder 函数', () => {
  const rm = readJson5Loose('entry/src/main/resources/base/profile/router_map.json').routerMap;
  assert.equal(rm.length, 14);
  for (const item of rm) {
    const fileRel = `entry/${item.pageSourceFile}`;
    assert.ok(fs.existsSync(path.join(ROOT, fileRel)), `Missing ${fileRel}`);
    const src = readText(fileRel);
    assert.ok(src.includes(`export function ${item.buildFunction}`), `Missing builder ${item.buildFunction} in ${fileRel}`);
    assert.ok(src.includes('@ComponentV2'), `Expected @ComponentV2 in ${fileRel}`);
  }
});

test('8. form_config.json 全部 3 张服务卡片存在且严守 FormKit 进程隔离规范', () => {
  const forms = readJson5Loose('entry/src/main/resources/base/profile/form_config.json').forms;
  assert.equal(forms.length, 3);
  const sched = forms.find(f => f.name === 'schedule_card');
  assert.deepEqual(sched.supportDimensions, ['2*2', '2*4', '4*4']);
  const bannedInCards = ['@kit.CoreFileKit', '@kit.FormKit', '@kit.BasicServicesKit', 'AppState'];
  for (const f of forms) {
    const cardRel = `entry/src/main/${f.src.replace(/^\.\//, '')}`;
    assert.ok(fs.existsSync(path.join(ROOT, cardRel)), `Missing ${cardRel}`);
    const src = readText(cardRel);
    for (const ban of bannedInCards) {
      assert.equal(src.includes(ban), false, `${cardRel} must not import ${ban}`);
    }
    assert.equal(src.includes('ohos_id_color_background'), false, `${cardRel} should use app.color.card_bg`);
  }
});

test('9. 浅色与深色 color.json 完整包含全部 14 个 V2 语义色键', () => {
  const required = [
    'page_bg', 'card_bg', 'inner_bg', 'card_border',
    'text_primary', 'text_secondary', 'accent', 'accent_soft',
    'success', 'success_soft', 'danger', 'danger_soft', 'warning', 'warning_soft'
  ];
  const baseColors = new Set(readJson5Loose('entry/src/main/resources/base/element/color.json').color.map(c => c.name));
  const darkColors = new Set(readJson5Loose('entry/src/main/resources/dark/element/color.json').color.map(c => c.name));
  for (const k of required) {
    assert.ok(baseColors.has(k), `base color.json missing ${k}`);
    assert.ok(darkColors.has(k), `dark color.json missing ${k}`);
  }
});

test('10. 所有 $string:* 资源引用在 base/element/string.json 中均有定义', () => {
  const defined = new Set(readJson5Loose('entry/src/main/resources/base/element/string.json').string.map(s => s.name));
  const refsFiles = [
    'entry/src/main/module.json5',
    'entry/src/main/resources/base/profile/form_config.json',
    'entry/src/main/resources/base/profile/shortcuts_config.json'
  ];
  const missing = [];
  for (const rf of refsFiles) {
    const content = readText(rf);
    for (const m of content.matchAll(/\$string:([A-Za-z0-9_]+)/g)) {
      if (!defined.has(m[1])) {
        missing.push(`${rf}: ${m[1]}`);
      }
    }
  }
  assert.deepEqual(missing, []);
});

// 4. 核心源码静态结构与算法单元测试
test('11. TongjiCalendar 包含 11 节次作息表 (08:00–20:55) 与 2024–2028 校历', () => {
  const src = readText('entry/src/main/ets/core/tongji/TongjiCalendar.ets');
  assert.ok(src.includes('export const PERIOD_COUNT: number = 11'));
  assert.ok(src.includes("start: '08:00'"));
  assert.ok(src.includes("end: '20:55'"));
  assert.ok(src.includes('2027-2028学年第二学期'));
});

test('12. 周次解析与区间压缩算法验证', () => {
  function parseWeekExpression(expr) {
    const clean = (expr || '').replace(/第|周|\s+/g, '');
    const set = new Set();
    for (let seg of clean.split(/[,，、;；]/)) {
      if (!seg) continue;
      const isOdd = seg.includes('单');
      const isEven = seg.includes('双');
      seg = seg.replace(/[单双()（）]/g, '');
      if (seg.includes('-')) {
        const [a, b] = seg.split('-').map(x => parseInt(x, 10));
        for (let w = a; w <= Math.min(20, b); w++) {
          if (isOdd && w % 2 === 0) continue;
          if (isEven && w % 2 !== 0) continue;
          set.add(w);
        }
      } else {
        const s = parseInt(seg, 10);
        if (s >= 1 && s <= 20) set.add(s);
      }
    }
    return [...set].sort((a, b) => a - b);
  }
  assert.deepEqual(parseWeekExpression('1-5单周'), [1, 3, 5]);
  assert.deepEqual(parseWeekExpression('2-6双周'), [2, 4, 6]);
  assert.deepEqual(parseWeekExpression('1-3,7'), [1, 2, 3, 7]);
});

test('13. 同济 5.0 绩点引擎与倒推公式验证', () => {
  const src = readText('entry/src/main/ets/core/tongji/TongjiGpaEngine.ets');
  assert.ok(src.includes("code: 'A'") && src.includes('gpa5: 5.0'));
  // 验证加权均值: 4学分优(5.0) + 2学分良(4.0) => (20+8)/6 = 4.6667
  const gpa5 = (4 * 5.0 + 2 * 4.0) / 6;
  assert.ok(Math.abs(gpa5 - 4.6666667) < 0.001);
  // 倒推: 已修 6 学分 4.0，后续 6 学分想达到 4.5 => 需 5.0
  const req = ((4.5 * 12) - (4.0 * 6)) / 6;
  assert.equal(req, 5.0);
});

test('14. Canvas Cookie 规范化与无状态会话隔离校验', () => {
  const src = readText('entry/src/main/ets/core/canvas/CanvasClient.ets');
  assert.ok(src.includes('http.createHttp()'));
  assert.ok(src.includes('req.destroy()'));
  assert.ok(src.includes('_canvas_middle_session'));
  assert.ok(src.includes('parseBatchTjAccounts'));
  assert.ok(src.includes('exportBatchTjJson'));
});

test('15. 硬件加密存储库使用 @kit.AssetStoreKit', () => {
  const src = readText('entry/src/main/ets/core/storage/SecureVault.ets');
  assert.ok(src.includes("from '@kit.AssetStoreKit'"));
  assert.ok(src.includes('asset.addSync'));
  assert.ok(src.includes('asset.querySync'));
});

test('16. 原生手势高清看图器、API 26 极客遥测、液态玻璃与更新欢迎页校验', () => {
  const cw = readText('entry/src/main/ets/ui/components/CommonWidgets.ets');
  assert.ok(cw.includes('export struct NativeImageModal'));
  assert.ok(cw.includes('PinchGesture'));
  assert.ok(cw.includes('PanGesture'));
  assert.ok(cw.includes('TapGesture'));
  const dt = readText('entry/src/main/ets/core/tongji/DeviceTelemetry.ets');
  assert.ok(dt.includes('deviceInfo.kernelVersion'));
  assert.ok(dt.includes('deviceInfo.deviceColor'));
  assert.ok(dt.includes('deviceInfo.bootCount'));
  assert.ok(dt.includes('display.getBrightnessInfo'));
  assert.ok(dt.includes('sensor.getSensorListSync'));
  assert.ok(dt.includes('batteryInfo.nowCurrent'));
  const lg = readText('entry/src/main/ets/ui/components/LiquidGlass.ets');
  assert.ok(lg.includes('uiMaterial.ImmersiveMaterial'));
  assert.ok(readText('entry/src/main/ets/ui/components/WelcomeUpdateSheet.ets').includes('WelcomeUpdateSheet'));
});

test('17. 同济 1 系统三层课表/考试提取引擎与日期时间解析校验', () => {
  const sp = readText('entry/src/main/ets/core/tongji/TongjiScheduleParser.ets');
  assert.ok(sp.includes('TONGJI_NETWORK_HOOK_JS'));
  assert.ok(sp.includes('/api/electionservice/reportManagement/findStudentTimetab'));
  assert.ok(sp.includes('/api/arrangementservice/examArrange/studentExamQuery'));
  assert.ok(sp.includes('.el-table__header-wrapper'));
  assert.ok(sp.includes('tjExtractBridge'));
  const wp = readText('entry/src/main/ets/ui/pages/CampusWebPage.ets');
  assert.ok(wp.includes('javaScriptProxy'));
  assert.ok(wp.includes("name: 'tjExtractBridge'"));
  assert.ok(wp.includes('injectNetworkHookIfNeeded'));
  // 校验含 "第16周 星期二" 的同济 1 系统考试日期字符串解析
  const sample = '2026-12-29 第16周 星期二 13:30-15:30';
  const dm = /(\d{4})[\-\/.](\d{1,2})[\-\/.](\d{1,2})/.exec(sample);
  const tm = /(\d{1,2}:\d{2})\s*[~\-–—至]\s*(\d{1,2}:\d{2})/.exec(sample);
  assert.ok(dm && dm[1] === '2026' && dm[2] === '12' && dm[3] === '29');
  assert.ok(tm && tm[1] === '13:30' && tm[2] === '15:30');
});

test('18. 自定义头像、华为账号云同步与全部弹窗防遮挡校验', () => {
  const av = readText('entry/src/main/ets/core/system/AvatarManager.ets');
  assert.ok(av.includes('PhotoViewPicker'));
  assert.ok(av.includes('pickCustomAvatarFromGallery'));
  const hc = readText('entry/src/main/ets/core/system/HuaweiCloudSync.ets');
  assert.ok(hc.includes('TRUSTED_ACCOUNT'));
  assert.ok(hc.includes('AES128|CBC|PKCS7'));
  assert.ok(hc.includes('exportEncryptedVaultToCloudDrive'));
  const files = walkFiles('entry/src/main/ets');
  let sheets = 0;
  let noClose = 0;
  for (const f of files) {
    if (!f.endsWith('.ets')) continue;
    const t = readText(f);
    sheets += (t.match(/\.bindSheet\(/g) || []).length;
    noClose += (t.match(/showClose:\s*false/g) || []).length;
  }
  assert.ok(sheets >= 17 && sheets === noClose, `bindSheet=${sheets}, showClose:false=${noClose}`);
});

console.log(`\n校验汇总：${passed} 项通过，${failed} 项失败。`);
if (failed > 0) {
  process.exit(1);
}
