part of '../web_templates.dart';

Map<String, String> _dashboardFiles(String name) => {
      'index.html': _dashboardHtml.replaceAll('{{NAME}}', name),
      'README.md': _readme(name, 'Single HTML'),
    };


const _dashboardHtml = r'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{NAME}} — Dashboard</title>
<style>
  :root { --bg:#f4f7fb; --panel:#ffffff; --ink:#0f172a; --muted:#64748b;
    --line:#e2e8f0; --accent:#0ea5e9; --accent-ink:#0369a1; --good:#16a34a; --bad:#dc2626; }
  * { box-sizing:border-box; margin:0; padding:0; }
  body { background:var(--bg); color:var(--ink); line-height:1.55;
    font-family:"Segoe UI",system-ui,-apple-system,sans-serif; }
  a { color:inherit; text-decoration:none; }
  .shell { display:grid; grid-template-columns:248px 1fr; min-height:100vh; }
  aside { background:#0b1220; color:#cbd5e1; padding:22px 16px; display:flex; flex-direction:column; gap:8px;
    position:sticky; top:0; height:100vh; overflow:auto; }
  .brand { display:flex; align-items:center; gap:10px; font-weight:800; color:#fff; padding:6px 10px 22px;
    letter-spacing:-.02em; }
  .brand i { width:30px; height:30px; border-radius:9px; background:linear-gradient(135deg,#0ea5e9,#22d3ee);
    display:grid; place-items:center; font-style:normal; color:#04121f; font-size:15px; }
  .side-label { font-size:10px; text-transform:uppercase; letter-spacing:.16em; color:#64748b;
    padding:16px 10px 6px; }
  .nav-item { display:flex; align-items:center; gap:10px; padding:10px 10px; border-radius:10px;
    font-size:13.5px; color:#cbd5e1; }
  .nav-item:hover { background:rgba(255,255,255,.05); color:#fff; }
  .nav-item.active { background:rgba(14,165,233,.16); color:#7dd3fc; font-weight:700; }
  .nav-item span:first-child { width:18px; text-align:center; }
  .aside-bottom { margin-top:auto; border-top:1px solid rgba(255,255,255,.08); padding-top:14px;
    display:flex; align-items:center; gap:10px; font-size:12.5px; }
  .avatar { width:32px; height:32px; border-radius:50%; background:linear-gradient(135deg,#38bdf8,#818cf8);
    display:grid; place-items:center; color:#0b1220; font-weight:800; font-size:12px; }
  main { min-width:0; padding:24px 28px 36px; }
  .topbar { display:flex; align-items:center; justify-content:space-between; gap:16px; margin-bottom:24px; }
  .topbar h1 { font-size:22px; letter-spacing:-.03em; }
  .topbar p { color:var(--muted); font-size:13px; }
  .top-actions { display:flex; align-items:center; gap:10px; }
  .search { display:flex; align-items:center; gap:8px; background:var(--panel); border:1px solid var(--line);
    border-radius:10px; padding:9px 12px; font-size:13px; color:var(--muted); min-width:200px; }
  .search input { border:0; outline:0; font:inherit; font-size:13px; width:100%; background:transparent; }
  .primary { background:var(--accent); color:#fff; border:0; border-radius:10px; padding:10px 15px;
    font-size:13px; font-weight:700; cursor:pointer; }
  .kpis { display:grid; grid-template-columns:repeat(4,1fr); gap:14px; margin-bottom:18px; }
  .kpi { background:var(--panel); border:1px solid var(--line); border-radius:14px; padding:17px; }
  .kpi span { font-size:11.5px; text-transform:uppercase; letter-spacing:.09em; color:var(--muted); font-weight:700; }
  .kpi b { display:block; font-size:26px; letter-spacing:-.04em; margin:7px 0 3px; }
  .delta { font-size:12px; font-weight:700; }
  .delta.up { color:var(--good); } .delta.down { color:var(--bad); }
  .panels { display:grid; grid-template-columns:1.65fr 1fr; gap:16px; }
  .card { background:var(--panel); border:1px solid var(--line); border-radius:14px; padding:19px; }
  .card-head { display:flex; justify-content:space-between; align-items:baseline; gap:10px; margin-bottom:16px; }
  .card-head h2 { font-size:15.5px; letter-spacing:-.02em; }
  .card-head span { font-size:12px; color:var(--muted); }
  .chart { display:flex; align-items:flex-end; gap:9px; height:216px; border-bottom:1px solid var(--line);
    padding:0 4px; }
  .bar { flex:1; border-radius:5px 5px 0 0; background:linear-gradient(180deg,#38bdf8,#0ea5e9 70%,#0284c7);
    opacity:.9; animation:grow 1s ease both; position:relative; }
  .bar:hover { opacity:1; }
  @keyframes grow { from { height:0 !important; } }
  .axis { display:flex; justify-content:space-between; font-size:10.5px; color:var(--muted); margin-top:8px; }
  .activity { display:grid; gap:13px; }
  .item { display:flex; gap:10px; }
  .dot { width:8px; height:8px; border-radius:50%; background:var(--accent); margin-top:6px; flex:none; }
  .item p { font-size:13px; }
  .item span { font-size:11.5px; color:var(--muted); }
  .table { width:100%; border-collapse:collapse; font-size:13px; }
  .table th { text-align:left; font-size:10.5px; text-transform:uppercase; letter-spacing:.09em;
    color:var(--muted); padding:0 8px 10px 0; border-bottom:1px solid var(--line); }
  .table td { padding:11px 8px 11px 0; border-bottom:1px solid var(--line); }
  .table tr:last-child td { border-bottom:0; }
  .pill { font-size:11px; font-weight:700; padding:3px 8px; border-radius:999px; background:#dcfce7; color:#15803d; }
  .pill.warn { background:#fef3c7; color:#a16207; }
  .below { margin-top:16px; }
  @media (max-width:1000px) { .kpis { grid-template-columns:1fr 1fr; } .panels { grid-template-columns:1fr; } }
  @media (max-width:760px) {
    .shell { grid-template-columns:1fr; }
    aside { position:static; height:auto; flex-direction:row; align-items:center; flex-wrap:wrap; padding:12px; }
    .brand { padding:0 10px 0 0; } .side-label, .aside-bottom, .nav-item span:last-child { display:none; }
    .nav-item { padding:9px; } main { padding:18px 16px 28px; }
    .search { display:none; } .topbar { margin-bottom:18px; }
  }
</style>
</head>
<body>
<div class="shell">
  <aside>
    <div class="brand"><i>◉</i>{{NAME}}</div>
    <div class="side-label">Workspace</div>
    <a class="nav-item active" href="#"><span>▦</span><span>Overview</span></a>
    <a class="nav-item" href="#"><span>◔</span><span>Analytics</span></a>
    <a class="nav-item" href="#"><span>▤</span><span>Reports</span></a>
    <a class="nav-item" href="#"><span>☰</span><span>Customers</span></a>
    <div class="side-label">Manage</div>
    <a class="nav-item" href="#"><span>⌁</span><span>Integrations</span></a>
    <a class="nav-item" href="#"><span>⚙</span><span>Settings</span></a>
    <div class="aside-bottom"><div class="avatar">NX</div><div><b style="color:#fff">Nadia Xu</b><br>Admin</div></div>
  </aside>
  <main>
    <div class="topbar">
      <div><h1>Overview</h1><p>Here’s what happened in the last 30 days.</p></div>
      <div class="top-actions">
        <label class="search">⌕<input placeholder="Search…" aria-label="Search"></label>
        <button class="primary" id="exportBtn">Export</button>
      </div>
    </div>
    <div class="kpis">
      <div class="kpi"><span>Revenue</span><b>$128.4k</b><div class="delta up">↑ 18.2% vs last month</div></div>
      <div class="kpi"><span>Active users</span><b>24,918</b><div class="delta up">↑ 6.4% vs last month</div></div>
      <div class="kpi"><span>Conversion</span><b>3.82%</b><div class="delta down">↓ 0.3% vs last month</div></div>
      <div class="kpi"><span>Churn</span><b>1.24%</b><div class="delta up">↓ 0.1% better</div></div>
    </div>
    <div class="panels">
      <div class="card">
        <div class="card-head"><h2>Revenue</h2><span>Last 12 weeks</span></div>
        <div class="chart">
          <div class="bar" style="height:38%"></div><div class="bar" style="height:52%"></div>
          <div class="bar" style="height:46%"></div><div class="bar" style="height:64%"></div>
          <div class="bar" style="height:58%"></div><div class="bar" style="height:76%"></div>
          <div class="bar" style="height:69%"></div><div class="bar" style="height:84%"></div>
          <div class="bar" style="height:78%"></div><div class="bar" style="height:92%"></div>
          <div class="bar" style="height:86%"></div><div class="bar" style="height:100%"></div>
        </div>
        <div class="axis"><span>Sep</span><span>Oct</span><span>Nov</span><span>Dec</span></div>
      </div>
      <div class="card">
        <div class="card-head"><h2>Recent activity</h2><span>Live</span></div>
        <div class="activity">
          <div class="item"><i class="dot"></i><div><p>Upgraded to Pro — annual</p><span>2 minutes ago</span></div></div>
          <div class="item"><i class="dot" style="background:#8b5cf6"></i><div><p>New workspace created</p><span>18 minutes ago</span></div></div>
          <div class="item"><i class="dot" style="background:#f59e0b"></i><div><p>Payment retry succeeded</p><span>42 minutes ago</span></div></div>
          <div class="item"><i class="dot" style="background:#22c55e"></i><div><p>Enterprise trial started</p><span>1 hour ago</span></div></div>
          <div class="item"><i class="dot" style="background:#ef4444"></i><div><p>Refund issued — duplicate</p><span>2 hours ago</span></div></div>
        </div>
      </div>
    </div>
    <div class="card below">
      <div class="card-head"><h2>Top customers</h2><span>By revenue</span></div>
      <table class="table">
        <thead><tr><th>Customer</th><th>Plan</th><th>MRR</th><th>Status</th></tr></thead>
        <tbody>
          <tr><td>Northwind Labs</td><td>Enterprise</td><td>$4,200</td><td><span class="pill">Active</span></td></tr>
          <tr><td>Atlas Studio</td><td>Pro</td><td>$1,890</td><td><span class="pill">Active</span></td></tr>
          <tr><td>Fern &amp; Co.</td><td>Pro</td><td>$1,240</td><td><span class="pill warn">Past due</span></td></tr>
          <tr><td>Orbit Notes</td><td>Starter</td><td>$490</td><td><span class="pill">Active</span></td></tr>
        </tbody>
      </table>
    </div>
  </main>
</div>
<script>
  document.getElementById('exportBtn').addEventListener('click', (e) => {
    const rows = [['customer','plan','mrr','status']];
    document.querySelectorAll('.table tbody tr').forEach(tr => {
      rows.push([...tr.children].map(td => td.textContent.trim()));
    });
    const csv = rows.map(r => r.map(v => '"' + v.replaceAll('"','""') + '"').join(',')).join('\n');
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([csv], {type:'text/csv'}));
    a.download = 'customers.csv';
    a.click();
    URL.revokeObjectURL(a.href);
    e.target.textContent = 'Exported ✓';
    setTimeout(() => e.target.textContent = 'Export', 1600);
  });
</script>
</body>
</html>''';

// ── Framework showcase starters ──────────────────────────────────────
// Each is a small but REAL demo of its framework's component/design
// patterns (not empty shells): open it, preview it, then ask AI to
// extend it in the same stack.

