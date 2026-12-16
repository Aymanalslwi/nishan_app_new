/* MIT License | Shared SDK Bridge for Nishan Instant Mini-Games */
(function () {
  const cfg = window.__NISHAN_CFG__ || {};
  const params = new URLSearchParams(location.search);
  const isAr = (cfg.lang || params.get('lang') || 'ar') === 'ar';
  const theme = cfg.theme || params.get('theme') || 'dark';
  const minSeconds = Math.max(10, parseInt(cfg.minSeconds || params.get('minSeconds') || '15', 10));
  const minScore = Math.max(1, parseInt(cfg.minScore || params.get('minScore') || '20', 10));

  if (theme === 'light') document.body.classList.add('light');
  document.documentElement.dir = isAr ? 'rtl' : 'ltr';

  let audioCtx = null;
  let muted = false;
  let elapsed = 0;
  let score = 0;
  let ended = false;
  let timerId = null;
  let resetHandler = null;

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

  function postEnd(won, customScore) {
    if (ended) return;
    ended = true;
    if (timerId) clearInterval(timerId);
    const finalScore = customScore !== undefined ? customScore : score;
    beep(won ? 660 : 210, 0.12);
    if (window.NishanGameChannel && window.NishanGameChannel.postMessage) {
      window.NishanGameChannel.postMessage(JSON.stringify({
        type: 'round_end',
        won: !!won,
        score: finalScore,
        elapsed: elapsed,
      }));
    }
  }

  function goalReady() {
    return score >= minScore && elapsed >= minSeconds;
  }

  function updateHud() {
    const scEl = document.getElementById('score');
    const tmEl = document.getElementById('timer');
    const bar = document.getElementById('goalBar');
    const txt = document.getElementById('goalText');
    const btn = document.getElementById('claimBtn');
    if (scEl) scEl.textContent = score;
    if (tmEl) tmEl.textContent = elapsed + 's';
    if (bar && txt) {
      if (goalReady()) {
        bar.classList.add('ready');
        txt.textContent = isAr
          ? 'الصندوق جاهز! افتح الصندوق أو حقق رقماً أعلى'
          : 'Box ready! Claim box or keep playing';
        if (btn) btn.disabled = false;
      } else {
        bar.classList.remove('ready');
        const remS = Math.max(0, minSeconds - elapsed);
        const remP = Math.max(0, minScore - score);
        txt.textContent = isAr
          ? `المتبقي للصندوق: ${remP} نقطة • ${remS} ثانية`
          : `Box left: ${remP} pts • ${remS}s`;
        if (btn) btn.disabled = true;
      }
    }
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
      claimBtn.textContent = isAr ? '🎁 فتح الصندوق' : '🎁 Claim Box';
      claimBtn.onclick = () => {
        if (goalReady()) postEnd(true);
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
    isEnded: () => ended,
    goalReady,
    beep,
    setScore(v) { score = Math.max(0, Math.floor(v)); updateHud(); },
    addScore(d) { score = Math.max(0, score + Math.floor(d)); updateHud(); },
    endRound(won, customScore) { postEnd(won, customScore); },
    finishWithWait(won, customScore) {
      if (!won) { postEnd(false, customScore); return; }
      if (elapsed >= minSeconds) { postEnd(true, customScore); return; }
      const rem = (minSeconds - elapsed) * 1000;
      ended = true;
      if (timerId) clearInterval(timerId);
      setTimeout(() => {
        elapsed = Math.max(elapsed, minSeconds);
        ended = false;
        postEnd(true, customScore);
      }, rem);
    },
    start(onReset, onTick) {
      resetHandler = onReset;
      setupButtons();
      window.resetNishanGame = () => {
        score = 0; elapsed = 0; ended = false;
        if (timerId) clearInterval(timerId);
        if (resetHandler) resetHandler();
        updateHud();
        timerId = setInterval(() => {
          if (!ended) {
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
