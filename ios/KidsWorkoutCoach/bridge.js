'use strict';
/* Glue between the website's code (session-engine.js, program.js, app.js,
 * copied from docs/ at build time) and the SwiftUI app. Swift calls Bridge.*
 * and reads JSON back. No workout rules live here. */

/* JavaScriptCore has no URL class; the engine uses it to check demo links. */
if (typeof globalThis.URL !== 'function') {
  globalThis.URL = function (input) {
    const m = /^(https?:)\/\/([^\/?#]+)([^?#]*)(\?[^#]*)?/.exec(String(input));
    if (!m) throw new TypeError('bad url');
    const query = (m[4] || '').slice(1);
    return {
      protocol: m[1], hostname: m[2], pathname: m[3] || '/',
      searchParams: { get: name => {
        const hit = query.split('&').map(p => p.split('=')).find(p => p[0] === name);
        return hit ? decodeURIComponent(hit[1] || '') : null;
      } },
    };
  };
}

var Bridge = (function (root) {
  const App = root.KidsApp;
  const KP = root.KidsProgram;
  const SE = root.SessionEngine;
  const storage = root.NativeStorage;
  let store = null;
  let engine = null;
  let notice = null;

  function save() {
    try { storage.setItem(App.LS_KEY, JSON.stringify(store)); } catch (e) { notice = 'Progress could not be saved.'; }
  }
  const options = () => ({ storage: storage, key: App.SESSION_KEY });
  function newEngine() {
    engine = SE.create(KP.buildSession({ level: store.level, theme: store.lastTheme, avoid: store.lastMoves }), options());
  }
  const idle = () => engine.getState().status === 'idle';

  /* Each action is the website's own rule; settings only change between workouts. */
  const actions = {
    setLevel: n => { if (idle() && App.chooseLevel(store, n)) { save(); newEngine(); } },
    setTheme: id => { if (idle()) { store.lastTheme = KP.normalizeTheme(id); save(); newEngine(); } },
    advance: () => { if (idle() && App.advance(store, new Date().toISOString()).ok) { save(); newEngine(); } },
    newMix: () => { if (idle()) newEngine(); },
    finishDone: () => { if (engine.getState().status === 'finished') newEngine(); },
    confirmEnd: () => { if (engine.confirmEnd()) newEngine(); },
    tick: () => engine.tick(),
  };
  ['start', 'done', 'skip', 'skipRest', 'pause', 'resume', 'requestEnd', 'cancelEnd']
    .forEach(name => { actions[name] = () => engine[name](); });

  function logIfFinished(before) {
    const state = engine.getState();
    if (before === 'finished' || state.status !== 'finished') return;
    if (App.logFinished(store, engine.summary(), new Date(), App.moveIds(state.slots)).logged) save();
  }

  function slotView(s) {
    if (!s) return null;
    return { id: s.id, name: s.name, phase: s.phase, label: s.dose.label, timed: s.dose.kind === 'time',
      perSide: s.dose.perSide, seconds: s.dose.seconds || 0, note: s.note, caution: s.caution, demoUrl: s.demoUrl };
  }

  return {
    boot: function () {
      let raw = null;
      try { raw = storage.getItem(App.LS_KEY); } catch (e) { raw = null; }
      const loaded = App.loadStoreFromRaw(raw);
      store = loaded.state;
      notice = loaded.notice;
      if (loaded.changed) save();
      App.dropStaleSession(storage, Date.now());
      const saved = SE.load(storage, App.SESSION_KEY);
      engine = saved ? SE.fromState(saved, options()) : null;
      if (!engine) newEngine();
      return true;
    },
    act: function (name, arg) {
      const fn = actions[name];
      if (!fn) return false;
      const before = engine.getState().status;
      fn(arg);
      logIfFinished(before);
      return true;
    },
    snapshot: function () {
      const state = engine.getState();
      const now = new Date();
      const start = App.weekStart(now);
      const week = [0, 1, 2, 3, 4, 5, 6].map(i => {
        const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
        const key = App.dayKey(d);
        return { key: key, day: d.getDate(), weekday: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][i],
          today: key === App.dayKey(now), done: !!store.completions[key] };
      });
      const decision = App.advanceDecision(store);
      const summary = engine.summary();
      return JSON.stringify({
        status: state.status,
        mode: engine.mode(),
        notice: notice,
        level: store.level,
        levels: KP.LEVELS.map(l => ({ id: l.id, name: l.name, locked: l.id > store.unlockedLevel })),
        levelSessions: Math.min(App.SESSIONS_PER_LEVEL, store.levelSessions[store.level] || 0),
        sessionsNeeded: App.SESSIONS_PER_LEVEL,
        canAdvance: decision.ok,
        theme: store.lastTheme,
        themes: KP.THEMES.map(t => ({ id: t.id, name: t.name, focus: t.focus, intro: t.intro })),
        week: week,
        title: state.title,
        minutes: Math.round(SE.estimateSeconds({ slots: state.slots, transitionSec: state.transitionSec }) / 60),
        slots: state.slots.map(slotView),
        safety: state.notes,
        index: state.index,
        finishedCount: state.completedIds.length + state.skippedIds.length,
        remainingMs: engine.remainingMs(),
        restLabel: (engine.current() || {}).restLabel || 'Rest',
        completed: summary.completed,
        skipped: summary.skipped,
        elapsedMs: summary.elapsedMs,
      });
    },
  };
})(globalThis);
