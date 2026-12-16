/* MIT License | Shared SDK Bridge & Stage Goal Engine for Nishan Instant Mini-Games */
(function () {
  const cfg = window.__NISHAN_CFG__ || {};
  const params = new URLSearchParams(location.search);
  const isAr = (cfg.lang || params.get('lang') || 'ar') === 'ar';
  const theme = cfg.theme || params.get('theme') || 'dark';
  const minSeconds = Math.max(10, parseInt(cfg.minSeconds || params.get('minSeconds') || '15', 10));
  const minScore = Math.max(1, parseInt(cfg.minScore || params.get('minScore') || '20', 10));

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

  function postEnd(won, customScore) {
    if (ended) return;
    ended = true;
    finishingWait = false;
    if (timerId) clearInterval(timerId);
    if (victoryTimer) clearTimeout(victoryTimer);
    if (waitTimer) clearInterval(waitTimer);
    const finalScore = customScore !== undefined ? customScore : score;
    if (!won) beep(210, 0.14);
    if (window.NishanGameChannel && window.NishanGameChannel.postMessage) {
      window.NishanGameChannel.postMessage(JSON.stringify({
        type: 'round_end',
        won: !!won,
        score: finalScore,
        elapsed: elapsed,
      }));
    }
  }

  function triggerVictory(customScore, customSubAr, customSubEn) {
    if (ended || finishingWait) return;
    finishingWait = true;
    playWinFanfare();
    const title = isAr ? '🏆 اكتمل هدف المرحلة!' : '🏆 Stage Goal Complete!';
    const sub = isAr
      ? (customSubAr || 'أحسنت! جاري تجهيز صندوق مكافآت نيشان...')
      : (customSubEn || 'Awesome! Opening your Nishan Reward Box...');
    showOverlay('🏆', title, sub);
    if (victoryTimer) clearTimeout(victoryTimer);
    victoryTimer = setTimeout(() => {
      ended = false;
      postEnd(true, customScore);
    }, 900);
  }

  function goalReady() {
    return score >= minScore && elapsed >= minSeconds;
  }

  function getProgressInfo() {
    if (typeof goalCfg.customProgress === 'function') {
      const p = goalCfg.customProgress(score, elapsed);
      if (p) return p;
    }
    const target = Math.max(minScore, goalCfg.target || minScore);
    return {
      cur: Math.min(score, target),
      max: target,
      ar: goalCfg.ar || `اجمع ${target} نقطة`,
      en: goalCfg.en || `Reach ${target} pts`,
    };
  }

  function checkAutoWin() {
    if (ended || finishingWait || !goalCfg.autoWin) return;
    const p = getProgressInfo();
    if (p.cur >= p.max && elapsed >= minSeconds && score >= minScore) {
      triggerVictory(score);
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
    const btn = document.getElementById('claimBtn');
    const l1 = document.getElementById('l1');

    if (l1 && (l1.textContent === 'النقاط' || l1.textContent === 'Score')) {
      l1.textContent = isAr ? 'نقاط المرحلة' : 'Stage Pts';
    }
    if (scEl) scEl.textContent = score;
    if (tmEl) tmEl.textContent = elapsed + 's';

    const p = getProgressInfo();
    const pctScore = Math.min(100, Math.round((p.cur / Math.max(1, p.max)) * 100));
    const pctTime = Math.min(100, Math.round((elapsed / minSeconds) * 100));
    const overallPct = Math.min(100, Math.round(pctScore * 0.75 + pctTime * 0.25));
    const ready = goalReady();
    const goalMet = p.cur >= p.max;

    if (fillEl) fillEl.style.width = (ready && goalMet ? 100 : Math.max(4, overallPct)) + '%';
    if (pctEl) pctEl.textContent = (ready && goalMet ? 100 : pctScore) + '%';

    if (bar && txt) {
      bar.classList.remove('ready', 'waiting');
      if (ready && goalMet) {
        bar.classList.add('ready');
        txt.textContent = isAr ? '🏆 اكتمل التحدي! الصندوق جاهز' : '🏆 Stage Complete! Box Ready';
        if (btn) btn.disabled = false;
      } else if (goalMet && elapsed < minSeconds) {
        bar.classList.add('waiting');
        const remS = Math.max(0, minSeconds - elapsed);
        txt.textContent = isAr
          ? `✅ حققت الهدف! ثبّت الفوز لـ ${remS}ث`
          : `✅ Goal hit! Hold for ${remS}s`;
        if (btn) btn.disabled = true;
      } else if (ready) {
        bar.classList.add('ready');
        txt.textContent = isAr
          ? `${p.ar} (${p.cur}/${p.max}) • أو افتح الصندوق`
          : `${p.en} (${p.cur}/${p.max}) • Box Ready`;
        if (btn) btn.disabled = false;
      } else {
        const remS = Math.max(0, minSeconds - elapsed);
        txt.textContent = isAr
          ? `🎯 ${p.ar}: ${p.cur}/${p.max}${remS > 0 ? ` • ${remS}ث` : ''}`
          : `🎯 ${p.en}: ${p.cur}/${p.max}${remS > 0 ? ` • ${remS}s` : ''}`;
        if (btn) btn.disabled = true;
      }
    }
    checkAutoWin();
  }

  function setupButtons() {
    const muteBtn = document.getElementById('muteBtn');
    const restartBtn = document.getElementById('restartBtn');
    const claimBtn = document.getElementById('claimBtn');
    if (muteBtn) {
      muteBtn.textContent = muted ? (isAr ? '🔇 صامت' : '🔇 Muted') : (isAr ? '🔊 صوت' : '🔊 Sound');
      muteBtn.onclick = () => {
        muted = !muted;
        muteBtn.textContent = muted ? (isAr ? '🔇 صامت' : '🔇 Muted') : (isAr ? '🔊 صوت' : '🔊 Sound');
      };
    }
    if (restartBtn) {
      restartBtn.textContent = isAr ? '🔄 إعادة' : '🔄 Restart';
      restartBtn.onclick = () => window.resetNishanGame && window.resetNishanGame();
    }
    if (claimBtn) {
      claimBtn.textContent = isAr ? '🎁 فتح صندوق نيشان' : '🎁 Open Box';
      claimBtn.onclick = () => {
        if (goalReady()) triggerVictory(score);
      };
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
    goalReady,
    beep,
    playWinFanfare,
    setGoal(options) {
      goalCfg = Object.assign({}, goalCfg, options || {});
      updateHud();
    },
    setScore(v) { score = Math.max(0, Math.floor(v)); updateHud(); },
    addScore(d) { score = Math.max(0, score + Math.floor(d)); updateHud(); },
    refreshGoal() { updateHud(); },
    winStage(customScore, customSubAr, customSubEn) {
      triggerVictory(customScore !== undefined ? customScore : score, customSubAr, customSubEn);
    },
    endRound(won, customScore) { postEnd(won, customScore); },
    finishWithWait(won, customScore) {
      if (!won) { postEnd(false, customScore); return; }
      if (elapsed >= minSeconds && (customScore !== undefined ? customScore : score) >= minScore) {
        triggerVictory(customScore);
        return;
      }
      if (finishingWait || ended) return;
      finishingWait = true;
      playWinFanfare();
      if (timerId) clearInterval(timerId);
      const tickWait = () => {
        const remS = Math.max(0, minSeconds - elapsed);
        showOverlay(
          '✨',
          isAr ? 'أحسنت! تم إتمام التحدي' : 'Well Played! Challenge Cleared',
          isAr
            ? `جاري تثبيت النتيجة وفتح صندوق نيشان خلال ${remS} ثانية...`
            : `Locking in your Nishan Reward Box in ${remS}s...`
        );
        if (elapsed >= minSeconds) {
          clearInterval(waitTimer);
          finishingWait = false;
          triggerVictory(customScore);
        } else {
          elapsed++;
          const tmEl = document.getElementById('timer');
          if (tmEl) tmEl.textContent = elapsed + 's';
        }
      };
      tickWait();
      waitTimer = setInterval(tickWait, 1000);
    },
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
    start(onReset, onTick) {
      applyTheme();
      ensureGoalChrome();
      resetHandler = onReset;
      setupButtons();
      window.resetNishanGame = () => {
        score = 0; elapsed = 0; ended = false; finishingWait = false;
        if (timerId) clearInterval(timerId);
        if (victoryTimer) clearTimeout(victoryTimer);
        if (waitTimer) clearInterval(waitTimer);
        hideOverlay();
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
