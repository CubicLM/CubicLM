part of '../web_templates.dart';

Map<String, String> _startupFiles(String name) => {
      'index.html': _startupHtml.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Single HTML'),
    };


const _startupHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{NAME}}</title>
<meta name="description" content="{{NAME}} — build faster, ship smarter.">
<style>
  :root { --bg:#080812; --card:#12121f; --line:rgba(255,255,255,.09);
    --text:#f4f4ff; --muted:#9a9ab8; --accent:#7c5cff; --accent2:#22d3ee; }
  * { box-sizing:border-box; margin:0; padding:0; }
  html { scroll-behavior:smooth; }
  body { background:var(--bg); color:var(--text);
    font-family:"Segoe UI",system-ui,-apple-system,sans-serif; line-height:1.6; overflow-x:hidden; }
  a { color:inherit; text-decoration:none; }
  .wrap { width:min(1120px,92vw); margin:0 auto; }
  .orb { position:fixed; border-radius:50%; filter:blur(90px); opacity:.5; z-index:0; pointer-events:none; }
  .orb.a { width:420px; height:420px; background:#5b2bff; top:-140px; right:-80px; }
  .orb.b { width:360px; height:360px; background:#0891b2; bottom:-160px; left:-100px; opacity:.35; }
  header { position:sticky; top:0; z-index:20; backdrop-filter:blur(14px);
    background:rgba(8,8,18,.72); border-bottom:1px solid var(--line); }
  nav { display:flex; align-items:center; justify-content:space-between; height:68px; }
  .logo { display:flex; align-items:center; gap:10px; font-weight:800; letter-spacing:-.02em; }
  .logo i { width:30px; height:30px; border-radius:9px; display:grid; place-items:center;
    background:linear-gradient(135deg,var(--accent),var(--accent2)); font-style:normal; font-size:15px; }
  .links { display:flex; gap:28px; font-size:14px; color:var(--muted); }
  .links a:hover { color:var(--text); }
  .btn { display:inline-flex; align-items:center; justify-content:center; gap:8px;
    border-radius:12px; padding:12px 20px; font-weight:700; font-size:14px;
    border:1px solid transparent; cursor:pointer; transition:.2s transform,.2s box-shadow; }
  .btn:hover { transform:translateY(-2px); }
  .btn.primary { background:linear-gradient(135deg,var(--accent),#a78bfa); color:#fff;
    box-shadow:0 12px 34px rgba(124,92,255,.35); }
  .btn.ghost { border-color:var(--line); color:var(--text); background:rgba(255,255,255,.03); }
  .menu-btn { display:none; background:none; border:0; color:var(--text); font-size:24px; cursor:pointer; }
  main { position:relative; z-index:1; }
  .hero { padding:96px 0 72px; display:grid; grid-template-columns:1.15fr .85fr; gap:56px; align-items:center; }
  .badge { display:inline-flex; align-items:center; gap:8px; padding:7px 12px; border-radius:999px;
    border:1px solid var(--line); background:rgba(255,255,255,.04); font-size:12px; color:var(--muted); }
  .badge b { color:var(--accent2); }
  h1 { font-size:clamp(38px,6vw,68px); line-height:1.04; letter-spacing:-.045em; margin:22px 0 20px; }
  h1 span { background:linear-gradient(100deg,#a78bfa,#22d3ee); -webkit-background-clip:text; background-clip:text; color:transparent; }
  .lead { color:var(--muted); font-size:17px; max-width:520px; }
  .cta { display:flex; gap:12px; margin-top:30px; flex-wrap:wrap; }
  .stats { display:flex; gap:34px; margin-top:44px; }
  .stats b { display:block; font-size:26px; letter-spacing:-.03em; }
  .stats span { font-size:12px; color:var(--muted); text-transform:uppercase; letter-spacing:.12em; }
  .panel { background:linear-gradient(180deg,rgba(255,255,255,.07),rgba(255,255,255,.02));
    border:1px solid var(--line); border-radius:24px; padding:22px; box-shadow:0 30px 80px rgba(0,0,0,.45); }
  .panel-top { display:flex; gap:6px; margin-bottom:18px; }
  .panel-top i { width:9px; height:9px; border-radius:50%; background:rgba(255,255,255,.18); }
  .chart { display:flex; align-items:flex-end; gap:10px; height:170px; padding:12px 8px 0;
    border-bottom:1px solid var(--line); }
  .chart span { flex:1; border-radius:6px 6px 0 0; background:linear-gradient(180deg,var(--accent),rgba(124,92,255,.15));
    animation:grow 1.1s ease both; }
  @keyframes grow { from { height:0 !important; } }
  .rows { margin-top:16px; display:grid; gap:10px; }
  .row { display:flex; justify-content:space-between; font-size:13px; color:var(--muted); }
  .row b { color:var(--text); }
  section { padding:72px 0; }
  .section-head { max-width:620px; margin-bottom:36px; }
  .eyebrow { font-size:12px; letter-spacing:.16em; text-transform:uppercase; color:var(--accent2); font-weight:700; }
  h2 { font-size:clamp(28px,4vw,42px); letter-spacing:-.035em; margin-top:10px; }
  .section-head p { color:var(--muted); margin-top:12px; }
  .grid { display:grid; grid-template-columns:repeat(3,1fr); gap:18px; }
  .card { background:var(--card); border:1px solid var(--line); border-radius:18px; padding:24px;
    transition:.25s transform,.25s border-color; }
  .card:hover { transform:translateY(-4px); border-color:rgba(124,92,255,.55); }
  .ic { width:42px; height:42px; border-radius:12px; display:grid; place-items:center; font-size:19px;
    background:rgba(124,92,255,.14); margin-bottom:16px; }
  .card h3 { font-size:17px; margin-bottom:8px; }
  .card p { color:var(--muted); font-size:14px; }
  .contact { display:grid; grid-template-columns:1fr 1fr; gap:48px; align-items:start;
    background:var(--card); border:1px solid var(--line); border-radius:26px; padding:40px; }
  form { display:grid; gap:12px; }
  input, textarea { width:100%; background:rgba(255,255,255,.04); border:1px solid var(--line);
    border-radius:12px; padding:13px 14px; color:var(--text); font:inherit; font-size:14px; }
  input:focus, textarea:focus { outline:none; border-color:var(--accent); }
  textarea { min-height:110px; resize:vertical; }
  .form-note { font-size:13px; color:var(--accent2); min-height:20px; }
  footer { border-top:1px solid var(--line); padding:28px 0; color:var(--muted); font-size:13px;
    display:flex; justify-content:space-between; gap:16px; flex-wrap:wrap; }
  @media (max-width:860px) {
    .hero { grid-template-columns:1fr; padding:64px 0 40px; }
    .grid { grid-template-columns:1fr; }
    .contact { grid-template-columns:1fr; padding:26px; }
    .menu-btn { display:block; }
    .links { position:absolute; top:68px; left:0; right:0; display:none; flex-direction:column;
      gap:0; background:#0d0d19; border-bottom:1px solid var(--line); padding:8px 4vw 16px; }
    .links.open { display:flex; }
    .links a { padding:12px 0; border-bottom:1px solid var(--line); }
    .stats { gap:22px; }
  }
</style>
</head>
<body>
<div class="orb a"></div><div class="orb b"></div>
<header>
  <nav class="wrap">
    <a class="logo" href="#top"><i>◆</i>{{NAME}}</a>
    <div class="links" id="links">
      <a href="#features">Features</a>
      <a href="#metrics">Metrics</a>
      <a href="#contact">Contact</a>
    </div>
    <div style="display:flex;align-items:center;gap:10px">
      <a class="btn primary" href="#contact">Get started</a>
      <button class="menu-btn" id="menuBtn" aria-label="Toggle menu">☰</button>
    </div>
  </nav>
</header>
<main id="top">
  <section class="hero wrap">
    <div>
      <span class="badge"><b>NEW</b> AI-native workflow is live</span>
      <h1>Ship your next big idea <span>10× faster.</span></h1>
      <p class="lead">{{NAME}} gives your team one calm place to plan, build and launch —
        without the tool sprawl. Start free, scale when you’re ready.</p>
      <div class="cta">
        <a class="btn primary" href="#contact">Start free →</a>
        <a class="btn ghost" href="#features">See features</a>
      </div>
      <div class="stats">
        <div><b>12k+</b><span>Teams</span></div>
        <div><b>99.99%</b><span>Uptime</span></div>
        <div><b>4.9/5</b><span>Rating</span></div>
      </div>
    </div>
    <div class="panel" aria-hidden="true">
      <div class="panel-top"><i></i><i></i><i></i></div>
      <div class="chart">
        <span style="height:38%"></span><span style="height:56%"></span><span style="height:44%"></span>
        <span style="height:72%"></span><span style="height:63%"></span><span style="height:88%"></span>
        <span style="height:78%"></span><span style="height:100%"></span>
      </div>
      <div class="rows">
        <div class="row"><span>Monthly growth</span><b>+38.4%</b></div>
        <div class="row"><span>Active workspaces</span><b>1,284</b></div>
        <div class="row"><span>Deploys this week</span><b>342</b></div>
      </div>
    </div>
  </section>

  <section id="features" class="wrap">
    <div class="section-head">
      <div class="eyebrow">Why {{NAME}}</div>
      <h2>Everything you need. Nothing you don’t.</h2>
      <p>Purpose-built blocks that keep your team moving from first sketch to production.</p>
    </div>
    <div class="grid">
      <article class="card"><div class="ic">⚡</div><h3>Instant previews</h3>
        <p>Every change renders live on device. No build queues, no waiting.</p></article>
      <article class="card"><div class="ic">🧠</div><h3>AI that ships</h3>
        <p>Generate, refactor and repair code with full project context.</p></article>
      <article class="card"><div class="ic">🔒</div><h3>Private by default</h3>
        <p>Your files stay on your device until you choose to deploy them.</p></article>
    </div>
  </section>

  <section id="metrics" class="wrap">
    <div class="section-head">
      <div class="eyebrow">Built for speed</div>
      <h2>Less overhead. More launches.</h2>
    </div>
    <div class="grid">
      <article class="card"><div class="ic">🚀</div><h3>One-click deploy</h3>
        <p>Publish static output to any host with a single action.</p></article>
      <article class="card"><div class="ic">📦</div><h3>Portable projects</h3>
        <p>Plain files, standard web APIs. Export ZIP and own everything.</p></article>
      <article class="card"><div class="ic">📈</div><h3>Built-in analytics</h3>
        <p>Know what shipped and what changed, right inside the workspace.</p></article>
    </div>
  </section>

  <section id="contact" class="wrap">
    <div class="contact">
      <div>
        <div class="eyebrow">Get started</div>
        <h2 style="margin-bottom:12px">Let’s build something.</h2>
        <p style="color:var(--muted)">Tell us what you’re working on and we’ll get back
          within one business day.</p>
        <p style="margin-top:24px;color:var(--muted);font-size:14px">hello@{{NAME}}.app<br>+1 (555) 014-2026</p>
      </div>
      <form id="contactForm">
        <input id="name" placeholder="Your name" required>
        <input id="email" type="email" placeholder="you@company.com" required>
        <textarea id="message" placeholder="What are you building?" required></textarea>
        <button class="btn primary" type="submit">Send message</button>
        <div class="form-note" id="note" role="status"></div>
      </form>
    </div>
  </section>
</main>
<footer class="wrap">
  <span>© <span id="year"></span> {{NAME}}. All rights reserved.</span>
  <span>Made with CubicWeb Builder</span>
</footer>
<script>
  const menuBtn = document.getElementById('menuBtn');
  const links = document.getElementById('links');
  menuBtn.addEventListener('click', () => links.classList.toggle('open'));
  links.querySelectorAll('a').forEach(a => a.addEventListener('click', () => links.classList.remove('open')));
  document.getElementById('contactForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const note = document.getElementById('note');
    const name = document.getElementById('name').value.trim();
    note.textContent = 'Thanks' + (name ? ', ' + name.split(' ')[0] : '') + '! Your message is queued.';
    e.target.reset();
  });
  document.getElementById('year').textContent = new Date().getFullYear();
</script>
</body>
</html>''';


