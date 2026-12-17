import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const ROOT = process.cwd();
const OUT_DIR = path.join(ROOT, 'docs', 'diagrams');
fs.mkdirSync(OUT_DIR, { recursive: true });

const W = 1720;
const H = 1220;

function esc(s) {
  return String(s)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

// System Boundary Box
const BOX = { x: 245, y: 28, w: 1230, h: 1158 };

// Actors (Stick Figures)
const actors = [
  { id: 'act_cst', cx: 115, cy: 315, side: 'left', lines: ['Customer /', 'Meat Dealer'] },
  { id: 'act_clk', cx: 115, cy: 890, side: 'left', lines: ['Receiving Clerk /', 'Cashier'] },
  { id: 'act_insp', cx: 1605, cy: 325, side: 'right', lines: ['Veterinary', 'Meat Inspector'] },
  { id: 'act_adm', cx: 1605, cy: 890, side: 'right', lines: ['Slaughterhouse', 'Administrator'] },
];

// Use Case Ovals
const useCases = [
  // ── TOP-LEFT: CUSTOMER / MEAT DEALER ──
  { id: 'uc_auth', cx: 430, cy: 138, rx: 108, ry: 30, lines: ['Authenticate Account', '(Login / OTP)'] },
  { id: 'uc_book', cx: 430, cy: 222, rx: 108, ry: 30, lines: ['Book Slaughter', 'Intake Schedule'] },
  { id: 'uc_permits', cx: 718, cy: 222, rx: 106, ry: 30, lines: ['Attach Statutory Permits', '& Declared Live Weight'] },
  { id: 'uc_track', cx: 430, cy: 306, rx: 108, ry: 30, lines: ['Track Live Slaughter', 'Line Status'] },
  { id: 'uc_alerts', cx: 718, cy: 306, rx: 106, ry: 30, lines: ['Receive Real-Time', 'App & SMS Alerts'] },
  { id: 'uc_pay', cx: 430, cy: 388, rx: 108, ry: 30, lines: ['Settle Municipal Tariff', '(GCash / Cash)'] },
  { id: 'uc_qr', cx: 430, cy: 468, rx: 108, ry: 30, lines: ['Access Official Receipt', '& QR Gate Pass'] },
  { id: 'uc_report', cx: 430, cy: 552, rx: 108, ry: 30, lines: ['File Illegal Slaughter', 'Report'] },
  { id: 'uc_gps', cx: 718, cy: 506, rx: 104, ry: 28, lines: ['Attach GPS Geolocation', '& Photo Evidence'] },
  { id: 'uc_comp_track', cx: 718, cy: 584, rx: 104, ry: 28, lines: ['Track Complaint', 'Status'] },

  // ── BOTTOM-LEFT: RECEIVING CLERK / CASHIER ──
  { id: 'uc_intake', cx: 430, cy: 694, rx: 108, ry: 30, lines: ['Receive Online &', 'Walk-In Intake'] },
  { id: 'uc_pen_cap', cx: 718, cy: 694, rx: 106, ry: 30, lines: ['Check Holding Pen', 'Capacity & Allocate Pen'] },
  { id: 'uc_verify', cx: 430, cy: 792, rx: 108, ry: 30, lines: ['Verify Permits &', 'Livestock Ear-Tags'] },
  { id: 'uc_reject', cx: 718, cy: 792, rx: 106, ry: 30, lines: ['Reject Intake & Notify', 'Customer (SMS / App)'] },
  { id: 'uc_billing', cx: 430, cy: 892, rx: 108, ry: 30, lines: ['Compute Fees & Verify', 'Payment (Cash / GCash)'] },
  { id: 'uc_or', cx: 718, cy: 892, rx: 106, ry: 30, lines: ['Issue Official Receipt', '& Update Revenue'] },
  { id: 'uc_release', cx: 430, cy: 994, rx: 108, ry: 30, lines: ['Scan QR Gate Pass &', 'Release Carcass'] },
  { id: 'uc_cold_upd', cx: 718, cy: 994, rx: 106, ry: 30, lines: ['Update Cold Storage &', 'Total Paid Heads'] },
  { id: 'uc_sms', cx: 430, cy: 1094, rx: 108, ry: 30, lines: ['Dispatch Real-Time', 'Walk-In SMS Updates'] },

  // ── TOP-RIGHT: VETERINARY MEAT INSPECTOR ──
  { id: 'uc_am', cx: 1290, cy: 168, rx: 108, ry: 30, lines: ['Conduct Ante-Mortem', 'Clinical Inspection'] },
  { id: 'uc_condemn', cx: 1002, cy: 230, rx: 104, ry: 30, lines: ['Issue Condemnation', 'Slip & Log Disposal'] },
  { id: 'uc_line', cx: 1290, cy: 274, rx: 108, ry: 30, lines: ['Update Live Slaughter', 'Floor Line Stages'] },
  { id: 'uc_pm', cx: 1290, cy: 382, rx: 108, ry: 30, lines: ['Perform Post-Mortem', 'Pathology Inspection'] },
  { id: 'uc_mic', cx: 1002, cy: 382, rx: 106, ry: 30, lines: ['Issue Digital Meat', 'Inspection Cert (MIC)'] },
  { id: 'uc_weight', cx: 1290, cy: 492, rx: 108, ry: 30, lines: ['Record Net Dressed', 'Carcass Weight'] },
  { id: 'uc_wt_val', cx: 1002, cy: 492, rx: 106, ry: 30, lines: ['Validate Carcass Weight', '(< Declared Live Weight)'] },

  // ── BOTTOM-RIGHT: SLAUGHTERHOUSE ADMINISTRATOR ──
  { id: 'uc_staff', cx: 1290, cy: 694, rx: 108, ry: 30, lines: ['Manage Staff Accounts', '& RBAC Permissions'] },
  { id: 'uc_butcher', cx: 1290, cy: 792, rx: 108, ry: 30, lines: ['Manage Butcher Records', '& Daily Schedule'] },
  { id: 'uc_resource', cx: 1290, cy: 892, rx: 108, ry: 30, lines: ['Monitor Facility', 'Resource Utilization'] },
  { id: 'uc_assets', cx: 1002, cy: 892, rx: 108, ry: 30, lines: ['Track Pens, Bays, Cold', 'Storage & Equipment'] },
  { id: 'uc_inv', cx: 1290, cy: 994, rx: 108, ry: 30, lines: ['Investigate Illegal', 'Slaughter Reports'] },
  { id: 'uc_status', cx: 1002, cy: 994, rx: 106, ry: 30, lines: ['Update Complaint', 'Enforcement Status'] },
  { id: 'uc_reports', cx: 1290, cy: 1094, rx: 108, ry: 30, lines: ['Generate NMIS & Daily', 'Production Reports'] },
  { id: 'uc_audit', cx: 1002, cy: 1094, rx: 106, ry: 30, lines: ['Audit Revenue &', 'Total Paid Heads'] },
];

const actById = Object.fromEntries(actors.map((a) => [a.id, a]));
const ucById = Object.fromEntries(useCases.map((u) => [u.id, u]));

// Solid association lines: Actor -> Primary Use Cases
const associations = [
  // Customer
  ['act_cst', 'uc_auth'],
  ['act_cst', 'uc_book'],
  ['act_cst', 'uc_track'],
  ['act_cst', 'uc_pay'],
  ['act_cst', 'uc_qr'],
  ['act_cst', 'uc_report'],

  // Clerk / Cashier
  ['act_clk', 'uc_intake'],
  ['act_clk', 'uc_verify'],
  ['act_clk', 'uc_billing'],
  ['act_clk', 'uc_release'],
  ['act_clk', 'uc_sms'],

  // Inspector
  ['act_insp', 'uc_am'],
  ['act_insp', 'uc_line'],
  ['act_insp', 'uc_pm'],
  ['act_insp', 'uc_weight'],

  // Administrator
  ['act_adm', 'uc_staff'],
  ['act_adm', 'uc_butcher'],
  ['act_adm', 'uc_resource'],
  ['act_adm', 'uc_inv'],
  ['act_adm', 'uc_reports'],
];

// UML 2.5 Dashed Dependencies:
// <<include>> : Base  ----->  Included
// <<extend>>  : Extension -----> Base
const dependencies = [
  // Customer
  { from: 'uc_book', to: 'uc_permits', type: 'include' },
  { from: 'uc_track', to: 'uc_alerts', type: 'include' },
  { from: 'uc_report', to: 'uc_gps', type: 'include' },
  { from: 'uc_comp_track', to: 'uc_report', type: 'extend' },

  // Clerk / Cashier
  { from: 'uc_intake', to: 'uc_pen_cap', type: 'include' },
  { from: 'uc_reject', to: 'uc_verify', type: 'extend' },
  { from: 'uc_billing', to: 'uc_or', type: 'include' },
  { from: 'uc_release', to: 'uc_cold_upd', type: 'include' },

  // Inspector
  { from: 'uc_condemn', to: 'uc_am', type: 'extend' },
  { from: 'uc_condemn', to: 'uc_pm', type: 'extend' },
  { from: 'uc_pm', to: 'uc_mic', type: 'include' },
  { from: 'uc_weight', to: 'uc_wt_val', type: 'include' },

  // Administrator
  { from: 'uc_resource', to: 'uc_assets', type: 'include' },
  { from: 'uc_inv', to: 'uc_status', type: 'include' },
  { from: 'uc_reports', to: 'uc_audit', type: 'include' },
];

// Helper: point on ellipse border toward (tx, ty)
function ellipseEdge(u, tx, ty) {
  const dx = tx - u.cx;
  const dy = ty - u.cy;
  const ang = Math.atan2(dy / u.ry, dx / u.rx);
  return [u.cx + u.rx * Math.cos(ang), u.cy + u.ry * Math.sin(ang)];
}

// ─── Render Actor Stick Figure (SVG) ─────────────────────────────────────────
function renderActorSvg(a) {
  const x = a.cx;
  const y = a.cy;
  const labelLines = a.lines
    .map(
      (line, i) =>
        `<text x="${x}" y="${y + 62 + i * 17}" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="13.5" font-weight="700" fill="#000000">${esc(line)}</text>`
    )
    .join('\n    ');
  return `  <g id="${a.id}">
    <circle cx="${x}" cy="${y - 34}" r="14" fill="#ffffff" stroke="#000000" stroke-width="2"/>
    <line x1="${x}" y1="${y - 20}" x2="${x}" y2="${y + 16}" stroke="#000000" stroke-width="2"/>
    <line x1="${x - 22}" y1="${y - 8}" x2="${x + 22}" y2="${y - 8}" stroke="#000000" stroke-width="2"/>
    <line x1="${x}" y1="${y + 16}" x2="${x - 18}" y2="${y + 42}" stroke="#000000" stroke-width="2"/>
    <line x1="${x}" y1="${y + 16}" x2="${x + 18}" y2="${y + 42}" stroke="#000000" stroke-width="2"/>
    ${labelLines}
  </g>`;
}

function renderUseCaseSvg(u) {
  const lh = 16;
  const totalH = (u.lines.length - 1) * lh;
  const sy = u.cy - totalH / 2 + 4.5;
  const txt = u.lines
    .map(
      (line, i) =>
        `<text x="${u.cx}" y="${(sy + i * lh).toFixed(1)}" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="12" font-weight="500" fill="#000000">${esc(line)}</text>`
    )
    .join('\n    ');
  return `  <g id="${u.id}">
    <ellipse cx="${u.cx}" cy="${u.cy}" rx="${u.rx}" ry="${u.ry}" fill="#ffffff" stroke="#000000" stroke-width="1.6"/>
    ${txt}
  </g>`;
}

function renderAssocSvg([aid, uid]) {
  const a = actById[aid];
  const u = ucById[uid];
  const sx = a.side === 'left' ? a.cx + 24 : a.cx - 24;
  const sy = a.cy - 4;
  const [tx, ty] = ellipseEdge(u, sx, sy);
  return `  <line x1="${sx}" y1="${sy}" x2="${tx.toFixed(1)}" y2="${ty.toFixed(1)}" stroke="#000000" stroke-width="1.4"/>`;
}

function renderDepSvg(d) {
  const u1 = ucById[d.from];
  const u2 = ucById[d.to];
  const [x1, y1] = ellipseEdge(u1, u2.cx, u2.cy);
  const [x2, y2] = ellipseEdge(u2, u1.cx, u1.cy);
  const mx = (x1 + x2) / 2;
  const my = (y1 + y2) / 2;
  const ang = (Math.atan2(y2 - y1, x2 - x1) * 180) / Math.PI;
  const rot = ang > 90 || ang < -90 ? ang + 180 : ang;
  const lbl = d.type === 'include' ? '«include»' : '«extend»';
  return `  <g>
    <line x1="${x1.toFixed(1)}" y1="${y1.toFixed(1)}" x2="${x2.toFixed(1)}" y2="${y2.toFixed(1)}" stroke="#000000" stroke-width="1.4" stroke-dasharray="6,4" marker-end="url(#openArrow)"/>
    <text x="${mx.toFixed(1)}" y="${(my - 6).toFixed(1)}" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="11" font-style="italic" fill="#000000" transform="rotate(${rot.toFixed(1)} ${mx.toFixed(1)} ${(my - 6).toFixed(1)})">${lbl}</text>
  </g>`;
}

// Subtle horizontal divider between top/bottom halves inside boundary? No—clean open space like standard UML!
const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
  <defs>
    <marker id="openArrow" viewBox="0 0 12 12" refX="10.5" refY="6" markerWidth="9" markerHeight="9" orient="auto">
      <path d="M 1 1.5 L 10.5 6 L 1 10.5" fill="none" stroke="#000000" stroke-width="1.5"/>
    </marker>
  </defs>
  <rect width="${W}" height="${H}" fill="#ffffff"/>

  <!-- System Boundary -->
  <rect x="${BOX.x}" y="${BOX.y}" width="${BOX.w}" height="${BOX.h}" fill="#ffffff" stroke="#000000" stroke-width="2"/>
  <text x="${BOX.x + BOX.w / 2}" y="${BOX.y + 34}" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="20" font-weight="700" fill="#000000">Operation Management Application for AA Slaughterhouse of Tabaco City</text>
  <line x1="${BOX.x}" y1="${BOX.y + 50}" x2="${BOX.x + BOX.w}" y2="${BOX.y + 50}" stroke="#000000" stroke-width="1.2"/>

  <!-- Associations -->
${associations.map(renderAssocSvg).join('\n')}

  <!-- Dependencies (<<include>> / <<extend>>) -->
${dependencies.map(renderDepSvg).join('\n')}

  <!-- Use Cases -->
${useCases.map(renderUseCaseSvg).join('\n')}

  <!-- Actors -->
${actors.map(renderActorSvg).join('\n')}
</svg>
`;

const svgPath = path.join(OUT_DIR, 'TC_AA_Revised_Use_Case_Diagram.svg');
const htmlPath = path.join(OUT_DIR, '_usecase_render.html');
const pngPath = path.join(OUT_DIR, 'TC_AA_Revised_Use_Case_Diagram.png');
const pdfPath = path.join(OUT_DIR, 'TC_AA_Revised_Use_Case_Diagram.pdf');
const drawioPath = path.join(OUT_DIR, 'TC_AA_Revised_Use_Case_Diagram.drawio');

fs.writeFileSync(svgPath, svg, 'utf8');

// ─── Generate Editable Draw.io (.drawio) XML ─────────────────────────────────
const cells = [];
// System boundary container
cells.push(
  `        <mxCell id="sys_boundary" value="Operation Management Application for AA Slaughterhouse of Tabaco City" style="rounded=0;whiteSpace=wrap;html=1;verticalAlign=top;fontStyle=1;fontSize=16;fontFamily=Helvetica;spacingTop=10;fillColor=#ffffff;strokeColor=#000000;strokeWidth=2;fontColor=#000000;" vertex="1" parent="1">\n` +
    `          <mxGeometry x="${BOX.x}" y="${BOX.y}" width="${BOX.w}" height="${BOX.h}" as="geometry" />\n` +
    `        </mxCell>`
);

// Actors
for (const a of actors) {
  const val = esc(a.lines.join('<br>'));
  cells.push(
    `        <mxCell id="${a.id}" value="${val}" style="shape=umlActor;verticalLabelPosition=bottom;verticalAlign=top;html=1;outlineConnect=0;strokeColor=#000000;fillColor=#ffffff;fontColor=#000000;fontFamily=Helvetica;fontSize=12;fontStyle=1;strokeWidth=1.8;" vertex="1" parent="1">\n` +
      `          <mxGeometry x="${a.cx - 20}" y="${a.cy - 45}" width="40" height="80" as="geometry" />\n` +
      `        </mxCell>`
  );
}

// Use cases
for (const u of useCases) {
  const val = esc(u.lines.join('<br>'));
  cells.push(
    `        <mxCell id="${u.id}" value="${val}" style="ellipse;whiteSpace=wrap;html=1;strokeColor=#000000;fillColor=#ffffff;fontColor=#000000;fontFamily=Helvetica;fontSize=11.5;strokeWidth=1.5;" vertex="1" parent="1">\n` +
      `          <mxGeometry x="${Math.round(u.cx - u.rx)}" y="${Math.round(u.cy - u.ry)}" width="${u.rx * 2}" height="${u.ry * 2}" as="geometry" />\n` +
      `        </mxCell>`
  );
}

// Associations
let eid = 100;
for (const [aid, uid] of associations) {
  cells.push(
    `        <mxCell id="assoc_${eid++}" value="" style="endArrow=none;html=1;strokeColor=#000000;strokeWidth=1.3;" edge="1" parent="1" source="${aid}" target="${uid}">\n` +
      `          <mxGeometry relative="1" as="geometry" />\n` +
      `        </mxCell>`
  );
}

// Dependencies
for (const d of dependencies) {
  const lbl = d.type === 'include' ? '«include»' : '«extend»';
  cells.push(
    `        <mxCell id="dep_${eid++}" value="${lbl}" style="endArrow=open;endSize=10;dashed=1;html=1;strokeColor=#000000;strokeWidth=1.3;fontFamily=Helvetica;fontSize=11;fontStyle=2;fontColor=#000000;" edge="1" parent="1" source="${d.from}" target="${d.to}">\n` +
      `          <mxGeometry relative="1" as="geometry" />\n` +
      `        </mxCell>`
  );
}

const drawioXml = `<?xml version="1.0" encoding="UTF-8"?>
<mxfile host="app.diagrams.net" modified="${new Date().toISOString()}" agent="Antigravity" version="24.0.0">
  <diagram id="tcaa-revised-use-case" name="Use Case Diagram">
    <mxGraphModel dx="${W}" dy="${H}" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="${W}" pageHeight="${H}" math="0" shadow="0">
      <root>
        <mxCell id="0" />
        <mxCell id="1" parent="0" />
${cells.join('\n')}
      </root>
    </mxGraphModel>
  </diagram>
</mxfile>
`;
fs.writeFileSync(drawioPath, drawioXml, 'utf8');

// Render PNG + PDF via Headless Chrome
const html = `<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8"/>
<style>
  @page { size: ${W}px ${H}px; margin: 0; }
  html, body { margin: 0; padding: 0; width: ${W}px; height: ${H}px; background: #ffffff; overflow: hidden; }
  svg { display: block; width: ${W}px; height: ${H}px; }
</style>
</head>
<body>
${svg}
</body>
</html>`;
fs.writeFileSync(htmlPath, html, 'utf8');

const chromeCandidates = [
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
  'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
];
const browser = chromeCandidates.find((p) => fs.existsSync(p));
if (!browser) throw new Error('Chrome/Edge not found');

const fileUrl = 'file:///' + htmlPath.replace(/\\/g, '/');

execFileSync(browser, [
  '--headless=new',
  '--disable-gpu',
  '--hide-scrollbars',
  '--force-device-scale-factor=2',
  `--window-size=${W},${H}`,
  `--screenshot=${pngPath}`,
  fileUrl,
]);

execFileSync(browser, [
  '--headless=new',
  '--disable-gpu',
  '--no-pdf-header-footer',
  `--print-to-pdf=${pdfPath}`,
  fileUrl,
]);

fs.unlinkSync(htmlPath);

const stat = (p) => `${(fs.statSync(p).size / 1024).toFixed(1)} KB`;
console.log('GENERATED SUCCESSFULLY:');
console.log(`  PNG    : ${pngPath} (${stat(pngPath)})`);
console.log(`  PDF    : ${pdfPath} (${stat(pdfPath)})`);
console.log(`  DRAWIO : ${drawioPath} (${stat(drawioPath)})`);
console.log(`  SVG    : ${svgPath} (${stat(svgPath)})`);
