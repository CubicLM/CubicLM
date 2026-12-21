part of '../web_templates.dart';

Map<String, String> _portfolioFiles(String name) => {
      'index.html': _portfolioHtml.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Single HTML'),
    };


const _portfolioHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{NAME}} — Portfolio</title>
<style>
  :root { --bg:#f6f3ee; --ink:#151412; --muted:#6b675f; --line:#dcd6cc;
    --card:#fffdf9; --accent:#e86a33; }
  body.dark { --bg:#131311; --ink:#f4f1ea; --muted:#a6a199; --line:#2c2b27;
    --card:#1b1a17; --accent:#ff8f5c; }
  * { box-sizing:border-box; margin:0; padding:0; }
  html { scroll-behavior:smooth; }
  body { background:var(--bg); color:var(--ink); transition:background .25s,color .25s;
    font-family:"Segoe UI",system-ui,-apple-system,sans-serif; line-height:1.6; }
  a { color:inherit; text-decoration:none; }
  .wrap { width:min(1080px,92vw); margin:0 auto; }
  header { border-bottom:1px solid var(--line); position:sticky; top:0; z-index:10;
    background:color-mix(in srgb,var(--bg) 86%,transparent); backdrop-filter:blur(12px); }
  nav { height:70px; display:flex; align-items:center; justify-content:space-between; }
  .brand { font-weight:800; letter-spacing:-.03em; font-size:17px; }
  .brand em { color:var(--accent); font-style:normal; }
  .nav-links { display:flex; gap:26px; font-size:14px; color:var(--muted); }
  .nav-links a:hover { color:var(--ink); }
  .theme-btn { border:1px solid var(--line); background:var(--card); color:var(--ink);
    width:38px; height:38px; border-radius:50%; cursor:pointer; font-size:16px; }
  .hero { padding:96px 0 72px; display:grid; grid-template-columns:1.2fr .8fr; gap:40px; align-items:end; }
  .kicker { font-size:12px; letter-spacing:.18em; text-transform:uppercase; color:var(--accent); font-weight:800; }
  h1 { font-size:clamp(44px,8vw,86px); line-height:.98; letter-spacing:-.055em; margin:16px 0 24px; }
  h1 span { color:var(--accent); }
  .lead { color:var(--muted); max-width:560px; font-size:17px; }
  .hero-side { border-left:1px solid var(--line); padding-left:28px; font-size:14px; color:var(--muted); }
  .hero-side b { display:block; color:var(--ink); font-size:15px; margin-bottom:4px; }
  .hero-side p + p { margin-top:18px; }
  .actions { display:flex; gap:12px; margin-top:32px; flex-wrap:wrap; }
  .btn { display:inline-flex; align-items:center; gap:8px; padding:12px 20px; border-radius:999px;
    font-size:14px; font-weight:700; border:1px solid var(--line); cursor:pointer; }
  .btn.solid { background:var(--ink); color:var(--bg); border-color:var(--ink); }
  section { padding:64px 0; border-top:1px solid var(--line); }
  .section-title { display:flex; justify-content:space-between; align-items:baseline; gap:16px; margin-bottom:30px; }
  h2 { font-size:clamp(26px,4vw,38px); letter-spacing:-.04em; }
  .section-title span { font-size:13px; color:var(--muted); }
  .projects { display:grid; grid-template-columns:1fr 1fr; gap:18px; }
  .project { background:var(--card); border:1px solid var(--line); border-radius:20px; overflow:hidden;
    transition:.25s transform,.25s box-shadow; }
  .project:hover { transform:translateY(-5px); box-shadow:0 20px 50px rgba(0,0,0,.08); }
  .thumb { height:190px; display:grid; place-items:center; font-size:42px; color:#fff; }
  .p1 { background:linear-gradient(135deg,#e86a33,#f5b26b); }
  .p2 { background:linear-gradient(135deg,#1d4ed8,#38bdf8); }
  .p3 { background:linear-gradient(135deg,#0f766e,#2dd4bf); }
  .p4 { background:linear-gradient(135deg,#6d28d9,#c084fc); }
  .project-body { padding:20px; }
  .project-body h3 { font-size:17px; letter-spacing:-.02em; }
  .project-body p { color:var(--muted); font-size:13.5px; margin-top:6px; }
  .tags { display:flex; gap:6px; flex-wrap:wrap; margin-top:14px; }
  .tag { font-size:11px; padding:4px 9px; border:1px solid var(--line); border-radius:999px; color:var(--muted); }
  .about { display:grid; grid-template-columns:1fr 1fr; gap:48px; }
  .about p { color:var(--muted); margin-bottom:14px; }
  .facts { display:grid; grid-template-columns:1fr 1fr; gap:16px; }
  .fact { border:1px solid var(--line); background:var(--card); border-radius:16px; padding:18px; }
  .fact b { display:block; font-size:24px; letter-spacing:-.03em; }
  .fact span { font-size:12px; color:var(--muted); text-transform:uppercase; letter-spacing:.12em; }
  .contact { display:flex; justify-content:space-between; align-items:center; gap:24px; flex-wrap:wrap; }
  .contact h2 { margin-bottom:8px; }
  .contact p { color:var(--muted); }
  footer { padding:26px 0; border-top:1px solid var(--line); color:var(--muted); font-size:12.5px;
    display:flex; justify-content:space-between; flex-wrap:wrap; gap:10px; }
  @media (max-width:820px) {
    .hero { grid-template-columns:1fr; padding:64px 0 40px; }
    .hero-side { border-left:0; border-top:1px solid var(--line); padding:20px 0 0; display:grid;
      grid-template-columns:1fr 1fr; gap:14px; }
    .projects, .about { grid-template-columns:1fr; }
    .nav-links { display:none; }
    .thumb { height:150px; }
  }
</style>
</head>
<body>
<header>
  <nav class="wrap">
    <a class="brand" href="#top">{{NAME}}<em>.</em></a>
    <div class="nav-links">
      <a href="#work">Work</a><a href="#about">About</a><a href="#contact">Contact</a>
    </div>
    <button class="theme-btn" id="themeBtn" aria-label="Toggle theme">◐</button>
  </nav>
</header>
<main class="wrap" id="top">
  <section class="hero" style="border-top:0">
    <div>
      <div class="kicker">Designer &amp; builder</div>
      <h1>Interfaces with <span>intent.</span></h1>
      <p class="lead">I’m {{NAME}} — I design and ship calm, useful digital products.
        Currently exploring the space where AI meets craft.</p>
      <div class="actions">
        <a class="btn solid" href="#work">View work</a>
        <a class="btn" href="#contact">Let’s talk</a>
      </div>
    </div>
    <div class="hero-side">
      <p><b>Based in</b>Dhaka · working worldwide</p>
      <p><b>Focus</b>Product design, design systems, front-end</p>
      <p><b>Status</b>Open for select projects</p>
    </div>
  </section>

  <section id="work">
    <div class="section-title"><h2>Selected work</h2><span>2024 — 2026</span></div>
    <div class="projects">
      <article class="project">
        <div class="thumb p1">✦</div>
        <div class="project-body"><h3>Northstar Finance</h3>
          <p>A calmer way to see cash flow. Product design and design system.</p>
          <div class="tags"><span class="tag">Fintech</span><span class="tag">Design system</span></div>
        </div>
      </article>
      <article class="project">
        <div class="thumb p2">◈</div>
        <div class="project-body"><h3>Atlas Analytics</h3>
          <p>From dashboard sprawl to one focused daily view.</p>
          <div class="tags"><span class="tag">SaaS</span><span class="tag">UX</span></div>
        </div>
      </article>
      <article class="project">
        <div class="thumb p3">◇</div>
        <div class="project-body"><h3>Fern Studio</h3>
          <p>Brand and site for an independent architecture studio.</p>
          <div class="tags"><span class="tag">Branding</span><span class="tag">Web</span></div>
        </div>
      </article>
      <article class="project">
        <div class="thumb p4">✧</div>
        <div class="project-body"><h3>Orbit Notes</h3>
          <p>A local-first writing app for people who think in fragments.</p>
          <div class="tags"><span class="tag">Mobile</span><span class="tag">Prototype</span></div>
        </div>
      </article>
    </div>
  </section>

  <section id="about" class="about">
    <div>
      <h2 style="margin-bottom:18px">About</h2>
      <p>For the past eight years I’ve helped teams turn fuzzy ideas into products
        people actually use. I care about typography, motion and the quiet details.</p>
      <p>Previously at a handful of startups and one very large bank. Now independent.</p>
    </div>
    <div class="facts">
      <div class="fact"><b>8+</b><span>Years</span></div>
      <div class="fact"><b>34</b><span>Products</span></div>
      <div class="fact"><b>12</b><span>Awards</span></div>
      <div class="fact"><b>∞</b><span>Curiosity</span></div>
    </div>
  </section>

  <section id="contact" class="contact">
    <div><h2>Have something in mind?</h2><p>The best projects start with a short conversation.</p></div>
    <a class="btn solid" href="mailto:hello@{{NAME}}.dev">hello@{{NAME}}.dev</a>
  </section>
</main>
<footer class="wrap"><span>© <span id="year"></span> {{NAME}}</span><span>Built with CubicWeb Builder</span></footer>
<script>
  const btn = document.getElementById('themeBtn');
  const saved = localStorage.getItem('portfolio-theme');
  if (saved === 'dark') document.body.classList.add('dark');
  btn.textContent = document.body.classList.contains('dark') ? '☀' : '◐';
  btn.addEventListener('click', () => {
    document.body.classList.toggle('dark');
    const dark = document.body.classList.contains('dark');
    btn.textContent = dark ? '☀' : '◐';
    localStorage.setItem('portfolio-theme', dark ? 'dark' : 'light');
  });
  document.getElementById('year').textContent = new Date().getFullYear();
</script>
</body>
</html>''';


