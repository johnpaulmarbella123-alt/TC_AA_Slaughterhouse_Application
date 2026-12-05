#!/usr/bin/env node
/**
 * Generates the polished 5-minute Capstone Defense PowerPoint (.pptx)
 * matching the Polytechnic Institute of Tabaco - College of Computer Studies
 * dark charcoal + cyan/blue aesthetic.
 *
 * Output:
 *   docs/presentation/Capstone_Defense_Presentation_5Min.pptx
 */

import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const WORKSPACE_ROOT = path.resolve(__dirname, '..');

// Load pptxgenjs from scratch tools folder (or local node_modules if present)
const scratchPkg = path.resolve(
  process.env.USERPROFILE || 'C:\\Users\\Dynabook',
  '.gemini',
  'antigravity',
  'brain',
  '7124d79a-a20d-4493-aa47-bd16a5004974',
  'scratch',
  'ppt_tools',
  'node_modules',
  'pptxgenjs'
);
const require = createRequire(import.meta.url);
const PptxGenJS = require(fs.existsSync(scratchPkg) ? scratchPkg : 'pptxgenjs');

const LOGO_PATH = path.join(WORKSPACE_ROOT, 'admin_panel', 'assets', 'images', 'logo1.png');
const OUT_DIR = path.join(WORKSPACE_ROOT, 'docs', 'presentation');
const OUT_FILE = path.join(OUT_DIR, 'Capstone_Defense_Presentation_5Min.pptx');

const C = {
  bg: '181B20',
  card: '22272F',
  cardAlt: '1E242C',
  border: '334155',
  cyan: '0EA5E9',
  cyanDark: '0284C7',
  sky: '38BDF8',
  emerald: '10B981',
  amber: 'F59E0B',
  white: 'F8FAFC',
  cream: 'E2E8F0',
  muted: '94A3B8',
};

const FONT_HEAD = 'Segoe UI';
const FONT_BODY = 'Segoe UI';

function addChrome(slide, { slideNum, totalSlides = 8, isTitle = false }) {
  slide.background = { color: C.bg };

  // Subtle decorative right vertical accent dashes (echoing the PIT CCS template)
  slide.addShape('rect', { x: 13.02, y: 2.35, w: 0.04, h: 0.85, fill: { color: C.cream, transparency: 30 } });
  slide.addShape('rect', { x: 13.02, y: 3.45, w: 0.04, h: 0.85, fill: { color: C.cyan, transparency: 15 } });
  slide.addShape('rect', { x: 13.02, y: 4.55, w: 0.04, h: 0.85, fill: { color: C.cream, transparency: 30 } });

  // Bottom decorative cyan/cream wave ribbons (clean geometric bands at very bottom)
  slide.addShape('rect', { x: 0, y: 7.30, w: 13.333, h: 0.20, fill: { color: C.cyanDark } });
  slide.addShape('rect', { x: 0, y: 7.22, w: 13.333, h: 0.08, fill: { color: C.sky, transparency: 25 } });

  if (isTitle) {
    // Top-right plus accent
    slide.addText('+', {
      x: 12.6, y: 0.22, w: 0.5, h: 0.5,
      fontFace: FONT_HEAD, fontSize: 22, color: C.cream, align: 'center',
    });
    return;
  }

  // Top-left plus + Top-right College header
  slide.addText('+', {
    x: 0.22, y: 0.20, w: 0.4, h: 0.4,
    fontFace: FONT_HEAD, fontSize: 18, color: C.cream, align: 'center',
  });
  slide.addText('COLLEGE OF COMPUTER STUDIES', {
    x: 9.2, y: 0.26, w: 3.7, h: 0.3,
    fontFace: FONT_HEAD, fontSize: 9.5, color: C.muted, align: 'right', charSpacing: 1.5,
  });

  // Clean Footer Bar (strictly y: 6.68 - 7.14 so body above y: 6.45 NEVER overlaps)
  slide.addShape('line', {
    x: 0.6, y: 6.62, w: 12.1, h: 0,
    line: { color: C.border, width: 0.75 },
  });

  if (fs.existsSync(LOGO_PATH)) {
    slide.addImage({ path: LOGO_PATH, x: 0.62, y: 6.72, w: 0.38, h: 0.38 });
  }
  slide.addShape('rect', { x: 1.08, y: 6.74, w: 0.025, h: 0.34, fill: { color: C.cyan } });
  slide.addText('POLYTECHNIC INSTITUTE OF TABACO  •  COMPUTER STUDIES SOCIETY  •  100 Panal, Tabaco City', {
    x: 1.18, y: 6.76, w: 8.8, h: 0.30,
    fontFace: FONT_BODY, fontSize: 9, color: C.muted, valign: 'middle',
  });

  slide.addText(`${slideNum} / ${totalSlides}`, {
    x: 11.6, y: 6.76, w: 1.1, h: 0.30,
    fontFace: FONT_HEAD, fontSize: 9.5, bold: true, color: C.sky, align: 'right', valign: 'middle',
  });
}

function addLayeredHeading(slide, text, { x = 0.65, y = 0.52, w = 11.8, fontSize = 28 }) {
  // Subtle cyan offset shadow echoing the template's cyan-layered title style
  slide.addText(text, {
    x: x - 0.03, y: y + 0.03, w, h: 0.58,
    fontFace: FONT_HEAD, fontSize, bold: true, color: C.cyanDark,
  });
  slide.addText(text, {
    x, y, w, h: 0.58,
    fontFace: FONT_HEAD, fontSize, bold: true, color: C.white,
  });
}

function addSopObjectiveSlide(
  pptx,
  {
    slideNum,
    sopNumber,
    sopQuestion,
    objectiveText,
    highlightsTitle,
    highlights,
    speakerNotes,
  }
) {
  const slide = pptx.addSlide();
  addChrome(slide, { slideNum });

  // Section badge
  slide.addShape('roundRect', {
    x: 0.65, y: 0.55, w: 2.35, h: 0.34, rectRadius: 0.15,
    fill: { color: C.cyanDark },
  });
  slide.addText(`SOP #${sopNumber}  &  OBJECTIVE #${sopNumber}`, {
    x: 0.65, y: 0.55, w: 2.35, h: 0.34,
    fontFace: FONT_HEAD, fontSize: 10.5, bold: true, color: C.white, align: 'center', valign: 'middle',
  });

  // SOP Card
  slide.addShape('roundRect', {
    x: 0.65, y: 1.05, w: 12.0, h: 1.48, rectRadius: 0.12,
    fill: { color: C.card }, line: { color: C.cyan, width: 1.2 },
  });
  slide.addShape('rect', { x: 0.65, y: 1.05, w: 0.10, h: 1.48, fill: { color: C.cyan } });
  slide.addText('STATEMENT OF THE PROBLEM', {
    x: 0.92, y: 1.16, w: 6.0, h: 0.28,
    fontFace: FONT_HEAD, fontSize: 10, bold: true, color: C.sky, charSpacing: 1.2,
  });
  slide.addText(`${sopNumber}. ${sopQuestion}`, {
    x: 0.92, y: 1.46, w: 11.45, h: 0.96,
    fontFace: FONT_BODY, fontSize: 18, bold: true, color: C.white, valign: 'top',
  });

  // Objective Card
  slide.addShape('roundRect', {
    x: 0.65, y: 2.72, w: 12.0, h: 1.32, rectRadius: 0.12,
    fill: { color: C.cardAlt }, line: { color: C.border, width: 1 },
  });
  slide.addShape('rect', { x: 0.65, y: 2.72, w: 0.10, h: 1.32, fill: { color: C.emerald } });
  slide.addText('OBJECTIVE OF THE STUDY', {
    x: 0.92, y: 2.83, w: 6.0, h: 0.28,
    fontFace: FONT_HEAD, fontSize: 10, bold: true, color: C.emerald, charSpacing: 1.2,
  });
  slide.addText(`${sopNumber}. ${objectiveText}`, {
    x: 0.92, y: 3.13, w: 11.45, h: 0.80,
    fontFace: FONT_BODY, fontSize: 15.5, color: C.cream, valign: 'top',
  });

  // Implemented Solution Highlights (2x2 or 1x3 cards)
  slide.addText(highlightsTitle.toUpperCase(), {
    x: 0.65, y: 4.24, w: 10.0, h: 0.30,
    fontFace: FONT_HEAD, fontSize: 10, bold: true, color: C.muted, charSpacing: 1.2,
  });

  const cols = highlights.length <= 3 ? highlights.length : 2;
  const gapX = 0.25;
  const gapY = 0.18;
  const cardW = (12.0 - gapX * (cols - 1)) / cols;
  const rows = Math.ceil(highlights.length / cols);
  const cardH = rows === 1 ? 1.78 : 0.88;

  highlights.forEach((item, idx) => {
    const col = idx % cols;
    const row = Math.floor(idx / cols);
    const cx = 0.65 + col * (cardW + gapX);
    const cy = 4.58 + row * (cardH + gapY);

    slide.addShape('roundRect', {
      x: cx, y: cy, w: cardW, h: cardH, rectRadius: 0.10,
      fill: { color: C.card }, line: { color: C.border, width: 0.9 },
    });
    slide.addText(item.title, {
      x: cx + 0.18, y: cy + 0.10, w: cardW - 0.36, h: 0.30,
      fontFace: FONT_HEAD, fontSize: 12.5, bold: true, color: C.sky,
    });
    slide.addText(item.desc, {
      x: cx + 0.18, y: cy + 0.38, w: cardW - 0.36, h: cardH - 0.44,
      fontFace: FONT_BODY, fontSize: 11, color: C.cream, valign: 'top',
    });
  });

  slide.addNotes(speakerNotes);
}

async function buildDeck() {
  const pptx = new PptxGenJS();
  pptx.layout = 'LAYOUT_WIDE';
  pptx.author = 'Melch John Paul B. Marbella, Andrie B. Barasona, Jonathan M. Bino';
  pptx.company = 'Polytechnic Institute of Tabaco - College of Computer Studies';
  pptx.subject = 'Capstone Project Final Defense - 5-Minute Summary';
  pptx.title = 'Operation Management Application for "AA" Slaughterhouse of Tabaco City';

  // ═══════════════════════════════════════════════════════════════════════════
  // SLIDE 1: TITLE SLIDE (0:25)
  // ═══════════════════════════════════════════════════════════════════════════
  {
    const s1 = pptx.addSlide();
    addChrome(s1, { slideNum: 1, isTitle: true });

    // Top-left Institution Banner
    if (fs.existsSync(LOGO_PATH)) {
      s1.addImage({ path: LOGO_PATH, x: 0.65, y: 0.45, w: 0.82, h: 0.82 });
    }
    s1.addShape('rect', { x: 1.60, y: 0.48, w: 0.035, h: 0.76, fill: { color: C.cyan } });
    s1.addText(
      [
        { text: 'POLYTECHNIC INSTITUTE OF TABACO\n', options: { bold: true, fontSize: 13, color: C.white } },
        { text: 'COLLEGE OF COMPUTER STUDIES\n', options: { fontSize: 11, color: C.sky } },
        { text: '100 Panal, Tabaco City, Albay', options: { fontSize: 10, color: C.muted } },
      ],
      { x: 1.76, y: 0.45, w: 6.5, h: 0.85, fontFace: FONT_HEAD, valign: 'middle' }
    );

    // Main Layered Title (Panel-Revised)
    const mainTitle = 'OPERATION MANAGEMENT APPLICATION FOR\n"AA" SLAUGHTERHOUSE OF TABACO CITY';
    s1.addText(mainTitle, {
      x: 0.62, y: 2.02, w: 12.1, h: 1.55,
      fontFace: FONT_HEAD, fontSize: 34, bold: true, color: C.cyanDark, align: 'center', valign: 'middle',
    });
    s1.addText(mainTitle, {
      x: 0.65, y: 1.98, w: 12.1, h: 1.55,
      fontFace: FONT_HEAD, fontSize: 34, bold: true, color: C.white, align: 'center', valign: 'middle',
    });

    // Subtitle
    s1.addText(
      'A Capstone Project Presented to the Faculty of the College of Computer Studies\nPolytechnic Institute of Tabaco  •  Bachelor of Science in Information Technology',
      {
        x: 1.5, y: 3.68, w: 10.33, h: 0.72,
        fontFace: FONT_BODY, fontSize: 13.5, color: C.cream, align: 'center', valign: 'middle',
      }
    );

    // Researchers & Adviser Card
    s1.addShape('roundRect', {
      x: 2.35, y: 4.70, w: 8.63, h: 1.95, rectRadius: 0.14,
      fill: { color: C.card }, line: { color: C.border, width: 1 },
    });
    s1.addText('RESEARCHERS', {
      x: 2.6, y: 4.82, w: 4.4, h: 0.28,
      fontFace: FONT_HEAD, fontSize: 9.5, bold: true, color: C.sky, charSpacing: 1.5,
    });
    s1.addText('Melch John Paul B. Marbella\nAndrie B. Barasona\nJonathan M. Bino', {
      x: 2.6, y: 5.14, w: 4.6, h: 1.25,
      fontFace: FONT_BODY, fontSize: 14.5, bold: true, color: C.white, lineSpacingMultiple: 1.25,
    });
    s1.addShape('line', {
      x: 7.35, y: 4.92, w: 0, h: 1.50,
      line: { color: C.border, width: 1 },
    });
    s1.addText('CAPSTONE ADVISER', {
      x: 7.65, y: 4.82, w: 3.1, h: 0.28,
      fontFace: FONT_HEAD, fontSize: 9.5, bold: true, color: C.emerald, charSpacing: 1.5,
    });
    s1.addText('Tom Justine B. Militante, MPM', {
      x: 7.65, y: 5.18, w: 3.1, h: 0.55,
      fontFace: FONT_BODY, fontSize: 13.5, bold: true, color: C.white,
    });
    s1.addText('FINAL DEFENSE  •  DECEMBER 2026', {
      x: 7.65, y: 5.88, w: 3.1, h: 0.40,
      fontFace: FONT_HEAD, fontSize: 10, bold: true, color: C.muted,
    });

    s1.addNotes(
      'TARGET TIME: 0:25\n' +
      'Good morning/afternoon to our esteemed panel of examiners. We are Melch John Paul Marbella, Andrie Barasona, and Jonathan Bino from the College of Computer Studies, Polytechnic Institute of Tabaco. Today we present our capstone project: the Operation Management Application for the "AA" Slaughterhouse of Tabaco City. In the next five minutes, we will briefly summarize our Background of the Study and Statement of the Problem before proceeding to our live system demonstration.'
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SLIDE 2: BACKGROUND OF THE STUDY (1:05)
  // ═══════════════════════════════════════════════════════════════════════════
  {
    const s2 = pptx.addSlide();
    addChrome(s2, { slideNum: 2 });
    addLayeredHeading(s2, 'Background of the Study', { y: 0.50, fontSize: 28 });

    s2.addText(
      'Transitioning the Tabaco City "AA" Slaughterhouse (Zone 5, San Carlos, Tabaco City, Albay) from paper-dependent workflows to a cloud-native digital operations ecosystem.',
      {
        x: 0.65, y: 1.15, w: 12.0, h: 0.58,
        fontFace: FONT_BODY, fontSize: 14, color: C.cream,
      }
    );

    const cards = [
      {
        tag: '01  LOCAL CHALLENGE',
        accent: C.amber,
        title: 'Manual Paper Bottlenecks',
        bullets: [
          'Paper logbooks cause scheduling congestion and lost records.',
          'Manual document checks delay animal receiving and inspection.',
          'Handwritten billing slips risk calculation errors and revenue leakage.',
          'No fast digital channel to report illegal "hot-meat" slaughtering.',
        ],
      },
      {
        tag: '02  REGULATORY & NATIONAL GAP',
        accent: C.sky,
        title: 'NMIS Standards & Digital Shift',
        bullets: [
          'Over 82% of Philippine LGU abattoirs still use manual records (DA-NMIS).',
          'R.A. 9296 & R.A. 8485 mandate strict Ante/Post-Mortem traceability.',
          'Digital payments now represent 57.4% of PH retail volume (BSP, 2024).',
          'Digitized LGU billing cuts revenue leakage by up to 28% (BSP, 2024).',
        ],
      },
      {
        tag: '03  OUR INTEGRATED SOLUTION',
        accent: C.emerald,
        title: 'Web + Mobile Ecosystem',
        bullets: [
          'Flutter Mobile App (Customers) + Web Admin Panel (Staff) + Supabase.',
          'Unified 300-head/day capacity control & on-device ML Kit OCR.',
          'Real-time slaughter tracking, digital MICs & Condemnation Slips.',
          'Cashless Xendit checkout (GCash/Maya/Card) & automated NMIS PDFs.',
        ],
      },
    ];

    cards.forEach((c, i) => {
      const cx = 0.65 + i * 4.10;
      const cw = 3.82;
      s2.addShape('roundRect', {
        x: cx, y: 1.92, w: cw, h: 4.42, rectRadius: 0.14,
        fill: { color: C.card }, line: { color: C.border, width: 1 },
      });
      s2.addShape('rect', { x: cx, y: 1.92, w: cw, h: 0.09, fill: { color: c.accent } });

      s2.addText(c.tag, {
        x: cx + 0.22, y: 2.12, w: cw - 0.44, h: 0.28,
        fontFace: FONT_HEAD, fontSize: 9.5, bold: true, color: c.accent, charSpacing: 1.1,
      });
      s2.addText(c.title, {
        x: cx + 0.22, y: 2.42, w: cw - 0.44, h: 0.42,
        fontFace: FONT_HEAD, fontSize: 16, bold: true, color: C.white,
      });

      const runs = [];
      c.bullets.forEach((b, bi) => {
        runs.push({
          text: `${b}${bi < c.bullets.length - 1 ? '\n' : ''}`,
          options: { bullet: { code: '2022', color: c.accent }, paraSpaceAfter: 9 },
        });
      });
      s2.addText(runs, {
        x: cx + 0.22, y: 2.94, w: cw - 0.44, h: 3.25,
        fontFace: FONT_BODY, fontSize: 12.2, color: C.cream, valign: 'top',
      });
    });

    s2.addNotes(
      'TARGET TIME: 1:05 (Cumulative 1:30)\n' +
      'The Tabaco City "AA" Slaughterhouse in Zone 5, San Carlos, Tabaco City plays a vital role in supplying safe meat to the community. However, like over 82% of LGU slaughterhouses nationwide per DA-NMIS, it has relied on manual paper logbooks—causing arrival bottlenecks, slow permit checking, billing discrepancies, and delayed NMIS reporting.\n' +
      'At the same time, Republic Act 9296 and 8485 require strict veterinary traceability, and BSP 2024 reports that 57.4% of Philippine retail payments are now digital. To bridge this gap, we developed an integrated Mobile and Web Operation Management Application built with Flutter, Supabase, and Xendit.'
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SLIDE 3: SOP #1 & OBJECTIVE #1 (0:45) — ZERO FOOTER OVERLAP!
  // ═══════════════════════════════════════════════════════════════════════════
  {
    const s3 = pptx.addSlide();
    addChrome(s3, { slideNum: 3 });

    s3.addShape('roundRect', {
      x: 0.65, y: 0.52, w: 2.35, h: 0.34, rectRadius: 0.15,
      fill: { color: C.cyanDark },
    });
    s3.addText('SOP #1  &  OBJECTIVE #1', {
      x: 0.65, y: 0.52, w: 2.35, h: 0.34,
      fontFace: FONT_HEAD, fontSize: 10.5, bold: true, color: C.white, align: 'center', valign: 'middle',
    });

    // SOP 1 Card
    s3.addShape('roundRect', {
      x: 0.65, y: 0.98, w: 12.0, h: 1.24, rectRadius: 0.12,
      fill: { color: C.card }, line: { color: C.cyan, width: 1.2 },
    });
    s3.addShape('rect', { x: 0.65, y: 0.98, w: 0.10, h: 1.24, fill: { color: C.cyan } });
    s3.addText('STATEMENT OF THE PROBLEM', {
      x: 0.92, y: 1.08, w: 6.0, h: 0.24,
      fontFace: FONT_HEAD, fontSize: 9.5, bold: true, color: C.sky, charSpacing: 1.2,
    });
    s3.addText(
      '1. What innovative features can be developed to automate and optimize the scheduling of animal arrivals, queueing, and real-time tracking of the slaughtering process?',
      {
        x: 0.92, y: 1.34, w: 11.45, h: 0.80,
        fontFace: FONT_BODY, fontSize: 16.5, bold: true, color: C.white,
      }
    );

    // Objective 1 Header
    s3.addShape('roundRect', {
      x: 0.65, y: 2.38, w: 12.0, h: 0.88, rectRadius: 0.12,
      fill: { color: C.cardAlt }, line: { color: C.border, width: 1 },
    });
    s3.addShape('rect', { x: 0.65, y: 2.38, w: 0.10, h: 0.88, fill: { color: C.emerald } });
    s3.addText('OBJECTIVE OF THE STUDY', {
      x: 0.92, y: 2.46, w: 6.0, h: 0.22,
      fontFace: FONT_HEAD, fontSize: 9.5, bold: true, color: C.emerald, charSpacing: 1.2,
    });
    s3.addText(
      '1. To develop innovative features that automate arrival scheduling, queueing, and real-time tracking across 8 core modules:',
      {
        x: 0.92, y: 2.72, w: 11.45, h: 0.46,
        fontFace: FONT_BODY, fontSize: 13.8, color: C.cream,
      }
    );

    // Clean 2x4 Grid of 8 Core Modules (ends at y: 6.32 — well above footer y: 6.62!)
    const modules = [
      ['a. Customer Portal', 'Mobile booking, saved role docs & status alerts'],
      ['b. Scheduling & Queueing', 'Live 300-head/day slots, cutoff & fast-track'],
      ['c. Real-Time Animal Tracking', 'Live 7-stage timeline including Dispatching'],
      ['d. Inspection Monitoring', 'Ante-Mortem, Post-Mortem & Condemnation'],
      ['e. Illegal Slaughter Reporting', 'GPS-tagged whistleblower reports & NMIS link'],
      ['f. Billing & Receipt Generation', 'Automated fees, Xendit checkout & PDF ORs'],
      ['g. Generated Reports', 'NMIS-POSM-F-034 & Meat Dealer Licensing PDF'],
      ['h. User & Workforce Management', 'RBAC roles, staff directory & audit logs'],
    ];

    const colW = 5.86;
    const rowH = 0.66;
    modules.forEach(([mTitle, mDesc], idx) => {
      const col = idx < 4 ? 0 : 1;
      const row = idx % 4;
      const mx = 0.65 + col * (colW + 0.28);
      const my = 3.44 + row * (rowH + 0.12);

      s3.addShape('roundRect', {
        x: mx, y: my, w: colW, h: rowH, rectRadius: 0.08,
        fill: { color: C.card }, line: { color: C.border, width: 0.8 },
      });
      s3.addText(mTitle, {
        x: mx + 0.16, y: my + 0.07, w: colW - 0.32, h: 0.25,
        fontFace: FONT_HEAD, fontSize: 12, bold: true, color: C.sky,
      });
      s3.addText(mDesc, {
        x: mx + 0.16, y: my + 0.34, w: colW - 0.32, h: 0.25,
        fontFace: FONT_BODY, fontSize: 10.5, color: C.cream,
      });
    });

    s3.addNotes(
      'TARGET TIME: 0:45 (Cumulative 2:15)\n' +
      'For Statement of the Problem #1, we asked what innovative features can automate and optimize animal arrival scheduling, queueing, and real-time tracking. We addressed this through 8 integrated core modules—including live 300-head daily slot availability, repeat-customer fast-tracking straight to Inspection, and a real-time 7-stage tracking timeline that updates customers all the way through Dispatching and Meat Release.'
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SLIDE 4: SOP #2 & OBJECTIVE #2 (0:35)
  // ═══════════════════════════════════════════════════════════════════════════
  addSopObjectiveSlide(pptx, {
    slideNum: 4,
    sopNumber: 2,
    sopQuestion:
      'What technological solutions can improve traceability, monitoring, reporting, and documentation to ensure compliance with regulatory and inspection requirements?',
    objectiveText:
      'To identify and integrate technological solutions—including OCR document verification, digital inspection monitoring, and automated reporting documentation—for end-to-end traceability and regulatory compliance.',
    highlightsTitle: 'Key Technological Solutions Implemented',
    highlights: [
      {
        title: 'On-Device ML Kit OCR Screening',
        desc: '4-way certificate verification (Barangay Cert, Business Permit, Ownership, Vet Health Cert) with reusable profile documents.',
      },
      {
        title: 'Per-Head Ear-Tag Traceability',
        desc: 'Unique uppercase ear-tags per animal, digital Ante/Post-Mortem records, Meat Inspection Certificates & Condemnation Slips.',
      },
      {
        title: 'Vet Cert Auto-Pass & Oversight',
        desc: 'Inspectors review attached Vet Certificates directly and auto-pass Ante-Mortem; citizens report illegal slaughter with GPS & photos.',
      },
      {
        title: 'Automated NMIS Legal PDFs',
        desc: 'One-click NMIS-POSM-F-034 Slaughtered Animals Data Report & Meat Dealer Licensing Monthly Reports with exact filenames.',
      },
    ],
    speakerNotes:
      'TARGET TIME: 0:35 (Cumulative 2:50)\n' +
      'For SOP #2 on traceability, monitoring, reporting, and regulatory compliance: we integrated on-device ML Kit OCR to screen certificates before submission, per-head ear-tag tracking, digital Meat Inspection Certificates and Condemnation Slips, and one-click PDF generation for official NMIS-POSM-F-034 and Meat Dealer Licensing reports.',
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // SLIDE 5: SOP #3 & OBJECTIVE #3 (0:35)
  // ═══════════════════════════════════════════════════════════════════════════
  addSopObjectiveSlide(pptx, {
    slideNum: 5,
    sopNumber: 3,
    sopQuestion:
      'What digital mechanism can be integrated to enhance the billing and payment process of the slaughterhouse?',
    objectiveText:
      'To design and integrate an automated billing and payment mechanism based on recorded dressed carcass weights for accurate fee calculation, digital receipt issuance, and auditable financial record-keeping.',
    highlightsTitle: 'Digital Billing & Payment Mechanisms',
    highlights: [
      {
        title: 'Automated Tariff Engine',
        desc: 'Computes municipal fees dynamically from inspected net carcass weight, animal species, and Tabaco City ordinance rates.',
      },
      {
        title: 'Cashless Xendit + Gateway Guard',
        desc: 'Supports GCash, Maya, Cards & QR Ph with live Xendit verification checks preventing unconfirmed payments from being marked paid.',
      },
      {
        title: 'Official Receipts & Cold Storage',
        desc: 'Instant digital & thermal PDF Official Receipts with automatic per-night Cold Storage (₱150/night) balance tracking.',
      },
    ],
    speakerNotes:
      'TARGET TIME: 0:35 (Cumulative 3:25)\n' +
      'For SOP #3 on billing and payment: our tariff engine computes all municipal fees automatically from the inspector\'s dressed carcass weight. Customers can pay via cash at the cashier or cashlessly through Xendit (GCash, Maya, Card), protected by automated gateway verification, instant Official Receipts, and transparent per-night Cold Storage balance tracking.',
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // SLIDE 6: SOP #4 & OBJECTIVE #4 (0:35) — FIXED: WORKFORCE MANAGEMENT!
  // ═══════════════════════════════════════════════════════════════════════════
  addSopObjectiveSlide(pptx, {
    slideNum: 6,
    sopNumber: 4,
    sopQuestion:
      'What digital process can be implemented to enhance workforce management and resource utilization?',
    objectiveText:
      'To implement digital processes for workforce management and slaughterhouse resource utilization, including role-based staff accountability and unified daily processing capacity control.',
    highlightsTitle: 'Workforce & Resource Utilization Controls',
    highlights: [
      {
        title: 'Role-Based Workforce Control',
        desc: 'Dedicated permissions for Super Admin, Admin, Clerk, and Meat Inspector—each staff role only sees their station queue.',
      },
      {
        title: 'Live Activity & Audit Dashboard',
        desc: 'Supervisors track today\'s active staff count, per-station workload, and an immutable audit trail of every approval and release.',
      },
      {
        title: 'Unified 300-Head Daily Capacity',
        desc: 'Live facility utilization gauge (booked / 300 heads/day) synced in real time with the mobile app to prevent holding-pen overbooking.',
      },
    ],
    speakerNotes:
      'TARGET TIME: 0:35 (Cumulative 4:00)\n' +
      'For SOP #4 on workforce management and resource utilization: we implemented strict role-based access for Admins, Clerks, and Inspectors, paired with a live Workforce Overview dashboard powered by immutable audit logs. For resource utilization, the facility enforces a unified 300-head daily handling capacity synced in real time to customers\' phones to prevent overbooking.',
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // SLIDE 7: SOP #5 & OBJECTIVE #5 (0:30) — FIXED NUMBERING 5.
  // ═══════════════════════════════════════════════════════════════════════════
  addSopObjectiveSlide(pptx, {
    slideNum: 7,
    sopNumber: 5,
    sopQuestion:
      'What is the level of usability, reliability, and accessibility of the proposed system?',
    objectiveText:
      'To evaluate the extent of the system\'s usability, reliability, and accessibility across meat dealers, clerks, veterinary inspectors, and administrators.',
    highlightsTitle: 'System Quality Evaluation Pillars (ISO/IEC 25010 & SUS)',
    highlights: [
      {
        title: 'Usability',
        desc: 'Minimal-tap mobile booking, auto-saved role documents, clear status timelines, and responsive light/dark admin console.',
      },
      {
        title: 'Reliability',
        desc: 'Cloud PostgreSQL with RLS security, idempotent payment guards, real-time sync with polling fallback, and automated DB backups.',
      },
      {
        title: 'Accessibility',
        desc: 'Cross-platform Flutter Web (Vercel) + Android APK with walk-in SMS notifications and offline-friendly QR installation flyer.',
      },
    ],
    speakerNotes:
      'TARGET TIME: 0:30 (Cumulative 4:30)\n' +
      'Finally, SOP #5 evaluates the system\'s usability, reliability, and accessibility under ISO/IEC 25010 and SUS criteria across all stakeholders—ensuring the platform is intuitive for dealers and staff, reliable with cloud backups and security guards, and accessible on both web browsers and Android smartphones.',
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // SLIDE 8: LIVE SYSTEM DEMONSTRATION TRANSITION (0:30)
  // ═══════════════════════════════════════════════════════════════════════════
  {
    const s8 = pptx.addSlide();
    addChrome(s8, { slideNum: 8 });
    addLayeredHeading(s8, 'Live System Demonstration', { y: 0.50, fontSize: 30 });

    s8.addText(
      'Proceeding to live end-to-end walkthrough of the deployed Mobile App and Admin Web Panel.',
      {
        x: 0.65, y: 1.15, w: 12.0, h: 0.42,
        fontFace: FONT_BODY, fontSize: 14.5, color: C.cream,
      }
    );

    // 2 Platform Cards
    const platforms = [
      {
        badge: 'CUSTOMER PORTAL',
        accent: C.emerald,
        title: 'Android Mobile Application (Flutter APK)',
        points: [
          'Live 300-head slot availability & on-device OCR screening',
          'Saved profile role documents & fast-track repeat booking',
          'Real-time 7-stage slaughter & dispatching tracker + receipts',
        ],
      },
      {
        badge: 'OPERATIONS CONSOLE',
        accent: C.sky,
        title: 'Admin Web Panel (Deployed on Vercel)',
        points: [
          'Workforce & 300-head resource utilization dashboard',
          'Receiving, Verification, Inspection, Cashiering & Releasing',
          'Automated NMIS-POSM-F-034 & Meat Dealer Licensing PDFs',
        ],
      },
    ];

    platforms.forEach((p, idx) => {
      const px = 0.65 + idx * 6.15;
      s8.addShape('roundRect', {
        x: px, y: 1.80, w: 5.85, h: 2.35, rectRadius: 0.14,
        fill: { color: C.card }, line: { color: p.accent, width: 1.2 },
      });
      s8.addText(p.badge, {
        x: px + 0.24, y: 1.96, w: 4.5, h: 0.26,
        fontFace: FONT_HEAD, fontSize: 9.5, bold: true, color: p.accent, charSpacing: 1.2,
      });
      s8.addText(p.title, {
        x: px + 0.24, y: 2.24, w: 5.35, h: 0.36,
        fontFace: FONT_HEAD, fontSize: 15, bold: true, color: C.white,
      });
      s8.addText(
        p.points.map((pt, i) => ({
          text: `${pt}${i < p.points.length - 1 ? '\n' : ''}`,
          options: { bullet: { code: '2022', color: p.accent }, paraSpaceAfter: 7 },
        })),
        { x: px + 0.24, y: 2.68, w: 5.35, h: 1.35, fontFace: FONT_BODY, fontSize: 12, color: C.cream }
      );
    });

    // 6-Step Demo Flow Banner
    s8.addText('END-TO-END DEMO FLOW', {
      x: 0.65, y: 4.42, w: 6.0, h: 0.28,
      fontFace: FONT_HEAD, fontSize: 10, bold: true, color: C.muted, charSpacing: 1.2,
    });

    const flowSteps = [
      ['1', 'Booking &\nOCR'],
      ['2', 'Receiving &\nFast-Track'],
      ['3', 'Ante/Post-\nMortem'],
      ['4', 'Cashiering\n& Xendit'],
      ['5', 'Releasing &\nDispatch'],
      ['6', 'NMIS PDF\nReports'],
    ];

    flowSteps.forEach(([num, label], i) => {
      const fx = 0.65 + i * 2.04;
      s8.addShape('roundRect', {
        x: fx, y: 4.78, w: 1.82, h: 1.48, rectRadius: 0.12,
        fill: { color: C.cardAlt }, line: { color: i === 5 ? C.emerald : C.cyanDark, width: 1.1 },
      });
      s8.addShape('ellipse', {
        x: fx + 0.68, y: 4.94, w: 0.46, h: 0.46,
        fill: { color: i === 5 ? C.emerald : C.cyanDark },
      });
      s8.addText(num, {
        x: fx + 0.68, y: 4.94, w: 0.46, h: 0.46,
        fontFace: FONT_HEAD, fontSize: 13, bold: true, color: C.white, align: 'center', valign: 'middle',
      });
      s8.addText(label, {
        x: fx + 0.10, y: 5.48, w: 1.62, h: 0.68,
        fontFace: FONT_HEAD, fontSize: 11.5, bold: true, color: C.white, align: 'center', valign: 'middle',
      });
      if (i < flowSteps.length - 1) {
        s8.addText('→', {
          x: fx + 1.80, y: 5.30, w: 0.26, h: 0.40,
          fontFace: FONT_HEAD, fontSize: 16, bold: true, color: C.sky, align: 'center', valign: 'middle',
        });
      }
    });

    s8.addNotes(
      'TARGET TIME: 0:30 (Cumulative 5:00)\n' +
      'That concludes our 5-minute overview of the Background of the Study and our five Statements of the Problem and Objectives. We will now proceed directly to our live system demonstration, walking through the complete end-to-end flow across our deployed Android Customer App and Vercel Admin Web Panel—from booking and OCR screening all the way to inspection, cashless billing, dispatching, and official NMIS PDF reporting.'
    );
  }

  fs.mkdirSync(OUT_DIR, { recursive: true });
  await pptx.writeFile({ fileName: OUT_FILE });
  console.log(`Generated PowerPoint successfully: ${OUT_FILE}`);
}

buildDeck().catch((err) => {
  console.error('Failed to generate PPTX:', err);
  process.exit(1);
});
