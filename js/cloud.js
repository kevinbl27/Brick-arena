// Brick Arena – Cloud über Supabase (nur außerhalb von claude.ai aktiv)
// Stellt dieselbe kleine Schnittstelle bereit, die das Spiel von claude.ai kennt:
// claude.use('user') -> {id}, claude.use('db') -> {doc(path), collection(name)}
(function () {
  if (window.claude) return; // auf claude.ai: dortige Cloud verwenden
  var URL = 'https://npqobgbynwbprbcwicji.supabase.co';
  var KEY = 'sb_publishable_ps7DyHnLme_g7o8YNOijIw_gBiLjg7M';
  var LIB = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/dist/umd/supabase.js';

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
        var q = await sb.from('players').select('user_id,name,trophies').gte('trophies', 1500).order('trophies', { ascending: false }).limit(5);
        if (q.error) throw q.error;
        return q.data.map(function (r) { return { id: myId(c, r.user_id), data: function () { return { name: r.name, tro: r.trophies }; } }; });
      }
      var q2 = await sb.from('scores').select('user_id,name,score,round').eq('mode', name).order('score', { ascending: false }).limit(80);
      if (q2.error) throw q2.error;
      var seen = {}, out = [];
      q2.data.forEach(function (r) { if (seen[r.user_id] || out.length >= 10) return; seen[r.user_id] = 1; out.push({ id: myId(c, r.user_id), data: function () { return { name: r.name, score: r.score, round: r.round }; } }); });
      return out;
    }
    function collection(name) {
      var api = {
        orderBy: function () { return api; },
        limit: function () { return api; },
        onSnapshot: function (ok, bad) {
          var stop = false;
          async function tick() { if (stop) return; try { ok({ docs: await top(name) }); } catch (e) { if (bad) bad(e); } }
          tick();
          var t = setInterval(tick, 30000);
          document.addEventListener('visibilitychange', function () { if (!document.hidden) tick(); });
          window.addEventListener('ba-board-refresh', tick);
          return function () { stop = true; clearInterval(t); };
        }
      };
      return api;
    }
    return { doc: doc, collection: collection };
  }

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
