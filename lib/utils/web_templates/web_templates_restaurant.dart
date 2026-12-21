part of '../web_templates.dart';

Map<String, String> _restaurantFiles(String name) => {
      'index.html': _restaurantHtml.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Single HTML'),
    };


const _restaurantHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{NAME}} — Kitchen &amp; Table</title>
<style>
  :root { --cream:#fbf6ee; --paper:#fffdf8; --ink:#2a2118; --muted:#7d7163;
    --line:#e8dece; --accent:#b45309; --accent-soft:#f4e3cc; }
  * { box-sizing:border-box; margin:0; padding:0; }
  html { scroll-behavior:smooth; }
  body { background:var(--cream); color:var(--ink); line-height:1.65;
    font-family:Georgia,"Times New Roman",serif; }
  a { color:inherit; text-decoration:none; }
  .sans { font-family:"Segoe UI",system-ui,sans-serif; }
  .wrap { width:min(1080px,92vw); margin:0 auto; }
  header { position:sticky; top:0; z-index:10; background:rgba(251,246,238,.9);
    backdrop-filter:blur(10px); border-bottom:1px solid var(--line); }
  nav { height:74px; display:flex; align-items:center; justify-content:space-between; }
  .logo { font-size:21px; letter-spacing:-.02em; }
  .logo span { color:var(--accent); }
  .links { display:flex; gap:28px; font-size:13px; letter-spacing:.12em; text-transform:uppercase; }
  .links a:hover { color:var(--accent); }
  .book { font-family:"Segoe UI",system-ui,sans-serif; background:var(--ink); color:#fff;
    padding:11px 18px; border-radius:999px; font-size:13px; font-weight:700; border:0; cursor:pointer; }
  .hero { padding:76px 0 56px; display:grid; grid-template-columns:1fr .9fr; gap:52px; align-items:center; }
  .eyebrow { font-size:12px; letter-spacing:.22em; text-transform:uppercase; color:var(--accent);
    font-family:"Segoe UI",system-ui,sans-serif; font-weight:700; }
  h1 { font-size:clamp(42px,7vw,76px); line-height:.98; letter-spacing:-.04em; margin:16px 0 20px; font-weight:400; }
  h1 em { font-style:italic; color:var(--accent); }
  .lead { color:var(--muted); font-size:16.5px; max-width:470px; }
  .hours { margin-top:30px; display:flex; gap:26px; flex-wrap:wrap; font-family:"Segoe UI",system-ui,sans-serif;
    font-size:13px; color:var(--muted); }
  .hours b { display:block; color:var(--ink); font-size:14px; }
  .hero-art { aspect-ratio:4/5; border-radius:220px 220px 24px 24px; position:relative; overflow:hidden;
    background:linear-gradient(160deg,#d9a066,#8b4a2b 60%,#42210f); box-shadow:0 30px 70px rgba(66,33,15,.25); }
  .hero-art::before { content:"🍲"; position:absolute; inset:0; display:grid; place-items:center; font-size:120px;
    filter:drop-shadow(0 18px 30px rgba(0,0,0,.35)); }
  .hero-art::after { content:"SINCE 2014"; position:absolute; bottom:22px; left:0; right:0; text-align:center;
    font-family:"Segoe UI",system-ui,sans-serif; font-size:11px; letter-spacing:.3em; color:rgba(255,255,255,.8); }
  section { padding:72px 0; border-top:1px solid var(--line); }
  .section-head { text-align:center; margin-bottom:38px; }
  h2 { font-size:clamp(30px,4vw,44px); letter-spacing:-.03em; font-weight:400; margin-top:8px; }
  .section-head p { color:var(--muted); margin-top:10px; }
  .menu { display:grid; grid-template-columns:1fr 1fr; gap:0 52px; }
  .dish { display:flex; justify-content:space-between; gap:18px; padding:18px 0; border-bottom:1px dashed var(--line); }
  .dish h3 { font-size:17px; font-weight:600; }
  .dish p { color:var(--muted); font-size:13.5px; margin-top:4px; max-width:360px; }
  .price { color:var(--accent); font-family:"Segoe UI",system-ui,sans-serif; font-weight:700; white-space:nowrap; }
  .gallery { display:grid; grid-template-columns:repeat(3,1fr); gap:14px; }
  .shot { aspect-ratio:1; border-radius:16px; display:grid; place-items:center; font-size:52px;
    background:var(--accent-soft); transition:.25s transform; }
  .shot:nth-child(2) { background:#e8f0e3; }
  .shot:nth-child(3) { background:#fde8e0; }
  .shot:hover { transform:scale(1.03); }
  .reserve { display:grid; grid-template-columns:1fr 1fr; gap:48px; align-items:start; }
  .reserve h2 { margin-bottom:12px; }
  .reserve p { color:var(--muted); }
  form { background:var(--paper); border:1px solid var(--line); border-radius:22px; padding:26px;
    display:grid; gap:12px; font-family:"Segoe UI",system-ui,sans-serif; }
  .fields { display:grid; grid-template-columns:1fr 1fr; gap:12px; }
  label { font-size:11px; letter-spacing:.1em; text-transform:uppercase; color:var(--muted); font-weight:700; }
  input, select, textarea { width:100%; margin-top:5px; border:1px solid var(--line); border-radius:10px;
    padding:11px 12px; font:inherit; font-size:14px; background:var(--cream); color:var(--ink); }
  input:focus, select:focus { outline:none; border-color:var(--accent); }
  .submit { background:var(--accent); color:#fff; border:0; border-radius:10px; padding:13px;
    font-weight:700; font-size:14px; cursor:pointer; margin-top:6px; }
  .note { min-height:20px; font-size:13px; color:#15803d; }
  footer { padding:30px 0; border-top:1px solid var(--line); display:flex; justify-content:space-between;
    gap:16px; flex-wrap:wrap; color:var(--muted); font-family:"Segoe UI",system-ui,sans-serif; font-size:12.5px; }
  @media (max-width:840px) {
    .hero { grid-template-columns:1fr; padding:52px 0 36px; }
    .hero-art { max-height:380px; }
    .menu, .reserve { grid-template-columns:1fr; gap:20px; }
    .links { display:none; }
    .gallery { grid-template-columns:1fr 1fr; }
    .fields { grid-template-columns:1fr; }
  }
</style>
</head>
<body>
<header>
  <nav class="wrap">
    <a class="logo" href="#top">{{NAME}} <span>·</span></a>
    <div class="links"><a href="#menu">Menu</a><a href="#gallery">Gallery</a><a href="#reserve">Reserve</a></div>
    <a class="book" href="#reserve">Book a table</a>
  </nav>
</header>
<main class="wrap" id="top">
  <section class="hero" style="border-top:0">
    <div>
      <div class="eyebrow">Kitchen &amp; table</div>
      <h1>Slow food,<br><em>warm rooms.</em></h1>
      <p class="lead">Seasonal plates, natural wine and long conversations. {{NAME}} is a
        neighbourhood kitchen built around the people who sit at our tables.</p>
      <div class="hours">
        <div><b>Tue — Thu</b>5pm – 10pm</div>
        <div><b>Fri — Sun</b>12pm – 11pm</div>
        <div><b>Monday</b>Closed</div>
      </div>
    </div>
    <div class="hero-art" aria-hidden="true"></div>
  </section>

  <section id="menu">
    <div class="section-head"><div class="eyebrow">This week</div><h2>On the menu</h2>
      <p>Small plates for sharing. Changes with the market.</p></div>
    <div class="menu">
      <div>
        <div class="dish"><div><h3>Charred sourdough</h3><p>Cultured butter, sea salt, olive oil</p></div><div class="price">$8</div></div>
        <div class="dish"><div><h3>Smoked beet tartare</h3><p>Horseradish cream, dill, rye crisp</p></div><div class="price">$14</div></div>
        <div class="dish"><div><h3>Brown butter gnocchi</h3><p>Sage, hazelnut, aged parmesan</p></div><div class="price">$21</div></div>
      </div>
      <div>
        <div class="dish"><div><h3>Cast-iron chicken</h3><p>Preserved lemon, greens, pan jus</p></div><div class="price">$28</div></div>
        <div class="dish"><div><h3>Market fish</h3><p>Fennel, blood orange, chilli oil</p></div><div class="price">$26</div></div>
        <div class="dish"><div><h3>Olive oil cake</h3><p>Whipped mascarpone, honey</p></div><div class="price">$11</div></div>
      </div>
    </div>
  </section>

  <section id="gallery">
    <div class="section-head"><div class="eyebrow">The room</div><h2>Evenings here</h2></div>
    <div class="gallery"><div class="shot">🕯️</div><div class="shot">🥂</div><div class="shot">🍽️</div></div>
  </section>

  <section id="reserve" class="reserve">
    <div>
      <div class="eyebrow">Reservations</div>
      <h2>Save your seat.</h2>
      <p>We hold a few walk-in seats at the bar every night. For groups of six or more,
        send us a note and we’ll take care of it.</p>
      <p style="margin-top:20px">hello@{{NAME}}.kitchen<br>+1 (555) 018-2014</p>
    </div>
    <form id="resForm">
      <div class="fields">
        <div><label for="rname">Name</label><input id="rname" required></div>
        <div><label for="rphone">Phone</label><input id="rphone" required></div>
      </div>
      <div class="fields">
        <div><label for="rdate">Date</label><input id="rdate" type="date" required></div>
        <div><label for="rguests">Guests</label>
          <select id="rguests"><option>2</option><option>3</option><option>4</option><option>5</option><option>6+</option></select></div>
      </div>
      <label for="rnotes" style="margin-top:4px">Notes</label>
      <textarea id="rnotes" rows="3" placeholder="Allergies, occasions, seating preference…"></textarea>
      <button class="submit" type="submit">Request table</button>
      <div class="note" id="rnote" role="status"></div>
    </form>
  </section>
</main>
<footer class="wrap"><span>© <span id="year"></span> {{NAME}}</span><span>Built with CubicWeb Builder</span></footer>
<script>
  document.getElementById('resForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const name = document.getElementById('rname').value.trim().split(' ')[0];
    document.getElementById('rnote').textContent =
      'Thank you' + (name ? ', ' + name : '') + ' — we’ll confirm your table shortly.';
    e.target.reset();
  });
  document.getElementById('year').textContent = new Date().getFullYear();
</script>
</body>
</html>''';


