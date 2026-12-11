// Momentum — interactive web prototype.
// Mirrors the Flutter screens (Today, New task, routine logging, Calendar,
// Record, Account, How to use) with sample data. Nothing is saved or sent.
(() => {
  'use strict';

  // ── Helpers ────────────────────────────────────────────────────────────────
  const $ = (s) => document.querySelector(s);
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const MON3 = MONTHS.map((m) => m.slice(0, 3));
  const DAY3 = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const DAYFULL = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const sameDay = (a, b) => a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
  const fmtDate = (d) => `${DAY3[d.getDay()]}, ${d.getDate()} ${MON3[d.getMonth()]}`;
  const hm24 = (m) => `${String(Math.floor(m / 60) % 24).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
  const hm12 = (m) => { const h = Math.floor(m / 60) % 24; return `${h % 12 || 12}:${String(m % 60).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`; };
  const fmtMins = (m) => { const h = Math.floor(m / 60), r = m % 60; return h && r ? `${h}h ${r}m` : h ? `${h}h` : `${r}m`; };
  let uid = 100;
  const nextId = () => ++uid;
  // Small seeded random so the sample history looks the same on every visit.
  const seeded = (seed) => () => { seed = (seed * 9301 + 49297) % 233280; return seed / 233280; };

  // ── Sample state ───────────────────────────────────────────────────────────
  const S = {
    tab: 'today',
    stack: [], // pushed screens: newTask | newRoutine | howTo | whatIs
    streak: 5,
    sugOpen: true,
    suggestions: [
      { id: 1, title: 'Face exercise', label: 'Every day' },
      { id: 2, title: 'Stretch for 10 minutes', label: 'Mon, Wed, Fri' },
    ],
    tasks: [
      { id: 3, title: 'Call mom', effort: 'medium', reminder: 18 * 60 + 30, done: false },
      { id: 4, title: 'Read 20 pages', effort: 'low', done: false },
      { id: 5, title: 'Submit report', effort: 'high', done: true },
    ],
    upcoming: [{ id: 6, title: 'Renew passport', date: new Date(today.getTime() + 3 * 864e5) }],
    upOpen: false,
    carried: [
      { id: 7, title: 'Pay electricity bill', days: 2 },
      { id: 8, title: 'Book dentist appointment', days: 1 },
    ],
    recovery: [
      { id: 9, title: '10-minute walk', level: 1, for: 'Book dentist appointment', points: 2, done: false },
      { id: 10, title: 'Plan tomorrow on paper', level: 2, for: 'Pay electricity bill', points: 3, done: false },
    ],
    routines: [
      { id: 11, name: 'Workout', mins: 30, start: 18 * 60 + 30, logs: [] },
      { id: 12, name: 'Sleeping', mins: 480, start: 23 * 60 + 45, logs: [{ s: 23 * 60 + 50, e: 7 * 60 + 2, m: 432 }] },
    ],
    openRoutine: null,
    logForm: false,
    pick: { start: null, end: null },
    calMonth: new Date(today.getFullYear(), today.getMonth(), 1),
    calSel: today,
    form: null,
  };

  // ── Score: same rules as scoreProvider (app_providers.dart) ──────────────────
  const W = { low: 1, medium: 2, high: 3 };
  function score() {
    let tasks = 0;
    const total = S.tasks.reduce((a, t) => a + W[t.effort], 0);
    if (total) tasks = Math.round((S.tasks.filter((t) => t.done).reduce((a, t) => a + W[t.effort], 0) / total) * 50);
    let routines = 0;
    if (S.routines.length) {
      const sum = S.routines.reduce((a, r) => {
        const logged = r.logs.reduce((x, l) => x + l.m, 0);
        return a + Math.min(1, Math.max(0, logged / r.mins / 0.75));
      }, 0);
      routines = Math.round((sum / S.routines.length) * 40);
    }
    const consistency = tasks + routines > 0 ? Math.round((Math.min(S.streak, 7) / 7) * 10) : 0;
    const recovery = Math.min(5, S.recovery.filter((t) => t.done).reduce((a, t) => a + t.points, 0));
    return { tasks, routines, consistency, recovery, today: tasks + routines + consistency + recovery };
  }

  // ── Building blocks ────────────────────────────────────────────────────────
  const icon = (n, cls = 'mi') => `<span class="${cls}" aria-hidden="true">${n}</span>`;
  const check = (on, violet) => `<span class="check${violet ? ' violet' : ''}${on ? ' on' : ''}">${icon('check')}</span>`;
  const sectionHead = (title, detail, action = '') => `
    <div class="section-head"><div class="t"><h2 class="h-medium">${title}</h2>${detail ? `<span class="d">${detail}</span>` : ''}</div>${action}</div>`;

  function gauge(v) {
    // 270° arc from bottom-left, violet → blue, like ScoreGauge.
    const r = 39.35, c = 2 * Math.PI * r, arc = c * 0.75, fill = arc * Math.min(1, v / 100);
    return `<div class="gauge"><svg viewBox="0 0 86 86" width="86" height="86">
      <defs><linearGradient id="gg" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stop-color="#B5A0FF"/><stop offset="1" stop-color="#568BFF"/></linearGradient></defs>
      <circle cx="43" cy="43" r="${r}" fill="none" stroke="#3B3848" stroke-width="7.3" stroke-linecap="round" stroke-dasharray="${arc} ${c}" transform="rotate(135 43 43)"/>
      ${v > 0 ? `<circle cx="43" cy="43" r="${r}" fill="none" stroke="url(#gg)" stroke-width="7.3" stroke-linecap="round" stroke-dasharray="${fill} ${c}" transform="rotate(135 43 43)" style="transition:stroke-dasharray .45s ease"/>` : ''}
    </svg><div class="num"><b>${v}</b><span>score</span></div></div>`;
  }

  // ── Today ─────────────────────────────────────────────────────────────────
  function todayScreen() {
    const sc = score();
    const h = now.getHours();
    const greet = h >= 5 && h < 12 ? 'Good morning' : h >= 12 && h < 17 ? 'Good afternoon' : 'Good evening';
    const left = S.tasks.filter((t) => !t.done).length;
    const logged = S.routines.filter((r) => r.logs.length).length;
    const line = (l, v, m) => `<div class="score-line"><span class="l">${l}</span><span><b>${v}</b><span class="m">${m ? ` / ${m}` : ''}</span></span></div>`;

    const parts = [];
    parts.push(`<div class="today-head"><div class="greet">${greet}</div><div class="row"><h1 class="display">Today</h1><span class="date">${fmtDate(today)}</span></div></div>`);
    parts.push(`<div class="card score-card" data-act="scoreInfo">${gauge(sc.today)}<div class="score-lines">
      ${line('Tasks', sc.tasks, 50)}${line('Routines', sc.routines, 40)}${line('Consistency', sc.consistency, 10)}${sc.recovery ? line('Recovery bonus', sc.recovery, 0) : ''}
      <div class="streak-row">${icon('local_fire_department')}<span>${S.streak}-day streak</span></div></div></div>`);

    if (S.suggestions.length) {
      parts.push(`<div><div class="group-label tappable" data-act="toggleSug"><span class="t">Suggested for today · ${S.suggestions.length}</span>
        <button class="link-sm" data-act="toast" data-msg="Repeat templates: edit or pause what gets suggested.">Manage</button>${icon('keyboard_arrow_down', 'mi chev' + (S.sugOpen ? ' up' : ''))}</div>
        ${S.sugOpen ? `<div class="group" style="margin-top:8px">${S.suggestions.map((t) => `<div class="sug-row"><div class="tx"><div class="w600">${esc(t.title)}</div><div class="body-s" style="margin-top:2px">${t.label}</div></div>
          <button class="quiet" data-act="skipSug" data-id="${t.id}">Skip</button><button class="row-btn primary" data-act="addSug" data-id="${t.id}">Add</button></div>`).join('')}</div>` : ''}</div>`);
    }

    parts.push(`<div>${sectionHead('Tasks', S.tasks.length ? (left ? `${left} of ${S.tasks.length} left` : 'all done') : '')}
      <div class="group raised">${S.tasks.length ? '' : '<div class="empty-note">Nothing planned yet.</div>'}
      ${S.tasks.map((t) => `<div class="task-row${t.done ? ' done' : ''}">
        <div class="check-hit" data-act="toggleTask" data-id="${t.id}" role="checkbox" aria-checked="${t.done}" aria-label="${esc(t.title)}">${check(t.done)}</div>
        <div class="row-text"><div class="row-title">${esc(t.title)}</div><div class="row-meta">${t.effort[0].toUpperCase() + t.effort.slice(1)}${t.reminder != null ? ' · ' + hm12(t.reminder) : ''}</div></div>
        <button class="icon-btn" aria-label="Edit task" data-act="toast" data-msg="Tap a task for details, or edit its effort, reminder and date.">${icon('edit', 'mo')}</button></div>`).join('')}
      <div class="add-row" data-act="push" data-screen="newTask">${icon('add')}<span>Add a task</span></div></div></div>`);

    if (S.carried.length) {
      parts.push(`<div>${sectionHead('Carried over', 'from earlier days')}<div class="group">
        ${S.carried.map((t) => `<div class="carried-row"><div class="tx"><div class="row-title">${esc(t.title)}</div>
          <span class="tag pill ${t.days >= 2 ? 'warning' : ''}">${t.days >= 2 ? `Day ${t.days} of 3 · expires tomorrow` : `Day ${t.days} of 3`}</span></div>
          <button class="row-btn wash" data-act="bring" data-id="${t.id}">Add to today</button></div>`).join('')}</div></div>`);
    }

    if (S.recovery.length) {
      const allDone = S.recovery.every((t) => t.done);
      parts.push(`<div>${sectionHead('Recovery', allDone ? 'all done' : 'keeps your streak safe')}<div class="group violet">
        ${S.recovery.map((t) => `<div class="task-row tappable${t.done ? ' done' : ''}" data-act="toggleRec" data-id="${t.id}">
          <div class="check-hit">${check(t.done, true)}</div>
          <div class="row-text"><div class="row-title">${esc(t.title)}</div><div class="row-meta" style="color:var(--text-2)">Level ${t.level} · for “${esc(t.for)}”</div></div>
          <span class="tag pill ${t.done ? '' : 'violet'}" style="margin-left:8px">+${t.points}</span></div>`).join('')}</div></div>`);
    }

    if (S.upcoming.length) {
      parts.push(`<div><div class="group-label tappable" data-act="toggleUp">${icon('event', 'mo')}<span class="t">Upcoming · ${S.upcoming.length}</span>${icon('keyboard_arrow_down', 'mi chev' + (S.upOpen ? ' up' : ''))}</div>
        ${S.upOpen ? `<div class="group" style="margin-top:8px">${S.upcoming.map((t) => `<div class="sug-row" style="height:54px"><div class="tx">${esc(t.title)}</div><span class="body-s">${fmtDate(t.date)}</span></div>`).join('')}</div>` : ''}</div>`);
    }

    const action = `<div style="display:flex;align-items:center"><button class="quiet" data-act="toast" data-msg="Manage: edit, reorder or delete your routines.">Manage</button>
      <button class="icon-btn" style="color:var(--accent-text)" aria-label="New routine" data-act="push" data-screen="newRoutine">${icon('add')}</button></div>`;
    parts.push(`<div>${sectionHead('Routines', S.routines.length ? `${logged} of ${S.routines.length} logged` : '', action)}${S.routines.map(routineCard).join('')}</div>`);

    return `<div class="screen with-nav" id="scroller"><div class="status-gap"></div><div class="pad sections rise">${parts.join('')}</div></div>`;
  }

  function routineCard(r) {
    const open = S.openRoutine === r.id;
    const total = r.logs.reduce((a, l) => a + l.m, 0);
    const meta = `${fmtMins(r.mins)} · ${hm24(r.start)} – ${hm24(r.start + r.mins)}`;
    let panel = '';
    if (open && (S.logForm || !r.logs.length)) {
      const { start, end } = S.pick;
      let dur = '';
      if (start != null && end != null) { let d = end - start; if (d < 0) d += 1440; dur = `<div class="dur">Duration: ${fmtMins(d)}</div>`; }
      const tb = (k, label, v) => `<button class="time-box${v != null ? ' set' : ''}" data-act="pickTime" data-k="${k}" data-id="${r.id}"><div class="label-s">${label}</div><div class="v">${v != null ? hm12(v) : 'Tap to set'}</div></button>`;
      panel = `<div class="panel"><div class="div"></div><div class="label-m">Log actual time</div>
        <div class="time-row">${tb('start', 'Started', start)}${icon('arrow_forward')}${tb('end', 'Finished', end)}</div>${dur}
        <div class="btn-row"><button class="btn ghost full" style="flex:1" data-act="cancelLog">Cancel</button>
        <button class="btn primary full" style="flex:2" data-act="saveLog" data-id="${r.id}" ${start != null && end != null ? '' : 'disabled'}>Save log</button></div></div>`;
    } else if (open) {
      panel = `<div class="panel"><div class="div"></div><div class="label-m">Today's sessions</div><div style="margin-top:6px">
        ${r.logs.map((l, i) => `<div class="session"><span class="dot"></span><span class="tx">${hm24(l.s)} – ${hm24(l.e)}  ·  ${fmtMins(l.m)}</span>
          <button class="icon-btn" aria-label="Remove this session" data-act="delLog" data-id="${r.id}" data-i="${i}">${icon('close')}</button></div>`).join('')}</div>
        <div class="btn-row" style="margin-top:12px"><button class="btn ghost" style="flex:1" data-act="closeRoutine">Close</button>
        <button class="btn secondary" style="flex:2" data-act="logAgain">${icon('add')}Log again</button></div></div>`;
    }
    return `<div class="routine${open ? ' open' : ''}"><div class="top" data-act="toggleRoutine" data-id="${r.id}">
      <div class="r1"><div class="tx"><div class="row-title">${esc(r.name)}</div><div class="body-s" style="margin-top:3px">${meta}</div></div>
      ${r.logs.length ? `<span class="logged">${icon('check')}Logged</span>` : `<button class="row-btn wash">Log time</button>`}</div>
      <div class="prog-head"><span>Progress</span><span>${fmtMins(total)} / ${fmtMins(r.mins)}</span></div>
      <div class="bar"><i style="width:${Math.min(100, (total / r.mins) * 100)}%"></i></div></div>${panel}</div>`;
  }

  // ── New task ──────────────────────────────────────────────────────────────
  function newTaskScreen() {
    const f = S.form;
    const can = f.title.trim().length > 0;
    const when = (k, label, ic) => `<button class="pill${f.when === k ? ' on' : ''}" data-act="setWhen" data-v="${k}">${ic ? icon(ic) : ''}${label}</button>`;
    const reps = f.effort === 'medium' ? 'Repeats at +15m and +45m if not completed' : f.effort === 'high' ? 'Repeats at +10m, +30m, and +60m if not completed' : '';
    return `<div class="screen" id="scroller"><div class="status-gap"></div>
      <div class="appbar"><button class="icon-btn" aria-label="Back" data-act="pop">${icon('arrow_back')}</button><h1 class="h-small">New task</h1></div>
      <div class="pad rise" style="padding-top:20px">
        <div><label class="field-label" for="t-title">Task title</label><input id="t-title" class="input" placeholder="What do you need to do?" autocapitalize="sentences" value="${esc(f.title)}" maxlength="60"></div>
        <div style="margin-top:20px"><label class="field-label" for="t-notes">Notes</label><textarea id="t-notes" class="input" rows="3" placeholder="Optional details...">${esc(f.notes)}</textarea></div>
        <div style="margin-top:24px"><span class="field-label" style="margin-bottom:10px">Effort required</span><div class="chips">
          ${['low', 'medium', 'high'].map((e) => `<button class="chip${f.effort === e ? ' on' : ''}" data-act="setEffort" data-v="${e}">${e[0].toUpperCase() + e.slice(1)}</button>`).join('')}</div></div>
        <div style="margin-top:24px"><span class="field-label" style="margin-bottom:10px">When</span><div class="pills">${when('today', 'Today')}${when('tomorrow', 'Tomorrow')}${when('pick', 'Pick date', 'calendar_today')}</div></div>
        <div class="sec-card" style="margin-top:24px"><div class="r"><span class="w600" style="font-size:14px">Task reminder</span><button class="switch${f.reminderOn ? ' on' : ''}" role="switch" aria-checked="${f.reminderOn}" aria-label="Task reminder" data-act="toggleReminder"></button></div>
          <div class="caption" style="margin-top:4px">Get a notification at your chosen time.</div>
          ${f.reminderOn ? `<button class="select-time${f.reminder != null ? ' set' : ''}" data-act="pickReminder">${icon('alarm')}<span>${f.reminder != null ? hm12(f.reminder) : 'Select time'}</span><span class="sp"></span>${icon('chevron_right')}</button>
            ${f.reminder != null ? `<div class="hint">Reminder ${f.when === 'today' ? 'today' : f.when === 'tomorrow' ? 'tomorrow' : 'on the chosen day'} at ${hm12(f.reminder)}</div>${reps ? `<div class="hint m">${reps}</div>` : ''}` : ''}` : ''}</div>
        <div class="sec-card" style="margin-top:16px"><div class="r"><span class="w600" style="font-size:14px">Repeat this task</span><button class="switch${f.repeat ? ' on' : ''}" role="switch" aria-checked="${f.repeat}" aria-label="Repeat this task" data-act="toggleRepeat"></button></div>
          <div class="caption" style="margin-top:4px">Creates a daily suggestion template.</div>
          ${f.repeat ? `<div class="days">${['M', 'T', 'W', 'T', 'F', 'S', 'S'].map((d, i) => `<button class="${f.days.includes(i) ? 'on' : ''}" data-act="toggleDay" data-i="${i}">${d}</button>`).join('')}</div>` : ''}</div>
        <div class="btn-row" style="margin-top:28px"><button class="btn ghost" style="flex:1" data-act="pop">Cancel</button><button class="btn primary" style="flex:2" data-act="saveTask" ${can ? '' : 'disabled'}>Add task</button></div>
      </div></div>`;
  }

  // ── New routine ───────────────────────────────────────────────────────────
  function newRoutineScreen() {
    const f = S.form;
    const can = f.name.trim().length > 0;
    return `<div class="screen" id="scroller"><div class="status-gap"></div>
      <div class="appbar"><button class="icon-btn" aria-label="Back" data-act="pop">${icon('arrow_back')}</button><h1 class="h-small">New routine</h1></div>
      <div class="pad rise" style="padding-top:20px">
        <div><label class="field-label" for="r-name">Routine name</label><input id="r-name" class="input" placeholder="e.g. Morning walk" value="${esc(f.name)}" maxlength="40"></div>
        <div style="margin-top:24px"><span class="field-label" style="margin-bottom:10px">Duration</span><div class="pills">
          ${[15, 30, 45, 60, 90].map((m) => `<button class="pill${f.mins === m ? ' on' : ''}" data-act="setMins" data-v="${m}">${fmtMins(m)}</button>`).join('')}</div></div>
        <div style="margin-top:24px"><span class="field-label" style="margin-bottom:10px">Planned start</span>
          <button class="select-time set" style="margin-top:0;background:var(--surface)" data-act="pickRoutineStart">${icon('schedule')}<span>${hm12(f.start)}</span><span class="sp"></span>${icon('chevron_right')}</button></div>
        <div class="caption" style="margin-top:14px;line-height:1.5">It shows up on Today every day. Log the time you actually spent; 75% of the goal counts as full.</div>
        <div class="btn-row" style="margin-top:28px"><button class="btn ghost" style="flex:1" data-act="pop">Cancel</button><button class="btn primary" style="flex:2" data-act="saveRoutine" ${can ? '' : 'disabled'}>Create routine</button></div>
      </div></div>`;
  }

  // ── Calendar ──────────────────────────────────────────────────────────────
  const history = {};
  (function buildHistory() {
    const rnd = seeded(7);
    const pool = ['Call the bank', 'Grocery run', 'Finish slides', 'Reply to emails', 'Water the plants', 'Read 20 pages', 'Clean the desk', 'Plan the week', 'Pay rent', 'Fix the bike'];
    for (let i = 1; i <= 120; i++) {
      const d = new Date(today.getTime() - i * 864e5);
      if (rnd() < 0.12) continue; // a few quiet days
      const mood = rnd(); // some days go well, some don't
      const n = 2 + Math.floor(rnd() * 3);
      const tasks = [];
      const picks = pool.slice();
      for (let k = 0; k < n; k++) tasks.push({ title: picks.splice(Math.floor(rnd() * picks.length), 1)[0], done: rnd() < 0.3 + mood * 0.65 });
      const workout = rnd() < 0.25 + mood * 0.6 ? 20 + Math.floor(rnd() * 3) * 5 : 0;
      const sleep = 300 + Math.floor(rnd() * 12) * 15;
      const doneShare = tasks.filter((t) => t.done).length / tasks.length;
      const s = Math.round(doneShare * 50 + ((Math.min(1, workout / 30 / 0.75) + Math.min(1, sleep / 480 / 0.75)) / 2) * 40 + 7);
      history[d.toDateString()] = { score: Math.min(100, s), tasks, routines: [{ name: 'Workout', m: workout, plan: 30 }, { name: 'Sleeping', m: sleep, plan: 480 }] };
    }
  })();
  const heat = (s) => (s == null ? '#2E2B3A' : s >= 75 ? '#568BFF' : s >= 50 ? '#4A6CD0' : s >= 25 ? '#3A4F8E' : '#2F3A5E');
  const scoreOf = (d) => { if (sameDay(d, today)) { const t = score().today; return t > 0 ? t : null; } return history[d.toDateString()]?.score ?? null; };

  function calendarScreen() {
    const m = S.calMonth;
    const isCurrent = m.getFullYear() === today.getFullYear() && m.getMonth() === today.getMonth();
    const first = (m.getDay() + 6) % 7;
    const days = new Date(m.getFullYear(), m.getMonth() + 1, 0).getDate();
    const cells = [];
    for (let i = 0; i < first; i++) cells.push('<div></div>');
    const scores = [];
    for (let d = 1; d <= days; d++) {
      const date = new Date(m.getFullYear(), m.getMonth(), d);
      const future = date > today;
      const s = future ? null : scoreOf(date);
      if (s != null) scores.push(s);
      const isToday = sameDay(date, today);
      const sel = S.calSel && sameDay(date, S.calSel);
      const bg = future ? 'transparent' : heat(s);
      const fg = future ? '' : s != null && s >= 75 ? 'color:#10182A' : 'color:#F0EEF5';
      cells.push(`<div class="cell${isToday ? ' today' : ''}${sel ? ' sel' : ''}${future ? ' future' : ''}" ${future ? '' : `data-act="selDay" data-d="${d}" role="button" aria-label="${DAYFULL[date.getDay()]} ${d} ${MONTHS[m.getMonth()]}"`}><div style="background:${bg};${fg}">${d}</div></div>`);
    }
    const summary = scores.length ? `${scores.length} active ${scores.length === 1 ? 'day' : 'days'} · average ${Math.round(scores.reduce((a, b) => a + b, 0) / scores.length)}` : 'No active days yet';
    return `<div class="screen with-nav" id="scroller"><div class="status-gap"></div><div class="pad rise" style="padding-top:20px">
      <div class="month-head"><div class="tx"><h1 class="display">${MONTHS[m.getMonth()]}</h1><div class="body-s" style="margin-top:2px">${m.getFullYear() === today.getFullYear() ? summary : m.getFullYear() + ' · ' + summary}</div></div>
        <button class="arrow" aria-label="Previous month" data-act="month" data-v="-1">${icon('chevron_left')}</button>
        <button class="arrow" aria-label="Next month" data-act="month" data-v="1" ${isCurrent ? 'disabled' : ''}>${icon('chevron_right')}</button></div>
      <div class="card" style="margin-top:20px;padding:16px 14px 14px"><div class="wk"><span>M</span><span>T</span><span>W</span><span>T</span><span>F</span><span>S</span><span>S</span></div>
        <div class="grid">${cells.join('')}</div>
        <div class="legend">Less&nbsp;${['#2E2B3A', '#2F3A5E', '#3A4F8E', '#4A6CD0', '#568BFF'].map((c) => `<i style="background:${c}"></i>`).join('')}&nbsp;More</div></div>
      <div class="day-box">${dayDetails()}</div></div></div>`;
  }

  function dayDetails() {
    const d = S.calSel;
    if (!d) return '<div class="body-s" style="font-size:15px;padding-bottom:8px">Tap a day to see what you did.</div>';
    const isToday = sameDay(d, today);
    const title = isToday ? `Today, ${d.getDate()} ${MON3[d.getMonth()]}` : `${DAYFULL[d.getDay()]}, ${d.getDate()} ${MON3[d.getMonth()]}`;
    let data;
    if (isToday) {
      data = { score: score().today, tasks: S.tasks.map((t) => ({ title: t.title, done: t.done })), routines: S.routines.map((r) => ({ name: r.name, m: r.logs.reduce((a, l) => a + l.m, 0), plan: r.mins })) };
    } else data = history[d.toDateString()];
    if (!data || (isToday && data.score === 0)) {
      return `<div class="hd"><span class="h-small">${title}</span></div><div class="body-s" style="font-size:15px;padding-bottom:8px">${isToday ? 'Nothing done yet today.' : 'No activity for this day.'}</div>`;
    }
    return `<div class="hd"><span class="h-small">${title}</span><span class="tag pill accent">Score ${data.score}</span></div>
      <div class="sub-label">Tasks</div>
      ${data.tasks.map((t) => `<div class="dline">${icon(t.done ? 'check_circle' : 'radio_button_unchecked', 'mi" style="color:' + (t.done ? 'var(--accent)' : 'var(--disabled)'))}<span class="tx" style="${t.done ? '' : 'color:var(--text-2)'}">${esc(t.title)}</span></div>`).join('')}
      <div class="sub-label">Routines</div>
      ${data.routines.map((r) => `<div class="dline"><span class="tx">${r.name}</span><span class="w600" style="font-size:14px;color:${r.m ? 'var(--text)' : 'var(--muted)'}">${r.m ? fmtMins(r.m) : 'Not logged'}</span></div><div class="caption" style="margin:-8px 0 6px">Planned ${fmtMins(r.plan)}</div>`).join('')}`;
  }

  // ── Record ────────────────────────────────────────────────────────────────
  function recordScreen() {
    const mon = new Date(today.getTime() - ((today.getDay() + 6) % 7) * 864e5);
    const span = (a, b) => (a.getMonth() === b.getMonth() ? `${a.getDate()} – ${b.getDate()} ${MON3[b.getMonth()]}` : `${a.getDate()} ${MON3[a.getMonth()]} – ${b.getDate()} ${MON3[b.getMonth()]}`);
    const lastMon = new Date(mon.getTime() - 7 * 864e5);
    const ranges = [
      ['This week', span(mon, new Date(mon.getTime() + 6 * 864e5))],
      ['Last week', span(lastMon, new Date(lastMon.getTime() + 6 * 864e5))],
      ['This month', MONTHS[today.getMonth()]],
      ['Last month', MONTHS[(today.getMonth() + 11) % 12]],
      ['Custom range', 'Pick dates'],
    ];
    // Year activity: 26 weeks back, columns of 7 days.
    const start = new Date(today.getTime() - (26 * 7 + ((today.getDay() + 6) % 7)) * 864e5);
    const cells = [];
    for (let d = new Date(start); d <= today; d = new Date(d.getTime() + 864e5)) cells.push(`<i style="background:${heat(scoreOf(d))}"></i>`);
    return `<div class="screen with-nav" id="scroller"><div class="status-gap"></div><div class="pad rise" style="padding-top:20px">
      <h1 class="display">Record</h1>
      <div class="card ins-card" style="margin-top:22px" data-act="toast" data-msg="Insights: score trend, best days, routine reliability and more.">
        <div class="ins-ic">${icon('insights')}</div><div style="flex:1"><div class="row-title">Insights</div><div class="body-s" style="margin-top:2px">Trends, best days, top routines</div></div>
        <span class="tag violet">PRO</span>${icon('chevron_right')}</div>
      <div style="margin-top:28px">${sectionHead('Period summary')}<div class="group">
        ${ranges.map(([l, h]) => `<div class="range-row" data-act="toast" data-msg="${l}: your score, tasks done and routine time for that period."><span class="tx">${l}</span><span class="hint2">${h}</span>${icon('chevron_right', 'mi" style="color:var(--text-2)')}</div>`).join('')}</div></div>
      <div style="margin-top:28px"><div class="section-head"><div class="t"><h2 class="h-medium">Year activity</h2></div><span class="body-s">${today.getFullYear()}</span></div>
        <div class="card" style="padding:16px"><div class="heat">${cells.join('')}</div>
        <div class="legend">Less&nbsp;${['#2E2B3A', '#2F3A5E', '#3A4F8E', '#4A6CD0', '#568BFF'].map((c) => `<i style="background:${c}"></i>`).join('')}&nbsp;More</div></div></div>
    </div></div>`;
  }

  // ── Account (settings) + How to use ───────────────────────────────────────
  function accountScreen() {
    const item = (label, act, extra = '', red) => `<div class="set-row tappable" style="padding:0 20px;border-bottom:1px solid var(--border)" data-act="${act}" ${extra}><span class="tx" style="${red ? 'color:#F08E91' : ''}">${label}</span>${icon('chevron_right')}</div>`;
    const t = (m) => `data-msg="${m}"`;
    return `<div class="screen with-nav" id="scroller"><div class="status-gap"></div>
      <div style="padding:24px 20px 20px" class="rise"><h1 class="display">Account</h1><div style="color:var(--muted);margin-top:4px">Guest account</div></div>
      ${item('What is MOMENTUM', 'push', 'data-screen="whatIs"')}
      ${item('How to use MOMENTUM', 'push', 'data-screen="howTo"')}
      ${item('Notification settings', 'toast', t('Active days and hours, which reminders you get, and their tone.'))}
      ${item('Repeat templates', 'toast', t('Tasks that come back as suggestions on the days you pick.'))}
      ${item('Pro subscription', 'toast', t('Pro unlocks Insights and longer history.'))}
      ${item('Data export', 'toast', t('Export everything you have logged, any time.'))}
      ${item('Delete data or account', 'toast', t('You can delete your data or your whole account from here.'), true)}
      <div style="text-align:center;margin-top:32px" class="caption">3.0.0</div><div style="height:16px"></div></div>`;
  }

  const HOW = [
    ['PENDING TASKS', 'Add what needs to happen today', 'Tap + to add a task. Give it a title, set an effort level, and optionally a reminder time. To plan ahead, set a future date — it won\'t show up until that day. Keep the list short.', 'Reply to Priya · Medium · Reminder at 2 PM'],
    ['CARRY-OVER', 'Unfinished tasks follow you forward', 'Any task you don\'t complete is automatically moved to the next day. It stays for up to 3 days. Miss it all 3 days and it expires permanently. You don\'t need to do anything — carry-over is automatic.', 'Day 1 skipped · Day 2 skipped · Day 3 last chance · expired'],
    ['ROUTINES', 'Set once, log every day', 'Create a routine with a name, start time, and duration. It appears in your today view every day automatically. To log it, tap it and enter how much time you actually spent. No need to recreate it — just log it daily.', 'Gym: 6 AM · 60 min planned · logged 45 min · partial credit'],
    ['SCORES', 'Points weighted by how hard you worked', 'Your daily score is out of 100: tasks (50 pts), routines (40 pts), consistency (10 pts). Task points are weighted by effort — a hard task carries 3× the weight of an easy one. Completing 1 hard task earns more than completing 2 easy ones.', ''],
    ['STREAKS', 'Paused before it breaks', 'Your streak grows when you complete at least 70% of today\'s tasks. If recovery tasks expire, your streak is paused — not immediately broken. You have 3 days to complete your recovery and resume. Ignore all 3 days and the streak resets to zero.', '12-day streak · recovery expires · paused · 3 days ignored · streak resets'],
    ['DAILY RESET', 'Your day ends at 2:30 AM', 'At 2:30 AM the app closes out your day — logs your score, carries over unfinished tasks, and starts fresh. If you\'re still awake past midnight, your current day continues until 2:30 AM.', 'Still awake at 1 AM? You\'re still on today until 2:30 AM'],
  ];
  const WHAT = [
    ['Tasks do not disappear if ignored.', 'Skipping something doesn\'t resolve it. Unfinished tasks carry forward until you face them.'],
    ['A small daily list beats a giant backlog.', 'Four tasks you can actually do beats forty you\'ll avoid. Momentum limits your list by design.'],
    ['Three days is honest.', 'When a task carries over, you get three days to finish it. That window is honesty — it reflects how long things actually take.'],
    ['Routines are commitments, not tasks.', 'Sleep, work, exercise — these aren\'t things you complete, they\'re time you reserve. Momentum tracks them separately so your task list stays clean.'],
    ['Streaks and scores are a mirror, not a judge.', 'They show you how your days are going so you can adjust — not to make you feel bad about a slow one.'],
  ];
  function howToScreen() {
    return `<div class="screen" id="scroller"><div class="status-gap"></div>
      <div class="appbar"><button class="icon-btn" aria-label="Back" data-act="pop">${icon('arrow_back')}</button><h1 class="h-small">How to use</h1></div>
      <div class="pad rise" style="padding-top:6px">${HOW.map(([k, h, p, c]) => `<div class="card how"><div class="k">${k}</div><h3>${h}</h3><p>${p}</p>${c ? `<span class="tag pill accent">${c}</span>` : ''}</div>`).join('')}</div></div>`;
  }
  function whatIsScreen() {
    return `<div class="screen" id="scroller"><div class="status-gap"></div>
      <div class="appbar"><button class="icon-btn" aria-label="Back" data-act="pop">${icon('arrow_back')}</button><h1 class="h-small">What is MOMENTUM</h1></div>
      <div class="pad rise" style="padding-top:6px">${WHAT.map(([h, p], i) => `<div class="card how"><div class="k">0${i + 1}</div><h3>${h}</h3><p>${p}</p></div>`).join('')}</div></div>`;
  }

  // ── Shell ─────────────────────────────────────────────────────────────────
  function nav() {
    const it = (tab, outl, fill, label) => `<button class="nav-item${S.tab === tab ? ' on' : ''}" data-act="tab" data-v="${tab}" aria-label="${label}">${S.tab === tab ? icon(fill) : icon(outl, outl === fill ? 'mi' : 'mo')}<span>${label}</span></button>`;
    return `<nav class="nav" aria-label="Main">${it('today', 'home', 'home', 'Today')}${it('calendar', 'calendar_month', 'calendar_month', 'Calendar')}
      <div class="fab-slot"><button class="fab" aria-label="Add" data-act="addSheet">${icon('add')}</button></div>
      ${it('record', 'bar_chart', 'bar_chart', 'Record')}${it('account', 'settings', 'settings', 'Settings')}</nav>`;
  }

  let keepScroll = false;
  function render() {
    const top = S.stack[S.stack.length - 1];
    const prev = $('#scroller');
    const y = keepScroll && prev ? prev.scrollTop : 0;
    let html;
    if (top === 'newTask') html = newTaskScreen();
    else if (top === 'newRoutine') html = newRoutineScreen();
    else if (top === 'howTo') html = howToScreen();
    else if (top === 'whatIs') html = whatIsScreen();
    else html = ({ today: todayScreen, calendar: calendarScreen, record: recordScreen, account: accountScreen }[S.tab])() + nav();
    $('#view').innerHTML = html;
    const sc = $('#scroller');
    if (sc) {
      if (keepScroll) { sc.scrollTop = y; sc.querySelectorAll('.rise').forEach((e) => e.classList.remove('rise')); }
    }
    keepScroll = false;
  }
  const update = () => { keepScroll = true; render(); };

  // ── Overlays ──────────────────────────────────────────────────────────────
  let snackTimer;
  function toast(msg, action) {
    const el = $('#snack');
    el.innerHTML = `<span class="tx">${esc(msg)}</span>${action ? `<button data-act="snackAction">${action.label}</button>` : ''}`;
    el._action = action && action.fn;
    el.classList.add('show');
    clearTimeout(snackTimer);
    snackTimer = setTimeout(() => el.classList.remove('show'), 3000);
  }
  function openSheet(html) {
    $('#sheet').innerHTML = `<div class="grab"></div>${html}`;
    $('#scrim').hidden = false; $('#sheet').hidden = false;
    requestAnimationFrame(() => { $('#scrim').classList.add('show'); $('#sheet').classList.add('show'); });
  }
  function closeSheet() {
    $('#scrim').classList.remove('show'); $('#sheet').classList.remove('show');
    setTimeout(() => { $('#scrim').hidden = true; $('#sheet').hidden = true; }, 220);
  }
  // Time picker: quarter-hour slots, grouped around a sensible hour.
  let timeCb = null;
  function timeSheet(title, around, current, cb) {
    timeCb = cb;
    const base = Math.max(0, Math.min(1440 - 16 * 15, Math.round((around - 120) / 15) * 15));
    const slots = [];
    for (let i = 0; i < 16; i++) slots.push(base + i * 15);
    openSheet(`<h2 class="h-medium">${title}</h2><div class="times">${slots.map((m) => `<button class="${current === m ? 'on' : ''}" data-act="timePicked" data-v="${m}">${hm12(m)}</button>`).join('')}</div>
      <div class="btn-row" style="margin-top:18px"><button class="btn ghost full" data-act="closeSheet">Cancel</button></div>`);
  }

  // ── Actions ───────────────────────────────────────────────────────────────
  const byId = (list, id) => list.find((x) => x.id === +id);
  const A = {
    tab(el) { S.tab = el.dataset.v; S.stack = []; render(); },
    push(el) {
      const s = el.dataset.screen;
      if (s === 'newTask') S.form = { title: '', notes: '', effort: 'medium', when: 'today', reminderOn: false, reminder: null, repeat: false, days: [0, 1, 2, 3, 4, 5, 6] };
      if (s === 'newRoutine') S.form = { name: '', mins: 30, start: 7 * 60 };
      S.stack.push(s); closeSheet(); render();
      if (s === 'newTask') setTimeout(() => $('#t-title')?.focus(), 250);
      if (s === 'newRoutine') setTimeout(() => $('#r-name')?.focus(), 250);
    },
    pop() { S.stack.pop(); render(); },
    toast(el) { toast(el.dataset.msg); },
    scoreInfo() { const s = score(); toast(`Score ${s.today}: tasks ${s.tasks}, routines ${s.routines}, consistency ${s.consistency}${s.recovery ? `, recovery +${s.recovery}` : ''}.`); },
    toggleSug() { S.sugOpen = !S.sugOpen; update(); },
    toggleUp() { S.upOpen = !S.upOpen; update(); },
    addSug(el) {
      const t = byId(S.suggestions, el.dataset.id);
      S.suggestions = S.suggestions.filter((x) => x !== t);
      S.tasks.push({ id: nextId(), title: t.title, effort: 'low', done: false });
      update(); toast(`“${t.title}” added to today`);
    },
    skipSug(el) {
      const t = byId(S.suggestions, el.dataset.id);
      S.suggestions = S.suggestions.filter((x) => x !== t); update();
    },
    toggleTask(el) {
      const t = byId(S.tasks, el.dataset.id); t.done = !t.done; update();
      if (S.tasks.every((x) => x.done)) toast('All tasks done. Nice work today.');
    },
    bring(el) {
      const t = byId(S.carried, el.dataset.id);
      if (S.tasks.some((x) => x.title.toLowerCase() === t.title.toLowerCase())) return toast(`“${t.title}” already exists for today`);
      S.carried = S.carried.filter((x) => x !== t);
      S.tasks.push({ id: t.id, title: t.title, effort: 'medium', done: false, carried: true });
      update(); toast(`“${t.title}” moved to today`);
    },
    toggleRec(el) { const t = byId(S.recovery, el.dataset.id); t.done = !t.done; update(); },
    toggleRoutine(el, ev) {
      const r = byId(S.routines, el.dataset.id);
      const wasOpen = S.openRoutine === r.id;
      S.openRoutine = wasOpen ? null : r.id;
      S.logForm = !r.logs.length; S.pick = { start: null, end: null };
      update();
    },
    pickTime(el) {
      const r = byId(S.routines, el.dataset.id); const k = el.dataset.k;
      const around = k === 'start' ? r.start : (S.pick.start ?? r.start) + r.mins;
      timeSheet(k === 'start' ? 'Started' : 'Finished', around % 1440, S.pick[k], (m) => { S.pick[k] = m; update(); });
    },
    timePicked(el) { closeSheet(); timeCb && timeCb(+el.dataset.v); },
    closeSheet() { closeSheet(); },
    cancelLog() {
      const r = byId(S.routines, S.openRoutine);
      if (r && r.logs.length) S.logForm = false; else S.openRoutine = null;
      update();
    },
    saveLog(el) {
      const r = byId(S.routines, el.dataset.id);
      let d = S.pick.end - S.pick.start; if (d < 0) d += 1440;
      r.logs.push({ s: S.pick.start, e: S.pick.end, m: d });
      S.logForm = false; S.openRoutine = null; S.pick = { start: null, end: null };
      update(); toast(`${r.name}: ${fmtMins(d)} logged`);
    },
    logAgain() { S.logForm = true; S.pick = { start: null, end: null }; update(); },
    closeRoutine() { S.openRoutine = null; update(); },
    delLog(el) {
      const r = byId(S.routines, el.dataset.id); const [log] = r.logs.splice(+el.dataset.i, 1);
      if (!r.logs.length) S.logForm = true;
      update();
      toast('Session removed', { label: 'Undo', fn: () => { r.logs.splice(+el.dataset.i, 0, log); S.logForm = false; update(); } });
    },
    snackAction() { const el = $('#snack'); el.classList.remove('show'); el._action && el._action(); },
    addSheet() {
      openSheet(`<h2 class="h-medium">Add</h2><div class="group" style="margin-top:14px;padding:0">
        <div class="sheet-opt" data-act="push" data-screen="newTask"><span class="ic">${icon('check_box', 'mo')}</span><div><div class="w600">Add task</div><div class="body-s">Something to get done</div></div></div>
        <div class="sheet-opt" data-act="push" data-screen="newRoutine" style="border-top:1px solid var(--border-subtle)"><span class="ic">${icon('layers', 'mo')}</span><div><div class="w600">Add routine</div><div class="body-s">A recurring part of your day</div></div></div></div>`);
    },
    // new task form
    setEffort(el) { S.form.effort = el.dataset.v; update(); },
    setWhen(el) { S.form.when = el.dataset.v; update(); },
    toggleReminder() { S.form.reminderOn = !S.form.reminderOn; if (!S.form.reminderOn) S.form.reminder = null; update(); },
    pickReminder() { timeSheet('Reminder time', Math.min(22 * 60, (now.getHours() + 2) * 60), S.form.reminder, (m) => { S.form.reminder = m; update(); }); },
    toggleRepeat() { S.form.repeat = !S.form.repeat; update(); },
    toggleDay(el) { const i = +el.dataset.i, d = S.form.days; S.form.days = d.includes(i) ? d.filter((x) => x !== i) : [...d, i]; update(); },
    saveTask() {
      const f = S.form; const title = f.title.trim();
      if (!title) return;
      if (f.when === 'today' && S.tasks.some((t) => t.title.toLowerCase() === title.toLowerCase())) return toast(`“${title}” already exists for today`);
      S.stack.pop();
      if (f.when === 'today') S.tasks.push({ id: nextId(), title, effort: f.effort, reminder: f.reminderOn ? f.reminder : null, done: false });
      else S.upcoming.push({ id: nextId(), title, date: new Date(today.getTime() + (f.when === 'tomorrow' ? 1 : 4) * 864e5) });
      S.tab = 'today'; render();
      toast(f.when === 'today' ? `“${title}” added` : `“${title}” planned for ${f.when === 'tomorrow' ? 'tomorrow' : 'later'} — see Upcoming`);
    },
    setMins(el) { S.form.mins = +el.dataset.v; update(); },
    pickRoutineStart() { timeSheet('Planned start', S.form.start, S.form.start, (m) => { S.form.start = m; update(); }); },
    saveRoutine() {
      const f = S.form; const name = f.name.trim(); if (!name) return;
      if (S.routines.some((r) => r.name.toLowerCase() === name.toLowerCase())) return toast(`A routine called “${name}” already exists`);
      S.routines.push({ id: nextId(), name, mins: f.mins, start: f.start, logs: [] });
      S.stack.pop(); S.tab = 'today'; render(); toast(`“${name}” added to your routines`);
    },
    month(el) { const m = S.calMonth; S.calMonth = new Date(m.getFullYear(), m.getMonth() + +el.dataset.v, 1); S.calSel = null; update(); },
    selDay(el) { const m = S.calMonth; S.calSel = new Date(m.getFullYear(), m.getMonth(), +el.dataset.d); update(); },
  };

  document.addEventListener('click', (ev) => {
    const el = ev.target.closest('[data-act]');
    if (!el || el.disabled) return;
    if (el === $('#scrim')) return closeSheet();
    const fn = A[el.dataset.act];
    if (fn) { ev.stopPropagation(); fn(el, ev); }
  });
  // Typing updates the form without re-rendering (keeps the caret in place).
  document.addEventListener('input', (ev) => {
    const t = ev.target;
    if (!S.form) return;
    const cap = (v) => (v.length ? v[0].toUpperCase() + v.slice(1) : v);
    if (t.id === 't-title' || t.id === 'r-name' || t.id === 't-notes') {
      const pos = t.selectionStart; const v = cap(t.value);
      if (v !== t.value) { t.value = v; t.setSelectionRange(pos, pos); }
    }
    if (t.id === 't-title') { S.form.title = t.value; $('[data-act="saveTask"]').disabled = !t.value.trim(); }
    if (t.id === 't-notes') S.form.notes = t.value;
    if (t.id === 'r-name') { S.form.name = t.value; $('[data-act="saveRoutine"]').disabled = !t.value.trim(); }
  });
  document.addEventListener('keydown', (ev) => {
    if (ev.key === 'Enter' && ev.target.id === 't-title') A.saveTask();
    if (ev.key === 'Enter' && ev.target.id === 'r-name') A.saveRoutine();
    if (ev.key === 'Escape') closeSheet();
  });

  // The landing page can ask the prototype to open a screen (e.g. "Try logging a routine").
  window.addEventListener('message', (ev) => {
    if (ev.origin !== location.origin || !ev.data || ev.data.type !== 'momentum:go') return;
    closeSheet(); S.stack = [];
    const to = ev.data.to;
    if (to === 'newTask') { S.tab = 'today'; A.push({ dataset: { screen: 'newTask' } }); return; }
    if (to === 'howTo') { S.tab = 'account'; A.push({ dataset: { screen: 'howTo' } }); return; }
    if (['today', 'calendar', 'record', 'account'].includes(to)) S.tab = to;
    if (to === 'routine') { S.tab = 'today'; S.openRoutine = 11; S.logForm = !byId(S.routines, 11).logs.length; }
    render();
    if (to === 'routine') setTimeout(() => { const el = document.querySelector('.routine.open'); el && el.scrollIntoView({ block: 'center', behavior: 'smooth' }); }, 60);
  });

  render();
})();
