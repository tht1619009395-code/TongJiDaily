import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(import.meta.dirname, '..');
const baseDir = path.join(ROOT, 'entry', 'src', 'main', 'resources', 'base', 'media');
const darkDir = path.join(ROOT, 'entry', 'src', 'main', 'resources', 'dark', 'media');

const icons = {
  tj_canvas_sign: (c, f) =>
    `<rect x="7" y="7" width="13" height="13" rx="2.5" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<rect x="28" y="7" width="13" height="13" rx="2.5" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<rect x="7" y="28" width="13" height="13" rx="2.5" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<circle cx="34.5" cy="34.5" r="7.5" fill="${c}"/>` +
    `<path d="M31 34.5l2.5 2.5 4.5-5" fill="none" stroke="${f}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>`,
  tj_schedule: (c) =>
    `<rect x="7" y="10" width="34" height="31" rx="4" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M7 18h34M16 6v7M32 6v7" stroke="${c}" stroke-width="2.4" stroke-linecap="round"/>` +
    `<rect x="13" y="23" width="8" height="5" rx="1" fill="${c}"/>` +
    `<rect x="25" y="23" width="10" height="5" rx="1" fill="${c}" opacity="0.35"/>` +
    `<rect x="13" y="31" width="14" height="5" rx="1" fill="${c}" opacity="0.35"/>`,
  tj_exam: (c) =>
    `<circle cx="24" cy="25" r="15" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M24 16v9l6 4M19 6h10M24 6v4" stroke="${c}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>`,
  tj_todo: (c) =>
    `<rect x="9" y="7" width="30" height="34" rx="4" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M16 17l2.5 2.5 5-5M27 17h6M16 27l2.5 2.5 5-5M27 27h6" fill="none" stroke="${c}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>`,
  tj_quiz: (c, f) =>
    `<rect x="8" y="8" width="32" height="32" rx="5" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M16 18h16M16 25h10M16 32h13" stroke="${c}" stroke-width="2.4" stroke-linecap="round"/>` +
    `<circle cx="33" cy="29" r="5" fill="${c}"/>` +
    `<path d="M31 29l1.5 1.5 3-3" fill="none" stroke="${f}" stroke-width="1.8" stroke-linecap="round"/>`,
  tj_one_system: (c, f) =>
    `<rect x="7" y="7" width="34" height="34" rx="8" fill="${c}"/>` +
    `<path d="M21 17l4-3v20M19 34h10" fill="none" stroke="${f}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>`,
  tj_canvas: (c) =>
    `<circle cx="24" cy="24" r="16" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<circle cx="24" cy="13" r="2.8" fill="${c}"/>` +
    `<circle cx="24" cy="35" r="2.8" fill="${c}"/>` +
    `<circle cx="13" cy="24" r="2.8" fill="${c}"/>` +
    `<circle cx="35" cy="24" r="2.8" fill="${c}"/>` +
    `<circle cx="24" cy="24" r="4" fill="${c}" opacity="0.35"/>`,
  tj_grades: (c) =>
    `<rect x="8" y="10" width="32" height="28" rx="4" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M13 21h6M13 27h6M24 30l4.5-13L33 30M25.5 26h6" fill="none" stroke="${c}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>`,
  tj_cet: (c, f) =>
    `<circle cx="24" cy="24" r="16" fill="${c}"/>` +
    `<text x="24" y="28.5" text-anchor="middle" font-family="sans-serif" font-size="13" font-weight="bold" fill="${f}">CET</text>`,
  tj_eval: (c, f) =>
    `<path d="M24 8l4.8 9.8 10.8 1.6-7.8 7.6 1.8 10.8L24 32.7l-9.6 5.1 1.8-10.8-7.8-7.6 10.8-1.6z" fill="${c}"/>` +
    `<path d="M19 24.5l3.5 3.5 7-7" fill="none" stroke="${f}" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>`,
  tj_sports: (c) =>
    `<circle cx="24" cy="12" r="4" fill="${c}"/>` +
    `<path d="M12 18h24M24 18v11M24 29l-6 11M24 29l6 11" stroke="${c}" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>`,
  tj_cert: (c) =>
    `<rect x="9" y="8" width="30" height="32" rx="4" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M15 16h18M15 23h18M15 30h10" stroke="${c}" stroke-width="2.3" stroke-linecap="round"/>` +
    `<circle cx="31" cy="31" r="4" fill="${c}"/>`,
  tj_leave: (c) =>
    `<path d="M15 16v-3a9 9 0 0 1 18 0v3" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<rect x="10" y="15" width="28" height="24" rx="6" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<rect x="16" y="24" width="16" height="10" rx="2.5" fill="none" stroke="${c}" stroke-width="2"/>`,
  tj_portal: (c) =>
    `<rect x="8" y="10" width="20" height="20" rx="4" fill="none" stroke="#12B3A8" stroke-width="2.6"/>` +
    `<rect x="20" y="18" width="20" height="20" rx="4" fill="none" stroke="${c}" stroke-width="2.6"/>` +
    `<path d="M15 20h6M27 28h6" stroke="${c}" stroke-width="2.4" stroke-linecap="round"/>`,
  tj_ecard: (c) =>
    `<rect x="6" y="12" width="36" height="24" rx="4" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M6 19h36" stroke="${c}" stroke-width="3"/>` +
    `<path d="M12 29h9" stroke="${c}" stroke-width="2.4" stroke-linecap="round"/>` +
    `<rect x="30" y="26" width="6" height="5" rx="1" fill="${c}"/>`,
  tj_classroom: (c) =>
    `<path d="M16 15l8-7 8 7" fill="none" stroke="${c}" stroke-width="2.2" stroke-linecap="round"/>` +
    `<rect x="8" y="15" width="32" height="23" rx="3.5" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<text x="24" y="25" text-anchor="middle" font-family="sans-serif" font-size="7.5" font-weight="bold" fill="${c}">CLASS</text>` +
    `<text x="24" y="33.5" text-anchor="middle" font-family="sans-serif" font-size="7.5" font-weight="bold" fill="${c}">ROOM</text>`,
  tj_mail: (c) =>
    `<rect x="7" y="12" width="34" height="24" rx="4" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M8 14l16 12 16-12" fill="none" stroke="${c}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>`,
  tj_5g_vpn: (c) =>
    `<path d="M12 8h16l10 10v22a2 2 0 0 1-2 2H12a2 2 0 0 1-2-2V10a2 2 0 0 1 2-2z" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<text x="24" y="33" text-anchor="middle" font-family="sans-serif" font-size="13" font-weight="bold" fill="${c}">5G</text>`,
  tj_notice: (c, f) =>
    `<rect x="8" y="8" width="32" height="32" rx="7" fill="${c}"/>` +
    `<rect x="15" y="14" width="18" height="20" rx="2.5" fill="${f}"/>` +
    `<path d="M19 20h10M19 25h10M19 30h6" stroke="${c}" stroke-width="2" stroke-linecap="round"/>`,
  tj_cloud: (c) =>
    `<path d="M15 35h19a8 8 0 0 0 1-15.9A11 11 0 0 0 13.5 17 7.5 7.5 0 0 0 15 35z" fill="none" stroke="${c}" stroke-width="2.4" stroke-linejoin="round"/>`,
  tj_book_search: (c) =>
    `<path d="M8 12l16 5 16-5v23l-16 5-16-5V12zM24 17v23" fill="none" stroke="${c}" stroke-width="2.4" stroke-linejoin="round"/>`,
  tj_space_book: (c) =>
    `<path d="M8 22L24 9l16 13v17a2 2 0 0 1-2 2H10a2 2 0 0 1-2-2V22z" fill="none" stroke="${c}" stroke-width="2.4" stroke-linejoin="round"/>` +
    `<circle cx="24" cy="28" r="7" fill="none" stroke="${c}" stroke-width="2.2"/>` +
    `<path d="M24 24v4l3 2" fill="none" stroke="${c}" stroke-width="2" stroke-linecap="round"/>`,
  tj_my_books: (c) =>
    `<rect x="10" y="12" width="7" height="25" rx="1.5" fill="${c}"/>` +
    `<rect x="20" y="10" width="7" height="27" rx="1.5" fill="${c}" opacity="0.75"/>` +
    `<rect x="30" y="14" width="7" height="23" rx="1.5" fill="none" stroke="${c}" stroke-width="2.4"/>`,
  tj_growth: (c, f) =>
    `<rect x="8" y="11" width="32" height="26" rx="4" fill="${c}"/>` +
    `<circle cx="17" cy="21" r="3.5" fill="${f}"/>` +
    `<path d="M12 31c1-3 3-4.5 5-4.5s4 1.5 5 4.5" fill="none" stroke="${f}" stroke-width="2.2" stroke-linecap="round"/>` +
    `<path d="M26 20h9M26 26h9" stroke="${f}" stroke-width="2.2" stroke-linecap="round"/>`,
  tj_abroad: (c) =>
    `<path d="M38 10L22 22l-10-3-3 3 9 6-3 7 3 2 6-5 6 8 3-3-3-10 11-14z" fill="none" stroke="${c}" stroke-width="2.4" stroke-linejoin="round"/>`,
  tj_gym: (c, f) =>
    `<rect x="8" y="14" width="18" height="25" rx="2.5" fill="${c}"/>` +
    `<rect x="13" y="19" width="4" height="4" fill="${f}"/>` +
    `<rect x="13" y="26" width="4" height="4" fill="${f}"/>` +
    `<circle cx="32" cy="31" r="8" fill="${c}" stroke="${f}" stroke-width="2"/>` +
    `<path d="M32 27v4l3 2" fill="none" stroke="${f}" stroke-width="2" stroke-linecap="round"/>`,
  tj_bus: (c, f) =>
    `<circle cx="24" cy="24" r="16" fill="${c}"/>` +
    `<rect x="15" y="15" width="18" height="16" rx="3" fill="${f}"/>` +
    `<path d="M15 23h18" stroke="${c}" stroke-width="2"/>` +
    `<circle cx="19" cy="27" r="1.5" fill="${c}"/>` +
    `<circle cx="29" cy="27" r="1.5" fill="${c}"/>`,
  tj_medical: (c) =>
    `<rect x="9" y="9" width="30" height="30" rx="7" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M24 16v16M16 24h16" stroke="${c}" stroke-width="3.2" stroke-linecap="round"/>`,
  tj_lab: (c) =>
    `<path d="M18 11h10M20 11v9l-9 15a3 3 0 0 0 2.6 4.5h18.8A3 3 0 0 0 35 35l-9-15v-9" fill="none" stroke="${c}" stroke-width="2.4" stroke-linejoin="round"/>` +
    `<path d="M15 31h16M35 10v8M31 14h8" stroke="${c}" stroke-width="2.3" stroke-linecap="round"/>`,
  tj_map: (c) =>
    `<path d="M24 40s12-10.5 12-19a12 12 0 1 0-24 0c0 8.5 12 19 12 19z" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<circle cx="24" cy="21" r="4" fill="${c}"/>`,
  tj_career: (c) =>
    `<circle cx="24" cy="24" r="15" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M24 13l3 5-3 15-3-15 3-5z" fill="none" stroke="${c}" stroke-width="2.2" stroke-linejoin="round"/>`,
  tj_dorm: (c) =>
    `<circle cx="24" cy="22" r="9" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M14 36c2-5 6-7 10-7s8 2 10 7M12 22c0-4 2-7 5-9M36 22c0-4-2-7-5-9" fill="none" stroke="${c}" stroke-width="2.3" stroke-linecap="round"/>`,
  tj_star_planet: (c) =>
    `<circle cx="24" cy="24" r="8" fill="${c}"/>` +
    `<ellipse cx="24" cy="24" rx="18" ry="6" transform="rotate(-20 24 24)" fill="none" stroke="${c}" stroke-width="2.4"/>`,
  tj_innov: (c) =>
    `<path d="M24 11a9 9 0 0 1 6 15.7V30H18v-3.3A9 9 0 0 1 24 11z" fill="none" stroke="${c}" stroke-width="2.4"/>` +
    `<path d="M14 36h20M19 33h10M24 7v2M35 14l2-1M13 14l-2-1" stroke="${c}" stroke-width="2.3" stroke-linecap="round"/>`
};

for (const [name, render] of Object.entries(icons)) {
  const lightSvg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">${render('#0B4EA2', '#FFFFFF')}</svg>\n`;
  const darkSvg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">${render('#64A8FF', '#121C2B')}</svg>\n`;
  fs.writeFileSync(path.join(baseDir, `${name}.svg`), lightSvg, 'utf8');
  fs.writeFileSync(path.join(darkDir, `${name}.svg`), darkSvg, 'utf8');
}
console.log(`Generated ${Object.keys(icons).length} Tongji Blue SVG icon pairs (light + dark).`);
