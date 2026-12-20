import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const ROOT = process.cwd();
const OUT_DIR = path.join(ROOT, 'docs', 'diagrams');
fs.mkdirSync(OUT_DIR, { recursive: true });

const W = 1990;
const H = 1360;

// ─── Helper: XML escape ──────────────────────────────────────────────────────
function esc(s) {
  return String(s)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

// ─── Flowchart Nodes (Single Source of Truth for SVG + Draw.io) ──────────────
// types: 'oval' | 'hex' | 'para' | 'diamond' | 'rect' | 'counter' | 'circle'
const nodes = [
  // Header
  { id: 'start', type: 'oval', cx: 940, cy: 44, w: 136, h: 48, lines: ['Start'] },
  {
    id: 'init',
    type: 'hex',
    cx: 940,
    cy: 142,
    w: 560,
    h: 106,
    lines: [
      'CST = Customer     |   PEN_CNT = 0',
      'CLK = Clerk            |   COLD_CNT = 0',
      'INSP = Inspector     |   TOTAL_HEADS = 0',
      'ADM = Admin          |   TOTAL_WT = 0,  TOTAL_REV = 0',
    ],
  },
  { id: 'login', type: 'para', cx: 940, cy: 242, w: 240, h: 44, lines: ['Login / OTP Auth'] },

  // Role Decision Row (cy = 338)
  { id: 'd_cst', type: 'diamond', cx: 280, cy: 338, w: 108, h: 66, lines: ['CST?'] },
  { id: 'd_clk', type: 'diamond', cx: 795, cy: 338, w: 108, h: 66, lines: ['CLK?'] },
  { id: 'd_insp', type: 'diamond', cx: 1255, cy: 338, w: 108, h: 66, lines: ['INSP?'] },

  // ── COLUMN 1: CUSTOMER (CST) ──
  { id: 'd_book', type: 'diamond', cx: 165, cy: 448, w: 136, h: 76, lines: ['Book', 'Slaughter?'] },
  { id: 'cst_book', type: 'rect', cx: 165, cy: 550, w: 220, h: 54, lines: ['Submit Booking & Permits', '(Live Wt, Heads)'] },
  { id: 'cst_notif', type: 'rect', cx: 165, cy: 634, w: 175, h: 44, lines: ['Notify Clerk'] },
  { id: 'conn_a_out', type: 'circle', cx: 165, cy: 704, w: 42, h: 42, lines: ['A'] },

  { id: 'd_rpt', type: 'diamond', cx: 395, cy: 448, w: 128, h: 74, lines: ['Report', 'Illegal?'] },
  { id: 'cst_rpt', type: 'rect', cx: 395, cy: 550, w: 196, h: 54, lines: ['Submit Complaint &', 'Track Status'] },
  { id: 'conn_f_out', type: 'circle', cx: 395, cy: 634, w: 42, h: 42, lines: ['F'] },

  { id: 'conn_c_in', type: 'circle', cx: 165, cy: 786, w: 42, h: 42, lines: ['C'] },
  { id: 'd_pay', type: 'diamond', cx: 165, cy: 878, w: 140, h: 76, lines: ['Pay Online', '(GCash)?'] },
  { id: 'cst_gcash', type: 'rect', cx: 165, cy: 980, w: 215, h: 52, lines: ['GCash / Xendit Payment', '& Notify Clerk'] },
  { id: 'cst_cash', type: 'rect', cx: 395, cy: 878, w: 185, h: 48, lines: ['Pay Cash at Window'] },
  { id: 'conn_d_out', type: 'circle', cx: 165, cy: 1066, w: 42, h: 42, lines: ['D'] },

  { id: 'conn_e_in', type: 'circle', cx: 395, cy: 1015, w: 42, h: 42, lines: ['E'] },
  { id: 'cst_claim', type: 'rect', cx: 395, cy: 1110, w: 196, h: 50, lines: ['Present QR &', 'Claim Meat'] },

  // ── COLUMN 2: CLERK (CLK — Receiving, Cashiering & Releasing) ──
  { id: 'conn_a_in', type: 'circle', cx: 555, cy: 448, w: 42, h: 42, lines: ['A'] },
  { id: 'clk_entry', type: 'rect', cx: 700, cy: 448, w: 206, h: 56, lines: ['Receive Booking / Walk-In', 'Verify Permits & Assign Pen'] },
  { id: 'd_pen', type: 'diamond', cx: 700, cy: 552, w: 138, h: 76, lines: ['Valid &', 'Pen Avail?'] },
  { id: 'clk_rej', type: 'rect', cx: 938, cy: 552, w: 188, h: 50, lines: ['Reject & Notify CST', '(SMS / App)'] },
  { id: 'cnt_pen_add', type: 'counter', cx: 700, cy: 652, w: 218, h: 46, lines: ['PEN_CNT = PEN_CNT + HEADS'] },
  { id: 'clk_notif_insp', type: 'rect', cx: 700, cy: 730, w: 178, h: 44, lines: ['Notify Inspector'] },
  { id: 'conn_b_out', type: 'circle', cx: 700, cy: 800, w: 42, h: 42, lines: ['B'] },

  { id: 'conn_d_in', type: 'circle', cx: 938, cy: 650, w: 42, h: 42, lines: ['D'] },
  { id: 'clk_pay', type: 'rect', cx: 938, cy: 732, w: 210, h: 54, lines: ['Verify Payment (Cash/GCash)', '& Issue Official Receipt'] },
  { id: 'acc_rev', type: 'counter', cx: 938, cy: 816, w: 210, h: 46, lines: ['TOTAL_REV = TOTAL_REV + FEE'] },
  { id: 'clk_rel', type: 'rect', cx: 938, cy: 896, w: 210, h: 46, lines: ['Scan QR & Release Carcass'] },
  { id: 'cnt_cold_sub', type: 'counter', cx: 938, cy: 974, w: 222, h: 46, lines: ['COLD_CNT = COLD_CNT - HEADS'] },
  { id: 'cnt_heads', type: 'counter', cx: 938, cy: 1052, w: 256, h: 46, lines: ['TOTAL_HEADS = TOTAL_HEADS + HEADS'] },
  { id: 'clk_notif_cst', type: 'rect', cx: 938, cy: 1126, w: 196, h: 42, lines: ['Notify CST (SMS / App)'] },
  { id: 'conn_e_out', type: 'circle', cx: 938, cy: 1188, w: 42, h: 42, lines: ['E'] },

  // ── COLUMN 3: INSPECTOR (INSP) ──
  { id: 'conn_b_in', type: 'circle', cx: 1125, cy: 448, w: 42, h: 42, lines: ['B'] },
  { id: 'd_am', type: 'diamond', cx: 1255, cy: 448, w: 138, h: 76, lines: ['Ante-Mortem', 'Passed?'] },
  { id: 'insp_cond1', type: 'rect', cx: 1492, cy: 448, w: 174, h: 48, lines: ['Condemn / Hold', 'Livestock'] },
  { id: 'cnt_pen_sub1', type: 'counter', cx: 1492, cy: 530, w: 208, h: 46, lines: ['PEN_CNT = PEN_CNT - HEADS'] },
  { id: 'insp_notif1', type: 'rect', cx: 1492, cy: 604, w: 150, h: 42, lines: ['Notify CST'] },

  { id: 'cnt_pen_sub2', type: 'counter', cx: 1255, cy: 548, w: 214, h: 46, lines: ['PEN_CNT = PEN_CNT - HEADS'] },
  { id: 'insp_sl', type: 'rect', cx: 1255, cy: 636, w: 196, h: 52, lines: ['Slaughter & Enter', 'Carcass Weight'] },
  { id: 'd_wt', type: 'diamond', cx: 1255, cy: 742, w: 146, h: 78, lines: ['Carcass Wt', '< Live Wt?'] },
  { id: 'd_pm', type: 'diamond', cx: 1255, cy: 856, w: 138, h: 76, lines: ['Post-Mortem', 'Passed?'] },
  { id: 'insp_cond2', type: 'rect', cx: 1492, cy: 856, w: 178, h: 50, lines: ['Condemn Carcass', '& Notify CST'] },

  { id: 'acc_wt', type: 'counter', cx: 1255, cy: 956, w: 252, h: 46, lines: ['TOTAL_WT = TOTAL_WT + CARCASS_WT'] },
  { id: 'cnt_cold_add', type: 'counter', cx: 1255, cy: 1032, w: 222, h: 46, lines: ['COLD_CNT = COLD_CNT + HEADS'] },
  { id: 'insp_mic', type: 'rect', cx: 1255, cy: 1106, w: 200, h: 46, lines: ['Issue MIC & Notify CST'] },
  { id: 'conn_c_out', type: 'circle', cx: 1255, cy: 1178, w: 42, h: 42, lines: ['C'] },

  // ── COLUMN 4: ADMIN (ADM) ──
  { id: 'adm_1', type: 'rect', cx: 1815, cy: 448, w: 218, h: 54, lines: ['Manage Staff &', 'Butcher Schedule'] },
  { id: 'adm_2', type: 'rect', cx: 1815, cy: 548, w: 218, h: 50, lines: ['Monitor Facility', 'Resource Utilization'] },
  { id: 'conn_f_in', type: 'circle', cx: 1662, cy: 654, w: 42, h: 42, lines: ['F'] },
  { id: 'adm_3', type: 'rect', cx: 1815, cy: 654, w: 218, h: 54, lines: ['Review & Update', 'Complaint Status'] },
  { id: 'adm_4', type: 'rect', cx: 1815, cy: 758, w: 218, h: 54, lines: ['Generate NMIS &', 'Production Reports'] },

  // End Terminal
  { id: 'end', type: 'oval', cx: 940, cy: 1300, w: 136, h: 48, lines: ['End'] },
];

const byId = Object.fromEntries(nodes.map((n) => [n.id, n]));

function top(id) { const n = byId[id]; return [n.cx, n.cy - n.h / 2]; }
function bot(id) { const n = byId[id]; return [n.cx, n.cy + n.h / 2]; }
function left(id) { const n = byId[id]; return [n.cx - n.w / 2, n.cy]; }
function right(id) { const n = byId[id]; return [n.cx + n.w / 2, n.cy]; }

// ─── Explicit Orthogonal Edges (Zero Overlaps / Zero Crossings) ──────────────
// label: { text, x, y, anchor? }
const edges = [
  // Header
  { pts: [bot('start'), top('init')] },
  { pts: [bot('init'), top('login')] },
  { pts: [bot('login'), [940, 286], [280, 286], top('d_cst')] },

  // Role Decision Chain
  { pts: [right('d_cst'), left('d_clk')], label: { text: 'No', x: 520, y: 329 } },
  { pts: [right('d_clk'), left('d_insp')], label: { text: 'No', x: 1020, y: 329 } },
  { pts: [right('d_insp'), [1815, 338], top('adm_1')], label: { text: 'No (ADM)', x: 1555, y: 329 } },

  // CST Branch
  { pts: [bot('d_cst'), [280, 392], [165, 392], top('d_book')], label: { text: 'Yes', x: 256, y: 386 } },
  { pts: [bot('d_book'), top('cst_book')], label: { text: 'Yes', x: 146, y: 504 } },
  { pts: [bot('cst_book'), top('cst_notif')] },
  { pts: [bot('cst_notif'), top('conn_a_out')] },

  { pts: [right('d_book'), left('d_rpt')], label: { text: 'No', x: 280, y: 439 } },
  { pts: [bot('d_rpt'), top('cst_rpt')], label: { text: 'Yes', x: 376, y: 504 } },
  { pts: [bot('cst_rpt'), top('conn_f_out')] },
  { pts: [right('d_rpt'), [508, 448], [508, 744], [240, 744], [240, 786], right('conn_c_in')], label: { text: 'No', x: 484, y: 439 } },

  { pts: [bot('conn_c_in'), top('d_pay')] },
  { pts: [bot('d_pay'), top('cst_gcash')], label: { text: 'Yes', x: 146, y: 936 } },
  { pts: [bot('cst_gcash'), top('conn_d_out')] },
  { pts: [right('d_pay'), left('cst_cash')], label: { text: 'No', x: 268, y: 869 } },
  { pts: [bot('cst_cash'), [395, 944], [296, 944], [296, 1066], right('conn_d_out')] },

  { pts: [bot('conn_e_in'), top('cst_claim')] },
  { pts: [bot('cst_claim'), [395, 1236], [940, 1236], top('end')] },

  // CLK Branch (Receiving)
  { pts: [bot('d_clk'), [795, 394], [700, 394], top('clk_entry')], label: { text: 'Yes', x: 774, y: 386 } },
  { pts: [right('conn_a_in'), left('clk_entry')] },
  { pts: [bot('clk_entry'), top('d_pen')] },
  { pts: [right('d_pen'), left('clk_rej')], label: { text: 'No', x: 804, y: 543 } },
  { pts: [right('clk_rej'), [1068, 552], [1068, 1236], [940, 1236]] },
  { pts: [bot('d_pen'), top('cnt_pen_add')], label: { text: 'Yes', x: 680, y: 610 } },
  { pts: [bot('cnt_pen_add'), top('clk_notif_insp')] },
  { pts: [bot('clk_notif_insp'), top('conn_b_out')] },

  // CLK Branch (Cashiering & Releasing)
  { pts: [bot('conn_d_in'), top('clk_pay')] },
  { pts: [bot('clk_pay'), top('acc_rev')] },
  { pts: [bot('acc_rev'), top('clk_rel')] },
  { pts: [bot('clk_rel'), top('cnt_cold_sub')] },
  { pts: [bot('cnt_cold_sub'), top('cnt_heads')] },
  { pts: [bot('cnt_heads'), top('clk_notif_cst')] },
  { pts: [bot('clk_notif_cst'), top('conn_e_out')] },

  // INSP Branch
  { pts: [bot('d_insp'), top('d_am')], label: { text: 'Yes', x: 1236, y: 392 } },
  { pts: [right('conn_b_in'), left('d_am')] },
  { pts: [right('d_am'), left('insp_cond1')], label: { text: 'No', x: 1342, y: 439 } },
  { pts: [bot('insp_cond1'), top('cnt_pen_sub1')] },
  { pts: [bot('cnt_pen_sub1'), top('insp_notif1')] },
  { pts: [right('insp_notif1'), [1618, 604], [1618, 1236], [940, 1236]] },

  { pts: [bot('d_am'), top('cnt_pen_sub2')], label: { text: 'Yes', x: 1236, y: 506 } },
  { pts: [bot('cnt_pen_sub2'), top('insp_sl')] },
  { pts: [bot('insp_sl'), top('d_wt')] },
  // Carcass Wt < Live Wt? No -> loop back to Slaughter & Enter Carcass Weight
  { pts: [left('d_wt'), [1114, 742], [1114, 636], left('insp_sl')], label: { text: 'No (Invalid)', x: 1114, y: 760 } },
  { pts: [bot('d_wt'), top('d_pm')], label: { text: 'Yes', x: 1236, y: 799 } },
  { pts: [right('d_pm'), left('insp_cond2')], label: { text: 'No', x: 1341, y: 847 } },
  { pts: [right('insp_cond2'), [1618, 856], [1618, 1236]] },

  { pts: [bot('d_pm'), top('acc_wt')], label: { text: 'Yes', x: 1236, y: 914 } },
  { pts: [bot('acc_wt'), top('cnt_cold_add')] },
  { pts: [bot('cnt_cold_add'), top('insp_mic')] },
  { pts: [bot('insp_mic'), top('conn_c_out')] },

  // ADM Branch
  { pts: [bot('adm_1'), top('adm_2')] },
  { pts: [bot('adm_2'), top('adm_3')] },
  { pts: [right('conn_f_in'), left('adm_3')] },
  { pts: [bot('adm_3'), top('adm_4')] },
  { pts: [right('adm_4'), [1962, 758], [1962, 1236], [940, 1236]] },
];

// ─── Render Precision SVG ────────────────────────────────────────────────────
function renderNodeSvg(n) {
  const x = n.cx - n.w / 2;
  const y = n.cy - n.h / 2;
  let shape = '';

  if (n.type === 'oval') {
    shape = `<ellipse cx="${n.cx}" cy="${n.cy}" rx="${n.w / 2}" ry="${n.h / 2}" fill="#ffffff" stroke="#000000" stroke-width="1.8"/>`;
  } else if (n.type === 'hex') {
    const dx = 32;
    const pts = [
      [x + dx, y],
      [x + n.w - dx, y],
      [x + n.w, n.cy],
      [x + n.w - dx, y + n.h],
      [x + dx, y + n.h],
      [x, n.cy],
    ]
      .map((p) => p.join(','))
      .join(' ');
    shape = `<polygon points="${pts}" fill="#ffffff" stroke="#000000" stroke-width="1.8"/>`;
  } else if (n.type === 'para') {
    const skew = 18;
    const pts = [
      [x + skew, y],
      [x + n.w, y],
      [x + n.w - skew, y + n.h],
      [x, y + n.h],
    ]
      .map((p) => p.join(','))
      .join(' ');
    shape = `<polygon points="${pts}" fill="#ffffff" stroke="#000000" stroke-width="1.8"/>`;
  } else if (n.type === 'diamond') {
    const pts = [
      [n.cx, y],
      [x + n.w, n.cy],
      [n.cx, y + n.h],
      [x, n.cy],
    ]
      .map((p) => p.join(','))
      .join(' ');
    shape = `<polygon points="${pts}" fill="#ffffff" stroke="#000000" stroke-width="1.8"/>`;
  } else if (n.type === 'circle') {
    shape = `<circle cx="${n.cx}" cy="${n.cy}" r="${n.w / 2}" fill="#ffffff" stroke="#000000" stroke-width="1.8"/>`;
  } else if (n.type === 'counter') {
    // Classic process rectangle with subtle bold border for counter/accumulator clarity
    shape = `<rect x="${x}" y="${y}" width="${n.w}" height="${n.h}" fill="#f7f7f7" stroke="#000000" stroke-width="2.1"/>`;
  } else {
    shape = `<rect x="${x}" y="${y}" width="${n.w}" height="${n.h}" fill="#ffffff" stroke="#000000" stroke-width="1.8"/>`;
  }

  const fontSize =
    n.type === 'hex' ? 13 : n.type === 'counter' ? 11.5 : n.type === 'circle' ? 15 : 13;
  const fontWeight =
    n.type === 'oval' || n.type === 'circle' || n.type === 'counter' ? '700' : '500';
  const lineHeight = n.type === 'hex' ? 20 : 17;
  const totalTextH = (n.lines.length - 1) * lineHeight;
  const startY = n.cy - totalTextH / 2 + 4.5;

  const textEls = n.lines
    .map(
      (line, idx) =>
        `<text x="${n.cx}" y="${(startY + idx * lineHeight).toFixed(1)}" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="${fontSize}" font-weight="${fontWeight}" fill="#000000">${esc(line)}</text>`
    )
    .join('\n    ');

  return `  <g id="${n.id}">\n    ${shape}\n    ${textEls}\n  </g>`;
}

function renderEdgeSvg(e, idx) {
  const ptsStr = e.pts.map((p) => `${p[0]},${p[1]}`).join(' ');
  // Only add arrowhead if edge ends at a node (all edges except collector joins that stop at bus y=1236)
  const last = e.pts[e.pts.length - 1];
  const endsAtBus = last[1] === 1236 && last[0] === 940;
  const endsAtSideBus = last[1] === 1236 && last[0] === 1618;
  const marker = endsAtBus || endsAtSideBus ? '' : ' marker-end="url(#arrow)"';
  let out = `  <polyline points="${ptsStr}" fill="none" stroke="#000000" stroke-width="1.6" stroke-linejoin="miter"${marker}/>`;
  if (e.label) {
    out += `\n  <text x="${e.label.x}" y="${e.label.y}" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="12" font-weight="700" fill="#000000">${esc(e.label.text)}</text>`;
  }
  return out;
}

// Compact black-and-white Legend box in the clean open space under ADM_4
const legendSvg = `
  <g id="legend">
    <rect x="1654" y="846" width="286" height="346" fill="#ffffff" stroke="#000000" stroke-width="1.4" stroke-dasharray="5,3"/>
    <text x="1797" y="870" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="12.5" font-weight="700" fill="#000000">CONNECTOR &amp; VARIABLE KEY</text>
    <line x1="1668" y1="880" x2="1926" y2="880" stroke="#000000" stroke-width="1"/>
    <text x="1668" y="900" font-family="Arial, Helvetica, sans-serif" font-size="11.5" font-weight="700" fill="#000000">On-Page Connectors:</text>
    <text x="1668" y="918" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">(A) CST Booking  →  CLK Receiving</text>
    <text x="1668" y="935" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">(B) CLK Pen Assigned  →  INSP Ante-Mortem</text>
    <text x="1668" y="952" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">(C) INSP MIC Issued  →  CST Payment</text>
    <text x="1668" y="969" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">(D) CST Payment  →  CLK Cashier / Release</text>
    <text x="1668" y="986" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">(E) CLK Released  →  CST QR Pickup</text>
    <text x="1668" y="1003" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">(F) CST Complaint  →  ADM Review</text>
    <line x1="1668" y1="1016" x2="1926" y2="1016" stroke="#000000" stroke-width="0.9"/>
    <text x="1668" y="1036" font-family="Arial, Helvetica, sans-serif" font-size="11.5" font-weight="700" fill="#000000">Counters &amp; Accumulators:</text>
    <text x="1668" y="1055" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">PEN_CNT : Holding Pen Occupancy (+/-)</text>
    <text x="1668" y="1073" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">COLD_CNT : Cold Storage Carcasses (+/-)</text>
    <text x="1668" y="1091" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">TOTAL_HEADS : Paid &amp; Released Heads (+)</text>
    <text x="1668" y="1109" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">TOTAL_WT : Verified Carcass Weight (+)</text>
    <text x="1668" y="1127" font-family="Arial, Helvetica, sans-serif" font-size="11" fill="#000000">TOTAL_REV : Collected Municipal Fees (+)</text>
    <line x1="1668" y1="1141" x2="1926" y2="1141" stroke="#000000" stroke-width="0.9"/>
    <rect x="1670" y="1152" width="24" height="14" fill="#f7f7f7" stroke="#000000" stroke-width="2"/>
    <text x="1702" y="1163" font-family="Arial, Helvetica, sans-serif" font-size="11" font-weight="700" fill="#000000">Bold Box = Counter / Accumulator Update</text>
  </g>
`;

const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
  <defs>
    <marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7.5" markerHeight="7.5" orient="auto-start-reverse">
      <path d="M 0 1.2 L 10 5 L 0 8.8 z" fill="#000000"/>
    </marker>
  </defs>
  <rect width="${W}" height="${H}" fill="#ffffff"/>
${edges.map(renderEdgeSvg).join('\n')}
${nodes.map(renderNodeSvg).join('\n')}
${legendSvg}
</svg>
`;

const svgPath = path.join(OUT_DIR, 'TC_AA_Proposed_System_Flowchart.svg');
const htmlPath = path.join(OUT_DIR, '_flowchart_render.html');
const pngPath = path.join(OUT_DIR, 'TC_AA_Proposed_System_Flowchart.png');
const pdfPath = path.join(OUT_DIR, 'TC_AA_Proposed_System_Flowchart.pdf');
const drawioPath = path.join(OUT_DIR, 'TC_AA_Proposed_System_Flowchart.drawio');

fs.writeFileSync(svgPath, svg, 'utf8');

// ─── Generate Editable Draw.io (.drawio) XML ─────────────────────────────────
function drawioStyle(n) {
  const base = 'whiteSpace=wrap;html=1;strokeColor=#000000;fillColor=#ffffff;fontColor=#000000;fontFamily=Helvetica;fontSize=12;';
  switch (n.type) {
    case 'oval':
      return `${base}ellipse;strokeWidth=2;fontStyle=1;`;
    case 'hex':
      return `${base}shape=hexagon;perimeter=hexagonPerimeter2;size=0.06;strokeWidth=2;`;
    case 'para':
      return `${base}shape=parallelogram;perimeter=parallelogramPerimeter;fixedSize=1;size=18;strokeWidth=2;`;
    case 'diamond':
      return `${base}rhombus;strokeWidth=2;`;
    case 'circle':
      return `${base}ellipse;aspect=fixed;strokeWidth=2;fontStyle=1;fontSize=14;`;
    case 'counter':
      return 'whiteSpace=wrap;html=1;strokeColor=#000000;fillColor=#f7f7f7;fontColor=#000000;fontFamily=Helvetica;fontSize=11;fontStyle=1;strokeWidth=2.2;';
    default:
      return `${base}rounded=0;strokeWidth=1.8;`;
  }
}

let cellId = 10;
const drawioCells = [];
for (const n of nodes) {
  const x = Math.round(n.cx - n.w / 2);
  const y = Math.round(n.cy - n.h / 2);
  const val = esc(n.lines.join('<br>'));
  drawioCells.push(
    `        <mxCell id="n_${n.id}" value="${val}" style="${drawioStyle(n)}" vertex="1" parent="1">\n` +
      `          <mxGeometry x="${x}" y="${y}" width="${n.w}" height="${n.h}" as="geometry" />\n` +
      `        </mxCell>`
  );
}

for (const e of edges) {
  const id = `e_${cellId++}`;
  const first = e.pts[0];
  const last = e.pts[e.pts.length - 1];
  const mids = e.pts.slice(1, -1);
  const endsAtBus = (last[1] === 1236 && last[0] === 940) || (last[1] === 1236 && last[0] === 1618);
  const arrowStyle = endsAtBus ? 'endArrow=none;' : 'endArrow=block;endFill=1;';
  const style = `edgeStyle=none;rounded=0;orthogonalLoop=1;jettySize=auto;html=1;strokeColor=#000000;strokeWidth=1.5;${arrowStyle}`;
  const val = e.label ? esc(e.label.text) : '';
  const midXml =
    mids.length > 0
      ? `\n            <Array as="points">\n` +
        mids.map((m) => `              <mxPoint x="${Math.round(m[0])}" y="${Math.round(m[1])}" />`).join('\n') +
        `\n            </Array>`
      : '';
  drawioCells.push(
    `        <mxCell id="${id}" value="${val}" style="${style}" edge="1" parent="1">\n` +
      `          <mxGeometry relative="1" as="geometry">\n` +
      `            <mxPoint x="${Math.round(first[0])}" y="${Math.round(first[1])}" as="sourcePoint" />\n` +
      `            <mxPoint x="${Math.round(last[0])}" y="${Math.round(last[1])}" as="targetPoint" />${midXml}\n` +
      `          </mxGeometry>\n` +
      `        </mxCell>`
  );
}

// Add Legend box in Draw.io too
const legendText = esc(
  '<b>CONNECTOR &amp; VARIABLE KEY</b><br><br>' +
    '<b>On-Page Connectors:</b><br>' +
    '(A) CST Booking → CLK Receiving<br>' +
    '(B) CLK Pen Assigned → INSP Ante-Mortem<br>' +
    '(C) INSP MIC Issued → CST Payment<br>' +
    '(D) CST Payment → CLK Cashier / Release<br>' +
    '(E) CLK Released → CST QR Pickup<br>' +
    '(F) CST Complaint → ADM Review<br><br>' +
    '<b>Counters &amp; Accumulators:</b><br>' +
    'PEN_CNT: Holding Pen Occupancy (+/-)<br>' +
    'COLD_CNT: Cold Storage Carcasses (+/-)<br>' +
    'TOTAL_HEADS: Paid &amp; Released Heads (+)<br>' +
    'TOTAL_WT: Verified Carcass Weight (+)<br>' +
    'TOTAL_REV: Collected Municipal Fees (+)'
);
drawioCells.push(
  `        <mxCell id="n_legend" value="${legendText}" style="whiteSpace=wrap;html=1;align=left;verticalAlign=top;spacingLeft=10;spacingTop=8;strokeColor=#000000;fillColor=#ffffff;fontColor=#000000;fontFamily=Helvetica;fontSize=11;dashed=1;strokeWidth=1.4;" vertex="1" parent="1">\n` +
    `          <mxGeometry x="1654" y="846" width="286" height="346" as="geometry" />\n` +
    `        </mxCell>`
);

const drawioXml = `<?xml version="1.0" encoding="UTF-8"?>
<mxfile host="app.diagrams.net" modified="${new Date().toISOString()}" agent="Antigravity" version="24.0.0">
  <diagram id="tcaa-proposed-flowchart" name="Proposed System Flowchart">
    <mxGraphModel dx="1990" dy="1360" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="1990" pageHeight="1360" math="0" shadow="0">
      <root>
        <mxCell id="0" />
        <mxCell id="1" parent="0" />
${drawioCells.join('\n')}
      </root>
    </mxGraphModel>
  </diagram>
</mxfile>
`;
fs.writeFileSync(drawioPath, drawioXml, 'utf8');

// ─── Render High-Res PNG & Vector PDF via Headless Chrome ───────────────────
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
if (!browser) {
  throw new Error('Neither Chrome nor Edge found for headless rendering.');
}

const fileUrl = 'file:///' + htmlPath.replace(/\\/g, '/');

// 2x HiDPI PNG (3840x2720 -> crisp 300+ DPI for Word manuscripts)
execFileSync(browser, [
  '--headless=new',
  '--disable-gpu',
  '--hide-scrollbars',
  '--force-device-scale-factor=2',
  `--window-size=${W},${H}`,
  `--screenshot=${pngPath}`,
  fileUrl,
]);

// Vector PDF
execFileSync(browser, [
  '--headless=new',
  '--disable-gpu',
  '--no-pdf-header-footer',
  `--print-to-pdf=${pdfPath}`,
  fileUrl,
]);

// Clean up temporary HTML helper
fs.unlinkSync(htmlPath);

const stat = (p) => `${(fs.statSync(p).size / 1024).toFixed(1)} KB`;
console.log('GENERATED SUCCESSFULLY:');
console.log(`  PNG    : ${pngPath} (${stat(pngPath)})`);
console.log(`  PDF    : ${pdfPath} (${stat(pdfPath)})`);
console.log(`  DRAWIO : ${drawioPath} (${stat(drawioPath)})`);
console.log(`  SVG    : ${svgPath} (${stat(svgPath)})`);
