/* MIT License | Shared SDK Bridge & Dynamic Mission Engine for Nishan Mini-Games */
(function () {
  const cfg = window.__NISHAN_CFG__ || {};
  const params = new URLSearchParams(location.search);
  const isAr = (cfg.lang || params.get('lang') || 'ar') === 'ar';
  const theme = cfg.theme || params.get('theme') || 'dark';
  const minSeconds = Math.max(10, parseInt(cfg.minSeconds || params.get('minSeconds') || '12', 10));
  const minScore = Math.max(1, parseInt(cfg.minScore || params.get('minScore') || '10', 10));

  function applyTheme() {
    if (theme === 'light') {
      document.documentElement.classList.add('light');
      if (document.body) document.body.classList.add('light');
    } else {
      document.documentElement.classList.remove('light');
      if (document.body) document.body.classList.remove('light');
    }
    document.documentElement.dir = isAr ? 'rtl' : 'ltr';
  }
  applyTheme();
  if (!document.body) {
    document.addEventListener('DOMContentLoaded', applyTheme);
  }

  // Polyfill roundRect for older Android System WebView (< Chromium 99)
  if (typeof CanvasRenderingContext2D !== 'undefined' && !CanvasRenderingContext2D.prototype.roundRect) {
    CanvasRenderingContext2D.prototype.roundRect = function (x, y, w, h, radii) {
      let r = 0;
      if (typeof radii === 'number') r = radii;
      else if (Array.isArray(radii) && radii.length) r = radii[0] || 0;
      r = Math.min(Math.max(0, r), Math.abs(w) / 2, Math.abs(h) / 2);
      this.moveTo(x + r, y);
      this.arcTo(x + w, y, x + w, y + h, r);
      this.arcTo(x + w, y + h, x, y + h, r);
      this.arcTo(x, y + h, x, y, r);
      this.arcTo(x, y, x + w, y, r);
      this.closePath();
      return this;
    };
  }

  let audioCtx = null;
  let muted = false;
  let elapsed = 0;
  let score = 0;
  let ended = false;
  let timerId = null;
  let victoryTimer = null;
  let waitTimer = null;
  let finishingWait = false;
  let missionComplete = false;
  let lastMissionIdx = -1;
  let resetHandler = null;

  let goalCfg = {
    target: Math.max(minScore, 60),
    ar: null,
    en: null,
    autoWin: true,
    customProgress: null,
  };

  function beep(freq, dur = 0.05, type = 'sine') {
    if (muted) return;
    try {
      audioCtx = audioCtx || new (window.AudioContext || window.webkitAudioContext)();
      const o = audioCtx.createOscillator();
      const g = audioCtx.createGain();
      o.type = type;
      o.frequency.value = freq;
      g.gain.setValueAtTime(0.05, audioCtx.currentTime);
      g.gain.exponentialRampToValueAtTime(0.001, audioCtx.currentTime + dur);
      o.connect(g);
      g.connect(audioCtx.destination);
      o.start();
      o.stop(audioCtx.currentTime + dur);
    } catch (_) {}
  }

  function playWinFanfare() {
    beep(523, 0.09, 'triangle');
    setTimeout(() => beep(659, 0.09, 'triangle'), 90);
    setTimeout(() => beep(784, 0.16, 'triangle'), 180);
  }

  function ensureGoalChrome() {
    const bar = document.getElementById('goalBar');
    if (bar && !document.getElementById('goalFill')) {
      const pct = document.createElement('span');
      pct.id = 'goalPct';
      pct.className = 'goal-pct';
      pct.textContent = '0%';
      bar.appendChild(pct);

      const track = document.createElement('div');
      track.className = 'goal-track';
      const fill = document.createElement('div');
      fill.id = 'goalFill';
      fill.className = 'goal-fill';
      track.appendChild(fill);
      bar.appendChild(track);
    }

    const stage = document.querySelector && document.querySelector('.stage');
    if (stage && !document.getElementById('stageOverlay')) {
      const ov = document.createElement('div');
      ov.id = 'stageOverlay';
      ov.className = 'stage-overlay';
      stage.appendChild(ov);
    }
  }

  function showOverlay(icon, title, subtitle) {
    ensureGoalChrome();
    const ov = document.getElementById('stageOverlay');
    if (!ov) return;
    ov.innerHTML = `<div class="stage-badge">${icon}</div><h2>${title}</h2><p>${subtitle}</p>`;
    ov.classList.add('show');
  }

  function hideOverlay() {
    const ov = document.getElementById('stageOverlay');
    if (ov) ov.classList.remove('show');
  }

  function postEnd(won, customScore, extra) {
    if (ended) return;
    ended = true;
    finishingWait = false;
    if (timerId) clearInterval(timerId);
    if (victoryTimer) clearTimeout(victoryTimer);
    if (waitTimer) clearInterval(waitTimer);
    const finalScore = customScore !== undefined ? customScore : score;
    const isDraw = !!(extra && extra.draw);
    if (!won && !isDraw) beep(200, 0.14);
    if (window.NishanGameChannel && window.NishanGameChannel.postMessage) {
      window.NishanGameChannel.postMessage(JSON.stringify({
        type: 'round_end',
        won: !!won,
        draw: isDraw,
        reason: (extra && extra.reason) ? String(extra.reason) : null,
        score: finalScore,
        elapsed: elapsed,
      }));
    }
  }

  function triggerVictory(customScore, customSubAr, customSubEn, extra) {
    if (ended || finishingWait) return;
    missionComplete = true;
    finishingWait = true;
    playWinFanfare();
    const title = isAr ? '🏆 أحسنت! اكتمل التحدي' : '🏆 Challenge Cleared!';
    const sub = isAr
      ? (customSubAr || 'جاري توثيق الفوز والنجوم...')
      : (customSubEn || 'Recording victory & stars...');
    showOverlay('🏆', title, sub);
    if (victoryTimer) clearTimeout(victoryTimer);
    victoryTimer = setTimeout(() => {
      ended = false;
      postEnd(true, customScore, extra);
    }, 550);
  }

  function getProgressInfo() {
    if (typeof goalCfg.customProgress === 'function') {
      const p = goalCfg.customProgress(score, elapsed);
      if (p) return p;
    }
    const target = Math.max(1, goalCfg.target || minScore);
    return {
      cur: Math.min(score, target),
      max: target,
      ar: goalCfg.ar || `اجمع ${target} نقطة`,
      en: goalCfg.en || `Reach ${target} pts`,
      readyToWin: score >= target,
    };
  }

  // Strictly true ONLY once full stage mission has been completed cleanly.
  function goalReady() {
    const p = getProgressInfo();
    const done = p.readyToWin !== undefined ? !!p.readyToWin : (p.cur >= p.max);
    return (missionComplete || done) && elapsed >= minSeconds && score >= minScore;
  }

  function checkAutoWin() {
    if (ended || finishingWait || !goalCfg.autoWin) return;
    const p = getProgressInfo();
    const done = p.readyToWin !== undefined ? !!p.readyToWin : (p.cur >= p.max);
    if (done) {
      if (elapsed >= minSeconds && score >= minScore) {
        triggerVictory(Math.max(minScore, score));
      } else {
        // Goal was accomplished rapidly; finish round cleanly once anti-bot minSeconds elapses.
        finishWithWait(true, Math.max(minScore, score));
      }
    }
  }

  function updateHud() {
    ensureGoalChrome();
    const scEl = document.getElementById('score');
    const tmEl = document.getElementById('timer');
    const bar = document.getElementById('goalBar');
    const txt = document.getElementById('goalText');
    const pctEl = document.getElementById('goalPct');
    const fillEl = document.getElementById('goalFill');
    const l1 = document.getElementById('l1');

    if (l1 && (l1.textContent === 'النقاط' || l1.textContent === 'Score')) {
      l1.textContent = isAr ? 'التقدم' : 'Progress';
    }
    if (scEl) scEl.textContent = score;
    if (tmEl) tmEl.textContent = elapsed + 's';

    const p = getProgressInfo();
    const pct = Math.min(100, Math.round((p.cur / Math.max(1, p.max)) * 100));
    const done = p.readyToWin !== undefined ? !!p.readyToWin : (p.cur >= p.max);

    if (fillEl) fillEl.style.width = (done ? 100 : Math.max(3, pct)) + '%';
    if (pctEl) pctEl.textContent = (done ? 100 : pct) + '%';

    if (bar && txt) {
      bar.classList.remove('ready', 'waiting');
      if (done && elapsed >= minSeconds) {
        bar.classList.add('ready');
        txt.textContent = isAr ? '🏆 اكتمل الهدف! جاري التوثيق...' : '🏆 Mission Complete! Finalizing...';
      } else if (done) {
        bar.classList.add('waiting');
        const remS = Math.max(0, minSeconds - elapsed);
        txt.textContent = isAr ? `✨ تم الهدف! تثبيت (${remS}ث)` : `✨ Goal hit! Locking (${remS}s)`;
      } else {
        const label = isAr ? p.ar : p.en;
        txt.textContent = p.hideCounter ? `🎯 ${label}` : `🎯 ${label}: ${p.cur}/${p.max}`;
      }
    }
    checkAutoWin();
  }

  function finishWithWait(won, customScore, extra) {
    if (!won) { postEnd(false, customScore, extra); return; }
    const finalScore = Math.max(minScore, customScore !== undefined ? customScore : score);
    if (score < finalScore) score = finalScore;
    if (elapsed >= minSeconds) {
      triggerVictory(finalScore, extra && extra.subAr, extra && extra.subEn, extra);
      return;
    }
    if (finishingWait || ended) return;
    missionComplete = true;
    finishingWait = true;
    playWinFanfare();
    if (timerId) clearInterval(timerId);
    const tickWait = () => {
      const remS = Math.max(0, minSeconds - elapsed);
      showOverlay(
        '🏆',
        isAr ? 'أحسنت! اكتمل التحدي' : 'Bravo! Stage Cleared',
        isAr
          ? `جاري تأكيد الفوز والنجوم (${remS}ث)...`
          : `Confirming victory & stars (${remS}s)...`
      );
      if (elapsed >= minSeconds) {
        clearInterval(waitTimer);
        finishingWait = false;
        triggerVictory(finalScore, extra && extra.subAr, extra && extra.subEn, extra);
      } else {
        elapsed++;
        const tmEl = document.getElementById('timer');
        if (tmEl) tmEl.textContent = elapsed + 's';
      }
    };
    tickWait();
    waitTimer = setInterval(tickWait, 1000);
  }

  function drawRound(customScore, reasonAr, reasonEn) {
    if (ended || finishingWait) return;
    finishingWait = true;
    beep(440, 0.08, 'triangle');
    setTimeout(() => beep(494, 0.12, 'triangle'), 110);
    const reasonText = isAr ? (reasonAr || 'انتهت المباراة بالتعادل') : (reasonEn || 'Match ended in a draw');
    showOverlay('🤝', isAr ? 'تعادل!' : 'Draw!', reasonText);
    if (victoryTimer) clearTimeout(victoryTimer);
    victoryTimer = setTimeout(() => {
      ended = false;
      postEnd(false, customScore, { draw: true, reason: reasonText });
    }, 650);
  }

  function setupButtons() {
    const muteBtn = document.getElementById('muteBtn');
    const restartBtn = document.getElementById('restartBtn');
    if (muteBtn) {
      muteBtn.textContent = muted ? (isAr ? '🔇 صامت' : '🔇 Muted') : (isAr ? '🔊 صوت' : '🔊 Sound');
      muteBtn.onclick = () => {
        muted = !muted;
        muteBtn.textContent = muted ? (isAr ? '🔇 صامت' : '🔇 Muted') : (isAr ? '🔊 صوت' : '🔊 Sound');
      };
    }
    if (restartBtn) {
      restartBtn.textContent = isAr ? '🔄 جولة جديدة' : '🔄 New Round';
      restartBtn.onclick = () => window.resetNishanGame && window.resetNishanGame();
    }
  }

  window.NishanSDK = {
    isAr,
    theme,
    isLight: theme === 'light',
    minSeconds,
    minScore,
    getScore: () => score,
    getElapsed: () => elapsed,
    isEnded: () => ended || finishingWait,
    isMuted: () => muted,
    toggleMute: () => { muted = !muted; return muted; },
    goalReady,
    beep,
    playWinFanfare,
    pickMission(variants) {
      if (!Array.isArray(variants) || !variants.length) return null;
      let idx = Math.floor(Math.random() * variants.length);
      if (variants.length > 1 && idx === lastMissionIdx) {
        idx = (idx + 1 + Math.floor(Math.random() * (variants.length - 1))) % variants.length;
      }
      lastMissionIdx = idx;
      return variants[idx];
    },
    setGoal(options) {
      goalCfg = Object.assign({}, goalCfg, options || {});
      updateHud();
    },
    setScore(v) { score = Math.max(0, Math.floor(v)); updateHud(); },
    addScore(d) { score = Math.max(0, score + Math.floor(d)); updateHud(); },
    refreshGoal() { updateHud(); },
    winStage(customScore, customSubAr, customSubEn) {
      finishWithWait(true, customScore, { subAr: customSubAr, subEn: customSubEn });
    },
    endRound(won, customScore, extra) { postEnd(won, customScore, extra); },
    drawRound,
    finishWithWait,
    watchCanvas(canvas, onResize) {
      if (!onResize) return;
      const run = () => { try { onResize(); } catch (e) { console.error(e); } };
      window.addEventListener('resize', run);
      if (typeof ResizeObserver !== 'undefined' && canvas && canvas.parentElement) {
        new ResizeObserver(run).observe(canvas.parentElement);
      }
      if (typeof requestAnimationFrame !== 'undefined') requestAnimationFrame(run);
      setTimeout(run, 100);
    },
    fitGrid(el, ratioW = 1, ratioH = 1, maxPx = 360) {
      if (!el) return;
      const fit = () => {
        const parent = el.parentElement;
        if (!parent) return;
        const cs = getComputedStyle(parent);
        const padX = (parseFloat(cs.paddingLeft) || 0) + (parseFloat(cs.paddingRight) || 0);
        const padY = (parseFloat(cs.paddingTop) || 0) + (parseFloat(cs.paddingBottom) || 0);
        let sibH = 0;
        const gap = parseFloat(cs.rowGap || cs.gap) || 0;
        let visSibs = 0;
        for (const ch of parent.children) {
          if (ch === el || ch.id === 'stageOverlay') continue;
          const pcs = getComputedStyle(ch);
          if (pcs.position === 'absolute' || pcs.position === 'fixed' || pcs.display === 'none') continue;
          sibH += ch.getBoundingClientRect().height;
          visSibs++;
        }
        const availW = Math.max(120, parent.clientWidth - padX - 4);
        const availH = Math.max(120, parent.clientHeight - padY - sibH - visSibs * gap - 4);
        const ratio = ratioW / ratioH;
        const w = Math.floor(Math.min(maxPx, availW, availH * ratio));
        const h = Math.floor(w / ratio);
        el.style.width = w + 'px';
        el.style.height = h + 'px';
      };
      window.addEventListener('resize', fit);
      if (typeof ResizeObserver !== 'undefined' && el.parentElement) {
        new ResizeObserver(fit).observe(el.parentElement);
      }
      if (typeof requestAnimationFrame !== 'undefined') requestAnimationFrame(fit);
      setTimeout(fit, 80);
      fit();
    },
    start(onReset, onTick) {
      applyTheme();
      ensureGoalChrome();
      resetHandler = onReset;
      setupButtons();
      window.resetNishanGame = () => {
        score = 0; elapsed = 0; ended = false; finishingWait = false; missionComplete = false;
        if (timerId) clearInterval(timerId);
        if (victoryTimer) clearTimeout(victoryTimer);
        if (waitTimer) clearInterval(waitTimer);
        hideOverlay();
        setupButtons();
        try {
          if (resetHandler) resetHandler();
        } catch (e) {
          console.error('NishanSDK reset error:', e);
          const g = document.getElementById('goalText');
          if (g) g.textContent = 'ERR: ' + ((e && e.message) ? e.message : e);
        }
        updateHud();
        timerId = setInterval(() => {
          if (!ended && !finishingWait) {
            elapsed++;
            if (onTick) onTick(elapsed);
            updateHud();
          }
        }, 1000);
      };
      window.resetNishanGame();
    },
  };
})();
