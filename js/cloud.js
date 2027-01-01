// Brick Arena – Cloud über Supabase (nur außerhalb von claude.ai aktiv)
// Stellt dieselbe kleine Schnittstelle bereit, die das Spiel von claude.ai kennt:
// claude.use('user') -> {id}, claude.use('db') -> {doc(path), collection(name)}
(function () {
  if (window.claude) return; // auf claude.ai: dortige Cloud verwenden
  var URL = 'https://npqobgbynwbprbcwicji.supabase.co';
  var KEY = 'sb_publishable_ps7DyHnLme_g7o8YNOijIw_gBiLjg7M';
  var LIB = 'js/supabase-2.121.0.js';

  function loadLib() {
    return new Promise(function (res) {
      if (window.supabase && window.supabase.createClient) return res(true);
      var s = document.createElement('script'); s.src = LIB; s.async = true;
      s.onload = function () { res(!!(window.supabase && window.supabase.createClient)); };
      s.onerror = function () { res(false); };
      document.head.appendChild(s);
      setTimeout(function () { res(false); }, 10000);
    });
  }

  var ready = null;
  function start() {
    if (ready) return ready;
    ready = (async function () {
      if (!(await loadLib())) return null;
      var sb = window.supabase.createClient(URL, KEY, { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true } });
      var r = await sb.auth.getSession();
      var session = r && r.data && r.data.session;
      if (!session) {
        var a = await sb.auth.signInAnonymously();
        if (a.error) throw a.error;
        session = a.data.session;
      }
      if (!session || !session.user) return null;
      window.__baSB = sb;
      return { sb: sb, uid: session.user.id };
    })().catch(function () { return null; });
    return ready;
  }

  function errTxt(e) { var m = String((e && (e.message || e.code)) || e || ''); if (/rate|seconds|too many/i.test(m)) return 'wait'; if (/already|registered|exists/i.test(m)) return 'taken'; if (/expired|invalid|token/i.test(m)) return 'code'; if (/not found|signups not allowed|user not/i.test(m)) return 'nouser'; if (/email/i.test(m) && /invalid|format/i.test(m)) return 'bad'; return 'err:' + m.slice(0, 80); }
  function snap(obj) { return { exists: !!obj, metadata: { fromCache: false }, data: function () { return obj; } }; }
  function clampName(n) { n = String(n || 'Spieler').trim().slice(0, 16); return n || 'Spieler'; }
  function myId(c, uid) { try { return uid === c.uid && window.__baPid ? window.__baPid() : uid; } catch (e) { return uid; } }

  function makeDb(c) {
    var sb = c.sb, uid = c.uid;
    function doc(path) {
      var p = path.split('/');
      // eigener Spielstand: data/users/<id>/p
      if (p[0] === 'data') return {
        get: async function () {
          var q = await sb.from('saves').select('data').eq('user_id', uid).maybeSingle();
          if (q.error) throw q.error;
          return snap(q.data ? q.data.data : null);
        },
        set: async function (obj) {
          var q = await sb.from('saves').upsert({ user_id: uid, data: obj, updated_at: new Date().toISOString() });
          if (q.error) throw q.error;
        }
      };
      // Solo-Bestwert: solo/<pid>
      if (p[0] === 'solo') return {
        get: async function () {
          var q = await sb.from('scores').select('name,score,round').eq('user_id', uid).eq('mode', 'solo').order('score', { ascending: false }).limit(1);
          if (q.error) throw q.error;
          return snap(q.data && q.data[0] ? q.data[0] : null);
        },
        set: async function (e) {
          var q = await sb.from('scores').insert({ mode: 'solo', name: clampName(e.name), score: Math.max(0, Math.round(e.score || 0)), round: Math.max(0, Math.round(e.round || 0)) });
          if (q.error) throw q.error;
        }
      };
      // Arena-Ruhm: trophies/<pid>
      if (p[0] === 'trophies') return {
        get: async function () {
          var q = await sb.from('players').select('name,trophies').eq('user_id', uid).maybeSingle();
          if (q.error) throw q.error;
          return snap(q.data ? { name: q.data.name, tro: q.data.trophies } : null);
        },
        set: async function (e) {
          var q = await sb.from('players').upsert({ user_id: uid, name: clampName(e.name), trophies: Math.max(0, Math.round(e.tro || 0)), updated_at: new Date().toISOString() });
          if (q.error) throw q.error;
        }
      };
      throw new Error('unbekannter Pfad ' + path);
    }
    async function top(name) {
      if (name === 'trophies') {
        var q = await sb.from('players').select('user_id,name,trophies').gt('trophies', 0).order('trophies', { ascending: false }).limit(12);
        if (q.error) throw q.error;
        var all = q.data.map(function (r) { return { id: myId(c, r.user_id), tro: r.trophies, name: r.name }; });
        // 1.20: Bots aus der Datenbank spielen mit und stehen auch in der Top 5
        try {
          var qb = await sb.from('bots').select('id,name,trophies').gt('trophies', 0).order('trophies', { ascending: false }).limit(12);
          if (!qb.error && qb.data) qb.data.forEach(function (r) { all.push({ id: 'bot:' + r.id, tro: r.trophies, name: r.name }); });
        } catch (e) {}
        all.sort(function (a, b) { return b.tro - a.tro; });
        return all.slice(0, 12).map(function (r) { return { id: r.id, data: function () { return { name: r.name, tro: r.tro }; } }; });
      }
      var q2 = await sb.from('scores').select('user_id,name,score,round').eq('mode', name).order('score', { ascending: false }).limit(80);
      if (q2.error) throw q2.error;
      var seen = {}, out = [];
      q2.data.forEach(function (r) { if (seen[r.user_id] || out.length >= 10) return; seen[r.user_id] = 1; out.push({ id: myId(c, r.user_id), s: r.score, data: function () { return { name: r.name, score: r.score, round: r.round }; } }); });
      // 1.50: laufende Solo-Runden („▶ läuft“) – zählen, wenn sie höher sind als der beste fertige Lauf
      if (false && name === 'solo') { try { /* 1.53.1: „läuft“ abgeschaltet (Kevin) */
        var ql = await sb.from('solo_live').select('user_id,name,score,round').gt('updated_at', new Date(Date.now() - 7 * 864e5).toISOString()).gt('score', 0).order('score', { ascending: false }).limit(20);
        if (!ql.error && ql.data) ql.data.forEach(function (r) {
          var id = myId(c, r.user_id), best = 0; q2.data.forEach(function (x) { if (x.user_id === r.user_id && x.score > best) best = x.score; });
          if (r.score <= best) return;
          out = out.filter(function (x) { return x.id !== id; });
          out.push({ id: id, s: r.score, data: function () { return { name: r.name, score: r.score, round: r.round, lv: 1 }; } });
        });
        out.sort(function (a, b) { return b.s - a.s; });
      } catch (e) {} }
      // 1.25: Bots spielen auch Solo (eher schwach) und stehen mit in der Solo-Top-10
      if (name === 'solo') { try {
        var qs = await sb.from('bots').select('id,name,best_solo,max_round').gt('best_solo', 0).order('best_solo', { ascending: false }).limit(10);
        if (!qs.error && qs.data) qs.data.forEach(function (r) { out.push({ id: 'bot:' + r.id, s: r.best_solo, data: function () { return { name: r.name, score: r.best_solo, round: r.max_round }; } }); });
        out.sort(function (a, b) { return b.s - a.s; }); out = out.slice(0, 10);
      } catch (e) {} }
      return out;
    }
    function collection(name) {
      var api = {
        orderBy: function () { return api; },
        limit: function () { return api; },
        onSnapshot: function (ok, bad) {
          var stop = false;
          async function tick() { if (stop) return; try { ok({ docs: await top(name) }); } catch (e) { if (bad) bad(e); } }
          var last = 0, tick0 = tick;
          tick = async function () { last = Date.now(); return tick0(); };
          tick();
          // 1.24: jede Minute, solange die Rangliste zu sehen ist, sonst alle 5 Minuten (eigener Wert kommt sofort)
          var t = setInterval(function () { var live = false; try { live = window.BA_BOARD_LIVE ? window.BA_BOARD_LIVE() : true; } catch (e) {} if (document.hidden) return; if (live ? Date.now() - last >= 59500 : Date.now() - last >= 299500) tick(); }, 5000);
          document.addEventListener('visibilitychange', function () { if (!document.hidden) tick(); });
          window.addEventListener('ba-board-refresh', tick);
          return function () { stop = true; clearInterval(t); };
        }
      };
      return api;
    }
    return { doc: doc, collection: collection };
  }


  // 1.04: Ghosts und Feedback
  function int(v) { return Math.max(0, Math.round(+v || 0)); }
  window.BA_NET = {
    // 1.20: Bot-Stamm (spielt rund um die Uhr selbst) und öffentliche Profile
    bots: async function (lo, hi) {
      var c = await start(); if (!c) return [];
      // 1.46: mehr Bots laden (Abwechslung in der Lobby) und Ghost-Test-Bots erkennen
      var q = await c.sb.from('bots').select('id,name,frame,trophies,skill,gh').gte('trophies', lo).lte('trophies', hi).is('pause_until', null).limit(200);
      if (q.error) q = await c.sb.from('bots').select('id,name,frame,trophies,skill').gte('trophies', lo).lte('trophies', hi).is('pause_until', null).limit(200);
      if (q.error) q = await c.sb.from('bots').select('id,name,frame,trophies,skill').gte('trophies', lo).lte('trophies', hi).limit(200);
      if (q.error) return [];
      return (q.data || []).map(function (r) { return { id: r.id, name: clampName(r.name), fr: r.frame, tro: int(r.trophies), sk: +r.skill || 1, gh: !!r.gh }; });
    },
    rank: async function (t, nm, other) {
      var c = await start(); if (!c) return 0;
      t = Math.max(0, Math.round(+t || 0));
      // 1.45.1: bei fremden Profilen sich selbst mitzählen (sonst rutscht z. B. Platz 3 auf Platz 2)
      var q = await c.sb.rpc('ba_rank3', { t: t, nm: String(nm || ''), me: !other });
      if (q.error) q = await c.sb.rpc('ba_rank2', { t: t, nm: String(nm || '') });
      if (q.error) q = await c.sb.rpc('ba_rank', { t: t });
      if (q.error) return 0;
      return Math.max(0, +q.data || 0);
    },
    // 1.25: eigener Solo-Platz (0 = unbekannt, z. B. wenn die Datenbank-Funktion fehlt)
    rankSolo: async function (sc, nm, other) {
      var c = await start(); if (!c) return 0;
      var q = await c.sb.rpc('ba_rank_solo2', { s: Math.max(0, Math.round(+sc || 0)), nm: String(nm || ''), me: !other });
      if (q.error) q = await c.sb.rpc('ba_rank_solo', { s: Math.max(0, Math.round(+sc || 0)), nm: String(nm || '') });
      if (q.error) return 0;
      return Math.max(0, +q.data || 0);
    },
    // 1.27: technische Fehlermeldungen aus dem Spiel sammeln (ohne persönliche Daten)
    logErr: async function (msg, src, line, ver) {
      var c = await start(); if (!c) return;
      try { await c.sb.from('ba_errors').insert({ user_id: c.uid, msg: String(msg || '').slice(0, 300) || '?', src: String(src || '').slice(0, 200), line: +line || null, ver: String(ver || '').slice(0, 20), dev: String(navigator.userAgent || '').replace(/\([^)]*\)/, function (m) { return m.slice(0, 60); }).slice(0, 120) }); } catch (e) {}
    },
    // 1.27: nur für Admins (Server prüft das): wie viele spielen gerade
    adminStats: async function () {
      var c = await start(); if (!c) return null;
      var q = await c.sb.rpc('ba_admin_stats');
      return q.error ? null : q.data;
    },
    // 1.27: Diamanten-Shop (Kontostand, Inventar, Kaufen, Bezahlen über Stripe – nur für Tester bzw. wenn live)
    shopState: async function () {
      var c = await start(); if (!c) return null;
      var q = await c.sb.rpc('ba_shop_state');
      return q.error ? null : q.data;
    },
    // 1.27.2: Münzen aus gekauften Paketen abholen (Server zählt sie nur einmal aus)
    // 1.28: Abzeichen (z. B. CEO) – vergibt nur der Server
    badges: async function () {
      var c = await start(); if (!c) return null;
      var q = await c.sb.rpc('ba_badges');
      if (q.error || !q.data) return null;
      return { map: q.data, me: q.data[c.uid] || '' };
    },
    claimCoins: async function () {
      var c = await start(); if (!c) return 0;
      var q = await c.sb.rpc('ba_claim_coins');
      return q.error ? 0 : (+q.data || 0);
    },
    // 1.32: Freunde werben – eigener Code + Liste der Geworbenen (zahlt fällige Belohnungen aus), Beitritt per Code
    refState: async function () {
      var c = await start(); if (!c) return null;
      var q = await c.sb.rpc('ba_ref_state');
      return q.error ? null : q.data;
    },
    refJoin: async function (code) {
      var c = await start(); if (!c) return 'offline';
      var q = await c.sb.rpc('ba_ref_join', { code: String(code || '').slice(0, 12) });
      return q.error ? 'offline' : String(q.data || '');
    },
    shopBuy: async function (item) {
      var c = await start(); if (!c) return { ok: false, err: 'offline' };
      var q = await c.sb.rpc('ba_shop_buy', { item: String(item || '') });
      return q.error ? { ok: false, err: 'db' } : q.data;
    },
    shopPay: async function (action, arg) {
      var c = await start(); if (!c) return { ok: false, err: 'offline' };
      try {
        var body = action === 'checkout' ? { action: 'checkout', pack: arg } : { action: 'confirm', sid: arg };
        var q = await c.sb.functions.invoke('shop', { body: body });
        if (q.error) { var d = null; try { d = await q.error.context.json(); } catch (e) {} return d || { ok: false, err: 'net' }; }
        return q.data;
      } catch (e) { return { ok: false, err: 'net' }; }
    },
    // 1.22: Namen ändern über die Datenbank ('ok' | 'taken' | 'wait:<s>' | 'bad'); ohne Datenbank-Update immer 'ok'
    rename: async function (n) {
      var c = await start(); if (!c) return 'offline';
      var q = await c.sb.rpc('ba_rename', { nm: clampName(n) });
      if (q.error) return /ba_rename/.test(q.error.message || '') || q.error.code === 'PGRST202' ? 'ok' : 'offline';
      return String(q.data || 'ok');
    },
    // 1.22: Ergebnis eines Arena-Matches für die Bots aus der Lobby melden
    report: async function (ids, places, scores) {
      var c = await start(); if (!c) return 0;
      try {
        var q = scores ? await c.sb.rpc('ba_match_report', { ids: ids, places: places, scores: scores.map(function (v) { return Math.max(0, Math.round(+v || 0)); }) }) : null;
        if (!q || q.error) q = await c.sb.rpc('ba_match_report', { ids: ids, places: places });
        return q.error ? 0 : (+q.data || 0);
      } catch (e) { return 0; }
    },
    // 1.44.1: Wochen-Rekord (echte Wochen-Bestwerte aller Spieler + Bots, Auszahlung montags)
    // Season-Modus Bollwerk: alle Aufrufe laufen über geprüfte Server-Funktionen (ba_sb_*)
    sbRpc: async function (fn, args) {
      if (!/^ba_sb_[a-z]+$/.test(fn)) return null;
      var c = await start(); if (!c) return null;
      try { var q = await c.sb.rpc(fn, args || {}); return q.error ? null : q.data; } catch (e) { return null; }
    },
    weekState: async function () {
      var c = await start(); if (!c) return null;
      try { var q = await c.sb.rpc('ba_week_state'); return q.error ? null : q.data; } catch (e) { return null; }
    },
    // 1.23: Freunde und Postfach
    // 1.40: Live (Supabase Realtime) – wer ist online/in der Arena, Zuschauen, Arena mit Freunden
    live: {
      chans: {},
      me: async function () { var c = await start(); return c ? c.uid : null; },
      // eigener Online-Status (alle Spieler auf einem gemeinsamen Kanal)
      online: async function (info, onSync) {
        var c = await start(); if (!c) return null; var L = window.BA_NET.live;
        if (!L.on) {
          L.on = c.sb.channel('ba-online', { config: { presence: { key: c.uid } } });
          L.on.on('presence', { event: 'sync' }, function () { try { onSync && onSync(L.state()); } catch (e) {} });
          await new Promise(function (r) { var d = 0; L.on.subscribe(function (st) { if (!d && (st === 'SUBSCRIBED' || st === 'CHANNEL_ERROR' || st === 'TIMED_OUT')) { d = 1; r(); } }); setTimeout(function () { if (!d) { d = 1; r(); } }, 8000); });
        }
        try { await L.on.track(info || {}); } catch (e) {}
        return c.uid;
      },
      state: function () { var L = window.BA_NET.live, out = {}; if (!L.on) return out; var st = L.on.presenceState(); for (var k in st) { var a = st[k]; if (a && a.length) out[k] = a[a.length - 1]; } return out; },
      // beliebiger Kanal: abonnieren + Nachrichten empfangen
      sub: async function (name, onMsg) {
        var c = await start(); if (!c) return null; var L = window.BA_NET.live;
        if (L.chans[name]) { L.chans[name].cb = onMsg; return L.chans[name].ch; }
        var ch = c.sb.channel(name, { config: { broadcast: { self: false } } }), rec = { ch: ch, cb: onMsg };
        ch.on('broadcast', { event: '*' }, function (m) { try { rec.cb && rec.cb(m.event, m.payload || {}); } catch (e) {} });
        L.chans[name] = rec;
        await new Promise(function (r) { var d = 0; ch.subscribe(function (st) { if (!d && (st === 'SUBSCRIBED' || st === 'CHANNEL_ERROR' || st === 'TIMED_OUT')) { d = 1; r(); } }); setTimeout(function () { if (!d) { d = 1; r(); } }, 8000); });
        return ch;
      },
      send: async function (name, ev, payload) {
        var L = window.BA_NET.live, rec = L.chans[name];
        if (!rec) { await L.sub(name, null); rec = L.chans[name]; }
        try { await rec.ch.send({ type: 'broadcast', event: ev, payload: payload || {} }); return true; } catch (e) { return false; }
      },
      unsub: async function (name) { var L = window.BA_NET.live, rec = L.chans[name]; if (!rec) return; delete L.chans[name]; try { var c = await start(); c && c.sb.removeChannel(rec.ch); } catch (e) {} }
    },
    // 1.40.4: einmalige Ruhm-Korrektur durch den Admin abholen (-1 = nichts da)
    troFix: async function () { var c = await start(); if (!c) return -1; var q = await c.sb.rpc('ba_tro_fix_take'); return q.error ? -1 : (+q.data); },
    friends: async function () {
      var c = await start(); if (!c) return null;
      var q = await c.sb.rpc('ba_friends_get'); if (q.error) return null;
      return Array.isArray(q.data) ? q.data : [];
    },
    friendAdd: async function (t) { var c = await start(); if (!c) return 'offline'; var q = await c.sb.rpc('ba_friend_add', { target: String(t) }); return q.error ? 'offline' : String(q.data || ''); },
    friendAnswer: async function (id, ok) { var c = await start(); if (!c) return; await c.sb.rpc('ba_friend_answer', { fid: +id, accept: !!ok }); },
    friendRemove: async function (id) { var c = await start(); if (!c) return; await c.sb.rpc('ba_friend_remove', { fid: +id }); },
    // 1.24: Konto ohne Zwang – Spielstand mit E-Mail sichern (6-stelliger Code), auf neuem Gerät wieder anmelden
    acc: async function () { var c = await start(); if (!c) return null; try { var r = await c.sb.auth.getUser(); var u = r && r.data && r.data.user; if (!u) return null; return { uid: u.id, email: u.email || (u.new_email ? '' : ''), pending: u.new_email || '', anon: !u.email }; } catch (e) { return null; } },
    linkStart: async function (email) { var c = await start(); if (!c) return 'offline'; var r = await c.sb.auth.updateUser({ email: String(email).trim().toLowerCase() }); if (r.error) return errTxt(r.error); return 'ok'; },
    linkVerify: async function (email, code) { var c = await start(); if (!c) return 'offline'; var r = await c.sb.auth.verifyOtp({ email: String(email).trim().toLowerCase(), token: String(code).trim(), type: 'email_change' }); if (r.error) return errTxt(r.error); return 'ok'; },
    loginStart: async function (email) { var c = await start(); if (!c) return 'offline'; var r = await c.sb.auth.signInWithOtp({ email: String(email).trim().toLowerCase(), options: { shouldCreateUser: false } }); if (r.error) return errTxt(r.error); return 'ok'; },
    loginVerify: async function (email, code) { var c = await start(); if (!c) return { err: 'offline' }; var r = await c.sb.auth.verifyOtp({ email: String(email).trim().toLowerCase(), token: String(code).trim(), type: 'email' }); if (r.error) return { err: errTxt(r.error) }; var uid = r.data && r.data.user && r.data.user.id; var q = await c.sb.from('saves').select('data').eq('user_id', uid).maybeSingle(); return { uid: uid, save: q && q.data ? q.data.data : null }; },
    pushSave: async function (uid, obj) { var c = await start(); if (!c) return false; var q = await c.sb.from('saves').upsert({ user_id: uid, data: obj, updated_at: new Date().toISOString() }); return !q.error; },
    friendsSeen: async function () { var c = await start(); if (!c) return; try { await c.sb.rpc('ba_friends_seen'); } catch (e) {} },
    tick: async function () {
      var c = await start(); if (!c) return;
      try { await c.sb.rpc('ba_bot_tick'); } catch (e) {}
    },
    profile: async function (id) {
      var c = await start(); if (!c) return null;
      var q;
      if (String(id).indexOf('bot:') === 0) { q = await c.sb.from('bots').select('name,frame,trophies,peak,swins,wins,games,best_solo,max_round,last_active,last5').eq('id', +String(id).slice(4)).maybeSingle(); if (q.error) q = await c.sb.from('bots').select('name,frame,trophies,peak,swins,wins,games,best_solo,max_round,last_active').eq('id', +String(id).slice(4)).maybeSingle(); if (q.data) { q.data.bot = 1; } if (q.error) q = await c.sb.from('bots').select('name,frame,trophies,peak,swins,wins,games,best_solo,max_round').eq('id', +String(id).slice(4)).maybeSingle(); }
      else {
        // 1.21: Ruhm und Solo-Rekord kommen immer aus den Ranglisten-Tabellen (gibt es für jeden Spieler, auch ohne neues Profil)
        var rs = await Promise.all([
          c.sb.from('profiles').select('name,frame,trophies,peak,swins,wins,games,best_solo,max_round,updated_at,xp,last5,emb,pbg,title,vit').eq('user_id', id).maybeSingle().then(function (r) { return r.error ? c.sb.from('profiles').select('name,frame,trophies,peak,swins,wins,games,best_solo,max_round,updated_at').eq('user_id', id).maybeSingle() : r; }),
          c.sb.from('players').select('name,trophies').eq('user_id', id).maybeSingle(),
          c.sb.from('scores').select('name,score,round').eq('user_id', id).eq('mode', 'solo').order('score', { ascending: false }).limit(1)
        ]);
        var pr = rs[0].data || null, pl = rs[1].data || null, sc = rs[2].data && rs[2].data[0] || null;
        if (!pr && !pl && !sc) return null;
        if (pr && pr.name === 'Spieler' && (pl || sc)) pr.name = (pl && pl.name) || sc.name;
        var r0 = pr || { name: (pl && pl.name) || (sc && sc.name) || 'Spieler', frame: 'basic', trophies: 0, peak: 0, swins: 0, wins: 0, games: 0, best_solo: 0, max_round: 0 };
        if (pl) { r0.trophies = pl.trophies; r0.peak = Math.max(r0.peak || 0, pl.trophies || 0); }
        if (sc) { r0.best_solo = Math.max(r0.best_solo || 0, sc.score || 0); r0.max_round = Math.max(r0.max_round || 0, sc.round || 0); }
        q = { data: r0, error: null, part: !pr };
      }
      if (q.error || !q.data) return null;
      var r = q.data;
      return { em: r.emb || '', pbg: r.pbg || '', ti: r.title || '', vit: Array.isArray(r.vit) ? r.vit : [], part: !!q.part, la: r.last_active || r.updated_at || null, l5: Array.isArray(r.last5) ? r.last5 : null, xp: r.bot ? (int(r.games) * 30 + int(r.wins) * 40) : (r.xp != null ? int(r.xp) : null), name: clampName(r.name), fr: r.frame, tro: int(r.trophies), peak: int(r.peak), swins: int(r.swins), wins: int(r.wins), games: int(r.games), best: int(r.best_solo), round: int(r.max_round) };
    },
    // 1.46: eigener Top-3-Zähler vom Server (für die Siegquote)
    myTop3: async function () {
      var c = await start(); if (!c) return null;
      var q = await c.sb.from('profiles').select('top3').eq('user_id', c.uid).maybeSingle();
      if (q.error || !q.data) return null;
      return int(q.data.top3);
    },
    saveProfile: async function (p) {
      var c = await start(); if (!c) return;
      var row = { user_id: c.uid, name: clampName(p.name), frame: String(p.fr || 'basic').slice(0, 12), trophies: int(p.tro), peak: int(p.peak), swins: int(p.swins), wins: int(p.wins), top3: int(p.top3), games: int(p.games), best_solo: int(p.best), max_round: int(p.round), updated_at: new Date().toISOString() };
      var row2 = Object.assign({ xp: int(p.xp), last5: Array.isArray(p.l5) ? p.l5.slice(0, 10) : [], emb: p.em ? String(p.em).slice(0, 20) : null, pbg: p.pbg ? String(p.pbg).slice(0, 20) : null, title: p.ti ? String(p.ti).slice(0, 20) : null, vit: Array.isArray(p.vit) ? p.vit.slice(0, 3) : null }, row);
      var q = await c.sb.from('profiles').upsert(row2);
      if (q.error) q = await c.sb.from('profiles').upsert(row);
      if (q.error) throw q.error;
    },
    ghosts: async function (lo, hi) {
      var c = await start(); if (!c) return [];
      var q = await c.sb.from('ghosts').select('user_id,name,tro,curve').gte('tro', lo).lte('tro', hi).order('created_at', { ascending: false }).limit(60);
      if (q.error) throw q.error;
      return (q.data || []).filter(function (r) { return r.user_id !== c.uid; }).map(function (r) { return { u: r.user_id, name: clampName(r.name), tro: r.tro, curve: (r.curve || []).map(function (v) { return Math.max(0, +v || 0); }) }; });
    },
    // 1.50: laufende Solo-Runde melden / beenden
    soloLive: async function (s, r) { var c = await start(); if (!c) return; try { await c.sb.rpc('ba_solo_live', { s: Math.max(0, Math.round(+s || 0)), r: Math.max(0, Math.round(+r || 0)) }); } catch (e) {} },
    soloLiveEnd: async function () { var c = await start(); if (!c) return; try { await c.sb.rpc('ba_solo_live_end'); } catch (e) {} },
    saveGhost: async function (g) {
      var c = await start(); if (!c) return;
      var curve = (g.curve || []).slice(0, 200).map(function (v) { return Math.max(0, Math.round(+v || 0)); });
      var q = await c.sb.from('ghosts').insert({ name: clampName(g.name), tro: Math.max(0, Math.round(g.tro || 0)), place: Math.min(10, Math.max(1, g.place | 0)), curve: curve, dbl: !!g.dbl });
      if (q.error) throw q.error;
    },
    feedback: async function (f) {
      var c = await start(); if (!c) throw new Error('offline');
      var q = await c.sb.from('feedback').insert({ kind: f.kind, text: String(f.text || '').slice(0, 2000), version: String(f.version || '').slice(0, 20), device: String(f.device || '').slice(0, 300), mode: String(f.mode || '').slice(0, 100) });
      if (q.error) throw q.error;
    }
  };
  window.claude = {
    use: async function (name) {
      if (name !== 'db' && name !== 'user') return null;
      var c = await start();
      if (!c) return null;
      if (name === 'user') return { id: async function () { return c.uid; } };
      return makeDb(c);
    }
  };
})();
