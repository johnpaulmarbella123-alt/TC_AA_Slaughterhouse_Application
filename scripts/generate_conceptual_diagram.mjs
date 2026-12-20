import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const ROOT = process.cwd();
const OUT_DIR = path.join(ROOT, 'docs', 'diagrams');
fs.mkdirSync(OUT_DIR, { recursive: true });

const W = 1480;
const H = 1040;

function esc(s) {
  return String(s)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

const inputItems = [
  'User Credentials & OTP',
  'Customer & Dealer Profile',
  'Slaughter Schedule Request',
  'Livestock Details & Live Weight',
  'Statutory Permits & Certificates',
  'Payment Details (Cash / GCash)',
  'Illegal Slaughter Report & Evidence',
  'Carcass Weight & Inspection Findings',
  'Butcher Records & Daily Shifts',
  'Facility Capacities & Equipment Logs',
];

const processItems = [
  'Authentication & Role-Based Access',
  'Intake Screening & Pen Allocation',
  'Permit & Ear-Tag Verification',
  'Ante-Mortem & Post-Mortem Inspection',
  'Slaughter Line & Butcher Scheduling',
  'Carcass Weight Security Validation',
  'Municipal Fee & Payment Processing',
  'QR Gate Pass & Carcass Releasing',
  'Facility Resource Utilization Tracking',
  'Complaint Investigation & Reporting',
];

const outputItems = [
  'Schedule Confirmation / Rejection',
  'Digital Meat Inspection Certificate',
  'Condemnation & Quarantine Slips',
  'Official Receipt & QR Gate Pass',
  'Live Slaughter & Complaint Trackers',
  'Real-Time App & Walk-In SMS Alerts',
  'Authorized Carcass Release Record',
  'Daily Butcher Assignment Schedule',
  'Facility Resource Utilization Report',
  'NMIS Daily Production & Audit PDF',
];

function renderItems(items, cx, startY, stepY) {
  return items
    .map((label, i) => {
      const y = startY + i * stepY;
      return `    <text x="${cx}" y="${y}" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="15.5" font-weight="500" fill="#000000">${esc(label)}</text>`;
    })
    .join('\n');
}

function blockArrowRight(x1, y, x2, headW = 24, shaftH = 14, headH = 34) {
  const sx = x2 - headW;
  const pts = [
    [x1, y - shaftH / 2],
    [sx, y - shaftH / 2],
    [sx, y - headH / 2],
    [x2, y],
    [sx, y + headH / 2],
    [sx, y + shaftH / 2],
    [x1, y + shaftH / 2],
  ]
    .map((p) => p.join(','))
    .join(' ');
  return `<polygon points="${pts}" fill="#ffffff" stroke="#000000" stroke-width="2" stroke-linejoin="miter"/>`;
}

// Geometry
const inPts = '76,105 440,105 412,815 48,815';
const outPts = '1068,105 1432,105 1404,815 1040,815';

const fbRightArrow = [
  [1220, 815],
  [1234, 815],
  [1234, 962],
  [902, 962],
  [902, 974],
  [875, 955],
  [902, 936],
  [902, 948],
  [1220, 948],
]
  .map((p) => p.join(','))
  .join(' ');

const fbLeftArrow = [
  [605, 948],
  [605, 962],
  [223, 962],
  [223, 842],
  [211, 842],
  [230, 815],
  [249, 842],
  [237, 842],
  [237, 948],
]
  .map((p) => p.join(','))
  .join(' ');

const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
  <defs>
    <marker id="openArrowDown" viewBox="0 0 12 12" refX="10" refY="6" markerWidth="9" markerHeight="9" orient="auto">
      <path d="M 1 1.5 L 10 6 L 1 10.5" fill="none" stroke="#000000" stroke-width="1.6"/>
    </marker>
  </defs>
  <rect width="${W}" height="${H}" fill="#ffffff"/>

  <!-- Title -->
  <text x="${W / 2}" y="46" text-anchor="middle" font-family="Georgia, 'Times New Roman', serif" font-size="23" font-weight="700" fill="#000000">Operation Management Application for AA Slaughterhouse of Tabaco City</text>
  <text x="${W / 2}" y="76" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="15" font-weight="600" fill="#333333">Conceptual Design Diagram (Input–Process–Output Model)</text>

  <!-- INPUT -->
  <polygon points="${inPts}" fill="#ffffff" stroke="#000000" stroke-width="2"/>
  <text x="248" y="146" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="19" font-weight="700" fill="#000000">INPUT</text>
  <line x1="108" y1="162" x2="394" y2="162" stroke="#000000" stroke-width="1.2"/>
${renderItems(inputItems, 244, 210, 62)}

  <!-- PROCESS -->
  <rect x="510" y="105" width="460" height="710" rx="54" ry="54" fill="#ffffff" stroke="#000000" stroke-width="2"/>
  <text x="740" y="146" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="19" font-weight="700" fill="#000000">PROCESS</text>
  <line x1="565" y1="162" x2="915" y2="162" stroke="#000000" stroke-width="1.2"/>
${renderItems(processItems, 740, 210, 62)}

  <!-- OUTPUT -->
  <polygon points="${outPts}" fill="#ffffff" stroke="#000000" stroke-width="2"/>
  <text x="1240" y="146" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="19" font-weight="700" fill="#000000">OUTPUT</text>
  <line x1="1100" y1="162" x2="1386" y2="162" stroke="#000000" stroke-width="1.2"/>
${renderItems(outputItems, 1236, 210, 62)}

  <!-- Horizontal Block Arrows -->
  ${blockArrowRight(432, 460, 504)}
  ${blockArrowRight(976, 460, 1048)}

  <!-- Dotted Process -> Feedback -->
  <line x1="740" y1="815" x2="740" y2="915" stroke="#000000" stroke-width="1.8" stroke-dasharray="4,5" marker-end="url(#openArrowDown)"/>

  <!-- Feedback Loop Block Arrows -->
  <polygon points="${fbRightArrow}" fill="#ffffff" stroke="#000000" stroke-width="1.8" stroke-linejoin="miter"/>
  <polygon points="${fbLeftArrow}" fill="#ffffff" stroke="#000000" stroke-width="1.8" stroke-linejoin="miter"/>

  <!-- FEEDBACK Box -->
  <rect x="605" y="920" width="270" height="70" fill="#ffffff" stroke="#000000" stroke-width="2"/>
  <text x="740" y="961" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#000000">FEEDBACK</text>
</svg>
`;

const svgPath = path.join(OUT_DIR, 'TC_AA_Revised_Conceptual_Diagram.svg');
const htmlPath = path.join(OUT_DIR, '_conceptual_render.html');
const pngPath = path.join(OUT_DIR, 'TC_AA_Revised_Conceptual_Diagram.png');
const pdfPath = path.join(OUT_DIR, 'TC_AA_Revised_Conceptual_Diagram.pdf');
const drawioPath = path.join(OUT_DIR, 'TC_AA_Revised_Conceptual_Diagram.drawio');

fs.writeFileSync(svgPath, svg, 'utf8');

function fmtList(title, items) {
  return `<b><font style="font-size: 16px;">${title}</font></b><hr><br>` + items.map((t) => esc(t)).join('<br><br>');
}

const drawioXml = `<?xml version="1.0" encoding="UTF-8"?>
<mxfile host="app.diagrams.net" modified="${new Date().toISOString()}" agent="Antigravity" version="24.0.0">
  <diagram id="tcaa-conceptual-ipo" name="Conceptual Design Diagram (IPO)">
    <mxGraphModel dx="${W}" dy="${H}" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="${W}" pageHeight="${H}" math="0" shadow="0">
      <root>
        <mxCell id="0" />
        <mxCell id="1" parent="0" />
        <mxCell id="title" value="&lt;b&gt;Operation Management Application for AA Slaughterhouse of Tabaco City&lt;/b&gt;&lt;br&gt;&lt;font style=&quot;font-size: 14px;&quot;&gt;Conceptual Design Diagram (Input–Process–Output Model)&lt;/font&gt;" style="text;html=1;align=center;verticalAlign=middle;whiteSpace=wrap;fontFamily=Georgia;fontSize=20;fontColor=#000000;" vertex="1" parent="1">
          <mxGeometry x="190" y="16" width="1100" height="70" as="geometry" />
        </mxCell>
        <mxCell id="box_input" value="${esc(fmtList('INPUT', inputItems))}" style="shape=parallelogram;perimeter=parallelogramPerimeter;fixedSize=1;size=28;whiteSpace=wrap;html=1;verticalAlign=top;spacingTop=16;spacingLeft=24;spacingRight=24;fillColor=#ffffff;strokeColor=#000000;strokeWidth=2;fontFamily=Helvetica;fontSize=13;fontColor=#000000;" vertex="1" parent="1">
          <mxGeometry x="48" y="105" width="392" height="710" as="geometry" />
        </mxCell>
        <mxCell id="box_process" value="${esc(fmtList('PROCESS', processItems))}" style="rounded=1;arcSize=10;whiteSpace=wrap;html=1;verticalAlign=top;spacingTop=16;spacingLeft=22;spacingRight=22;fillColor=#ffffff;strokeColor=#000000;strokeWidth=2;fontFamily=Helvetica;fontSize=13;fontColor=#000000;" vertex="1" parent="1">
          <mxGeometry x="510" y="105" width="460" height="710" as="geometry" />
        </mxCell>
        <mxCell id="box_output" value="${esc(fmtList('OUTPUT', outputItems))}" style="shape=parallelogram;perimeter=parallelogramPerimeter;fixedSize=1;size=28;whiteSpace=wrap;html=1;verticalAlign=top;spacingTop=16;spacingLeft=24;spacingRight=24;fillColor=#ffffff;strokeColor=#000000;strokeWidth=2;fontFamily=Helvetica;fontSize=13;fontColor=#000000;" vertex="1" parent="1">
          <mxGeometry x="1040" y="105" width="392" height="710" as="geometry" />
        </mxCell>
        <mxCell id="box_feedback" value="&lt;b&gt;FEEDBACK&lt;/b&gt;" style="rounded=0;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor=#000000;strokeWidth=2;fontFamily=Helvetica;fontSize=15;fontColor=#000000;" vertex="1" parent="1">
          <mxGeometry x="605" y="920" width="270" height="70" as="geometry" />
        </mxCell>
        <mxCell id="arr_in_proc" value="" style="shape=flexArrow;endArrow=classic;html=1;strokeColor=#000000;fillColor=#ffffff;strokeWidth=1.8;width=14;endSize=8;" edge="1" parent="1" source="box_input" target="box_process">
          <mxGeometry relative="1" as="geometry" />
        </mxCell>
        <mxCell id="arr_proc_out" value="" style="shape=flexArrow;endArrow=classic;html=1;strokeColor=#000000;fillColor=#ffffff;strokeWidth=1.8;width=14;endSize=8;" edge="1" parent="1" source="box_process" target="box_output">
          <mxGeometry relative="1" as="geometry" />
        </mxCell>
        <mxCell id="arr_proc_fb" value="" style="endArrow=open;dashed=1;dashPattern=4 4;html=1;strokeColor=#000000;strokeWidth=1.6;" edge="1" parent="1" source="box_process" target="box_feedback">
          <mxGeometry relative="1" as="geometry" />
        </mxCell>
        <mxCell id="arr_out_fb" value="" style="shape=flexArrow;endArrow=classic;edgeStyle=orthogonalEdgeStyle;html=1;strokeColor=#000000;fillColor=#ffffff;strokeWidth=1.8;width=12;endSize=8;" edge="1" parent="1" source="box_output" target="box_feedback">
          <mxGeometry relative="1" as="geometry">
            <Array as="points">
              <mxPoint x="1227" y="955" />
            </Array>
          </mxGeometry>
        </mxCell>
        <mxCell id="arr_fb_in" value="" style="shape=flexArrow;endArrow=classic;edgeStyle=orthogonalEdgeStyle;html=1;strokeColor=#000000;fillColor=#ffffff;strokeWidth=1.8;width=12;endSize=8;" edge="1" parent="1" source="box_feedback" target="box_input">
          <mxGeometry relative="1" as="geometry">
            <Array as="points">
              <mxPoint x="230" y="955" />
            </Array>
          </mxGeometry>
        </mxCell>
      </root>
    </mxGraphModel>
  </diagram>
</mxfile>
`;
fs.writeFileSync(drawioPath, drawioXml, 'utf8');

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
