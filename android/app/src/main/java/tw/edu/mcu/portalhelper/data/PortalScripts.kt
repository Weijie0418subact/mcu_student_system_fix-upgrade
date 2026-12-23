package tw.edu.mcu.portalhelper.data

import org.json.JSONObject

object PortalScripts {
    fun buildStudentLoginScript(
        username: String,
        password: String,
        autoFill: Boolean,
        autoLogin: Boolean,
        didSubmit: Boolean
    ): String {
        val u = JSONObject.quote(username)
        val p = JSONObject.quote(password)
        return """
        (() => {
          const text = (document.body?.innerText || '').slice(0, 2500);
          const err = text.match(/帳號錯誤|密碼錯誤|密碼有誤|帳號有誤|查無此帳號|驗證失敗|登入失敗/);
          if (err) return JSON.stringify({status: 'invalidCredentials', message: err[0]});
          if (document.querySelector('a[href*="Default_LogOut.asp" i]')) return JSON.stringify({status: 'loggedIn'});
          if (!$autoFill) return JSON.stringify({status: 'autoFillDisabled'});
          const form = document.querySelector('form[name="f"]');
          const user = document.getElementById('id1') || document.querySelector('input[name="t_tea_no"]');
          const pass = document.getElementById('id2') || document.querySelector('input[name="t_tea_pass"]');
          if (!form || !user || !pass) return JSON.stringify({status: 'notLoginPage'});
          if ($didSubmit) return JSON.stringify({status: 'pending'});
          if (!$u || !$p) return JSON.stringify({status: 'missingCredentials'});
          user.value = $u;
          pass.value = $p;
          user.dispatchEvent(new Event('input', {bubbles: true}));
          pass.dispatchEvent(new Event('input', {bubbles: true}));
          if ($autoLogin) {
            setTimeout(() => {
              if (typeof window.gosubmit === 'function') window.gosubmit();
              else form.submit();
            }, 150);
            return JSON.stringify({status: 'submitted'});
          }
          return JSON.stringify({status: 'filled'});
        })()
        """.trimIndent()
    }

    fun buildMoodleLoginScript(
        username: String,
        password: String,
        autoFill: Boolean,
        autoFillPassword: Boolean,
        autoLogin: Boolean,
        didSubmit: Boolean
    ): String {
        val u = JSONObject.quote(username)
        val p = JSONObject.quote(password)
        return """
        (() => {
          const errEl = document.querySelector('.loginerrors .alert-danger, .loginerrors, #loginerrormessage');
          if (errEl && errEl.textContent && errEl.textContent.trim().length > 0) {
            return JSON.stringify({status: 'invalidCredentials', message: errEl.textContent.trim().slice(0, 120)});
          }
          const queryFields = () => {
            let userInput = document.querySelector('form#login input#username, form#login input[name="username"]');
            let passInput = document.querySelector('form#login input#password, form#login input[name="password"]');
            let submitBtn = document.querySelector('form#login button#loginbtn, form#login button[type="submit"]');
            if (!userInput || !passInput) {
              userInput = document.querySelector('form.navbar-form input#inputName, input#inputName[name="username"]');
              passInput = document.querySelector('form.navbar-form input#inputPassword, input#inputPassword[name="password"]');
              submitBtn = document.querySelector('form.navbar-form button#submit, form.navbar-form button[type="submit"]');
            }
            return {userInput, passInput, submitBtn};
          };
          const initial = queryFields();
          if (!initial.userInput || !initial.passInput) {
            const loggedIn = document.querySelector('.usermenu .userbutton, a[href*="logout.php"], .usermenu');
            return JSON.stringify({status: loggedIn ? 'loggedIn' : 'notLoginPage'});
          }
          if (!$autoFill) return JSON.stringify({status: 'autoFillDisabled'});
          if ($didSubmit) return JSON.stringify({status: 'pending'});
          const userValue = $u;
          const passValue = $p;
          const shouldFillPass = $autoFillPassword && !!passValue;
          const shouldSubmit = $autoLogin && shouldFillPass;
          if (!userValue) return JSON.stringify({status: 'missingCredentials'});
          const nativeSetter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value')?.set;
          const setVal = (el, val) => {
            if (!el) return;
            if (nativeSetter) nativeSetter.call(el, val);
            else el.value = val;
            el.dispatchEvent(new Event('input', {bubbles: true}));
            el.dispatchEvent(new Event('change', {bubbles: true}));
          };
          let userEditedPass = false;
          const fillAll = () => {
            const {userInput, passInput} = queryFields();
            if (userInput && userInput.value !== userValue) setVal(userInput, userValue);
            if (shouldFillPass && passInput && !userEditedPass && passInput.value !== passValue) {
              setVal(passInput, passValue);
              passInput.addEventListener('keydown', () => { userEditedPass = true; }, {once: true});
            }
            return queryFields();
          };
          fillAll();
          const form = initial.userInput.form || document.querySelector('form#login');
          if (shouldFillPass && form && typeof MutationObserver !== 'undefined') {
            const observer = new MutationObserver(() => fillAll());
            observer.observe(form, {childList: true, subtree: true});
            setTimeout(() => observer.disconnect(), 4000);
          }
          if (shouldFillPass) {
            [180, 450, 900, 1500].forEach(ms => setTimeout(() => fillAll(), ms));
          }
          if (shouldSubmit) {
            let submitted = false;
            const trySubmit = (attempt) => {
              if (submitted) return;
              const {userInput, passInput, submitBtn} = fillAll();
              const toggleReady = !!document.querySelector('.toggle-sensitive-btn');
              if (!toggleReady && attempt < 6) { setTimeout(() => trySubmit(attempt + 1), 150); return; }
              if ((!passInput || !passInput.value) && attempt < 10) { setTimeout(() => trySubmit(attempt + 1), 150); return; }
              submitted = true;
              if (submitBtn) submitBtn.click();
              else if (userInput && userInput.form) userInput.form.submit();
            };
            setTimeout(() => trySubmit(0), 220);
            return JSON.stringify({status: 'submitted'});
          }
          return JSON.stringify({status: shouldFillPass ? 'filled' : 'usernameFilled'});
        })()
        """.trimIndent()
    }

    const val MOBILE_STUDENT_THEME_SCRIPT = """
    (() => {
      const host = (location.hostname || '').toLowerCase();
      if (host === 'moodle.mcu.edu.tw' || !(host === 'mcu.edu.tw' || host.endsWith('.mcu.edu.tw'))) return;
      const doc = document;
      if (!doc.querySelector('meta[name="viewport"]')) {
        const meta = doc.createElement('meta');
        meta.name = 'viewport';
        meta.content = 'width=device-width, initial-scale=1.0, maximum-scale=3.0, viewport-fit=cover';
        (doc.head || doc.documentElement).appendChild(meta);
      }
      if (!doc.getElementById('mcu-android-mobile-theme')) {
        const style = doc.createElement('style');
        style.id = 'mcu-android-mobile-theme';
        style.textContent = `
          :root { color-scheme: light !important; --m3-bg:#f2f4f3; --m3-surface:#fff; --m3-surface-alt:#f6f9f8;
            --m3-border:#e2e8e6; --m3-text:#162220; --m3-muted:#546763; --m3-accent:#157f63; --m3-accent-soft:#e4f4ee; }
          * { box-sizing:border-box; }
          html,body { background:var(--m3-bg)!important; color:var(--m3-text)!important; font-size:16px!important;
            margin:0!important; padding:12px 12px 28px!important; font-family:system-ui,-apple-system,sans-serif!important; }
          .mcu-m3-home-active > table#___01 { display:none!important; }
          #mcu-m3-portal { display:flex; flex-direction:column; gap:14px; max-width:680px; margin:0 auto; }
          .m3-hero { background:linear-gradient(135deg,#157f63 0%,#0f634d 58%,#174c5b 100%); color:#fff;
            border-radius:20px; padding:20px; box-shadow:0 8px 24px rgba(21,127,99,.22); }
          .m3-hero h1 { margin:6px 0 0; font-size:25px!important; color:#fff!important; }
          .m3-hero p { margin:6px 0 0; font-size:14px!important; color:rgba(255,255,255,.85)!important; }
          .m3-card { background:#fff; border:1px solid var(--m3-border); border-radius:18px; padding:16px; }
          .m3-card h2 { margin:0 0 12px; font-size:18px!important; }
          .m3-list { display:flex; flex-direction:column; gap:9px; }
          .m3-row { display:flex; align-items:center; gap:10px; min-height:46px; padding:11px 13px; border-radius:12px;
            background:var(--m3-surface-alt); color:var(--m3-text); text-decoration:none; font-size:15.5px!important; }
          .m3-nav { display:flex; flex-wrap:wrap; gap:8px; }
          .m3-nav-group { flex:1 1 calc(50% - 8px); }
          .m3-nav-group.is-open { flex-basis:100%; }
          .m3-nav-btn { width:100%; min-height:42px; padding:9px 12px; border:1px solid var(--m3-border); border-radius:12px;
            background:var(--m3-surface-alt); font-size:15px!important; font-weight:600; display:flex; justify-content:space-between; }
          .m3-nav-menu { display:none; margin-top:6px; padding:6px; border:1px solid var(--m3-border); border-radius:12px; background:#fff; }
          .m3-nav-group.is-open .m3-nav-menu { display:grid; gap:4px; }
          .m3-nav-menu a { padding:10px 12px; border-radius:10px; color:var(--m3-text); text-decoration:none; font-size:15px!important; }
        `;
        (doc.head || doc.documentElement).appendChild(style);
      }
      const outer = doc.querySelector('table#___01');
      if (!outer || doc.getElementById('mcu-m3-portal')) return;
      const clean = v => (v || '').replace(/[\u00a0\u3000\s]+/g, ' ').trim();
      const esc = v => (v || '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
      const logout = outer.querySelector('a[href*="Default_LogOut.asp" i]');
      if (!logout) return;
      doc.body.classList.add('mcu-m3-home-active');
      const loginCell = outer.querySelector('td[background*="login_bg" i]');
      const greeting = (loginCell?.textContent || '').split(/\r?\n/).map(clean).find(l => l.includes('您好') || l.includes('同學')) || '歡迎回來';
      const menus = Array.from(doc.querySelectorAll('#Stm0p0iTRR > td.st_tdcss')).map((td, idx) => {
        const popup = doc.getElementById('Stm0p' + (idx + 1) + 'i');
        const links = Array.from(popup?.querySelectorAll('a[href]') || []).map(a => ({t: clean(a.textContent), h: a.href})).filter(x => x.t && x.h.startsWith('https:'));
        return {title: clean(td.textContent), links};
      }).filter(m => m.title);
      const courses = Array.from(outer.querySelectorAll('table[width="184"] table[width="160"] tr')).map(tr => {
        const tds = tr.querySelectorAll('td');
        if (tds.length < 3) return null;
        const code = clean(tds[0].textContent), name = clean(tds[1].textContent);
        if (!code || !name) return null;
        const src = (tds[2].querySelector('img')?.getAttribute('src') || '').toLowerCase();
        const emoji = src.includes('_3_') ? '🔴' : (src.includes('_2_') ? '🟡' : '🟢');
        const href = tds[1].querySelector('a')?.href || tds[0].querySelector('a')?.href || '#';
        return {code, name, emoji, href};
      }).filter(Boolean);
      const notices = Array.from(outer.querySelectorAll('fieldset')).map(fs => ({
        title: clean(fs.querySelector('legend')?.textContent || '最新消息'),
        links: Array.from(fs.querySelectorAll('a[href]')).map(a => ({t: clean(a.textContent), h: a.href})).filter(x => x.t)
      }));
      const shell = doc.createElement('main');
      shell.id = 'mcu-m3-portal';
      shell.innerHTML =
        '<header class="m3-hero"><div style="font-size:11px;font-weight:700;opacity:.9">MCU CAMPUS PORTAL</div><h1>' + esc(greeting) + '</h1><p>學生資訊、課程與校園服務，一處掌握。</p></header>' +
        '<section class="m3-card"><div class="m3-nav">' + menus.map(m =>
          '<div class="m3-nav-group"><button type="button" class="m3-nav-btn"><span>' + esc(m.title) + '</span><span>⌄</span></button><div class="m3-nav-menu">' +
          m.links.map(l => '<a href="' + esc(l.h) + '">' + esc(l.t) + '</a>').join('') + '</div></div>'
        ).join('') + '</div></section>' +
        notices.map(n => '<section class="m3-card"><h2>🔔 ' + esc(n.title) + '</h2><div class="m3-list">' +
          n.links.map(l => '<a class="m3-row" href="' + esc(l.h) + '"><span>›</span><span>' + esc(l.t) + '</span></a>').join('') + '</div></section>'
        ).join('') +
        (courses.length ? '<section class="m3-card"><h2>📚 本學期課程 (' + courses.length + ')</h2><div class="m3-list">' +
          courses.map(c => '<a class="m3-row" href="' + esc(c.href) + '"><span style="font-size:13px;color:#546763;min-width:56px">' + esc(c.code) + '</span><span style="flex:1;font-weight:600">' + esc(c.name) + '</span><span>' + c.emoji + '</span></a>').join('') +
          '</div></section>' : '');
      doc.body.insertBefore(shell, doc.body.firstChild);
      shell.querySelectorAll('.m3-nav-btn').forEach(btn => {
        btn.addEventListener('click', () => {
          const grp = btn.closest('.m3-nav-group');
          const open = grp.classList.contains('is-open');
          shell.querySelectorAll('.m3-nav-group.is-open').forEach(g => g.classList.remove('is-open'));
          if (!open) grp.classList.add('is-open');
        });
      });
    })()
    """

    const val EXTRACT_COURSES_SCRIPT = """
    (() => {
      const outer = document.querySelector('table#___01');
      const logout = document.querySelector('a[href*="Default_LogOut.asp" i]');
      const clean = v => (v || '').replace(/[\u00A0\u3000\s]+/g, ' ').trim();
      const loginCell = outer?.querySelector('td[background*="login_bg" i]');
      const lines = (loginCell?.textContent || '').split(/\r?\n/).map(clean).filter(Boolean);
      const courses = [];
      outer?.querySelectorAll('table[width="184"] table[width="160"] tr').forEach(row => {
        const cells = row.querySelectorAll('td');
        if (cells.length < 3) return;
        const codeLink = cells[0].querySelector('a');
        const nameLink = cells[1].querySelector('a');
        const status = cells[2].querySelector('img[src*="cour_att_" i]');
        const classCode = clean(codeLink?.textContent || cells[0].textContent);
        const courseName = clean(nameLink?.textContent || cells[1].textContent);
        if (!classCode || !courseName) return;
        const img = (status?.getAttribute('src') || '').toLowerCase();
        const statusLevel = img.includes('_3_') ? 3 : (img.includes('_2_') ? 2 : 1);
        courses.push({classCode, courseName, syllabusUrl: nameLink?.href || codeLink?.href || '', statusLevel});
      });
      return JSON.stringify({
        loggedIn: !!logout,
        greeting: lines.find(l => l.includes('您好') || l.includes('同學')) || '歡迎回來',
        courses
      });
    })()
    """

    const val SWITCH_TO_BLOCK_SCHEDULE_SCRIPT = """
    (() => {
      const r = document.getElementById('RadioButtonList2_1');
      if (r && !r.checked) r.click();
      return JSON.stringify({ready: !!r});
    })()
    """

    const val EXTRACT_BLOCK_SCHEDULE_SCRIPT = """
    (() => {
      const frame = document.getElementById('ASPxDocumentViewer3_Splitter_Viewer_ContentFrame')
        || document.querySelector('iframe[id*="ASPxDocumentViewer3"][id*="ContentFrame"]');
      if (!frame) return JSON.stringify({ready: false, slots: []});
      let doc;
      try { doc = frame.contentDocument || frame.contentWindow.document; } catch (_) { return JSON.stringify({ready: false, slots: []}); }
      if (!doc?.body) return JSON.stringify({ready: false, slots: []});
      const periods = new Set(['01','02','03','04','20','05','06','07','08','09','40','50','60','70']);
      const table = Array.from(doc.querySelectorAll('table')).find(t => (t.innerText || '').includes('星期一'));
      if (!table) return JSON.stringify({ready: false, slots: []});
      const slots = [];
      table.querySelectorAll('tr').forEach(row => {
        const cells = Array.from(row.children).filter(el => ['TD','TH'].includes(el.tagName));
        if (cells.length < 8) return;
        let pIdx = -1, pCode = '';
        for (let i = 0; i < Math.min(3, cells.length); i++) {
          const val = (cells[i].innerText || '').trim().replace(/\s+/g, '');
          if (periods.has(val)) { pIdx = i; pCode = val; break; }
        }
        if (pIdx < 0) return;
        for (let d = 0; d < 7; d++) {
          const cell = cells[pIdx + 1 + d];
          if (!cell) continue;
          let lines = Array.from(cell.querySelectorAll('nobr')).map(n => (n.innerText || '').trim()).filter(Boolean);
          if (!lines.length) lines = (cell.innerText || '').split(/\r?\n/).map(s => s.trim()).filter(Boolean);
          if (!lines.length) continue;
          let courseCode = '', courseName = '', room = '';
          if (lines.length >= 3) { courseCode = lines[0]; courseName = lines.slice(1, -1).join(' '); room = lines[lines.length - 1]; }
          else if (lines.length === 2) { courseName = lines[0]; room = lines[1]; }
          else { courseName = lines[0]; }
          if (courseName && courseName !== '-' && courseName !== '　') slots.push({periodCode: pCode, dayIndex: d, courseCode, courseName, room});
        }
      });
      return JSON.stringify({ready: true, slots});
    })()
    """

    const val EXTRACT_FALLBACK_SCHEDULE_SCRIPT = """
    (() => {
      const order = ['01','02','03','04','20','05','06','07','08','09','40','50','60','70'];
      const dayMap = {'一':0,'二':1,'三':2,'四':3,'五':4,'六':5,'日':6,'1':0,'2':1,'3':2,'4':3,'5':4,'6':5,'7':6};
      const table = document.querySelector('table[border="1"], table[bordercolor]');
      if (!table) return JSON.stringify({ready: false, slots: []});
      const slots = [];
      Array.from(table.querySelectorAll('tr')).slice(1).forEach(row => {
        const cells = Array.from(row.querySelectorAll('td')).map(c => (c.innerText || '').trim());
        if (cells.length < 9) return;
        const parts = (cells[1] || '').split(/[／/\s]+/).filter(Boolean);
        const courseCode = parts.length > 1 ? parts[0] : (cells[0] || '');
        const courseName = parts.length > 1 ? parts.slice(1).join(' ') : (cells[1] || '');
        const room = cells[3] || '';
        const dayIndex = dayMap[(cells[6] || '').replace('星期', '').trim()];
        const first = order.indexOf((cells[7] || '').padStart(2, '0'));
        const last = order.indexOf((cells[8] || '').padStart(2, '0'));
        if (dayIndex === undefined || !courseName || first < 0 || last < first) return;
        for (let i = first; i <= last; i++) slots.push({periodCode: order[i], dayIndex, courseCode, courseName, room});
      });
      return JSON.stringify({ready: true, slots});
    })()
    """

    const val EXTRACT_SCORES_SCRIPT = """
    (() => {
      const table = document.getElementById('ctl00_ContentPlaceHolder1_grvShow');
      if (!table) return JSON.stringify({found: false, rows: []});
      const rows = [];
      Array.from(table.querySelectorAll('tr')).slice(1).forEach(row => {
        const cells = Array.from(row.querySelectorAll('td')).map(c => (c.innerText || '').trim());
        if (cells.length < 5) return;
        const v = i => cells[i] || '';
        rows.push({category: v(0), courseCode: v(1), courseName: v(2), credits: v(4), regular: v(5), midterm: v(7), finalScore: v(9), overAbsence: v(11), semester: v(12), grade: v(13)});
      });
      return JSON.stringify({found: true, rows});
    })()
    """
}
