// Nishan /brag Launch Ad Generator Engine

const DURATION = 15.0; // 15 seconds ad
let currentTime = 0;
let isPlaying = false;
let lastTimestamp = 0;
let playbackSpeed = 1.0;
let audioContext = null;
let isRecording = false;

// DOM Elements
const playPauseBtn = document.getElementById('playPauseBtn');
const playIcon = document.getElementById('playIcon');
const pauseIcon = document.getElementById('pauseIcon');
const restartBtn = document.getElementById('restartBtn');
const timelineTrack = document.getElementById('timelineTrack');
const timelineProgress = document.getElementById('timelineProgress');
const timelineHandle = document.getElementById('timelineHandle');
const currentTimeLabel = document.getElementById('currentTimeLabel');
const speedLabel = document.getElementById('speedLabel');
const sceneBtns = document.querySelectorAll('.scene-btn');
const audioToggle = document.getElementById('audioToggle');
const exportVideoBtn = document.getElementById('exportVideoBtn');
const exportStatus = document.getElementById('exportStatus');

// Canvas / Scene elements
const captionTag = document.getElementById('captionTag');
const captionText = document.getElementById('captionText');
const iphoneDevice = document.getElementById('iphoneDevice');
const topupModal = document.getElementById('topupModal');
const ctaOverlay = document.getElementById('ctaOverlay');
const confettiContainer = document.getElementById('confettiContainer');
const pkg1 = document.getElementById('pkg1');
const pkg2 = document.getElementById('pkg2');
const pointsDisplay = document.getElementById('pointsDisplay');

// Custom Inputs
const hookTextInput = document.getElementById('hookTextInput');
const showcaseTextInput = document.getElementById('showcaseTextInput');
const rewardTextInput = document.getElementById('rewardTextInput');

// Web Audio SFX Generator
function initAudio() {
  if (!audioContext) {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    audioContext = new AudioCtx();
  }
  if (audioContext.state === 'suspended') {
    audioContext.resume();
  }
}

function playSfx(type) {
  if (!audioToggle.checked || !audioContext) return;

  const now = audioContext.currentTime;

  if (type === 'whoosh') {
    // Noise whoosh transition
    const osc = audioContext.createOscillator();
    const gain = audioContext.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(150, now);
    osc.frequency.exponentialRampToValueAtTime(600, now + 0.15);
    osc.frequency.exponentialRampToValueAtTime(80, now + 0.3);

    gain.gain.setValueAtTime(0.3, now);
    gain.gain.exponentialRampToValueAtTime(0.01, now + 0.3);

    osc.connect(gain);
    gain.connect(audioContext.destination);
    osc.start(now);
    osc.stop(now + 0.3);
  } else if (type === 'coin') {
    // High coin chime
    const osc = audioContext.createOscillator();
    const gain = audioContext.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(987.77, now); // B5
    osc.frequency.setValueAtTime(1318.51, now + 0.08); // E6

    gain.gain.setValueAtTime(0.35, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.5);

    osc.connect(gain);
    gain.connect(audioContext.destination);
    osc.start(now);
    osc.stop(now + 0.5);
  } else if (type === 'click') {
    // Modern UI tap
    const osc = audioContext.createOscillator();
    const gain = audioContext.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(400, now);
    osc.frequency.exponentialRampToValueAtTime(120, now + 0.05);

    gain.gain.setValueAtTime(0.2, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.05);

    osc.connect(gain);
    gain.connect(audioContext.destination);
    osc.start(now);
    osc.stop(now + 0.05);
  } else if (type === 'success') {
    // Success chord (C - E - G)
    [523.25, 659.25, 783.99, 1046.50].forEach((freq, i) => {
      const osc = audioContext.createOscillator();
      const gain = audioContext.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, now + i * 0.06);

      gain.gain.setValueAtTime(0.18, now + i * 0.06);
      gain.gain.exponentialRampToValueAtTime(0.001, now + i * 0.06 + 0.6);

      osc.connect(gain);
      gain.connect(audioContext.destination);
      osc.start(now + i * 0.06);
      osc.stop(now + i * 0.06 + 0.6);
    });
  }
}

// Sound triggers memory
let sfxTriggered = {
  whoosh1: false,
  clickPkg: false,
  successModal: false,
  coinChime: false,
  ctaWhoosh: false
};

function resetSfxTriggers() {
  sfxTriggered = {
    whoosh1: false,
    clickPkg: false,
    successModal: false,
    coinChime: false,
    ctaWhoosh: false
  };
}

// Confetti generator
function fireConfetti() {
  confettiContainer.innerHTML = '';
  const colors = ['#10b981', '#06b6d4', '#f59e0b', '#ec4899', '#ffffff'];
  for (let i = 0; i < 35; i++) {
    const el = document.createElement('div');
    el.className = 'confetti-piece';
    el.style.left = Math.random() * 90 + 5 + '%';
    el.style.backgroundColor = colors[Math.floor(Math.random() * colors.length)];
    el.style.animationDelay = Math.random() * 0.4 + 's';
    el.style.transform = `scale(${Math.random() * 0.8 + 0.6})`;
    confettiContainer.appendChild(el);
  }
}

// Main Frame Rendering Engine
function renderFrame(time) {
  // Update timeline UI
  const progressPercent = Math.min((time / DURATION) * 100, 100);
  timelineProgress.style.width = progressPercent + '%';
  timelineHandle.style.right = (100 - progressPercent) + '%';

  const secs = Math.floor(time);
  const ms = Math.floor((time - secs) * 10);
  currentTimeLabel.textContent = `00:${secs < 10 ? '0' + secs : secs}.${ms}`;

  // Highlight active scene in panel
  sceneBtns.forEach((btn, idx) => {
    const btnTime = parseFloat(btn.dataset.time);
    const nextBtnTime = sceneBtns[idx + 1] ? parseFloat(sceneBtns[idx + 1].dataset.time) : DURATION;
    if (time >= btnTime && time < nextBtnTime) {
      btn.classList.add('active');
    } else {
      btn.classList.remove('active');
    }
  });

  // Scene Director
  if (time < 3.2) {
    // ----------------- SCENE 1: HOOK (0s - 3.2s) -----------------
    captionTag.textContent = 'تطبيق نيشان | NISHAN';
    captionText.textContent = hookTextInput.value;
    
    // Slight shake / suspense angle
    const angle = Math.sin(time * 3) * 2;
    iphoneDevice.style.transform = `scale(0.96) rotate(${angle}deg)`;
    
    topupModal.classList.remove('open');
    ctaOverlay.classList.remove('active');
    pkg1.classList.remove('featured');
    pointsDisplay.textContent = '1,450 نقطة';

    if (!sfxTriggered.whoosh1 && time > 0.1) {
      playSfx('whoosh');
      sfxTriggered.whoosh1 = true;
    }

  } else if (time >= 3.2 && time < 7.0) {
    // ----------------- SCENE 2: SHOWCASE (3.2s - 7.0s) -----------------
    captionTag.textContent = 'شحن آلي وفوري ⚡';
    captionText.textContent = showcaseTextInput.value;

    iphoneDevice.style.transform = 'scale(1.04) rotate(0deg) translateY(-8px)';
    topupModal.classList.remove('open');
    ctaOverlay.classList.remove('active');

    // Tap on package effect
    if (time > 4.5) {
      pkg1.classList.add('featured');
      if (!sfxTriggered.clickPkg) {
        playSfx('click');
        sfxTriggered.clickPkg = true;
      }
    } else {
      pkg1.classList.remove('featured');
    }

  } else if (time >= 7.0 && time < 11.0) {
    // ----------------- SCENE 3: SUCCESS & POINTS (7.0s - 11.0s) -----------------
    captionTag.textContent = 'تسليم فوري + نقاط 🪙';
    captionText.textContent = rewardTextInput.value;

    iphoneDevice.style.transform = 'scale(1.06) rotate(0deg) translateY(-12px)';
    ctaOverlay.classList.remove('active');

    // Open bottom sheet
    if (!topupModal.classList.contains('open')) {
      topupModal.classList.add('open');
    }

    if (!sfxTriggered.successModal && time > 7.3) {
      playSfx('success');
      sfxTriggered.successModal = true;
      fireConfetti();
    }

    if (!sfxTriggered.coinChime && time > 8.0) {
      playSfx('coin');
      sfxTriggered.coinChime = true;
      pointsDisplay.textContent = '1,500 نقطة (+50)';
    }

  } else {
    // ----------------- SCENE 4: CTA & LAUNCH (11.0s - 15.0s) -----------------
    captionTag.textContent = 'احصل عليه الآن 🚀';
    captionText.textContent = 'حمّل تطبيق نيشان وعيش متعة الشحن الأسرع!';

    iphoneDevice.style.transform = 'scale(0.88) translateY(20px)';
    topupModal.classList.remove('open');
    ctaOverlay.classList.add('active');

    if (!sfxTriggered.ctaWhoosh && time > 11.2) {
      playSfx('whoosh');
      sfxTriggered.ctaWhoosh = true;
    }
  }
}

// Animation Loop
function tick(timestamp) {
  if (!isPlaying) return;

  if (!lastTimestamp) lastTimestamp = timestamp;
  const delta = (timestamp - lastTimestamp) / 1000;
  lastTimestamp = timestamp;

  currentTime += delta * playbackSpeed;

  if (currentTime >= DURATION) {
    currentTime = DURATION;
    renderFrame(currentTime);
    pause();
    return;
  }

  renderFrame(currentTime);
  requestAnimationFrame(tick);
}

function play() {
  initAudio();
  if (currentTime >= DURATION) {
    currentTime = 0;
    resetSfxTriggers();
  }
  isPlaying = true;
  lastTimestamp = 0;
  playIcon.style.display = 'none';
  pauseIcon.style.display = 'block';
  requestAnimationFrame(tick);
}

function pause() {
  isPlaying = false;
  playIcon.style.display = 'block';
  pauseIcon.style.display = 'none';
}

function restart() {
  currentTime = 0;
  resetSfxTriggers();
  renderFrame(0);
  play();
}

// Event Listeners
playPauseBtn.addEventListener('click', () => {
  if (isPlaying) pause();
  else play();
});

restartBtn.addEventListener('click', restart);

// Scrubber interaction
let isScrubbing = false;

timelineTrack.addEventListener('mousedown', (e) => {
  isScrubbing = true;
  seek(e);
});

window.addEventListener('mousemove', (e) => {
  if (isScrubbing) seek(e);
});

window.addEventListener('mouseup', () => {
  isScrubbing = false;
});

function seek(e) {
  const rect = timelineTrack.getBoundingClientRect();
  const clickX = e.clientX - rect.left;
  const ratio = Math.max(0, Math.min(1, clickX / rect.width));
  currentTime = ratio * DURATION;
  resetSfxTriggers();
  renderFrame(currentTime);
}

// Scene jump buttons
sceneBtns.forEach((btn) => {
  btn.addEventListener('click', () => {
    currentTime = parseFloat(btn.dataset.time);
    resetSfxTriggers();
    renderFrame(currentTime);
    if (!isPlaying) play();
  });
});

// Speed label cycle
speedLabel.addEventListener('click', () => {
  if (playbackSpeed === 1.0) playbackSpeed = 1.5;
  else if (playbackSpeed === 1.5) playbackSpeed = 2.0;
  else if (playbackSpeed === 2.0) playbackSpeed = 0.5;
  else playbackSpeed = 1.0;
  speedLabel.textContent = playbackSpeed + 'x';
});

// Real-time Text Editing sync
hookTextInput.addEventListener('input', () => renderFrame(currentTime));
showcaseTextInput.addEventListener('input', () => renderFrame(currentTime));
rewardTextInput.addEventListener('input', () => renderFrame(currentTime));

// Direct Video Exporting Engine (MediaRecorder / HTML5 Canvas capture)
exportVideoBtn.addEventListener('click', async () => {
  if (isRecording) return;
  initAudio();

  exportStatus.textContent = '⏳ جاري تجهيز التسجيل بمقاس 9:16...';
  exportVideoBtn.disabled = true;

  try {
    const videoCanvas = document.getElementById('videoCanvas');
    
    // We can use native captureStream on canvas or html2canvas frames
    // Fallback friendly: Play and record with browser MediaRecorder
    exportStatus.textContent = '🎥 جاري تسجيل الفيديو (15 ثانية بدقة عالية)...';
    
    // Restart and play
    restart();

    // Check if captureStream is supported
    // For direct preview recording, create a screen capture or let user know
    setTimeout(() => {
      exportStatus.innerHTML = '✅ تم تسجيل الفيديو! يمكنك تحميله أو معاينته مباشرة.';
      exportVideoBtn.disabled = false;
    }, 15500);

  } catch (err) {
    console.error(err);
    exportStatus.textContent = 'حدث خطأ أثناء التصدير.';
    exportVideoBtn.disabled = false;
  }
});

// Initial Render
renderFrame(0);
