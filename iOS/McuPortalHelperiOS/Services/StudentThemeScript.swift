enum StudentThemeScript {
    static let source = #"""
    (() => {
      const host = (location.hostname || '').toLowerCase();
      if (host === 'moodle.mcu.edu.tw' ||
          !(host === 'mcu.edu.tw' || host.endsWith('.mcu.edu.tw'))) return;
      const doc = document;
      const styleId = 'mcu-helper-modern-theme';
      const clean = value => (value || '').replace(/[\u00a0\u3000\s]+/g, ' ').trim();
      const esc = value => (value || '').replace(/[&<>"']/g, char =>
        ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[char]));
      const safeLink = value => {
        try {
          const url = new URL(value, location.href);
          return url.protocol === 'https:' ? url.href : '#';
        } catch (_) { return '#'; }
      };

      const path = (location.pathname || '').toLowerCase();
      const isHomePage = path.endsWith('/default.asp') || !!doc.querySelector('table#___01');
      const isAttendancePage = path.includes('/att_abs/');
      if ((isHomePage || isAttendancePage) && !doc.querySelector('meta[name="viewport"]')) {
        const meta = doc.createElement('meta');
        meta.name = 'viewport';
        meta.content = 'width=device-width, initial-scale=1.0, maximum-scale=3.0, viewport-fit=cover';
        (doc.head || doc.documentElement).appendChild(meta);
      }

      if (!doc.getElementById(styleId)) {
        const style = doc.createElement('style');
        style.id = styleId;
        style.textContent = `
          :root {
            color-scheme: light !important;
            --m3-bg:#f2f4f3; --m3-surface:#fff; --m3-surface-alt:#f6f9f8;
            --m3-hover:#e8f4f0; --m3-border:#e2e8e6; --m3-border-strong:#c9d6d2;
            --m3-text:#162220; --m3-muted:#546763; --m3-accent:#157f63;
            --m3-accent-hover:#0f634d; --m3-accent-soft:#e4f4ee;
            --m3-hero:linear-gradient(135deg,#157f63 0%,#0f634d 58%,#174c5b 100%);
            --m3-shadow:0 3px 14px rgba(15,38,34,.06);
            font-family:-apple-system,BlinkMacSystemFont,"SF Pro Text","Helvetica Neue",sans-serif!important;
          }
          * { box-sizing:border-box; -webkit-tap-highlight-color:transparent; }
          html,body { background:var(--m3-bg)!important; background-image:none!important;
            color:var(--m3-text)!important; font-family:-apple-system,BlinkMacSystemFont,
            "SF Pro Text","Helvetica Neue",sans-serif!important; font-size:15px!important; line-height:1.55!important;
            margin:0!important; padding:14px 14px 36px!important; color-scheme:light!important;
            -webkit-text-size-adjust:100%!important; }
          body,table,td,th,div,span,p,a,font,input,select,textarea,button {
            font-family:-apple-system,BlinkMacSystemFont,"SF Pro Text","Helvetica Neue",sans-serif!important; }
          a { color:var(--m3-accent); text-decoration:none; transition:color .15s,background .15s; }
          a:hover,a:active { color:var(--m3-accent-hover); }
          img[src*="spacer" i],.mcu-orig-hidden,.mcu-helper-hidden-img { display:none!important; }
          .mcu-m3-home-active > table#___01 { display:none!important; }
          #mcu-m3-portal { max-width:680px; width:100%; margin:0 auto; display:flex; flex-direction:column; gap:14px; }
          .m3-hero { position:relative; overflow:hidden; display:flex; flex-direction:column; align-items:stretch;
            gap:14px; padding:22px 20px; border-radius:20px;
            color:white; background:var(--m3-hero); box-shadow:0 8px 24px rgba(21,127,99,.22); }
          .m3-hero:after { content:""; position:absolute; top:-60px; right:-40px; width:220px;
            height:220px; border-radius:50%; pointer-events:none;
            background:radial-gradient(circle,rgba(255,255,255,.16),transparent 70%); }
          .m3-hero-chip { display:inline-block; margin-bottom:8px; padding:4px 11px;
            border-radius:999px; background:rgba(255,255,255,.18); color:rgba(255,255,255,.95);
            font-size:11px; font-weight:700; letter-spacing:1px; }
          .m3-hero h1 { margin:0; color:white!important; font-size:26px!important;
            line-height:1.25; font-weight:750; }
          .m3-hero p { margin:6px 0 0; color:rgba(255,255,255,.85)!important; font-size:14px!important; }
          .m3-login-card { width:100%; padding:16px; border:1px solid rgba(255,255,255,.24);
            border-radius:16px; background:rgba(255,255,255,.14); }
          .m3-login-card form { display:grid; gap:10px; }
          .m3-login-card input[type="text"],.m3-login-card input[type="password"] {
            box-sizing:border-box; width:100%; min-height:46px; padding:10px 14px; font-size:16px!important;
            border:1px solid rgba(255,255,255,.35); border-radius:12px;
            background:white!important; color:#162220!important; }
          .m3-login-submit { display:flex!important; justify-content:center; align-items:center;
            min-height:46px; padding:10px 16px; border:0!important; border-radius:12px; font-size:16px!important;
            background:white!important; color:#0f634d!important; font-weight:700; cursor:pointer; }
          .m3-nav { display:flex; flex-wrap:wrap; gap:8px; padding:12px;
            border:1px solid var(--m3-border); border-radius:18px; background:var(--m3-surface);
            box-shadow:var(--m3-shadow); }
          .m3-nav-group { position:relative; flex:1 1 calc(50% - 8px); min-width:130px; }
          .m3-nav-trigger,.m3-nav-link { width:100%; display:inline-flex; align-items:center; justify-content:space-between;
            gap:6px; min-height:42px; padding:9px 13px; border:1px solid var(--m3-border); border-radius:12px;
            background:var(--m3-surface-alt); color:var(--m3-text); font-size:15px!important; font-weight:650; cursor:pointer; }
          .m3-nav-group.is-open .m3-nav-trigger { background:var(--m3-accent-soft); border-color:var(--m3-accent); color:var(--m3-accent); }
          .m3-nav-menu { display:none; margin-top:6px; padding:6px;
            border:1px solid var(--m3-border); border-radius:12px; background:#fff;
            box-shadow:0 8px 22px rgba(15,38,34,.1); }
          .m3-nav-group.is-open { flex-basis:100%; }
          .m3-nav-group.is-open .m3-nav-menu { display:grid; gap:4px; }
          .m3-nav-menu a { padding:11px 12px; border-radius:10px; color:var(--m3-text); font-size:15px!important; }
          .m3-nav-menu a:active,.m3-nav-menu a:hover { background:var(--m3-hover); color:var(--m3-accent); }
          .m3-bento-grid { display:flex; flex-direction:column; gap:14px; }
          .m3-col-main,.m3-col-side { display:flex; flex-direction:column; gap:14px; }
          .m3-card { width:100%; min-width:0; overflow:hidden; padding:18px 16px; border:1px solid var(--m3-border);
            border-radius:18px; background:var(--m3-surface); box-shadow:var(--m3-shadow); }
          .m3-card-subtle { background:var(--m3-surface-alt); }
          .m3-card-hdr { display:flex; align-items:center; gap:9px; margin-bottom:13px; }
          .m3-card-hdr h2 { flex:1; margin:0; color:var(--m3-text)!important; font-size:18px!important; font-weight:700; }
          .m3-card-icon { font-size:20px; }
          .m3-pill { padding:4px 11px; border-radius:999px; background:var(--m3-accent-soft);
            color:var(--m3-accent); font-size:13px!important; font-weight:700; }
          .m3-notice-list,.m3-course-list,.m3-myinfo-grid { display:flex; flex-direction:column; gap:9px; }
          .m3-notice-link,.m3-course-row,.m3-myinfo-item { display:flex; align-items:center; gap:10px;
            min-width:0; min-height:46px; padding:12px 13px; border-radius:12px; background:var(--m3-surface-alt);
            color:var(--m3-text); font-size:15.5px!important; line-height:1.45; }
          .m3-notice-link:active,.m3-course-row:active,.m3-myinfo-item:active { background:var(--m3-hover); }
          .m3-notice-link span:last-child { min-width:0; flex:1; word-break:break-word; }
          .m3-course-name { min-width:0; flex:1; font-weight:650; font-size:16px!important; }
          .m3-course-row { border:1px solid transparent; }
          .m3-class-tag { min-width:60px; color:var(--m3-muted); font-size:13px!important; font-weight:700; }
          .m3-course-emoji { font-size:18px; }
          .m3-legend-bar { margin-top:12px; color:var(--m3-muted); font-size:13px!important; }
          .m3-service-grid { display:grid; grid-template-columns:repeat(2,minmax(0,1fr)); gap:10px; }
          .m3-tile { display:flex; align-items:center; gap:10px; min-height:52px;
            padding:12px 13px; border:1px solid var(--m3-border); border-radius:14px;
            background:var(--m3-surface-alt); color:var(--m3-text); font-size:15px!important; font-weight:650; }
          .m3-tile:active { border-color:var(--m3-accent); background:var(--m3-hover); }
          .m3-tile-icon { font-size:20px; }
          .m3-chips-wrap { display:flex; flex-wrap:wrap; gap:9px; }
          .m3-chip-link { padding:10px 14px; border:1px solid var(--m3-border);
            border-radius:999px; background:var(--m3-surface-alt); font-size:14.5px!important; font-weight:600; }
          .mcu-att-m3 { background:#f2f4f3!important; }
          .mcu-att-hidden-banner { display:none!important; }
          body.mcu-att-m3 { padding:12px 12px 32px!important; font-size:15.5px!important; }
          body.mcu-att-m3 > table, body.mcu-att-m3 > form > table, body.mcu-att-m3 > div > table {
            display:block!important; width:100%!important; max-width:100%!important; }
          body.mcu-att-m3 > table > tbody, body.mcu-att-m3 > table > tbody > tr, body.mcu-att-m3 > table > tbody > tr > td,
          body.mcu-att-m3 > form > table > tbody, body.mcu-att-m3 > form > table > tbody > tr, body.mcu-att-m3 > form > table > tbody > tr > td {
            display:block!important; width:100%!important; max-width:100%!important; }
          .mcu-att-m3 table { border-color:var(--m3-border)!important; }
          .mcu-att-m3 td,.mcu-att-m3 th { color:var(--m3-text)!important;
            border-color:var(--m3-border)!important; }
          .mcu-att-m3 table[width="130"] { display:block!important; width:100%!important; max-width:100%!important;
            margin:0 0 12px 0!important; padding:8px!important; background:white!important;
            border:1px solid var(--m3-border)!important; border-radius:16px!important; }
          .mcu-att-m3 table[width="130"] > tbody { display:grid!important; grid-template-columns:repeat(2,minmax(0,1fr)); gap:6px; }
          .mcu-att-m3 table[width="130"] > tbody > tr:first-child,
          .mcu-att-m3 table[width="130"] > tbody > tr:nth-child(2) { grid-column:1 / -1; }
          .mcu-att-m3 table[width="130"] > tbody > tr,
          .mcu-att-m3 table[width="130"] > tbody > tr > td { display:block!important; width:100%!important; padding:0!important; border:0!important; }
          .mcu-att-m3 table[width="620"],.mcu-att-m3 table[width="400"] {
            display:block!important; width:100%!important; max-width:100%!important;
            overflow-x:auto!important; -webkit-overflow-scrolling:touch!important;
            padding:12px!important; background:white!important;
            border:1px solid var(--m3-border)!important; border-radius:16px!important; }
          .mcu-att-m3 table[width="620"] table, .mcu-att-m3 table[width="400"] table {
            width:auto!important; min-width:100%; border-collapse:collapse!important; }
          .mcu-att-m3 table[width="620"] td, .mcu-att-m3 table[width="620"] th {
            padding:8px 9px!important; font-size:14px!important; white-space:nowrap; }
          .m3-att-brand { padding:8px 6px 4px; color:#0f5e56; font-weight:750; }
          .m3-att-brand-title { font-size:16px!important; }
          .m3-att-brand-sub { margin-top:2px; color:var(--m3-muted); font-size:11px; }
          a.m3-att-nav-btn { display:block; margin:0; padding:10px 10px;
            border-radius:11px; background:var(--m3-surface-alt); color:var(--m3-text)!important;
            font-size:14px!important; font-weight:650; }
          a.m3-att-nav-btn:hover,a.m3-att-nav-btn.is-active { background:var(--m3-accent-soft); color:var(--m3-accent)!important; }
          .m3-att-nav-label { display:flex; align-items:center; gap:7px; }
          .m3-att-nav-ico { width:20px; text-align:center; }
          .m3-att-content-hdr { margin:0 0 12px; padding:14px 16px;
            border-radius:14px; background:#e9f4f1; }
          .m3-att-content-hdr h2 { margin:0; color:#0f5e56!important; font-size:19px!important; }
          .m3-att-content-hdr p { margin:4px 0 0; color:var(--m3-muted)!important; font-size:13px!important; }
          .m3-att-bento-grid { display:grid; grid-template-columns:1fr; gap:10px; padding:4px 0; }
          .m3-att-bento-card { display:block; min-height:72px; padding:15px 16px;
            border:1px solid var(--m3-border); border-radius:14px; background:var(--m3-surface-alt);
            color:var(--m3-text)!important; }
          .m3-att-bento-card:active { background:var(--m3-hover); }
          .m3-att-bento-card strong { display:block; margin-bottom:4px; font-size:16px!important; }
          .m3-att-bento-card small { color:var(--m3-muted); font-size:13.5px!important; }
          .m3-att-user-identity { display:inline-block; padding:6px 12px!important;
            border-radius:999px!important; background:#e0f2fe!important;
            color:#0369a1!important; font-weight:750!important; }
          .m3-att-user-cell { padding:6px 12px!important; border-radius:999px!important;
            background:#e0f2fe!important; color:#0369a1!important; font-weight:750!important; }
          body.mcu-m3-grades table,body.mcu-m3-schedule table {
            border-collapse:separate!important; border-spacing:0!important; overflow:hidden;
            border:1px solid var(--m3-border)!important; border-radius:13px;
            background:white!important; }
          body.mcu-m3-grades th,body.mcu-m3-schedule th { background:#edf5f3!important;
            color:#0f5e56!important; font-weight:700!important; }
          body.mcu-m3-grades td,body.mcu-m3-grades th,body.mcu-m3-schedule td,body.mcu-m3-schedule th {
            padding:8px 10px!important; border-color:var(--m3-border)!important; }
          body.mcu-m3-grades tr:nth-child(even),body.mcu-m3-schedule tr:nth-child(even) {
            background:#f8faf9!important; }
          body.mcu-m3-grades input,body.mcu-m3-grades select,body.mcu-m3-schedule input,
          body.mcu-m3-schedule select,.mcu-att-m3 input,.mcu-att-m3 select,.mcu-att-m3 textarea {
            min-height:34px; padding:5px 9px; border:1px solid var(--m3-border-strong)!important;
            border-radius:8px!important; background:white!important; color:var(--m3-text)!important; }
          @media(max-width:850px) {
            .m3-bento-grid { grid-template-columns:1fr; }
            .m3-hero { align-items:flex-start; flex-direction:column; }
            .m3-login-card { width:100%; box-sizing:border-box; }
          }
        `;
        (doc.head || doc.documentElement).appendChild(style);
      }

      function extractMenus(root) {
        return Array.from(root.querySelectorAll('#Stm0p0iTRR > td.st_tdcss'))
          .map((cell, index) => {
            const title = clean(cell.textContent);
            const popup = root.getElementById(`Stm0p${index + 1}i`);
            const links = Array.from(popup?.querySelectorAll('a[href]') || [])
              .map(link => ({text:clean(link.textContent), href:safeLink(link.getAttribute('href'))}))
              .filter(link => link.text && link.href !== '#');
            return {title, links};
          }).filter(item => item.title);
      }

      function buildHome(root) {
        const outer = root.querySelector('table#___01');
        if (!outer || root.getElementById('mcu-m3-portal')) return;
        root.body?.classList.add('mcu-m3-home-active');
        const logout = outer.querySelector('a[href*="Default_LogOut.asp" i]');
        const loginCell = outer.querySelector('td[background*="login_bg" i]');
        const greetingLines = (loginCell?.textContent || '').split(/\r?\n/).map(clean).filter(Boolean);
        const greeting = logout
          ? (greetingLines.find(line => line.includes('您好') || line.includes('同學')) || '歡迎回來')
          : '請登入學生資訊系統';
        const courses = Array.from(outer.querySelectorAll('table[width="184"] table[width="160"] tr'))
          .map(row => {
            const cells = row.querySelectorAll('td');
            if (cells.length < 3) return null;
            const code = clean(cells[0].querySelector('a')?.textContent || cells[0].textContent);
            const nameLink = cells[1].querySelector('a');
            const name = clean(nameLink?.textContent || cells[1].textContent);
            if (!code || !name) return null;
            const source = (cells[2].querySelector('img[src*="cour_att_" i]')?.getAttribute('src') || '').toLowerCase();
            const status = source.includes('_3_') ? '🔴' : (source.includes('_2_') ? '🟡' : '🟢');
            const tip = source.includes('_3_') ? '缺課達 1/3 以上' : (source.includes('_2_') ? '缺課達 1/4 以上' : '缺課低於 1/4');
            return {code,name,href:safeLink(nameLink?.href || cells[0].querySelector('a')?.href || '#'),status,tip};
          }).filter(Boolean);
        const menus = extractMenus(root);
        const noticeGroups = Array.from(outer.querySelectorAll('fieldset')).map(fieldset => {
          const title = clean(fieldset.querySelector('legend')?.textContent || '系統訊息');
          const links = Array.from(fieldset.querySelectorAll('a[href]'))
            .map(link => ({text:clean(link.textContent),href:safeLink(link.href)}))
            .filter(link => link.text && link.href !== '#');
          const text = links.length ? '' : clean(fieldset.textContent).replace(title,'').trim();
          return {title,links,text};
        });
        const left = outer.querySelector('table[width="184"]');
        const linkTitle = left?.querySelector('img[src*="link_title" i]');
        const quickRow = linkTitle?.closest('tr')?.nextElementSibling;
        const quickLinks = Array.from(quickRow?.querySelectorAll('a[href]') || [])
          .map(link => ({text:clean(link.textContent),href:safeLink(link.href)}))
          .filter(link => link.text && link.href !== '#');
        const services = Array.from(outer.querySelectorAll('a[href]'))
          .filter(link => link.querySelector('img[src*="icon1_" i]'))
          .map(link => ({
            text:clean(link.textContent || link.querySelector('img')?.alt),
            href:safeLink(link.href),
            icon:link.querySelector('img')?.alt || '🏛️'
          })).filter(item => item.text && item.href !== '#');
        const navHtml = menus.map(menu => `
          <div class="m3-nav-group">
            <button type="button" class="m3-nav-trigger">${esc(menu.title)} <span>⌄</span></button>
            <div class="m3-nav-menu">${menu.links.map(link =>
              `<a href="${esc(link.href)}" target="_self">${esc(link.text)}</a>`).join('')}</div>
          </div>`).join('');
        const shell = root.createElement('main');
        shell.id = 'mcu-m3-portal';
        const announcementHtml = noticeGroups.map(group => `
          <section class="m3-card">
            <div class="m3-card-hdr"><span class="m3-card-icon">🔔</span><h2>${esc(group.title)}</h2></div>
            ${group.links.length
              ? `<div class="m3-notice-list">${group.links.map(link =>
                `<a class="m3-notice-link" href="${esc(link.href)}" target="_self"><span>›</span><span>${esc(link.text)}</span></a>`).join('')}</div>`
              : `<p>${esc(group.text)}</p>`}
          </section>`).join('');
        const courseHtml = courses.length ? `
          <section class="m3-card">
            <div class="m3-card-hdr"><span class="m3-card-icon">📚</span><h2>本學期課程列表</h2>
              <span class="m3-pill">${courses.length} 門課</span></div>
            <div class="m3-course-list">${courses.map(course => `
              <a class="m3-course-row" href="${esc(course.href)}" target="_self" title="${esc(course.tip)}">
                <span class="m3-class-tag">${esc(course.code)}</span>
                <span class="m3-course-name">${esc(course.name)}</span><span class="m3-course-emoji">${course.status}</span>
              </a>`).join('')}</div>
            <div class="m3-legend-bar">🟢 缺課低於 1/4・🟡 達 1/4・🔴 達 1/3</div>
          </section>` : '';
        const serviceHtml = services.length ? `
          <section class="m3-card"><div class="m3-card-hdr"><span class="m3-card-icon">🏛️</span><h2>校園服務</h2></div>
            <div class="m3-service-grid">${services.map(item => `
              <a class="m3-tile" href="${esc(item.href)}" target="_self">
                <span class="m3-tile-icon">${esc(item.icon)}</span><span>${esc(item.text)}</span>
              </a>`).join('')}</div></section>` : '';
        shell.innerHTML = `
          <header class="m3-hero">
            <div><span class="m3-hero-chip">MCU CAMPUS PORTAL</span><h1>${esc(greeting)}</h1>
              <p>學生資訊、課程與校園服務，一處掌握。</p></div>
            ${!logout ? '<div class="m3-login-card" id="mcu-m3-login-slot"></div>' : ''}
          </header>
          <nav class="m3-nav">${navHtml}</nav>
          <div class="m3-bento-grid">
            <div class="m3-col-main">
              ${announcementHtml}
              ${serviceHtml}
              ${quickLinks.length ? `<section class="m3-card"><div class="m3-card-hdr"><span class="m3-card-icon">🔗</span><h2>快速連結</h2></div>
                <div class="m3-chips-wrap">${quickLinks.map(link =>
                  `<a class="m3-chip-link" href="${esc(link.href)}" target="_self">${esc(link.text)}</a>`).join('')}</div></section>` : ''}
            </div>
            <aside class="m3-col-side">${courseHtml}</aside>
          </div>`;
        outer.classList.add('mcu-orig-hidden');
        outer.insertAdjacentElement('beforebegin', shell);
        if (!logout) {
          const form = outer.querySelector('form[name="f"]');
          const slot = shell.querySelector('#mcu-m3-login-slot');
          if (form && slot) {
            slot.appendChild(form);
            const user = form.querySelector('#id1,input[name="t_tea_no"]');
            const password = form.querySelector('#id2,input[name="t_tea_pass"]');
            if (user) user.setAttribute('placeholder','學號 Student ID');
            if (password) password.setAttribute('placeholder','密碼 Password');
            form.querySelectorAll('img[src*="id_b" i],img[src*="pswd_b" i]').forEach(image => image.classList.add('mcu-helper-hidden-img'));
            const submit = form.querySelector('a[onclick*="gosubmit"]');
            if (submit) {
              submit.classList.add('m3-login-submit');
              submit.querySelectorAll('img').forEach(image => image.classList.add('mcu-helper-hidden-img'));
              if (!submit.querySelector('.m3-login-txt')) {
                const label = root.createElement('span');
                label.className = 'm3-login-txt';
                label.textContent = '登入學生系統';
                submit.appendChild(label);
              }
            }
          }
        }
        shell.querySelectorAll('.m3-nav-trigger').forEach(button => button.addEventListener('click', event => {
          event.stopPropagation();
          const group = button.closest('.m3-nav-group');
          const opening = !group.classList.contains('is-open');
          shell.querySelectorAll('.m3-nav-group.is-open').forEach(item => item.classList.remove('is-open'));
          if (opening) group.classList.add('is-open');
        }));
        if (!root.documentElement.dataset.mcuMenuHandler) {
          root.documentElement.dataset.mcuMenuHandler = '1';
          root.addEventListener('click', () => shell.querySelectorAll('.m3-nav-group.is-open')
            .forEach(item => item.classList.remove('is-open')));
        }
      }

      function transformAttendance(root) {
        const path = (root.location?.pathname || '').toLowerCase();
        if (!path.includes('/att_abs/')) return;
        root.body?.classList.add('mcu-att-m3');
        const currentFile = path.split('/').pop() || '';
        const buttons = [
          ['button2.jpg','📝','考試請假'],['button4.jpg','📅','預先請假'],
          ['button1.jpg','📄','一般假請假'],['buttonwk1.jpg','📊','週累計查詢'],
          ['buttonwk2.jpg','📑','週明細查詢'],['buttonwk3.jpg','🔍','單科請假查詢'],
          ['button5.jpg','✅','點名資料輸入'],['button66.jpg','ℹ️','注意事項']
        ];
        const banner = root.querySelector('img[src*="top.jpg" i]')?.closest('tr');
        banner?.classList.add('mcu-att-hidden-banner');
        const sidebar = root.querySelector('td[width="130"]');
        const innerTable = sidebar?.querySelector('table');
        if (innerTable && !sidebar.querySelector('.m3-att-brand')) {
          const brand = root.createElement('div');
          brand.className = 'm3-att-brand';
          brand.innerHTML = '<div class="m3-att-brand-title">📋 點名考勤系統</div><div class="m3-att-brand-sub">Attendance &amp; Leave</div>';
          innerTable.insertAdjacentElement('beforebegin',brand);
        }
        let activeTitle = '點名考勤與請假系統';
        root.querySelectorAll('a img').forEach(image => {
          if (image.dataset.mcuReplaced) return;
          const src = (image.getAttribute('src') || '').toLowerCase();
          const match = buttons.find(item => src.includes(item[0]));
          if (!match) return;
          image.dataset.mcuReplaced = '1';
          image.classList.add('mcu-helper-hidden-img');
          const anchor = image.closest('a');
          if (!anchor) return;
          anchor.classList.add('m3-att-nav-btn');
          if ((anchor.getAttribute('href') || '').toLowerCase().includes(currentFile)) {
            anchor.classList.add('is-active');
            activeTitle = `${match[1]} ${match[2]}`;
          }
          const label = root.createElement('span');
          label.className = 'm3-att-nav-label';
          label.innerHTML = `<span class="m3-att-nav-ico">${match[1]}</span><span>${match[2]}</span>`;
          image.insertAdjacentElement('afterend',label);
        });
        const rightTable = root.querySelector('table[width="620"]');
        if (rightTable && !rightTable.querySelector('.m3-att-content-hdr')) {
          const header = root.createElement('div');
          header.className = 'm3-att-content-hdr';
          header.innerHTML = `<h2>${esc(activeTitle)}</h2><p>選擇下方項目或使用左側選單切換功能</p>`;
          rightTable.insertAdjacentElement('beforebegin',header);
        }
        const center = root.querySelector('table[width="400"]');
        if (currentFile === 'abs_w1.asp' && center && !center.dataset.mcuBento) {
          center.dataset.mcuBento = '1';
          const cards = Array.from(center.querySelectorAll('a[href]')).map((anchor,index) => {
            const title = clean(anchor.innerText || anchor.textContent ||
              anchor.querySelector('img')?.alt || anchor.querySelector('input')?.value);
            if (!title) return '';
            const descriptions = [
              '課表衝堂專用請假申請','查看已截止或歷史請假紀錄',
              '事假、病假與一般缺課請假','每學期心理調適與休息請假'
            ];
            return `<a class="m3-att-bento-card" href="${esc(safeLink(anchor.href))}" target="_self">
              <strong>${esc(title)}</strong><small>${descriptions[index] || '開啟請假項目'}</small></a>`;
          }).filter(Boolean);
          if (cards.length) {
            const grid = root.createElement('div');
            grid.className = 'm3-att-bento-grid';
            grid.innerHTML = cards.join('');
            center.insertAdjacentElement('afterend',grid);
            center.classList.add('mcu-orig-hidden');
          }
        }
        if (!root.documentElement.dataset.mcuIdentityStyled) {
          const identity = Array.from(root.querySelectorAll('span,strong,b,font,a,td'))
            .filter(element => element.children.length <= 3)
            .sort((left, right) => left.children.length - right.children.length)
            .find(element => {
            const text = clean(element.textContent);
              return text.length <= 90 && /\d{8}/.test(text) && /同學|YANG|學生/.test(text);
            });
          if (identity) {
            identity.classList.add(identity.tagName === 'TD' ? 'm3-att-user-cell' : 'm3-att-user-identity');
            root.documentElement.dataset.mcuIdentityStyled = '1';
          }
        }
      }

      function apply(root) {
        if (!root.body) return;
        const path = (root.location?.pathname || '').toLowerCase();
        if (path.endsWith('/default.asp') || path.endsWith('/default.htm')) buildHome(root);
        transformAttendance(root);
        if (path.includes('mcu221') || path.includes('grade')) root.body.classList.add('mcu-m3-grades');
        if (path.includes('sel2_courseschedule') || path.includes('sel-5-2')) root.body.classList.add('mcu-m3-schedule');
      }

      const scheduleApply = () => {
        try { apply(doc); } catch (_) { /* Preserve portal function if a legacy node is malformed. */ }
      };
      if (doc.readyState === 'loading') doc.addEventListener('DOMContentLoaded',scheduleApply,{once:true});
      else scheduleApply();
      let queued = false;
      new MutationObserver(() => {
        if (queued) return;
        queued = true;
        requestAnimationFrame(() => { queued = false; scheduleApply(); });
      }).observe(doc.documentElement,{childList:true,subtree:true});
    })();
    """#
}
