(function () {
  var root = document.body.getAttribute('data-root') || '';
  // In the one-file build every page lives in window.DOC_BUNDLE, and the
  // address bar never changes: ask it where we are and to move.
  var bundle = window.DOC_BUNDLE;
  var pagePath = function () { return bundle ? '/' + bundle.current : location.pathname; };
  var linkPath = function (a) { return bundle ? '/' + bundle.resolve(a.getAttribute('href')).path : a.pathname; };
  var navigate = function (href) { if (!(bundle && bundle.go(href))) location.href = href; };

  // Theme
  var themeBtn = document.getElementById('theme-toggle');
  if (themeBtn) themeBtn.addEventListener('click', function () {
    var next = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark';
    document.documentElement.dataset.theme = next;
    try { localStorage.setItem('doc-gen-theme', next); } catch (e) {}
  });

  // Menu on small screens
  var menuBtn = document.querySelector('.menu-toggle');
  if (menuBtn) menuBtn.addEventListener('click', function () { document.body.classList.toggle('menu-open'); });

  // Copy buttons
  document.addEventListener('click', function (e) {
    var btn = e.target.closest && e.target.closest('.copy');
    if (!btn) return;
    var text = btn.getAttribute('data-copy');
    if (text == null) { var pre = btn.parentNode.querySelector('pre'); text = pre ? pre.innerText : ''; }
    var done = function () { btn.classList.add('done'); var old = btn.textContent; btn.textContent = 'Copied'; setTimeout(function () { btn.classList.remove('done'); btn.textContent = old; }, 1200); };
    if (navigator.clipboard && window.isSecureContext) { navigator.clipboard.writeText(text).then(done); }
    else { var ta = document.createElement('textarea'); ta.value = text; document.body.appendChild(ta); ta.select(); try { document.execCommand('copy'); done(); } catch (x) {} ta.remove(); }
  });

  // Headings in doc comments get a # link, like members do
  Array.prototype.forEach.call(document.querySelectorAll('.doc h2[id], .doc h3[id], .doc h4[id]'), function (h) {
    var a = document.createElement('a');
    a.className = 'anchor'; a.href = '#' + h.id; a.textContent = '#'; a.setAttribute('aria-label', 'Link to this');
    h.appendChild(a);
  });

  // Private members: hidden until the reader asks for them, and the choice
  // sticks across pages
  var privates = document.querySelectorAll('.member.private');
  var content = document.querySelector('.content');
  if (privates.length && content) {
    var showPrivate = false;
    try { showPrivate = localStorage.getItem('doc-gen-private') === '1'; } catch (e) {}
    var bar = document.createElement('label');
    bar.className = 'private-toggle';
    bar.innerHTML = '<input type="checkbox"> Show ' + privates.length + ' private ' + (privates.length === 1 ? 'member' : 'members');
    var box = bar.firstChild;
    var apply = function () {
      document.body.classList.toggle('show-private', showPrivate);
      box.checked = showPrivate;
      try { localStorage.setItem('doc-gen-private', showPrivate ? '1' : '0'); } catch (e) {}
    };
    box.addEventListener('change', function () { showPrivate = box.checked; apply(); });
    var title = content.querySelector('.title-row');
    content.insertBefore(bar, title ? title.nextSibling : content.firstChild);
    // A link straight to a private member shows them
    if (location.hash) { var target = document.getElementById(decodeURIComponent(location.hash.slice(1))); if (target && target.classList.contains('private')) showPrivate = true; }
    apply();
  }

  // Library list: written once in nav.js, shared by every page. Everything
  // starts closed; what the reader opens stays open as they move around,
  // and the list keeps its scroll position, like a sidebar on a real site.
  var side = document.querySelector('.sidebar');
  var nav = document.getElementById('nav');
  var store = {
    get: function (k, d) { try { var v = sessionStorage.getItem(k); return v == null ? d : JSON.parse(v); } catch (e) { return d; } },
    set: function (k, v) { try { sessionStorage.setItem(k, JSON.stringify(v)); } catch (e) {} }
  };
  if (nav && window.DOC_NAV) {
    nav.innerHTML = window.DOC_NAV.split('@ROOT@').join(root);
    var here = pagePath().replace(/\/index\.html$/, '/');
    var opened = store.get('doc-gen-open', {});
    var currentLib = nav.getAttribute('data-current');
    Array.prototype.forEach.call(nav.querySelectorAll('details.fold'), function (d) {
      var key = d.getAttribute('data-key');
      if (opened[key]) d.open = true;
      if (currentLib && d.getAttribute('data-lib') === currentLib) d.classList.add('current-lib');
      d.addEventListener('toggle', function () {
        if (d.open) opened[key] = 1; else delete opened[key];
        store.set('doc-gen-open', opened);
      });
    });
    Array.prototype.forEach.call(nav.querySelectorAll('a'), function (a) {
      if (a.hash) return;
      if (linkPath(a).replace(/\/index\.html$/, '/') !== here) return;
      a.classList.add('current');
      // Mark the closed sections it's in, so the way back is visible
      for (var d = a.parentElement; d && d !== nav; d = d.parentElement) {
        if (d.tagName === 'DETAILS') d.classList.add('has-current');
      }
    });
    var tools = document.createElement('div');
    tools.className = 'nav-tools';
    tools.innerHTML = '<button type="button" class="link-btn">Collapse all</button>';
    tools.firstChild.addEventListener('click', function () {
      Array.prototype.forEach.call(nav.querySelectorAll('details[open]'), function (d) { d.open = false; });
    });
    nav.insertBefore(tools, nav.firstChild);
  }
  if (side) {
    var saved = store.get('doc-gen-side-scroll', null);
    if (saved != null) side.scrollTop = saved;
    else {
      var cur = side.querySelector('a.current');
      if (cur && cur.offsetParent) side.scrollTop = cur.offsetTop - side.clientHeight / 3;
    }
    var keep = function () { store.set('doc-gen-side-scroll', side.scrollTop); };
    window.addEventListener('pagehide', keep);
    window.addEventListener('beforeunload', keep);
  }

  // "On this page": follows the reading position, opening the section
  // being read and closing it again when the reader moves on.
  var toc = document.querySelector('.toc');
  var tocLinks = toc ? Array.prototype.slice.call(toc.querySelectorAll('a[href^="#"]')) : [];
  if (toc && tocLinks.length) {
    var targets = [];
    tocLinks.forEach(function (a) {
      var el = document.getElementById(decodeURIComponent(a.getAttribute('href').slice(1)));
      if (el) targets.push({ a: a, el: el, sec: a.closest('.toc-sec') });
    });
    var setOpen = function (sec, open, byHand) {
      if (!sec || !sec.classList.contains('has-items')) return;
      sec.classList.toggle('open', open);
      if (byHand) sec.classList.toggle('pinned', open);
      var btn = sec.querySelector('.toc-twist');
      if (btn) btn.setAttribute('aria-expanded', open ? 'true' : 'false');
    };
    toc.addEventListener('click', function (e) {
      var twist = e.target.closest('.toc-twist');
      if (twist) { var sec = twist.closest('.toc-sec'); setOpen(sec, !sec.classList.contains('open'), true); return; }
      if (e.target.closest('.toc-top')) { window.scrollTo({ top: 0, behavior: 'smooth' }); history.replaceState(null, '', location.pathname + location.search); }
    });
    var activeSec = null, activeLink = null, ticking = false;
    var update = function () {
      ticking = false;
      var line = parseFloat(getComputedStyle(document.documentElement).scrollPaddingTop) || 80;
      var hit = null;
      for (var i = 0; i < targets.length; i++) {
        if (targets[i].el.getBoundingClientRect().top - line <= 4) hit = targets[i]; else if (hit) break;
      }
      // At the very bottom, the last heading may never reach the line
      if (window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 2 && targets.length) hit = targets[targets.length - 1];
      var link = hit ? hit.a : null;
      if (link === activeLink) return;
      if (activeLink) activeLink.classList.remove('active');
      activeLink = link;
      var sec = hit ? hit.sec : null;
      if (sec !== activeSec) {
        if (activeSec) { activeSec.classList.remove('reading'); if (!activeSec.classList.contains('pinned')) setOpen(activeSec, false); }
        activeSec = sec;
        if (sec) { sec.classList.add('reading'); setOpen(sec, true); }
      }
      if (!link) return;
      link.classList.add('active');
      // Keep it in view inside the outline without moving the page
      var top = link.offsetTop, h = link.offsetHeight;
      if (top < toc.scrollTop + 40 || top + h > toc.scrollTop + toc.clientHeight - 40) toc.scrollTop = top - toc.clientHeight / 3;
    };
    var onScroll = function () { if (!ticking) { ticking = true; requestAnimationFrame(update); } };
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll);
    update();

    var filter = toc.querySelector('.toc-filter');
    if (filter) filter.addEventListener('input', function () {
      var q = filter.value.trim().toLowerCase();
      Array.prototype.forEach.call(toc.querySelectorAll('.toc-sec'), function (sec) {
        var own = sec.querySelector('.toc-row a').textContent.toLowerCase().indexOf(q) >= 0;
        var any = false;
        Array.prototype.forEach.call(sec.querySelectorAll('.toc-items li'), function (li) {
          var match = !q || own || li.textContent.toLowerCase().indexOf(q) >= 0;
          li.hidden = !match;
          if (match && q) any = true;
        });
        sec.hidden = !!q && !own && !any;
        sec.classList.toggle('filtering', !!q && any);
      });
    });
  }

  // Served by `run dev doc --serve` or `--watch`? Then pages reload after
  // a rebuild and samples can run in the project.
  var served = null;
  function serverInfo() {
    if (!served) {
      served = location.protocol === 'http:' && window.fetch
        ? fetch(root + '__doc/ping', { cache: 'no-store' })
            .then(function (r) { return r.ok ? r.json() : null; })
            ['catch'](function () { return null; })
        : Promise.resolve(null);
    }
    return served;
  }
  function toast(text) {
    var t = document.createElement('div');
    t.className = 'toast';
    t.textContent = text;
    document.body.appendChild(t);
    setTimeout(function () { t.classList.add('gone'); }, 2600);
    setTimeout(function () { t.remove(); }, 3200);
  }
  function copyText(text) {
    if (navigator.clipboard && window.isSecureContext) return navigator.clipboard.writeText(text);
    var ta = document.createElement('textarea'); ta.value = text; document.body.appendChild(ta); ta.select();
    try { document.execCommand('copy'); } catch (x) {}
    ta.remove();
    return Promise.resolve();
  }

  // Back where you were after a live reload
  var back = store.get('doc-gen-reload-scroll', null);
  if (back && back.path === location.pathname) { window.scrollTo(0, back.y); }
  store.set('doc-gen-reload-scroll', null);

  function banner(message) {
    var old = document.querySelector('.build-error');
    if (old) old.remove();
    if (!message) return;
    var b = document.createElement('div');
    b.className = 'build-error';
    b.innerHTML = '<strong>The docs couldn’t be rebuilt.</strong> These are the last good ones.<pre></pre><button type="button" aria-label="Hide">×</button>';
    b.querySelector('pre').textContent = message;
    b.querySelector('button').addEventListener('click', function () { b.remove(); });
    document.body.appendChild(b);
  }

  serverInfo().then(function (info) {
    if (!info || !info.live || !window.EventSource) return;
    var events = new EventSource(root + '__doc/events');
    events.addEventListener('reload', function () {
      store.set('doc-gen-reload-scroll', { path: location.pathname, y: window.scrollY });
      if (side) store.set('doc-gen-side-scroll', side.scrollTop);
      location.reload();
    });
    events.addEventListener('build-error', function (e) { banner(e.data); });
  });

  // Run buttons on code samples
  var samples = document.querySelectorAll('.code-block[data-run]');
  if (samples.length) serverInfo().then(function (info) {
    var local = !!(info && info.run);
    Array.prototype.forEach.call(samples, function (block) { setupRun(block, local); });
  });

  function setupRun(block, local) {
    var kind = block.getAttribute('data-run');
    var src = block.getAttribute('data-src');
    var hash = block.getAttribute('data-snippet');
    var bar = document.createElement('div');
    bar.className = 'run-bar';
    var button = function (label, cls, title, onClick) {
      var b = document.createElement('button');
      b.type = 'button'; b.className = 'run-btn ' + cls; b.innerHTML = label; b.title = title;
      b.addEventListener('click', onClick);
      bar.appendChild(b);
      return b;
    };
    if (local && kind !== 'flutter') {
      button('<span class="play"></span>Run', 'primary', 'Run it in this project with dart run', function () { runLocal(block, src); });
    }
    if (kind !== 'project') {
      if (location.protocol === 'https:') {
        button(local && kind !== 'flutter' ? 'DartPad' : '<span class="play"></span>Run in DartPad', local ? '' : 'primary',
          'Run it in DartPad, here on the page', function () { dartPad(block, hash); });
      } else {
        button('Open in DartPad', local && kind !== 'flutter' ? '' : 'primary', 'Copies the code and opens DartPad, where you paste it', function () {
          copyText(src).then(function () {
            window.open('https://dartpad.dev/', '_blank', 'noopener');
            toast('Code copied: paste it into DartPad');
          });
        });
      }
    }
    if (kind === 'project' && !local) {
      var hint = document.createElement('span');
      hint.className = 'run-hint';
      hint.innerHTML = 'Uses this package: run <code>run dev doc --serve</code> to run it here';
      bar.appendChild(hint);
    }
    if (bar.childNodes.length) block.appendChild(bar);
  }

  function panel(block) {
    var out = block.querySelector('.run-out');
    if (out) return out;
    out = document.createElement('div');
    out.className = 'run-out';
    out.innerHTML = '<div class="run-head"><span class="run-status"></span>' +
      '<button type="button" class="run-stop">Stop</button><button type="button" class="run-close" aria-label="Close output">×</button></div><pre></pre>';
    out.querySelector('.run-close').addEventListener('click', function () {
      if (out.controller) out.controller.abort();
      out.remove();
    });
    block.appendChild(out);
    return out;
  }

  function runLocal(block, src) {
    var out = panel(block);
    var pre = out.querySelector('pre'), status = out.querySelector('.run-status'), stop = out.querySelector('.run-stop');
    if (out.controller) out.controller.abort();
    var controller = window.AbortController ? new AbortController() : null;
    out.controller = controller;
    pre.textContent = '';
    status.className = 'run-status running';
    status.textContent = 'Running…';
    stop.hidden = false;
    stop.onclick = function () { if (controller) controller.abort(); };
    var started = Date.now();
    var finish = function (text, cls) {
      status.className = 'run-status ' + cls;
      status.textContent = text;
      stop.hidden = true;
    };
    fetch(root + '__doc/run', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ code: src }), signal: controller ? controller.signal : undefined
    }).then(function (response) {
      if (!response.ok) return response.text().then(function (t) { pre.textContent = t; finish('Couldn’t run it', 'failed'); });
      var reader = response.body.getReader(), decoder = new TextDecoder(), text = '';
      var marker = '\u0000exit:';
      var pump = function () {
        return reader.read().then(function (chunk) {
          if (chunk.done) {
            var at = text.indexOf(marker), code = at < 0 ? null : parseInt(text.slice(at + marker.length), 10);
            pre.textContent = at < 0 ? text : text.slice(0, at);
            var secs = ((Date.now() - started) / 1000).toFixed(1) + 's';
            if (code === 0) finish('Done in ' + secs, 'ok');
            else if (code === null) finish('Stopped', 'failed');
            else finish('Exited with code ' + code + ' after ' + secs, 'failed');
            return;
          }
          text += decoder.decode(chunk.value, { stream: true });
          var shown = text.indexOf(marker);
          pre.textContent = shown < 0 ? text : text.slice(0, shown);
          pre.scrollTop = pre.scrollHeight;
          return pump();
        });
      };
      return pump();
    })['catch'](function () { finish('Stopped', 'failed'); });
  }

  function dartPad(block, hash) {
    var old = block.querySelector('.dartpad');
    if (old) { old.remove(); return; }
    var dark = document.documentElement.dataset.theme === 'dark';
    var archive = new URL(root + 'snippets/' + hash + '.tar.gz', location.href).href;
    var frame = document.createElement('div');
    frame.className = 'dartpad';
    frame.innerHTML = '<iframe title="DartPad" loading="lazy" allow="clipboard-read; clipboard-write" src="https://dartpad.dev/?embed=true&theme=' +
      (dark ? 'dark' : 'light') + '&url=' + encodeURIComponent(archive) + '"></iframe>';
    block.appendChild(frame);
  }

  // Search
  var input = document.getElementById('search');
  var box = document.getElementById('search-results');
  var index = window.DOC_INDEX || [];
  var currentLibrary = document.body.getAttribute('data-library') || '';
  var GROUPS = [
    ['types', 'Types', ['class', 'enum', 'mixin', 'extension', 'extension type', 'typedef', 'widget']],
    ['members', 'Members', ['constructor', 'property', 'method', 'operator', 'value', 'function', 'constant', 'variable']],
    ['pages', 'Libraries, modules and topics', ['library', 'module', 'category', 'tag']]
  ];
  var PREFIXES = {
    'class': ['class'], 'enum': ['enum'], 'mixin': ['mixin'], 'ext': ['extension', 'extension type'],
    'widget': ['widget'], 'typedef': ['typedef'], 'type': GROUPS[0][2],
    'fn': ['function', 'method'], 'method': ['method'], 'prop': ['property', 'variable', 'constant'],
    'ctor': ['constructor'], 'const': ['constant'], 'lib': ['library', 'module'], 'module': ['module'],
    'cat': ['category'], 'tag': ['tag']
  };
  function groupOf(kind) {
    for (var g = 0; g < GROUPS.length; g++) if (GROUPS[g][2].indexOf(kind) >= 0) return GROUPS[g][0];
    return 'members';
  }
  function esc(s) { return String(s).replace(/[&<>"']/g, function (c) { return '&#' + c.charCodeAt(0) + ';'; }); }

  // Splits a query like "class: user" into a kind filter and the words.
  function parse(raw) {
    var q = raw.trim(), kinds = null;
    var m = /^([a-z]+):\s*/i.exec(q);
    if (m && PREFIXES[m[1].toLowerCase()]) { kinds = PREFIXES[m[1].toLowerCase()]; q = q.slice(m[0].length); }
    return { q: q.toLowerCase(), kinds: kinds };
  }

  // Word starts in a name: UserRepository -> [0, 4]; user_repo -> [0, 5]
  function wordStarts(s) {
    var starts = [0];
    for (var i = 1; i < s.length; i++) {
      var c = s[i], p = s[i - 1];
      if ((c >= 'A' && c <= 'Z' && !(p >= 'A' && p <= 'Z')) || ((p === '_' || p === '.' || p === ' ' || p === '-') && c !== '_')) starts.push(i);
    }
    return starts;
  }

  // How well [name] matches [q], and which characters matched, or null.
  function match(name, q) {
    var n = name.toLowerCase();
    var dot = n.lastIndexOf('.') + 1;
    var last = n.slice(dot);
    var range = function (from, len) { var r = []; for (var i = 0; i < len; i++) r.push(from + i); return r; };
    if (n === q || last === q) return { s: 1000 - (n === q ? 0 : 20), hits: range(n === q ? 0 : dot, q.length) };
    if (last.indexOf(q) === 0) return { s: 850 - last.length, hits: range(dot, q.length) };
    if (n.indexOf(q) === 0) return { s: 800 - n.length, hits: range(0, q.length) };
    // Initials: "ur" finds UserRepository
    var starts = wordStarts(name.slice(dot)).map(function (i) { return i + dot; });
    var initials = starts.map(function (i) { return n[i]; }).join('');
    if (q.length > 1 && initials.indexOf(q) === 0) return { s: 750 - starts.length, hits: starts.slice(0, q.length) };
    // A word inside the name starts with the query: "repo" finds UserRepository
    for (var w = 1; w < starts.length; w++) {
      if (n.indexOf(q, starts[w]) === starts[w]) return { s: 650 - n.length / 10, hits: range(starts[w], q.length) };
    }
    var at = n.indexOf(q);
    if (at >= 0) return { s: 500 - at - n.length / 10, hits: range(at, q.length) };
    // Letters in order: "usrp" finds UserRepository
    var hits = [], j = 0, gaps = 0;
    for (var i = 0; i < n.length && j < q.length; i++) {
      if (n[i] === q[j]) { hits.push(i); j++; } else if (j > 0) gaps++;
    }
    if (j === q.length && gaps <= q.length * 3) return { s: 250 - gaps * 4 - n.length / 10, hits: hits };
    return null;
  }

  function search(raw, limit) {
    var p = parse(raw);
    if (!FS.q && !FS.kinds) return [];
    var results = [];
    for (var k = 0; k < index.length; k++) {
      var e = index[k];
      if (FS.kinds && FS.kinds.indexOf(e[1]) < 0) continue;
      var m = FS.q ? match(e[0], FS.q) : { s: 100, hits: [] }, why = '';
      if (!m && FS.q.length > 1 && e[5]) {
        // Parameters, categories and tags find things too, lower down
        var words = e[5].split(' ');
        for (var w = 0; w < words.length; w++) {
          var word = words[w].toLowerCase(), bare = word.replace(/^[(@#]|\)$/g, '').replace(/_/g, ' ');
          if (bare.indexOf(FS.q) === 0) {
            m = { s: 150 - bare.length, hits: [] };
            why = word[0] === '(' ? 'parameter ' + bare : word[0] === '@' ? 'in ' + bare : '#' + bare;
            break;
          }
        }
      }
      if (!m && FS.q.length > 3 && e[4] && e[4].toLowerCase().indexOf(FS.q) >= 0) { m = { s: 60, hits: [] }; why = 'in the description'; }
      if (!m) continue;
      var g = groupOf(e[1]);
      var s = m.s + (g === 'types' ? 40 : g === 'pages' ? 25 : 0) + (currentLibrary && e[2] === currentLibrary ? 20 : 0);
      results.push({ s: s, e: e, hits: m.hits, why: why, group: g });
    }
    results.sort(function (a, b) { return b.s - a.s || a.e[0].length - b.e[0].length; });
    return limit ? results.slice(0, limit) : results;
  }

  function highlight(name, hits) {
    if (!hits.length) return esc(name);
    var out = '', set = {};
    hits.forEach(function (i) { set[i] = true; });
    for (var i = 0; i < name.length; i++) out += set[i] ? '<mark>' + esc(name[i]) + '</mark>' : esc(name[i]);
    return out.replace(/<\/mark><mark>/g, '');
  }

  function resultHtml(r, active) {
    var e = r.e;
    var where = [e[2], r.why].filter(Boolean).join(' · ');
    return '<a href="' + root + e[3] + '" class="result' + (active ? ' active' : '') + '">' +
      '<span class="r-top"><span class="r-name">' + highlight(e[0], r.hits) + '</span>' +
      '<span class="r-kind k-' + esc(e[1].replace(' ', '-')) + '">' + esc(e[1]) + '</span>' +
      (where ? '<span class="r-where">' + esc(where) + '</span>' : '') + '</span>' +
      (e[4] ? '<span class="r-doc">' + esc(e[4]) + '</span>' : '') + '</a>';
  }

  // Results under a heading per group, best group first.
  function grouped(results, perGroup, filter) {
    var byGroup = {}, order = [];
    results.forEach(function (r) {
      if (filter !== 'all' && r.group !== filter) return;
      if (!byGroup[r.group]) { byGroup[r.group] = []; order.push(r.group); }
      byGroup[r.group].push(r);
    });
    var html = '', first = true;
    order.forEach(function (g) {
      var list = byGroup[g], label = GROUPS.filter(function (x) { return x[0] === g; })[0][1];
      html += '<div class="r-group"><div class="r-head">' + label + '<span>' + list.length + '</span></div>';
      list.slice(0, perGroup || list.length).forEach(function (r) { html += resultHtml(r, first); first = false; });
      html += '</div>';
    });
    return html;
  }

  function chips(results, filter) {
    var counts = { all: results.length, types: 0, members: 0, pages: 0 };
    results.forEach(function (r) { counts[r.group]++; });
    return '<div class="r-chips">' + [['all', 'All'], ['types', 'Types'], ['members', 'Members'], ['pages', 'Pages']].map(function (c) {
      return '<button type="button" data-filter="' + c[0] + '"' + (c[0] === filter ? ' class="on"' : '') + (counts[c[0]] ? '' : ' disabled') + '>' +
        c[1] + ' <span>' + counts[c[0]] + '</span></button>';
    }).join('') + '</div>';
  }

  function searchUrl(q) { return root + 'search.html?q=' + encodeURIComponent(q); }

  // The full results page
  var page = document.getElementById('search-page');
  if (page) {
    var pageFilter = 'all';
    var pageInput = document.createElement('input');
    pageInput.type = 'search'; pageInput.className = 'search-page-input'; pageInput.placeholder = 'Search names, parameters, categories and tags';
    pageInput.value = new URLSearchParams(bundle ? bundle.search : location.search).get('q') || '';
    var pageOut = document.createElement('div');
    page.innerHTML = '';
    page.appendChild(pageInput); page.appendChild(pageOut);
    var renderPage = function () {
      var results = search(pageInput.value, 0);
      if (!pageInput.value.trim()) { pageOut.innerHTML = '<p class="muted">Type to search. Start with <code>class:</code>, <code>fn:</code>, <code>prop:</code>, <code>lib:</code>, <code>cat:</code> or <code>tag:</code> to look for one kind.</p>'; return; }
      pageOut.innerHTML = chips(results, pageFilter) + (results.length ? grouped(results, 0, pageFilter) : '<p class="muted">Nothing matches “' + esc(pageInput.value) + '”.</p>');
      if (!bundle) history.replaceState(null, '', location.pathname + (pageInput.value ? '?q=' + encodeURIComponent(pageInput.value) : ''));
    };
    pageInput.addEventListener('input', renderPage);
    pageOut.addEventListener('click', function (e) {
      var b = e.target.closest('[data-filter]');
      if (b) { pageFilter = b.getAttribute('data-filter'); renderPage(); }
    });
    renderPage();
    pageInput.focus();
  }

  if (!input || !box) return;
  var active = -1, boxFilter = 'all';
  function render() {
    var q = input.value;
    if (!q.trim()) { box.hidden = true; return; }
    var results = search(q, 200);
    if (!results.length) {
      box.innerHTML = '<div class="r-empty">Nothing matches “' + esc(q) + '”</div>';
    } else {
      box.innerHTML = chips(results, boxFilter) + '<div class="r-list">' + grouped(results, 8, boxFilter) + '</div>' +
        '<a class="r-all" href="' + searchUrl(q) + '">See all results <kbd>Shift</kbd>+<kbd>Enter</kbd></a>';
    }
    active = box.querySelector('.result') ? 0 : -1;
    box.hidden = false;
  }
  function move(step) {
    var links = box.querySelectorAll('.result');
    if (!links.length) return;
    active = (active + step + links.length) % links.length;
    Array.prototype.forEach.call(links, function (a, i) { a.classList.toggle('active', i === active); });
    links[active].scrollIntoView({ block: 'nearest' });
  }
  input.addEventListener('input', render);
  input.addEventListener('focus', render);
  box.addEventListener('mousedown', function (e) {
    var b = e.target.closest('[data-filter]');
    if (b) { e.preventDefault(); boxFilter = b.getAttribute('data-filter'); render(); }
  });
  input.addEventListener('keydown', function (e) {
    if (e.key === 'ArrowDown') { e.preventDefault(); move(1); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); move(-1); }
    else if (e.key === 'Enter') {
      e.preventDefault();
      var a = box.querySelectorAll('.result')[active];
      navigate(e.shiftKey || !a ? searchUrl(input.value) : a.getAttribute('href'));
    }
    else if (e.key === 'Escape') { input.value = ''; box.hidden = true; input.blur(); }
  });
  document.addEventListener('keydown', function (e) {
    var tag = (document.activeElement && document.activeElement.tagName) || '';
    var typing = tag === 'INPUT' || tag === 'TEXTAREA';
    if ((e.key === '/' && !typing) || (e.key.toLowerCase() === 'k' && (e.ctrlKey || e.metaKey))) {
      e.preventDefault(); input.focus(); input.select();
    }
  });
  document.addEventListener('click', function (e) { if (!e.target.closest('.search')) box.hidden = true; });
})();

// Diagrams: ```mermaid blocks are drawn by mermaid.js, fetched from a CDN
// only on pages that have one. Offline, the block stays as code.
(function () {
  if (!document.body.hasAttribute('data-diagrams')) return;
  var blocks = document.querySelectorAll('.code-block[data-lang="mermaid"]');
  if (!blocks.length) return;
  var script = document.createElement('script');
  script.src = 'https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.min.js';
  script.onload = function () {
    var dark = document.documentElement.dataset.theme === 'dark';
    window.mermaid.initialize({ startOnLoad: false, theme: dark ? 'dark' : 'default', securityLevel: 'strict' });
    Array.prototype.forEach.call(blocks, function (block, i) {
      var code = block.querySelector('pre').innerText;
      window.mermaid.render('doc-diagram-' + i, code).then(function (out) {
        var figure = document.createElement('div');
        figure.className = 'diagram';
        figure.innerHTML = out.svg;
        block.parentNode.insertBefore(figure, block);
        block.hidden = true;
      }, function () { /* leave the code showing */ });
    });
  };
  document.head.appendChild(script);
})();
