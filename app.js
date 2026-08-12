// Elements
const themeToggle = document.getElementById('themeToggle');
const moonIcon = document.getElementById('moonIcon');
const sunIcon = document.getElementById('sunIcon');
const directionSelect = document.getElementById('direction');
const startSurahSelect = document.getElementById('startSurah');
const startAyahSelect = document.getElementById('startAyah');
const endSurahSelect = document.getElementById('endSurah');
const endAyahSelect = document.getElementById('endAyah');
const calculateBtn = document.getElementById('calculateBtn');
const resultSection = document.getElementById('resultSection');
const totalPagesEl = document.getElementById('totalPages');
const totalAyahsEl = document.getElementById('totalAyahs');
const detailsBody = document.getElementById('detailsBody');

// State
let pageWordsMap = {};

// Theme Logic
function initTheme() {
    const savedTheme = localStorage.getItem('theme') || 'light';
    document.documentElement.setAttribute('data-theme', savedTheme);
    updateThemeIcon(savedTheme);
}

function toggleTheme() {
    const currentTheme = document.documentElement.getAttribute('data-theme');
    const newTheme = currentTheme === 'dark' ? 'light' : 'dark';
    document.documentElement.setAttribute('data-theme', newTheme);
    localStorage.setItem('theme', newTheme);
    updateThemeIcon(newTheme);
}

function updateThemeIcon(theme) {
    if (theme === 'dark') {
        moonIcon.style.display = 'none';
        sunIcon.style.display = 'block';
    } else {
        moonIcon.style.display = 'block';
        sunIcon.style.display = 'none';
    }
}

themeToggle.addEventListener('click', toggleTheme);

// Data Initialization
function initData() {
    // Calculate total words per page for the entire Quran
    quranData.forEach(surah => {
        surah.ayahs.forEach(ayah => {
            if (!pageWordsMap[ayah.p]) {
                pageWordsMap[ayah.p] = 0;
            }
            pageWordsMap[ayah.p] += ayah.w;
        });
    });

    populateSurahSelect(startSurahSelect, 1, 114);
    updateAyahSelect(startSurahSelect.value, startAyahSelect);
    updateEndSurahOptions();
}

function cleanSurahName(name) {
    // Remove Arabic diacritics (Tashkeel)
    let cleaned = name.replace(/[\u064B-\u065F\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED]/g, '');
    // Replace Alef Wasla with normal Alef
    cleaned = cleaned.replace(/\u0671/g, 'ا');
    return cleaned;
}

function populateSurahSelect(select, start, end, reverse = false) {
    select.innerHTML = '';
    const options = [];
    
    // We always iterate over the full quranData array
    // but we only include Surahs based on the range/direction
    
    if (reverse) {
        for (let i = start - 1; i >= end - 1; i--) {
            if (quranData[i]) {
                const cleanName = cleanSurahName(quranData[i].name);
                options.push(`<option value="${quranData[i].id}">${quranData[i].id}. ${cleanName}</option>`);
            }
        }
    } else {
        for (let i = start - 1; i <= end - 1; i++) {
            if (quranData[i]) {
                const cleanName = cleanSurahName(quranData[i].name);
                options.push(`<option value="${quranData[i].id}">${quranData[i].id}. ${cleanName}</option>`);
            }
        }
    }
    
    select.innerHTML = options.join('');
}

function updateAyahSelect(surahId, selectElement) {
    surahId = parseInt(surahId);
    if (!surahId) return;
    
    const surah = quranData.find(s => s.id === surahId);
    if (!surah) return;
    
    const totalAyahs = surah.ayahs.length;
    let options = '';
    for (let i = 1; i <= totalAyahs; i++) {
        options += `<option value="${i}">${i}</option>`;
    }
    selectElement.innerHTML = options;
}

function updateEndSurahOptions() {
    const direction = directionSelect.value;
    const startSurahId = parseInt(startSurahSelect.value);
    
    endSurahSelect.disabled = false;
    endAyahSelect.disabled = false;
    
    if (direction === 'forward') {
        populateSurahSelect(endSurahSelect, startSurahId, 114, false);
    } else {
        // Backward: from StartSurah down to 1
        populateSurahSelect(endSurahSelect, startSurahId, 1, true);
    }
    
    updateAyahSelect(endSurahSelect.value, endAyahSelect);
}

// Event Listeners
directionSelect.addEventListener('change', () => {
    // Reset start to default based on direction
    if (directionSelect.value === 'forward') {
        populateSurahSelect(startSurahSelect, 1, 114, false);
    } else {
        populateSurahSelect(startSurahSelect, 114, 1, true);
    }
    updateAyahSelect(startSurahSelect.value, startAyahSelect);
    updateEndSurahOptions();
});

startSurahSelect.addEventListener('change', () => {
    updateAyahSelect(startSurahSelect.value, startAyahSelect);
    updateEndSurahOptions();
});

endSurahSelect.addEventListener('change', () => {
    updateAyahSelect(endSurahSelect.value, endAyahSelect);
});

// Calculation Logic
function formatFraction(val) {
    if (val <= 0) return "0";
    
    let whole = Math.floor(val + 0.00001);
    let dec = val - whole;
    
    let text = "";
    if (dec < 0.25) {
        text = "";
    } else if (dec < 0.75) {
        text = "ونصف";
    } else {
        whole += 1;
        text = "";
    }
    
    if (whole === 0) {
        if (text === "") return "0"; 
        return text.replace("و", ""); 
    }
    
    if (text === "") return `${whole}`;
    return `${whole} ${text}`;
}

calculateBtn.addEventListener('click', () => {
    const direction = directionSelect.value;
    const startSurahId = parseInt(startSurahSelect.value);
    const startAyah = parseInt(startAyahSelect.value);
    const endSurahId = parseInt(endSurahSelect.value);
    const endAyah = parseInt(endAyahSelect.value);
    
    let totalAyahs = 0;
    let totalPagesVal = 0;
    
    const details = [];
    const globalPages = {}; // To track exact pages across all surahs
    
    const isForward = direction === 'forward';
    
    // Validate range
    if (isForward && startSurahId > endSurahId) {
        alert("سورة النهاية يجب أن تكون بعد سورة البداية في الاتجاه الطبيعي.");
        return;
    }
    if (!isForward && startSurahId < endSurahId) {
        alert("سورة النهاية يجب أن تكون قبل سورة البداية في الاتجاه العكسي.");
        return;
    }
    if (startSurahId === endSurahId) {
        if (startAyah > endAyah) {
            alert("آية النهاية يجب أن تكون بعد آية البداية.");
            return;
        }
    }
    
    const step = isForward ? 1 : -1;
    
    for (let sId = startSurahId; isForward ? sId <= endSurahId : sId >= endSurahId; sId += step) {
        const surah = quranData.find(s => s.id === sId);
        if (!surah) continue;
        
        let fromAyah = 1;
        let toAyah = surah.ayahs.length;
        
        if (sId === startSurahId) {
            fromAyah = startAyah;
        }
        if (sId === endSurahId) {
            toAyah = endAyah; // In both directions, the end surah stops at the selected endAyah!
        }
        
        // Collect ayahs for this surah
        const memorizedAyahs = surah.ayahs.filter(a => a.a >= fromAyah && a.a <= toAyah);
        
        if (memorizedAyahs.length === 0) continue;
        
        totalAyahs += memorizedAyahs.length;
        
        // Add to global pages to avoid rounding accumulation in the final total
        memorizedAyahs.forEach(a => {
            if (!globalPages[a.p]) globalPages[a.p] = 0;
            globalPages[a.p] += a.w;
        });
        
        // Calculate pages for this specific surah (for details table)
        const pagesInSurah = {};
        memorizedAyahs.forEach(a => {
            if (!pagesInSurah[a.p]) pagesInSurah[a.p] = 0;
            pagesInSurah[a.p] += a.w;
        });
        
        let surahPagesExact = 0;
        for (const [pageNum, words] of Object.entries(pagesInSurah)) {
            const totalWordsOnPage = pageWordsMap[pageNum];
            surahPagesExact += (words / totalWordsOnPage);
        }
        
        details.push({
            name: cleanSurahName(surah.name),
            ayahsCount: memorizedAyahs.length,
            pagesCount: surahPagesExact
        });
    }

    // Calculate EXACT Total Pages based on the global pages map
    let exactTotalPagesVal = 0;
    for (const [pageNum, words] of Object.entries(globalPages)) {
        const totalWordsOnPage = pageWordsMap[pageNum];
        exactTotalPagesVal += (words / totalWordsOnPage);
    }
    totalPagesVal = exactTotalPagesVal;
    
    // Update UI
    totalAyahsEl.innerText = totalAyahs;
    totalPagesEl.innerText = formatFraction(totalPagesVal);
    
    detailsBody.innerHTML = details.map(d => `
        <tr>
            <td>${d.name}</td>
            <td><span class="badge">${d.ayahsCount} آية</span></td>
        </tr>
    `).join('');
    
    resultSection.classList.remove('hidden');
    resultSection.scrollIntoView({ behavior: 'smooth' });
});

// Init
initTheme();
// Wait for quranData to be loaded
window.addEventListener('DOMContentLoaded', () => {
    if (typeof quranData !== 'undefined') {
        initData();
    } else {
        alert('خطأ: بيانات القرآن غير موجودة!');
    }
});
