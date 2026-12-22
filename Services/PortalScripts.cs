using System.Text.Json;
using McuPortalHelper.Models;

namespace McuPortalHelper.Services;

public static class PortalScripts
{
    public const string StudentSystemUrl = "https://www.mcu.edu.tw/student/new-query/default.asp";
    public const string MoodleHomeUrl = "https://moodle.mcu.edu.tw/mcu/mysemmnetcourses.php";
    public const string MoodleBaseUrl = "https://moodle.mcu.edu.tw/";
    public const string AttendanceEntryUrl = "https://www.mcu.edu.tw/student/new-query/att_abs/index.asp?data=1";
    public const string AttendanceBaseUrl = "https://www.mcu.edu.tw/student/new-query/att_abs/";
    public const string ScoreEntryUrl = "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=webmcu221";
    public const string ScheduleEntryUrl = "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=SEL_QUERY_M";
    public const string FallbackScheduleUrl = "https://www.mcu.edu.tw/student/new-query/sel-5-2.asp";

    /// <summary>
    /// Material Design 3 + Fluent Glass redesign for MCU Student System (Default.asp),
    /// Attendance System (att_abs/*), Grades (mcu221.aspx), Schedule (sel2_CourseSchedule.aspx),
    /// and child frames. Cleanly reversible to Original mode.
    /// </summary>
    public static string BuildStudentThemeScript(StudentThemeMode mode)
    {
        var modeName = mode switch
        {
            StudentThemeMode.Dark => "dark",
            StudentThemeMode.Original => "original",
            _ => "light"
        };

        var css = mode switch
        {
            StudentThemeMode.Light => GetStudentThemeCss(isDark: false),
            StudentThemeMode.Dark => GetStudentThemeCss(isDark: true),
            _ => string.Empty
        };

        var cssJson = JsonSerializer.Serialize(css);
        var modeJson = JsonSerializer.Serialize(modeName);

        return $$"""
        (function() {
            const MODE = {{modeJson}};
            const CSS_TEXT = {{cssJson}};
            const STYLE_ID = 'mcu-helper-modern-theme';

            function isMcuStudentHost(host) {
                if (!host) return false;
                const h = host.toLowerCase();
                if (h === 'moodle.mcu.edu.tw') return false;
                return h.endsWith('.mcu.edu.tw') || h === 'mcu.edu.tw';
            }

            function esc(str) {
                return (str || '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
            }

            function cleanLabel(str) {
                return (str || '').replace(/[\u00A0\u3000\s]+/g, ' ').trim();
            }

            function extractSothinkMenus(doc) {
                const categories = [];
                const topCells = doc.querySelectorAll('#Stm0p0iTRR > td.st_tdcss');
                topCells.forEach((td, idx) => {
                    const title = cleanLabel(td.textContent);
                    if (!title) return;
                    const items = [];
                    const popup = doc.getElementById(`Stm0p${idx + 1}i`);
                    if (popup) {
                        popup.querySelectorAll('a.st_acss[href], a[href]').forEach(a => {
                            const href = (a.getAttribute('href') || '').trim();
                            const text = cleanLabel(a.textContent);
                            if (!text || !href || href === '#' || href.toLowerCase().startsWith('javascript:')) return;
                            const target = (a.getAttribute('target') || '_blank').trim() || '_blank';
                            items.push({ isGroup: false, text, href, target });
                        });
                    }
                    categories.push({ title, items });
                });
                return categories;
            }

            function buildDefaultPortalRedesign(doc) {
                const outer = doc.querySelector('table#___01');
                if (!outer) return;
                if (doc.getElementById('mcu-m3-portal')) return;

                doc.body.classList.add('mcu-m3-home-active');

                // 1. Parse Auth & Greeting
                const logoutLink = outer.querySelector('a[href*="Default_LogOut.asp" i]');
                const isLoggedIn = !!logoutLink;
                let greeting = isLoggedIn ? '歡迎回來' : '請登入學生資訊系統';
                const loginCell = outer.querySelector('td[background*="login_bg" i]');
                if (isLoggedIn && loginCell) {
                    const lines = (loginCell.textContent || '').split(/\r?\n/).map(s => cleanLabel(s)).filter(Boolean);
                    greeting = lines.find(l => l.includes('您好') || l.includes('同學')) || greeting;
                }

                // 2. Parse Menus
                const menus = extractSothinkMenus(doc);

                // 3. Parse Courses
                const courses = [];
                outer.querySelectorAll('table[width="184"] table[width="160"] tr').forEach(tr => {
                    const tds = tr.querySelectorAll('td');
                    if (tds.length < 3) return;
                    const cLink = tds[0].querySelector('a');
                    const nLink = tds[1].querySelector('a');
                    const dot = tds[2].querySelector('img[src*="cour_att_" i]');
                    const code = (cLink ? cLink.textContent : tds[0].textContent || '').trim();
                    const name = (nLink ? nLink.textContent : tds[1].textContent || '').trim();
                    if (!code || !name) return;
                    const src = (dot && dot.getAttribute('src') || '').toLowerCase();
                    const emoji = src.includes('_3_') ? '🔴' : (src.includes('_2_') ? '🟡' : '🟢');
                    const tip = src.includes('_3_') ? '缺課達 1/3 以上' : (src.includes('_2_') ? '缺課達 1/4 以上' : '缺課低於 1/4');
                    courses.push({ code, name, href: (nLink && nLink.href) || (cLink && cLink.href) || '#', emoji, tip });
                });

                // 4. Parse Fieldsets (最新消息 / 個人訊息 / 校內訊息)
                const noticeGroups = [];
                outer.querySelectorAll('fieldset').forEach(fs => {
                    const legend = (fs.querySelector('legend')?.textContent || '系統訊息').trim();
                    const links = [];
                    fs.querySelectorAll('a[href]').forEach(a => {
                        const t = cleanLabel(a.textContent);
                        if (t) links.push({ text: t, href: a.href, target: a.getAttribute('target') || '_blank' });
                    });
                    const rawText = links.length === 0 ? cleanLabel(fs.textContent).replace(legend, '').trim() : '';
                    noticeGroups.push({ title: legend, links, rawText });
                });

                // 5. Parse Quick Links + 4 Campus Action Buttons
                const quickLinks = [];
                const leftTable = outer.querySelector('table[width="184"]');
                if (leftTable) {
                    const linkTitleImg = leftTable.querySelector('img[src*="link_title" i]');
                    const linkRow = linkTitleImg ? linkTitleImg.closest('tr')?.nextElementSibling : null;
                    if (linkRow) {
                        linkRow.querySelectorAll('a[href]').forEach(a => {
                            const t = cleanLabel(a.textContent);
                            if (t) quickLinks.push({ text: t, href: a.href, target: a.getAttribute('target') || '_blank' });
                        });
                    }
                }

                const serviceTiles = [];
                const tileMeta = [
                    { sel: 'img[src*="icon1_03" i]', icon: '🏛️', label: '行政單位', tone: 'teal' },
                    { sel: 'img[src*="icon1_06" i]', icon: '🎓', label: '學術單位', tone: 'indigo' },
                    { sel: 'img[src*="icon1_08" i]', icon: '📅', label: '行事曆', tone: 'amber' },
                    { sel: 'img[src*="icon1_10" i]', icon: '🚌', label: '交通資訊', tone: 'rose' }
                ];
                tileMeta.forEach(m => {
                    const img = outer.querySelector(m.sel);
                    const a = img ? img.closest('a') : null;
                    if (a) serviceTiles.push({ ...m, href: a.href, target: a.getAttribute('target') || '_blank' });
                });

                // 6. Parse Right Sidebar: My Info (個人常用資料) & Notice (注意事項)
                const myInfoLinks = [];
                const myInfoImg = outer.querySelector('img[src*="myinfo_title" i]');
                if (myInfoImg) {
                    const row = myInfoImg.closest('tr')?.nextElementSibling;
                    if (row) {
                        row.querySelectorAll('a[href]').forEach(a => {
                            const t = cleanLabel(a.textContent);
                            if (t) myInfoLinks.push({ text: t, href: a.href, target: a.getAttribute('target') || '_blank' });
                        });
                    }
                }

                const policyLinks = [];
                const noticeImg = outer.querySelector('img[src*="notice_title" i]');
                if (noticeImg) {
                    const row = noticeImg.closest('tr')?.nextElementSibling;
                    if (row) {
                        row.querySelectorAll('a[href]').forEach(a => {
                            const t = cleanLabel(a.textContent);
                            if (t) policyLinks.push({ text: t, href: a.href, target: a.getAttribute('target') || '_blank' });
                        });
                    }
                }

                // === Build Material 3 Portal Shell ===
                const shell = doc.createElement('div');
                shell.id = 'mcu-m3-portal';

                // Hero Card (Inspired by Taste Skill deep teal card in Light & Deep Indigo Glass in Dark)
                const heroHtml = `
                    <section class="m3-hero">
                        <div class="m3-hero-left">
                            <span class="m3-hero-chip">MING CHUAN UNIVERSITY</span>
                            <h1 class="m3-hero-title">銘傳大學 學生資訊系統</h1>
                            <p class="m3-hero-greeting">${esc(greeting)}</p>
                        </div>
                        <div class="m3-hero-right" id="mcu-m3-hero-auth">
                            ${isLoggedIn
                                ? `<div class="m3-hero-stats">
                                       <div class="m3-stat-box"><span class="m3-stat-num">${courses.length}</span><span class="m3-stat-lbl">本學期課程</span></div>
                                       <a class="m3-logout-btn" href="${esc(logoutLink.getAttribute('href') || 'Default_LogOut.asp')}">登出系統</a>
                                   </div>`
                                : `<div class="m3-login-slot" id="mcu-m3-login-slot"></div>`
                            }
                        </div>
                    </section>
                `;

                // Material 3 Horizontal Category Navigation Strip with Floating Popovers
                const navIcons = ['🎓', '📝', '📚', '📋', '🏫', '📊', '💳', '📄'];
                const navHtml = menus.length > 0 ? `
                    <nav class="m3-navbar" aria-label="系統功能選單">
                        ${menus.map((cat, idx) => `
                            <div class="m3-nav-group">
                                <button type="button" class="m3-nav-trigger">
                                    <span>${navIcons[idx % navIcons.length]}</span>
                                    <span>${esc(cat.title)}</span>
                                    <span class="m3-caret">▾</span>
                                </button>
                                <div class="m3-dropdown">
                                    ${cat.items.length > 0
                                        ? cat.items.map(it => it.isGroup
                                            ? `<div class="m3-dd-group">${esc(it.text)}</div>`
                                            : `<a class="m3-dd-item" href="${esc(it.href)}" target="${esc(it.target)}">${esc(it.text)}</a>`
                                          ).join('')
                                        : `<div class="m3-dd-empty">請先登入以檢視項目</div>`
                                    }
                                </div>
                            </div>
                        `).join('')}
                    </nav>
                ` : '';

                // Left Column: Announcements + Campus Services & Quick Links
                const announcementsHtml = noticeGroups.map((grp, i) => `
                    <section class="m3-card">
                        <div class="m3-card-hdr">
                            <span class="m3-card-icon">${i === 0 ? '📢' : '✉️'}</span>
                            <h2>${esc(grp.title)}</h2>
                            <span class="m3-pill">${grp.links.length} 則</span>
                        </div>
                        ${grp.links.length > 0
                            ? `<ul class="m3-news-list">
                                   ${grp.links.map(l => `<li><a href="${esc(l.href)}" target="${esc(l.target)}"><span class="m3-news-dot"></span><span>${esc(l.text)}</span><span class="m3-arrow">→</span></a></li>`).join('')}
                               </ul>`
                            : `<p class="m3-empty-note">${esc(grp.rawText || '目前沒有新的訊息')}</p>`
                        }
                    </section>
                `).join('');

                const servicesHtml = (serviceTiles.length > 0 || quickLinks.length > 0) ? `
                    <section class="m3-card">
                        <div class="m3-card-hdr">
                            <span class="m3-card-icon">🧭</span>
                            <h2>校園服務與快速連結</h2>
                        </div>
                        ${serviceTiles.length > 0 ? `
                            <div class="m3-tiles-row">
                                ${serviceTiles.map(t => `
                                    <a class="m3-tile m3-tone-${t.tone}" href="${esc(t.href)}" target="${esc(t.target)}">
                                        <span class="m3-tile-icon">${t.icon}</span>
                                        <span class="m3-tile-label">${esc(t.label)}</span>
                                    </a>
                                `).join('')}
                            </div>
                        ` : ''}
                        ${quickLinks.length > 0 ? `
                            <div class="m3-chips-wrap">
                                ${quickLinks.map(q => `<a class="m3-chip-link" href="${esc(q.href)}" target="${esc(q.target)}">${esc(q.text)}</a>`).join('')}
                            </div>
                        ` : ''}
                    </section>
                ` : '';

                // Right Column: Course List + My Info + Policy Notice
                const coursesHtml = courses.length > 0 ? `
                    <section class="m3-card">
                        <div class="m3-card-hdr">
                            <span class="m3-card-icon">📚</span>
                            <h2>本學期課程列表</h2>
                            <span class="m3-pill">${courses.length} 門課</span>
                        </div>
                        <div class="m3-course-list">
                            ${courses.map(c => `
                                <a class="m3-course-row" href="${esc(c.href)}" target="_blank" title="${esc(c.tip)}">
                                    <span class="m3-class-tag">${esc(c.code)}</span>
                                    <span class="m3-course-name">${esc(c.name)}</span>
                                    <span class="m3-course-emoji">${c.emoji}</span>
                                </a>
                            `).join('')}
                        </div>
                        <div class="m3-legend-bar">🟢 低於1/4 · 🟡 達1/4以上 · 🔴 達1/3以上</div>
                    </section>
                ` : '';

                const myInfoHtml = myInfoLinks.length > 0 ? `
                    <section class="m3-card">
                        <div class="m3-card-hdr">
                            <span class="m3-card-icon">👤</span>
                            <h2>個人常用資料</h2>
                        </div>
                        <div class="m3-myinfo-grid">
                            ${myInfoLinks.map(m => `<a class="m3-myinfo-item" href="${esc(m.href)}" target="${esc(m.target)}">${esc(m.text)}</a>`).join('')}
                        </div>
                    </section>
                ` : '';

                const policyHtml = policyLinks.length > 0 ? `
                    <section class="m3-card m3-card-subtle">
                        <div class="m3-card-hdr">
                            <span class="m3-card-icon">ℹ️</span>
                            <h2>注意事項</h2>
                        </div>
                        <div class="m3-chips-wrap">
                            ${policyLinks.map(p => `<a class="m3-chip-link" href="${esc(p.href)}" target="${esc(p.target)}">${esc(p.text)}</a>`).join('')}
                        </div>
                    </section>
                ` : '';

                shell.innerHTML = `
                    ${heroHtml}
                    ${navHtml}
                    <div class="m3-bento-grid">
                        <div class="m3-col-main">
                            ${announcementsHtml}
                            ${servicesHtml}
                        </div>
                        <div class="m3-col-side">
                            ${coursesHtml}
                            ${myInfoHtml}
                            ${policyHtml}
                        </div>
                    </div>
                `;

                // Insert our clean Material 3 shell right before table#___01
                outer.classList.add('mcu-orig-hidden');
                outer.insertAdjacentElement('beforebegin', shell);

                // If logged out, move the real <form name="f"> into #mcu-m3-login-slot so gosubmit() works 100% natively!
                if (!isLoggedIn) {
                    const form = outer.querySelector('form[name="f"]');
                    const slot = shell.querySelector('#mcu-m3-login-slot');
                    if (form && slot) {
                        const marker = doc.createComment('mcu-form-home');
                        form.parentNode.insertBefore(marker, form);
                        form.dataset.mcuMoved = '1';
                        slot.appendChild(form);

                        const idInput = form.querySelector('#id1, input[name="t_tea_no"]');
                        const pwInput = form.querySelector('#id2, input[name="t_tea_pass"]');
                        if (idInput) idInput.setAttribute('placeholder', '學號 Student ID');
                        if (pwInput) pwInput.setAttribute('placeholder', '密碼 Password');
                        form.querySelectorAll('img[src*="id_b" i], img[src*="pswd_b" i]').forEach(img => img.classList.add('mcu-helper-hidden-img'));

                        const loginBtn = form.querySelector('a[onclick*="gosubmit"]');
                        if (loginBtn) {
                            loginBtn.classList.add('m3-login-submit');
                            const img = loginBtn.querySelector('img');
                            if (img) img.classList.add('mcu-helper-hidden-img');
                            if (!loginBtn.querySelector('.m3-login-txt')) {
                                const sp = doc.createElement('span');
                                sp.className = 'm3-login-txt';
                                sp.textContent = '登入學生系統';
                                loginBtn.appendChild(sp);
                            }
                        }
                    }
                }

                // Wire dropdown click/hover behavior cleanly
                shell.querySelectorAll('.m3-nav-group').forEach(grp => {
                    const btn = grp.querySelector('.m3-nav-trigger');
                    btn.addEventListener('click', (e) => {
                        e.stopPropagation();
                        const wasOpen = grp.classList.contains('is-open');
                        shell.querySelectorAll('.m3-nav-group.is-open').forEach(g => g.classList.remove('is-open'));
                        if (!wasOpen) grp.classList.add('is-open');
                    });
                });
                doc.addEventListener('click', () => {
                    shell.querySelectorAll('.m3-nav-group.is-open').forEach(g => g.classList.remove('is-open'));
                });
            }

            function transformAttendancePages(doc) {
                const path = (doc.location && doc.location.pathname || '').toLowerCase();
                if (!path.includes('/att_abs/')) return;
                doc.body.classList.add('mcu-att-m3');
                transformAttendanceHeader(doc);
                transformAttendanceIdentity(doc);

                // Hide the ugly Top.jpg banner row completely (no top-heavy banner!)
                const topBanner = doc.querySelector('img[src*="top.jpg" i]');
                if (topBanner) {
                    const topRow = topBanner.closest('tr');
                    if (topRow) topRow.classList.add('mcu-att-hidden-banner');
                }

                // Map all 8 sidebar image buttons cleanly and inject sleek sidebar brand header
                const attButtons = [
                    { key: 'button2.jpg', icon: '📝', text: '考試請假' },
                    { key: 'button4.jpg', icon: '📅', text: '預先請假' },
                    { key: 'button1.jpg', icon: '📄', text: '一般假請假' },
                    { key: 'buttonwk1.jpg', icon: '📊', text: '週累計查詢' },
                    { key: 'buttonwk2.jpg', icon: '📑', text: '週明細查詢' },
                    { key: 'buttonwk3.jpg', icon: '🔍', text: '單科請假查詢' },
                    { key: 'button5.jpg', icon: '✅', text: '點名資料輸入' },
                    { key: 'button66.jpg', icon: 'ℹ️', text: '注意事項' }
                ];

                const currentFile = path.split('/').pop() || '';
                let activeTitle = '點名考勤與請假系統';

                const sidebarTd = doc.querySelector('td[width="130"]');
                if (sidebarTd && !sidebarTd.querySelector('.m3-att-brand')) {
                    const innerTbl = sidebarTd.querySelector('table');
                    if (innerTbl) {
                        const brand = doc.createElement('div');
                        brand.className = 'm3-att-brand';
                        brand.innerHTML = '<div class="m3-att-brand-title">📋 點名考勤系統</div><div class="m3-att-brand-sub">Attendance &amp; Leave</div>';
                        innerTbl.insertAdjacentElement('beforebegin', brand);
                    }
                }

                doc.querySelectorAll('a img').forEach(img => {
                    if (img.dataset.mcuReplaced) return;
                    const src = (img.getAttribute('src') || '').toLowerCase();
                    const match = attButtons.find(b => src.includes(b.key));
                    if (!match) return;
                    img.dataset.mcuReplaced = '1';
                    img.classList.add('mcu-helper-hidden-img');
                    const anchor = img.closest('a');
                    if (anchor) {
                        anchor.classList.add('m3-att-nav-btn');
                        const href = (anchor.getAttribute('href') || '').toLowerCase();
                        if (currentFile && href.includes(currentFile)) {
                            anchor.classList.add('is-active');
                            activeTitle = `${match.icon} ${match.text}`;
                        }
                        const span = doc.createElement('span');
                        span.className = 'm3-att-nav-label';
                        span.innerHTML = `<span class="m3-att-nav-ico">${match.icon}</span><span>${match.text}</span>`;
                        img.insertAdjacentElement('afterend', span);
                    }
                });

                // Add sleek balanced page title header inside right content card
                const rightCard = doc.querySelector('table[width="620"]');
                if (rightCard && !rightCard.querySelector('.m3-att-content-hdr')) {
                    const hdr = doc.createElement('div');
                    hdr.className = 'm3-att-content-hdr';
                    hdr.innerHTML = `<h2>${esc(activeTitle)}</h2><p>選擇下方項目或使用左側選單切換功能</p>`;
                    rightCard.insertAdjacentElement('afterbegin', hdr);
                }

                // Upgrade center 4 options on abs_w1.asp into rich 2x2 Material 3 Bento Cards
                const optMeta = {
                    '衝堂假': { icon: '🔀', desc: '課表衝堂專用請假申請' },
                    '截止請假查詢': { icon: '🕒', desc: '查看已截止或歷史請假紀錄' },
                    '缺課請假': { icon: '📝', desc: '事假、病假與一般缺課請假' },
                    '身心調適假': { icon: '🌿', desc: '每學期心理調適與休息請假' }
                };
                const optLabels = Object.keys(optMeta);
                const centerTable = doc.querySelector('table[width="400"]');
                if (centerTable && !centerTable.dataset.mcuBento) {
                    centerTable.dataset.mcuBento = '1';
                    const links = Array.from(centerTable.querySelectorAll('a[href]'));
                    if (links.length > 0) {
                        const grid = doc.createElement('div');
                        grid.className = 'm3-att-bento-grid';
                        links.forEach((a, index) => {
                            const image = a.querySelector('img');
                            const input = a.querySelector('input');
                            const cell = a.closest('td');
                            const label = [
                                a.innerText,
                                a.textContent,
                                a.getAttribute('aria-label'),
                                a.title,
                                image && image.alt,
                                image && image.title,
                                input && input.value,
                                input && input.title,
                                cell && cell.textContent
                            ].map(cleanLabel).find(Boolean) || '';
                            const knownLabel = optLabels.find(name => label.includes(name));
                            const fallbackLabel = optLabels[index];
                            const displayLabel = knownLabel || label || fallbackLabel || `申請／查詢項目 ${index + 1}`;
                            const meta = optMeta[knownLabel || (!label && fallbackLabel)] || { icon: '📄', desc: '點擊進入辦理或查詢' };
                            const card = doc.createElement('a');
                            card.className = 'm3-att-bento-card';
                            card.href = a.getAttribute('href') || '#';
                            if (a.getAttribute('target')) card.target = a.getAttribute('target');
                            card.innerHTML = `
                                <div class="m3-bento-ico">${meta.icon}</div>
                                <div class="m3-bento-body">
                                    <div class="m3-bento-title">${esc(displayLabel)}</div>
                                    <div class="m3-bento-desc">${esc(meta.desc)}</div>
                                </div>
                                <span class="m3-bento-arr">→</span>
                            `;
                            grid.appendChild(card);
                        });
                        centerTable.classList.add('mcu-orig-hidden');
                        centerTable.insertAdjacentElement('afterend', grid);
                    }
                }
            }

            function transformAttendanceIdentity(doc) {
                const sidebar = doc.querySelector('td[width="130"]');
                if (!sidebar) return;

                const menu = sidebar.querySelector('table');
                const walker = doc.createTreeWalker(sidebar, NodeFilter.SHOW_TEXT);
                let node;
                while ((node = walker.nextNode())) {
                    const text = cleanLabel(node.nodeValue);
                    if (!text || !(/\d{8}|同學|YANG/i.test(text))) continue;

                    const parent = node.parentElement;
                    if (parent && parent.classList && (!menu || !menu.contains(parent))) {
                        parent.classList.add('m3-att-user-identity-source');
                    }
                }
            }

            function transformAttendanceHeader(doc) {
                const heading = '平時點名考勤系統';
                const target = Array.from(doc.querySelectorAll('td, font, b, strong, span, div'))
                    .filter(el => !el.closest('.mcu-att-user-header-wrap') && cleanLabel(el.textContent).includes(heading))
                    .sort((a, b) => cleanLabel(a.textContent).length - cleanLabel(b.textContent).length)[0];
                if (!target || target.querySelector('.mcu-att-user-header-wrap')) return;

                const identity = cleanLabel(target.textContent).replace(heading, '').replace(/^[：:｜|\\-\\s]+/, '');
                const wrapper = doc.createElement('div');
                wrapper.className = 'mcu-att-user-header-wrap';

                const header = doc.createElement('div');
                header.className = 'm3-att-user-header';

                const title = doc.createElement('div');
                title.className = 'm3-att-user-header-title';
                title.textContent = heading;
                header.appendChild(title);

                if (identity) {
                    const user = doc.createElement('div');
                    user.className = 'm3-att-user-identity';
                    user.textContent = identity;
                    header.appendChild(user);
                }

                const original = doc.createElement('div');
                original.className = 'mcu-att-original-heading';
                while (target.firstChild) original.appendChild(target.firstChild);
                wrapper.append(header, original);
                target.appendChild(wrapper);
            }

            function transformScoreAndSchedulePages(doc) {
                const host = (doc.location && doc.location.hostname || '').toLowerCase();
                const path = (doc.location && doc.location.pathname || '').toLowerCase();

                if (host === 'stu.mcu.edu.tw' && path.includes('mcu221')) {
                    doc.body.classList.add('mcu-score-page');
                    const banner = doc.querySelector('img[src*="mcu221" i]');
                    if (banner && !banner.dataset.mcuReplaced) {
                        banner.dataset.mcuReplaced = '1';
                        banner.classList.add('mcu-helper-hidden-img');
                        const hdr = doc.createElement('div');
                        hdr.className = 'm3-subpage-hdr';
                        hdr.innerHTML = '<span>📊</span><div><h1>銘傳大學 成績查詢系統</h1><p>Academic Grades &amp; Transcript</p></div>';
                        banner.insertAdjacentElement('afterend', hdr);
                    }
                }
                if (host === 'tea.mcu.edu.tw' && path.includes('sel2_courseschedule')) {
                    doc.body.classList.add('mcu-schedule-page');
                }
            }

            function cleanupEnhancements(doc) {
                // Restore moved login form if present
                const movedForm = doc.querySelector('form[name="f"][data-mcu-moved="1"]');
                if (movedForm) {
                    const walker = doc.createTreeWalker(doc.body, NodeFilter.SHOW_COMMENT);
                    let node;
                    while ((node = walker.nextNode())) {
                        if (node.nodeValue === 'mcu-form-home') {
                            node.parentNode.insertBefore(movedForm, node);
                            node.remove();
                            break;
                        }
                    }
                    delete movedForm.dataset.mcuMoved;
                }

                doc.getElementById('mcu-m3-portal')?.remove();
                doc.querySelectorAll('.mcu-orig-hidden').forEach(el => el.classList.remove('mcu-orig-hidden'));
                doc.querySelectorAll('.mcu-att-hidden-banner').forEach(el => el.classList.remove('mcu-att-hidden-banner'));
                doc.querySelectorAll('.mcu-helper-hidden-img').forEach(el => {
                    el.classList.remove('mcu-helper-hidden-img');
                    delete el.dataset.mcuReplaced;
                });
                doc.querySelectorAll('.m3-att-brand, .m3-att-nav-label, .m3-att-content-hdr, .m3-att-bento-grid, .m3-subpage-hdr, .m3-login-txt').forEach(el => el.remove());
                doc.querySelectorAll('.mcu-att-user-header-wrap').forEach(wrapper => {
                    const original = wrapper.querySelector('.mcu-att-original-heading');
                    if (original) {
                        const content = doc.createDocumentFragment();
                        while (original.firstChild) content.appendChild(original.firstChild);
                        wrapper.replaceWith(content);
                    } else {
                        wrapper.remove();
                    }
                });
                doc.querySelectorAll('.m3-att-user-identity-source').forEach(el => {
                    el.classList.remove('m3-att-user-identity-source');
                });
                doc.querySelectorAll('[data-mcu-bento]').forEach(el => delete el.dataset.mcuBento);
                doc.body && doc.body.classList.remove('mcu-m3-home-active', 'mcu-att-m3', 'mcu-score-page', 'mcu-schedule-page');
                doc.documentElement.removeAttribute('data-mcu-att-pending');
            }

            function runDomTransforms(doc) {
                const path = (doc.location && doc.location.pathname || '').toLowerCase();
                try {
                    buildDefaultPortalRedesign(doc);
                    transformAttendancePages(doc);
                    transformScoreAndSchedulePages(doc);
                } finally {
                    if (path.includes('/att_abs/')) {
                        doc.documentElement.removeAttribute('data-mcu-att-pending');
                    }
                }
            }

            function applyToDocument(doc) {
                if (!doc || !doc.documentElement) return;
                try {
                    if (!isMcuStudentHost(doc.location && doc.location.hostname)) return;
                } catch (_) { return; }

                const path = (doc.location && doc.location.pathname || '').toLowerCase();
                if (MODE !== 'original' && path.includes('/att_abs/')) {
                    doc.documentElement.setAttribute('data-mcu-att-pending', '1');
                }

                const existing = doc.getElementById(STYLE_ID);
                if (MODE === 'original') {
                    if (existing) existing.remove();
                    doc.documentElement.removeAttribute('data-mcu-theme');
                    cleanupEnhancements(doc);
                    return;
                }

                doc.documentElement.setAttribute('data-mcu-theme', MODE);
                let styleEl = existing;
                if (!styleEl) {
                    styleEl = doc.createElement('style');
                    styleEl.id = STYLE_ID;
                    (doc.head || doc.documentElement).appendChild(styleEl);
                }
                if (styleEl.textContent !== CSS_TEXT) {
                    styleEl.textContent = CSS_TEXT;
                }

                if (doc.readyState === 'loading') {
                    doc.addEventListener('DOMContentLoaded', () => runDomTransforms(doc), { once: true });
                } else {
                    runDomTransforms(doc);
                }
            }

            function applyRecursive(win) {
                if (!win) return;
                try {
                    applyToDocument(win.document);
                    for (let i = 0; i < win.frames.length; i++) {
                        try { applyRecursive(win.frames[i]); } catch (_) {}
                    }
                } catch (_) {}
            }

            applyRecursive(window);
        })();
        """;
    }

    /// <summary>
    /// Moodle WinUI 3 Fluent stylesheet — with crisp navbar contrast fixed for Light & Dark modes.
    /// </summary>
    public static string BuildMoodleThemeScript(StudentThemeMode mode)
    {
        var modeName = mode switch
        {
            StudentThemeMode.Dark => "dark",
            StudentThemeMode.Original => "original",
            _ => "light"
        };

        var css = mode switch
        {
            StudentThemeMode.Light => GetMoodleThemeCss(isDark: false),
            StudentThemeMode.Dark => GetMoodleThemeCss(isDark: true),
            _ => string.Empty
        };

        var cssJson = JsonSerializer.Serialize(css);
        var modeJson = JsonSerializer.Serialize(modeName);

        return $$"""
        (function() {
            const MODE = {{modeJson}};
            const CSS_TEXT = {{cssJson}};
            const STYLE_ID = 'mcu-helper-moodle-theme';

            try {
                if (!window.location.hostname.toLowerCase().includes('moodle.mcu.edu.tw')) return;
            } catch (_) { return; }

            const existing = document.getElementById(STYLE_ID);
            if (MODE === 'original') {
                if (existing) existing.remove();
                document.documentElement.removeAttribute('data-mcu-moodle-theme');
                return;
            }

            document.documentElement.setAttribute('data-mcu-moodle-theme', MODE);
            let styleEl = existing;
            if (!styleEl) {
                styleEl = document.createElement('style');
                styleEl.id = STYLE_ID;
                (document.head || document.documentElement).appendChild(styleEl);
            }
            if (styleEl.textContent !== CSS_TEXT) {
                styleEl.textContent = CSS_TEXT;
            }
        })();
        """;
    }

    public static string BuildStudentAutoLoginScript(string username, string password, bool autoFill, bool autoSubmit)
    {
        var userJson = JsonSerializer.Serialize(username);
        var passJson = JsonSerializer.Serialize(password);

        return $$"""
        (function() {
            const logoutLink = document.querySelector('a[href*="Default_LogOut.asp" i]');
            if (logoutLink) return { status: 'logged_in' };

            const form = document.querySelector('form[name="f"]');
            const idInput = document.getElementById('id1') || document.querySelector('input[name="t_tea_no"]');
            const pwInput = document.getElementById('id2') || document.querySelector('input[name="t_tea_pass"]');
            if (!form || !idInput || !pwInput) return { status: 'not_login_page' };

            const user = {{userJson}};
            const pass = {{passJson}};
            if (!user || !pass) return { status: 'missing_credentials' };

            if ({{(autoFill ? "true" : "false")}}) {
                idInput.value = user;
                pwInput.value = pass;
                idInput.dispatchEvent(new Event('input', { bubbles: true }));
                idInput.dispatchEvent(new Event('change', { bubbles: true }));
                pwInput.dispatchEvent(new Event('input', { bubbles: true }));
                pwInput.dispatchEvent(new Event('change', { bubbles: true }));
            }

            if ({{(autoSubmit ? "true" : "false")}}) {
                setTimeout(() => {
                    try {
                        if (typeof window.gosubmit === 'function') window.gosubmit();
                        else {
                            const btn = document.querySelector('a[onclick*="gosubmit"]');
                            if (btn) btn.click();
                            else form.submit();
                        }
                    } catch (_) { form.submit(); }
                }, 120);
                return { status: 'submitted' };
            }
            return { status: 'filled' };
        })();
        """;
    }

    public static string BuildMoodleAutoLoginScript(string username, string password, bool autoFill, bool autoSubmit)
    {
        var userJson = JsonSerializer.Serialize(username);
        var passJson = JsonSerializer.Serialize(password);

        return $$"""
        (function() {
            const errEl = document.querySelector('.loginerrors .alert-danger, .loginerrors, #loginerrormessage');
            if (errEl && errEl.textContent && errEl.textContent.trim().length > 0) {
                return { status: 'login_error', message: errEl.textContent.trim().slice(0, 120) };
            }

            let userInput = document.querySelector('form#login input#username, form#login input[name="username"]');
            let passInput = document.querySelector('form#login input#password, form#login input[name="password"]');
            let submitBtn = document.querySelector('form#login button#loginbtn, form#login button[type="submit"]');

            if (!userInput || !passInput) {
                userInput = document.querySelector('form.navbar-form input#inputName, input#inputName[name="username"]');
                passInput = document.querySelector('form.navbar-form input#inputPassword, input#inputPassword[name="password"]');
                submitBtn = document.querySelector('form.navbar-form button#submit, form.navbar-form button[type="submit"]');
            }

            if (!userInput || !passInput) {
                const loggedInMarker = document.querySelector('.usermenu .userbutton, a[href*="logout.php"], .usermenu');
                return { status: loggedInMarker ? 'logged_in' : 'not_login_page' };
            }

            const user = {{userJson}};
            const pass = {{passJson}};
            if (!user || !pass) return { status: 'missing_credentials' };

            if ({{(autoFill ? "true" : "false")}}) {
                userInput.value = user;
                passInput.value = pass;
                userInput.dispatchEvent(new Event('input', { bubbles: true }));
                userInput.dispatchEvent(new Event('change', { bubbles: true }));
                passInput.dispatchEvent(new Event('input', { bubbles: true }));
                passInput.dispatchEvent(new Event('change', { bubbles: true }));
            }

            if ({{(autoSubmit ? "true" : "false")}}) {
                setTimeout(() => {
                    if (submitBtn) submitBtn.click();
                    else if (userInput.form) userInput.form.submit();
                }, 150);
                return { status: 'submitted' };
            }
            return { status: 'filled' };
        })();
        """;
    }

    public static string BuildExtractDefaultPortalDataScript() => """
        (function() {
            const logout = document.querySelector('a[href*="Default_LogOut.asp" i]');
            if (!logout) return { loggedIn: false, greeting: '', courses: [] };

            let greeting = '';
            const loginCell = document.querySelector('td[background*="login_bg" i]');
            if (loginCell) {
                const lines = (loginCell.textContent || '').split(/\r?\n/).map(s => s.replace(/[\u00A0\u3000\s]+/g, ' ').trim()).filter(Boolean);
                greeting = lines.find(l => l.includes('您好') || l.includes('同學')) || '';
            }

            const courses = [];
            const rows = document.querySelectorAll('table[width="184"] table[width="160"] tr');
            rows.forEach(tr => {
                const tds = tr.querySelectorAll('td');
                if (tds.length < 3) return;
                const classLink = tds[0].querySelector('a');
                const nameLink = tds[1].querySelector('a');
                const dotImg = tds[2].querySelector('img[src*="cour_att_" i]');
                const classCode = (classLink ? classLink.textContent : tds[0].textContent || '').trim();
                const courseName = (nameLink ? nameLink.textContent : tds[1].textContent || '').trim();
                if (!classCode || !courseName) return;

                let statusLevel = 1;
                if (dotImg) {
                    const src = (dotImg.getAttribute('src') || '').toLowerCase();
                    if (src.includes('_3_')) statusLevel = 3;
                    else if (src.includes('_2_')) statusLevel = 2;
                }
                const syllabusUrl = (nameLink && nameLink.href) || (classLink && classLink.href) || '';
                courses.push({ classCode, courseName, syllabusUrl, statusLevel });
            });

            return { loggedIn: true, greeting, courses };
        })();
        """;

    public static string BuildExtractScoreDataScript() => """
        (function() {
            const table = document.getElementById('ctl00_ContentPlaceHolder1_grvShow');
            if (!table) return { found: false, rows: [] };
            const rows = [];
            const trs = table.querySelectorAll('tr');
            for (let i = 1; i < trs.length; i++) {
                const tds = Array.from(trs[i].querySelectorAll('td')).map(td => (td.innerText || '').trim());
                if (tds.length < 5) continue;
                rows.push({
                    category: tds[0] || '',
                    courseCode: tds[1] || '',
                    courseName: tds[2] || '',
                    credits: tds[4] || '',
                    regular: tds[5] || '',
                    midterm: tds[7] || '',
                    finalScore: tds[9] || '',
                    overAbsence: tds[11] || '',
                    semester: tds[12] || '',
                    grade: tds[13] || ''
                });
            }
            return { found: true, rows };
        })();
        """;

    public static string BuildSwitchToBlockScheduleScript() => """
        (function() {
            const blockRadio = document.getElementById('RadioButtonList2_1');
            if (!blockRadio) return { status: 'no_radio' };
            if (!blockRadio.checked) {
                blockRadio.click();
                return { status: 'clicked' };
            }
            return { status: 'already_checked' };
        })();
        """;

    public static string BuildExtractBlockScheduleScript() => """
        (function() {
            const frame = document.getElementById('ASPxDocumentViewer3_Splitter_Viewer_ContentFrame')
                       || document.querySelector('iframe[id*="ASPxDocumentViewer3"][id*="ContentFrame"]');
            if (!frame) return { ready: false, slots: [] };
            let doc;
            try { doc = frame.contentDocument || frame.contentWindow.document; } catch (_) { return { ready: false, slots: [] }; }
            if (!doc || !doc.body) return { ready: false, slots: [] };

            const validPeriods = new Set(['01','02','03','04','20','05','06','07','08','09','40','50','60','70']);
            const tables = doc.querySelectorAll('table');
            let targetTable = null;
            for (const t of tables) {
                const txt = t.innerText || '';
                if (txt.includes('星期一') && (txt.includes('01') || txt.includes('02'))) {
                    targetTable = t;
                    break;
                }
            }
            if (!targetTable) return { ready: false, slots: [] };

            const slots = [];
            const trs = targetTable.querySelectorAll('tr');
            for (const tr of trs) {
                const cells = Array.from(tr.children).filter(el => el.tagName === 'TD' || el.tagName === 'TH');
                if (cells.length < 8) continue;

                let periodIdx = -1;
                let periodCode = '';
                for (let c = 0; c < Math.min(3, cells.length); c++) {
                    const txt = (cells[c].innerText || '').trim().replace(/\s+/g, '');
                    if (validPeriods.has(txt)) {
                        periodIdx = c;
                        periodCode = txt;
                        break;
                    }
                }
                if (periodIdx < 0) continue;

                for (let d = 0; d < 7; d++) {
                    const cell = cells[periodIdx + 1 + d];
                    if (!cell) continue;
                    const nobrs = Array.from(cell.querySelectorAll('nobr'))
                        .map(n => (n.innerText || '').trim())
                        .filter(Boolean);
                    let lines = nobrs;
                    if (lines.length === 0) {
                        lines = (cell.innerText || '').split(/\r?\n/).map(s => s.trim()).filter(Boolean);
                    }
                    if (lines.length === 0) continue;

                    let courseCode = '';
                    let courseName = '';
                    let room = '';
                    if (lines.length >= 3) {
                        courseCode = lines[0];
                        courseName = lines.slice(1, lines.length - 1).join(' ');
                        room = lines[lines.length - 1];
                    } else if (lines.length === 2) {
                        courseName = lines[0];
                        room = lines[1];
                    } else {
                        courseName = lines[0];
                    }

                    if (!courseName || courseName === '-' || courseName === '　') continue;
                    slots.push({ periodCode, dayIndex: d, courseCode, courseName, room });
                }
            }
            return { ready: true, slots };
        })();
        """;

    public static string BuildExtractFallbackScheduleScript() => """
        (function() {
            const periodOrder = ['01','02','03','04','20','05','06','07','08','09','40','50','60','70'];
            const dayMap = { '一':0, '二':1, '三':2, '四':3, '五':4, '六':5, '日':6, '1':0, '2':1, '3':2, '4':3, '5':4, '6':5, '7':6 };
            const table = document.querySelector('table[border="1"], table[bordercolor]');
            if (!table) return { ready: false, slots: [] };

            const slots = [];
            const trs = table.querySelectorAll('tr');
            for (let i = 1; i < trs.length; i++) {
                const tds = Array.from(trs[i].querySelectorAll('td')).map(td => (td.innerText || '').trim());
                if (tds.length < 9) continue;
                const rawName = tds[1] || '';
                const parts = rawName.split(/[／/\s]+/).filter(Boolean);
                const courseCode = parts.length > 1 ? parts[0] : (tds[0] || '');
                const courseName = parts.length > 1 ? parts.slice(1).join(' ') : rawName;
                const room = tds[3] || '';
                const dayRaw = (tds[6] || '').replace('星期', '').trim();
                const dayIndex = dayMap[dayRaw];
                if (dayIndex === undefined || !courseName) continue;

                const startP = (tds[7] || '').padStart(2, '0');
                const endP = (tds[8] || '').padStart(2, '0');
                const sIdx = periodOrder.indexOf(startP);
                const eIdx = periodOrder.indexOf(endP);
                if (sIdx >= 0 && eIdx >= sIdx) {
                    for (let p = sIdx; p <= eIdx; p++) {
                        slots.push({ periodCode: periodOrder[p], dayIndex, courseCode, courseName, room });
                    }
                }
            }
            return { ready: true, slots };
        })();
        """;

    private static string GetStudentThemeCss(bool isDark)
    {
        // Light Mode: Taste Skill editorial alabaster + deep botanical teal hero + Material 3 tonal depth
        // Dark Mode: Deep obsidian navy + luminous violet-indigo Material Glass cards (matching user's ref images)
        var bgPage = isDark ? "#11131E" : "#F4F6F5";
        var bgSurface = isDark ? "#191C2B" : "#FFFFFF";
        var bgSurfaceAlt = isDark ? "#22263A" : "#F8FAF9";
        var bgHover = isDark ? "#2A2F47" : "#ECF5F3";
        var borderCol = isDark ? "rgba(148,163,184,0.14)" : "#E4EAE8";
        var borderStrong = isDark ? "rgba(148,163,184,0.24)" : "#CFDAD6";
        var textPrimary = isDark ? "#F3F4F6" : "#182422";
        var textSecondary = isDark ? "#9CA3AF" : "#556864";
        var accent = isDark ? "#818CF8" : "#0F766E";
        var accentHover = isDark ? "#6366F1" : "#115E59";
        var accentSoft = isDark ? "rgba(129,140,248,0.16)" : "#E6F4F1";
        var heroGrad = isDark
            ? "linear-gradient(135deg, #1B1F3A 0%, #2B245B 58%, #1C264A 100%)"
            : "linear-gradient(135deg, #1E3D37 0%, #265148 56%, #1D3B4D 100%)";
        var shadow = isDark
            ? "0 10px 30px rgba(0, 0, 0, 0.36)"
            : "0 4px 20px rgba(15, 38, 34, 0.06)";
        var inputBg = isDark ? "#121524" : "#FFFFFF";
        var thBg = isDark ? "#232842" : "#EDF5F3";
        var thText = isDark ? "#C7D2FE" : "#0F5E56";

        return $$"""
        /* === MCU Portal Helper v3: Material Design 3 + Modern Bento Redesign === */
        :root {
            --m3-bg: {{bgPage}};
            --m3-surface: {{bgSurface}};
            --m3-surface-alt: {{bgSurfaceAlt}};
            --m3-hover: {{bgHover}};
            --m3-border: {{borderCol}};
            --m3-border-strong: {{borderStrong}};
            --m3-text: {{textPrimary}};
            --m3-muted: {{textSecondary}};
            --m3-accent: {{accent}};
            --m3-accent-hover: {{accentHover}};
            --m3-accent-soft: {{accentSoft}};
            --m3-hero: {{heroGrad}};
            --m3-shadow: {{shadow}};
            --m3-input: {{inputBg}};
            --m3-th-bg: {{thBg}};
            --m3-th-text: {{thText}};
            color-scheme: {{(isDark ? "dark" : "light")}};
        }

        html, body {
            background-color: var(--m3-bg) !important;
            background-image: none !important;
            color: var(--m3-text) !important;
            font-family: "Segoe UI Variable", "Segoe UI", "Microsoft JhengHei UI", "Microsoft JhengHei", sans-serif !important;
            font-size: 14px !important;
            line-height: 1.55 !important;
            margin: 0 !important;
            padding: 18px 24px 36px 24px !important;
            box-sizing: border-box;
        }

        body, table, td, th, div, span, p, a, font, input, select, textarea, button {
            font-family: "Segoe UI Variable", "Segoe UI", "Microsoft JhengHei UI", "Microsoft JhengHei", sans-serif !important;
        }

        .mcu-orig-hidden, .mcu-helper-hidden-img, .mcu-att-hidden-banner {
            display: none !important;
        }

        html[data-mcu-att-pending] body {
            visibility: hidden !important;
        }

        a { color: var(--m3-accent); text-decoration: none; transition: color 0.15s ease, background-color 0.15s ease; }
        a:hover { color: var(--m3-accent-hover); }

        /* === 1. Material 3 Redesigned Default.asp Portal === */
        #mcu-m3-portal {
            max-width: 1240px;
            margin: 0 auto;
            display: flex;
            flex-direction: column;
            gap: 18px;
        }

        .m3-hero {
            background: var(--m3-hero);
            color: #FFFFFF;
            border-radius: 22px;
            padding: 26px 30px;
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 24px;
            box-shadow: 0 12px 32px rgba(0,0,0,{{(isDark ? "0.42" : "0.14")}});
            position: relative;
            overflow: hidden;
        }
        .m3-hero::after {
            content: "";
            position: absolute;
            top: -70px; right: -40px;
            width: 280px; height: 280px;
            border-radius: 50%;
            background: radial-gradient(circle, rgba(255,255,255,0.14) 0%, rgba(255,255,255,0) 70%);
            pointer-events: none;
        }
        .m3-hero-chip {
            display: inline-block;
            font-size: 11px;
            font-weight: 700;
            letter-spacing: 1.2px;
            padding: 4px 12px;
            border-radius: 999px;
            background: rgba(255,255,255,0.15);
            color: rgba(255,255,255,0.92);
            margin-bottom: 10px;
        }
        .m3-hero-title {
            margin: 0;
            font-size: 26px;
            font-weight: 700;
            color: #FFFFFF;
            letter-spacing: 0.4px;
        }
        .m3-hero-greeting {
            margin: 6px 0 0 0;
            font-size: 14.5px;
            color: rgba(255,255,255,0.84);
        }
        .m3-hero-stats {
            display: flex;
            align-items: center;
            gap: 14px;
            z-index: 1;
        }
        .m3-stat-box {
            background: rgba(255,255,255,0.12);
            border: 1px solid rgba(255,255,255,0.18);
            backdrop-filter: blur(10px);
            border-radius: 14px;
            padding: 10px 18px;
            text-align: center;
            min-width: 96px;
        }
        .m3-stat-num { display: block; font-size: 22px; font-weight: 800; color: #FFFFFF; line-height: 1.1; }
        .m3-stat-lbl { display: block; font-size: 11.5px; color: rgba(255,255,255,0.78); margin-top: 2px; }
        .m3-logout-btn {
            display: inline-flex;
            align-items: center;
            justify-content: center;
            padding: 10px 20px;
            border-radius: 999px;
            background: rgba(255,255,255,0.18);
            border: 1px solid rgba(255,255,255,0.28);
            color: #FFFFFF !important;
            font-weight: 600;
            font-size: 13.5px;
            text-decoration: none !important;
        }
        .m3-logout-btn:hover { background: rgba(239,68,68,0.85); border-color: transparent; }

        /* Embedded Login Form in Hero when logged out */
        .m3-login-slot {
            background: rgba(255,255,255,0.12);
            border: 1px solid rgba(255,255,255,0.22);
            backdrop-filter: blur(14px);
            border-radius: 16px;
            padding: 16px 20px;
            min-width: 260px;
            z-index: 1;
        }
        .m3-login-slot table { background: transparent !important; border: none !important; box-shadow: none !important; margin: 0 !important; }
        .m3-login-slot td { border: none !important; padding: 3px 0 !important; color: #FFFFFF !important; background: transparent !important; }
        .m3-login-slot input[type="text"], .m3-login-slot input[type="password"], .m3-login-slot input[type="Password"] {
            width: 100% !important;
            background: rgba(255,255,255,0.92) !important;
            color: #111827 !important;
            border: none !important;
            border-radius: 10px !important;
            padding: 8px 12px !important;
            margin-bottom: 4px;
        }
        .m3-login-slot a { color: rgba(255,255,255,0.85) !important; font-size: 12px; }
        a.m3-login-submit {
            display: flex !important;
            align-items: center;
            justify-content: center;
            width: 100%;
            height: 38px;
            margin-top: 6px;
            border-radius: 999px !important;
            background: #FFFFFF !important;
            color: #111827 !important;
            font-weight: 700 !important;
            font-size: 14px !important;
            text-decoration: none !important;
        }

        /* Material 3 Category Navigation Strip */
        .m3-navbar {
            display: flex;
            flex-wrap: wrap;
            gap: 8px;
            background: var(--m3-surface);
            border: 1px solid var(--m3-border);
            border-radius: 16px;
            padding: 8px 10px;
            box-shadow: var(--m3-shadow);
            position: relative;
            z-index: 50;
        }
        .m3-nav-group { position: relative; }
        .m3-nav-trigger {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 8px 14px !important;
            border-radius: 10px !important;
            background: transparent !important;
            color: var(--m3-text) !important;
            border: none !important;
            font-size: 13.5px !important;
            font-weight: 600 !important;
            cursor: pointer;
            transition: background-color 0.14s ease, color 0.14s ease;
        }
        .m3-nav-trigger:hover, .m3-nav-group.is-open .m3-nav-trigger {
            background: var(--m3-accent-soft) !important;
            color: var(--m3-accent) !important;
        }
        .m3-caret { font-size: 10px; opacity: 0.65; }

        .m3-dropdown {
            display: none;
            position: absolute;
            top: 100%;
            left: 0;
            min-width: 230px;
            max-height: 420px;
            overflow-y: auto;
            background: var(--m3-surface);
            border: 1px solid var(--m3-border-strong);
            border-radius: 14px;
            padding: 6px;
            box-shadow: 0 16px 36px rgba(0,0,0,{{(isDark ? "0.52" : "0.15")}});
            z-index: 200;
        }
        .m3-nav-group:hover .m3-dropdown,
        .m3-nav-group.is-open .m3-dropdown {
            display: flex;
            flex-direction: column;
            gap: 2px;
        }
        .m3-dd-group {
            font-size: 11.5px;
            font-weight: 700;
            color: var(--m3-muted);
            padding: 8px 10px 3px 10px;
            border-top: 1px solid var(--m3-border);
            margin-top: 4px;
        }
        .m3-dd-group:first-child { border-top: none; margin-top: 0; }
        .m3-dd-item {
            display: block;
            padding: 8px 12px;
            border-radius: 8px;
            color: var(--m3-text) !important;
            font-size: 13px;
            font-weight: 500;
            text-decoration: none !important;
        }
        .m3-dd-item:hover {
            background: var(--m3-hover);
            color: var(--m3-accent) !important;
        }
        .m3-dd-empty { padding: 10px 12px; font-size: 12.5px; color: var(--m3-muted); }

        /* Balanced 2-Column Material 3 Bento Grid */
        .m3-bento-grid {
            display: grid;
            grid-template-columns: minmax(0, 1.55fr) minmax(320px, 1fr);
            gap: 18px;
            align-items: start;
        }
        .m3-col-main, .m3-col-side {
            display: flex;
            flex-direction: column;
            gap: 18px;
        }

        .m3-card {
            background: var(--m3-surface);
            border: 1px solid var(--m3-border);
            border-radius: 18px;
            padding: 20px 22px;
            box-shadow: var(--m3-shadow);
        }
        .m3-card-subtle { background: var(--m3-surface-alt); }
        .m3-card-hdr {
            display: flex;
            align-items: center;
            gap: 9px;
            margin-bottom: 14px;
        }
        .m3-card-icon { font-size: 17px; }
        .m3-card-hdr h2 {
            margin: 0;
            font-size: 16px;
            font-weight: 700;
            color: var(--m3-text);
        }
        .m3-pill {
            margin-left: auto;
            font-size: 11.5px;
            font-weight: 600;
            padding: 3px 10px;
            border-radius: 999px;
            background: var(--m3-accent-soft);
            color: var(--m3-accent);
        }

        /* News List */
        .m3-news-list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 4px; }
        .m3-news-list li a {
            display: flex;
            align-items: center;
            gap: 10px;
            padding: 10px 12px;
            border-radius: 10px;
            color: var(--m3-text) !important;
            font-size: 13.5px;
            font-weight: 500;
        }
        .m3-news-list li a:hover { background: var(--m3-hover); color: var(--m3-accent) !important; }
        .m3-news-dot {
            width: 7px; height: 7px; border-radius: 50%;
            background: var(--m3-accent); flex-shrink: 0;
        }
        .m3-arrow { margin-left: auto; opacity: 0.45; font-size: 13px; }
        .m3-empty-note { margin: 4px 0; color: var(--m3-muted); font-size: 13px; }

        /* Campus Service Tonal Tiles */
        .m3-tiles-row {
            display: grid;
            grid-template-columns: repeat(4, 1fr);
            gap: 10px;
            margin-bottom: 14px;
        }
        .m3-tile {
            display: flex;
            flex-direction: column;
            align-items: center;
            justify-content: center;
            gap: 6px;
            padding: 14px 10px;
            border-radius: 14px;
            border: 1px solid var(--m3-border);
            background: var(--m3-surface-alt);
            color: var(--m3-text) !important;
            font-weight: 600;
            font-size: 13px;
            transition: transform 0.14s ease, border-color 0.14s ease, background-color 0.14s ease;
        }
        .m3-tile:hover { transform: translateY(-2px); border-color: var(--m3-accent); background: var(--m3-hover); }
        .m3-tile-icon { font-size: 22px; }

        .m3-chips-wrap { display: flex; flex-wrap: wrap; gap: 8px; }
        .m3-chip-link {
            display: inline-flex;
            align-items: center;
            padding: 6px 13px;
            border-radius: 999px;
            background: var(--m3-surface-alt);
            border: 1px solid var(--m3-border);
            color: var(--m3-text) !important;
            font-size: 12.5px;
            font-weight: 500;
        }
        .m3-chip-link:hover {
            background: var(--m3-accent-soft);
            border-color: var(--m3-accent);
            color: var(--m3-accent) !important;
        }

        /* Course List inside Portal */
        .m3-course-list { display: flex; flex-direction: column; gap: 4px; }
        .m3-course-row {
            display: flex;
            align-items: center;
            gap: 10px;
            padding: 8px 10px;
            border-radius: 10px;
            color: var(--m3-text) !important;
        }
        .m3-course-row:hover { background: var(--m3-hover); }
        .m3-class-tag {
            font-size: 11.5px;
            font-weight: 600;
            padding: 2px 8px;
            border-radius: 6px;
            background: var(--m3-surface-alt);
            border: 1px solid var(--m3-border);
            color: var(--m3-muted);
            flex-shrink: 0;
        }
        .m3-course-name { flex: 1; font-size: 13.5px; font-weight: 500; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
        .m3-course-emoji { font-size: 15px; }
        .m3-legend-bar {
            margin-top: 12px;
            padding: 8px 10px;
            border-radius: 10px;
            background: var(--m3-surface-alt);
            font-size: 12px;
            color: var(--m3-muted);
            text-align: center;
        }

        /* Compact 2-Column My Info Grid */
        .m3-myinfo-grid {
            display: grid;
            grid-template-columns: repeat(2, minmax(0, 1fr));
            gap: 7px;
        }
        .m3-myinfo-item {
            display: flex;
            align-items: center;
            padding: 8px 11px;
            border-radius: 10px;
            background: var(--m3-surface-alt);
            border: 1px solid var(--m3-border);
            color: var(--m3-text) !important;
            font-size: 12.5px;
            font-weight: 500;
            line-height: 1.3;
        }
        .m3-myinfo-item:hover {
            background: var(--m3-accent-soft);
            border-color: var(--m3-accent);
            color: var(--m3-accent) !important;
        }

        /* === 2. Balanced Material 3 Two-Pane Attendance System (att_abs/*) === */
        body.mcu-att-m3,
        body.mcu-att-m3 td[bgcolor="#B7FFC2"],
        body.mcu-att-m3 td[bgcolor="#E6FCF3"],
        body.mcu-att-m3 td[bgcolor] {
            background-color: transparent !important;
            background-image: none !important;
        }
        body.mcu-att-m3 {
            background-color: var(--m3-bg) !important;
            padding: 24px !important;
        }
        body.mcu-att-m3 > table,
        body.mcu-att-m3 table[width="750"] {
            width: 100% !important;
            max-width: 1120px !important;
            margin: 0 auto !important;
            border-collapse: separate !important;
            border-spacing: 0 !important;
        }

        /* Left Navigation Rail Card (248px) */
        body.mcu-att-m3 td[width="130"] {
            width: 248px !important;
            vertical-align: top !important;
            padding-right: 18px !important;
        }
        .m3-att-brand {
            background: var(--m3-hero);
            color: #FFFFFF;
            border-radius: 16px 16px 0 0;
            padding: 18px 18px 16px 18px;
        }
        .m3-att-brand-title { font-size: 16px; font-weight: 700; color: #FFFFFF; }
        .m3-att-brand-sub { font-size: 11.5px; color: rgba(255,255,255,0.75); margin-top: 2px; }

        .m3-att-user-header {
            display: flex;
            align-items: center;
            justify-content: space-between;
            flex-wrap: wrap;
            gap: 10px 18px;
            margin: 0 0 18px;
            padding: 16px 20px;
            background: linear-gradient(120deg, var(--m3-accent-soft), var(--m3-surface-alt));
            border: 1px solid var(--m3-border);
            border-left: 4px solid var(--m3-accent);
            border-radius: 14px;
            box-shadow: var(--m3-shadow);
        }
        .m3-att-user-header-title {
            color: var(--m3-text);
            font-size: 18px;
            font-weight: 700;
            letter-spacing: 0.2px;
        }
        .m3-att-user-identity {
            padding: 7px 12px;
            background: #E0F2FE;
            border: 1px solid #BAE6FD;
            border-radius: 10px;
            color: #0284C7;
            font-size: 13px;
            font-weight: 700;
        }
        .m3-att-user-identity-source { color: #0284C7 !important; font-weight: 700 !important; }
        .mcu-att-original-heading { display: none !important; }

        body.mcu-att-m3 td[width="130"] table {
            width: 100% !important;
            background: var(--m3-surface) !important;
            border: 1px solid var(--m3-border) !important;
            border-top: none !important;
            border-radius: 0 0 16px 16px !important;
            padding: 10px !important;
            box-shadow: var(--m3-shadow) !important;
        }
        a.m3-att-nav-btn { display: block !important; margin: 3px 0 !important; }
        .m3-att-nav-label {
            display: flex;
            align-items: center;
            gap: 10px;
            padding: 10px 14px;
            border-radius: 12px;
            color: var(--m3-text);
            font-size: 13.5px;
            font-weight: 500;
            transition: background-color 0.14s ease, color 0.14s ease;
        }
        a.m3-att-nav-btn:hover .m3-att-nav-label {
            background: var(--m3-hover);
            color: var(--m3-accent);
        }
        a.m3-att-nav-btn.is-active .m3-att-nav-label {
            background: var(--m3-accent-soft);
            color: var(--m3-accent);
            font-weight: 700;
        }

        /* Strip 9-slice border images & style Right Main Content Card */
        body.mcu-att-m3 td[background*="Images/" i] {
            background-image: none !important;
            width: 0 !important; height: 0 !important; padding: 0 !important;
        }
        body.mcu-att-m3 table[width="620"] {
            width: 100% !important;
            background: var(--m3-surface) !important;
            border: 1px solid var(--m3-border) !important;
            border-radius: 18px !important;
            padding: 26px 28px !important;
            box-shadow: var(--m3-shadow) !important;
            display: block !important;
        }
        body.mcu-att-m3 table[width="620"] > tbody { display: block; width: 100%; }
        body.mcu-att-m3 table[width="620"] > tbody > tr { display: block; width: 100%; }
        body.mcu-att-m3 table[width="620"] > tbody > tr > td { display: block; width: 100%; }

        body.mcu-att-m3 table[width="620"] table {
            width: 100% !important;
            max-width: 100% !important;
            margin: 12px 0 !important;
            border: 1px solid var(--m3-border) !important;
            border-collapse: separate !important;
            border-spacing: 0 !important;
            border-radius: 12px !important;
            background: var(--m3-surface) !important;
            box-shadow: var(--m3-shadow) !important;
        }
        body.mcu-att-m3 table[width="620"] table td,
        body.mcu-att-m3 table[width="620"] table th {
            padding: 9px 11px !important;
            border: 0 !important;
            border-bottom: 1px solid var(--m3-border) !important;
            color: var(--m3-text) !important;
            background: transparent !important;
            vertical-align: middle !important;
        }
        body.mcu-att-m3 table[width="620"] table tr:first-child td,
        body.mcu-att-m3 table[width="620"] table th {
            background: var(--m3-accent-soft) !important;
            color: var(--m3-accent) !important;
            font-weight: 700 !important;
        }
        body.mcu-att-m3 table[width="620"] table tr:nth-child(even) td {
            background: var(--m3-surface-alt) !important;
        }

        .m3-att-content-hdr {
            border-bottom: 1px solid var(--m3-border);
            padding-bottom: 14px;
            margin-bottom: 20px;
        }
        .m3-att-content-hdr h2 { margin: 0; font-size: 20px; font-weight: 700; color: var(--m3-text); }
        .m3-att-content-hdr p { margin: 4px 0 0 0; font-size: 13px; color: var(--m3-muted); }

        /* 2x2 Material 3 Bento Grid for Leave Options on abs_w1.asp */
        .m3-att-bento-grid {
            display: grid;
            grid-template-columns: repeat(2, minmax(0, 1fr));
            gap: 14px;
            margin-top: 6px;
        }
        .m3-att-bento-card {
            display: flex;
            align-items: center;
            gap: 14px;
            padding: 18px 20px;
            border-radius: 16px;
            background: var(--m3-surface-alt);
            border: 1px solid var(--m3-border);
            color: var(--m3-text) !important;
            transition: transform 0.15s ease, border-color 0.15s ease, background-color 0.15s ease, box-shadow 0.15s ease;
        }
        .m3-att-bento-card:hover {
            transform: translateY(-2px);
            background: var(--m3-hover);
            border-color: var(--m3-accent);
            box-shadow: 0 8px 20px rgba(0,0,0,{{(isDark ? "0.35" : "0.08")}});
        }
        .m3-bento-ico {
            width: 44px; height: 44px;
            border-radius: 12px;
            background: var(--m3-accent-soft);
            display: flex; align-items: center; justify-content: center;
            font-size: 22px; flex-shrink: 0;
        }
        .m3-bento-body { flex: 1; }
        .m3-bento-title { font-size: 15.5px; font-weight: 700; color: var(--m3-text); }
        .m3-bento-desc { font-size: 12.5px; color: var(--m3-muted); margin-top: 3px; }
        .m3-bento-arr { font-size: 16px; color: var(--m3-accent); font-weight: 700; }

        /* === 3. Subpages (Grades mcu221, Schedule sel2, Frames) === */
        .m3-subpage-hdr {
            display: flex; align-items: center; gap: 14px;
            background: var(--m3-hero); color: #FFFFFF;
            border-radius: 16px; padding: 18px 24px; margin-bottom: 16px;
        }
        .m3-subpage-hdr span { font-size: 26px; }
        .m3-subpage-hdr h1 { margin: 0; font-size: 20px; font-weight: 700; color: #FFFFFF; }
        .m3-subpage-hdr p { margin: 2px 0 0 0; font-size: 12.5px; color: rgba(255,255,255,0.8); }

        #ctl00_RadMenu1, .RadMenu_Vista {
            background: var(--m3-surface) !important;
            border: 1px solid var(--m3-border) !important;
            border-radius: 12px !important;
            padding: 6px 10px !important;
            margin-bottom: 14px !important;
        }
        #ctl00_RadMenu1 a { border-radius: 8px !important; padding: 6px 14px !important; color: var(--m3-text) !important; font-weight: 600 !important; }
        #ctl00_RadMenu1 a:hover { background: var(--m3-accent-soft) !important; color: var(--m3-accent) !important; }

        table.table_green_center {
            width: 100% !important;
            background: var(--m3-surface) !important;
            border: 1px solid var(--m3-border) !important;
            border-radius: 14px !important;
            padding: 14px 18px !important;
            box-shadow: var(--m3-shadow) !important;
        }
        table.table_green_center td { background: transparent !important; color: var(--m3-text) !important; border: none !important; }

        body.mcu-score-page table {
            border: 1px solid var(--m3-border-strong) !important;
            border-collapse: separate !important;
            border-spacing: 0 !important;
            border-radius: 12px !important;
            background: var(--m3-surface) !important;
            box-shadow: var(--m3-shadow) !important;
            overflow: hidden !important;
            margin: 12px 0 18px !important;
        }
        body.mcu-score-page table td,
        body.mcu-score-page table th {
            padding: 9px 12px !important;
            border: 0 !important;
            border-bottom: 1px solid var(--m3-border) !important;
            border-right: 1px solid var(--m3-border) !important;
            color: var(--m3-text) !important;
            background: transparent !important;
        }
        body.mcu-score-page table tr:first-child td,
        body.mcu-score-page table th {
            background: var(--m3-th-bg) !important;
            color: var(--m3-th-text) !important;
            font-weight: 700 !important;
        }
        body.mcu-score-page table tr:nth-child(even) td {
            background: var(--m3-surface-alt) !important;
        }

        /* Universal Form Controls & Data Tables */
        input[type="text"], input[type="password"], input[type="Password"],
        input[type="number"], input[type="email"], input[type="search"], select, textarea {
            background-color: var(--m3-input) !important;
            color: var(--m3-text) !important;
            border: 1px solid var(--m3-border-strong) !important;
            border-radius: 10px !important;
            padding: 7px 12px !important;
            font-size: 13.5px !important;
            outline: none !important;
            box-sizing: border-box;
        }
        input:focus, select:focus, textarea:focus {
            border-color: var(--m3-accent) !important;
            box-shadow: 0 0 0 3px var(--m3-accent-soft) !important;
        }
        button:not(.m3-nav-trigger), input[type="submit"], input[type="button"], input[type="reset"] {
            background: var(--m3-accent) !important;
            color: #FFFFFF !important;
            border: none !important;
            border-radius: 10px !important;
            padding: 8px 18px !important;
            font-size: 13.5px !important;
            font-weight: 600 !important;
            cursor: pointer !important;
        }
        button:not(.m3-nav-trigger):hover, input[type="submit"]:hover, input[type="button"]:hover {
            background: var(--m3-accent-hover) !important;
        }

        table[border="1"], table[bordercolor], table.GridView, #ctl00_ContentPlaceHolder1_grvShow {
            border-collapse: separate !important;
            border-spacing: 0 !important;
            background: var(--m3-surface) !important;
            border: 1px solid var(--m3-border-strong) !important;
            border-radius: 14px !important;
            overflow: hidden !important;
            box-shadow: var(--m3-shadow) !important;
            margin: 12px 0 18px 0 !important;
        }
        table[border="1"] th, table[bordercolor] tr:first-child td, #ctl00_ContentPlaceHolder1_grvShow th {
            background: var(--m3-th-bg) !important;
            color: var(--m3-th-text) !important;
            font-weight: 700 !important;
            padding: 10px 12px !important;
            border: none !important;
            border-bottom: 1px solid var(--m3-border-strong) !important;
        }
        table[border="1"] td, table[bordercolor] td, #ctl00_ContentPlaceHolder1_grvShow td {
            border: none !important;
            border-bottom: 1px solid var(--m3-border) !important;
            border-right: 1px solid var(--m3-border) !important;
            padding: 9px 12px !important;
            color: var(--m3-text) !important;
        }
        table[border="1"] tr:nth-child(even) td, #ctl00_ContentPlaceHolder1_grvShow tr:nth-child(even) td {
            background: var(--m3-surface-alt) !important;
        }
        table[border="1"] tr:hover td, #ctl00_ContentPlaceHolder1_grvShow tr:hover td {
            background: var(--m3-hover) !important;
        }

        ::-webkit-scrollbar { width: 9px; height: 9px; }
        ::-webkit-scrollbar-track { background: var(--m3-bg); }
        ::-webkit-scrollbar-thumb { background: var(--m3-border-strong); border-radius: 999px; }
        """;
    }

    private static string GetMoodleThemeCss(bool isDark)
    {
        var bg = isDark ? "#11131E" : "#F4F6F8";
        var surface = isDark ? "#191C2B" : "#FFFFFF";
        var surfaceAlt = isDark ? "#22263A" : "#F8FAFC";
        var border = isDark ? "rgba(148,163,184,0.16)" : "#E2E8F0";
        var text = isDark ? "#F3F4F6" : "#1E293B";
        var muted = isDark ? "#9CA3AF" : "#64748B";
        var accent = isDark ? "#818CF8" : "#2563EB";
        var accentHover = isDark ? "#6366F1" : "#1D4ED8";
        var navBg = isDark ? "#191C2B" : "#FFFFFF";
        var navItemHover = isDark ? "rgba(129,140,248,0.18)" : "#EFF6FF";

        return $$"""
        /* === MCU Moodle WinUI 3 Fluent Theme (Navbar Contrast Fixed) === */
        :root {
            --winui-bg: {{bg}};
            --winui-surface: {{surface}};
            --winui-surface-alt: {{surfaceAlt}};
            --winui-border: {{border}};
            --winui-text: {{text}};
            --winui-muted: {{muted}};
            --winui-accent: {{accent}};
            --winui-accent-hover: {{accentHover}};
            color-scheme: {{(isDark ? "dark" : "light")}};
        }

        html, body, #page, #page-wrapper, #topofscroll {
            background-color: var(--winui-bg) !important;
            color: var(--winui-text) !important;
            font-family: "Segoe UI Variable", "Segoe UI", "Microsoft JhengHei UI", "Microsoft JhengHei", sans-serif !important;
        }

        /* Header & Fixed Lambda2 Navbar (Overrides dark charcoal button bg cleanly!) */
        header#page-header,
        .navbar, .lambda-nav, #wrapper .header-main, .header-top,
        nav.navbar, .navbar-inner, .primary-navigation {
            background-color: {{navBg}} !important;
            background-image: none !important;
            border-bottom: 1px solid var(--winui-border) !important;
            box-shadow: 0 2px 10px rgba(0,0,0,{{(isDark ? "0.28" : "0.04")}}) !important;
        }

        /* Fix Moodle lambda2 dark charcoal nav items & dropdown toggles */
        .navbar .nav-item,
        .navbar .nav-link,
        .navbar-nav > li,
        .navbar-nav > li > a,
        .lambda-nav li,
        .lambda-nav li > a,
        .primary-navigation .navigation .nav-link {
            background-color: transparent !important;
            background-image: none !important;
            color: var(--winui-text) !important;
            border: none !important;
            border-radius: 8px !important;
            font-weight: 600 !important;
            box-shadow: none !important;
        }

        .navbar .nav-link:hover,
        .navbar-nav > li > a:hover,
        .lambda-nav li > a:hover,
        .navbar .nav-item.show > .nav-link {
            background-color: {{navItemHover}} !important;
            color: var(--winui-accent) !important;
        }

        .navbar .nav-link.active,
        .navbar-nav > li.active > a,
        .lambda-nav li.active > a {
            background-color: var(--winui-accent) !important;
            color: #FFFFFF !important;
        }

        /* Fix Moodle top-right search button & icons */
        .navbar .search-input-wrapper button,
        .navbar button[type="submit"],
        #searchform_button {
            background-color: var(--winui-accent) !important;
            color: #FFFFFF !important;
            border: none !important;
            border-radius: 8px !important;
        }

        /* Cards & Course Lists */
        .card, .block, .coursebox, .dashboard-card, #region-main, .login-container, .moodle-dialogue-wrap,
        table.generaltable, .box.generalbox {
            background-color: var(--winui-surface) !important;
            color: var(--winui-text) !important;
            border: 1px solid var(--winui-border) !important;
            border-radius: 14px !important;
            box-shadow: 0 4px 16px rgba(0,0,0,{{(isDark ? "0.32" : "0.05")}}) !important;
        }

        #region-main { padding: 20px 24px !important; }

        .card-header, .block .header, table.generaltable thead th {
            background-color: var(--winui-surface-alt) !important;
            color: var(--winui-text) !important;
            border-bottom: 1px solid var(--winui-border) !important;
            font-weight: 600 !important;
        }

        h1, h2, h3, h4, h5, h6, .h1, .h2, .h3, .h4, p, span, td, th, li, label {
            color: var(--winui-text);
        }
        .text-muted, small { color: var(--winui-muted) !important; }
        a { color: var(--winui-accent) !important; }
        a:hover { color: var(--winui-accent-hover) !important; }

        input.form-control, select.form-control, select.custom-select, textarea.form-control {
            background-color: var(--winui-surface-alt) !important;
            color: var(--winui-text) !important;
            border: 1px solid var(--winui-border) !important;
            border-radius: 8px !important;
        }
        .btn-primary, button#loginbtn, button#submit {
            background-color: var(--winui-accent) !important;
            border-color: var(--winui-accent) !important;
            color: #FFFFFF !important;
            border-radius: 8px !important;
            font-weight: 600 !important;
        }
        .btn-secondary {
            background-color: var(--winui-surface-alt) !important;
            border-color: var(--winui-border) !important;
            color: var(--winui-text) !important;
            border-radius: 8px !important;
        }

        .dropdown-menu, .popover, .modal-content {
            background-color: var(--winui-surface) !important;
            color: var(--winui-text) !important;
            border: 1px solid var(--winui-border) !important;
            border-radius: 12px !important;
        }
        .dropdown-item { color: var(--winui-text) !important; border-radius: 6px; }
        .dropdown-item:hover { background-color: {{navItemHover}} !important; color: var(--winui-accent) !important; }

        footer, #page-footer {
            background-color: var(--winui-surface) !important;
            color: var(--winui-muted) !important;
            border-top: 1px solid var(--winui-border) !important;
        }

        ::-webkit-scrollbar { width: 9px; height: 9px; }
        ::-webkit-scrollbar-track { background: var(--winui-bg); }
        ::-webkit-scrollbar-thumb { background: var(--winui-border); border-radius: 999px; }
        """;
    }
}
